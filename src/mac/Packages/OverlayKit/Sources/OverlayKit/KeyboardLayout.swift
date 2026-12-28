import Carbon.HIToolbox
import Foundation

/// Resolves physical key codes under the active keyboard layout so letter shortcuts match their
/// printed labels on QWERTZ, AZERTY and other non-US layouts.
public enum KeyboardLayout {
    private static let letterKeyCodes: Range<Int64> = 0 ..< 51

    public static func keyCode(forLetter letter: Character, fallback: Int64) -> Int64 {
        let target = String(letter).lowercased()
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let rawPtr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return fallback }
        let layoutData = Unmanaged<CFData>.fromOpaque(rawPtr).takeUnretainedValue() as Data
        let matched = layoutData.withUnsafeBytes { bytes -> Int64? in
            guard let ptr = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else {
                return nil
            }
            for code in letterKeyCodes where character(for: UInt16(code), layout: ptr) == target {
                return code
            }
            return nil
        }
        return matched ?? fallback
    }

    private static func character(for keyCode: UInt16, layout: UnsafePointer<UCKeyboardLayout>) -> String? {
        var deadKeyState: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(
            layout,
            keyCode,
            UInt16(kUCKeyActionDisplay),
            0,
            UInt32(LMGetKbdType()),
            OptionBits(kUCKeyTranslateNoDeadKeysBit),
            &deadKeyState,
            chars.count,
            &length,
            &chars
        )
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: chars, count: length).lowercased()
    }
}
