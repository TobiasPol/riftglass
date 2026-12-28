import AppKit
import CoreGraphics
import os

/// Watches the Tab key and the ⌥A overlay toggle with a **listen-only** event tap (never blocks or
/// alters input – the game still receives both keys).
///
/// Runs on the main run loop – a listen-only tap cannot delay input, so no extra thread is needed.
/// Requires Input Monitoring; after granting it macOS needs an app restart.
@MainActor
public final class HotkeyMonitor {
    public static let tabKeyCode: Int64 = 48
    /// `kVK_ANSI_A`; with Option (and no ⌘/⌃) it toggles the augment overlay.
    public static let toggleKeyCode: Int64 = 0

    /// Called with `true` on key down and `false` on key up (repeats are ignored).
    public var onTabChange: ((Bool) -> Void)?
    /// Called on toggle shortcut key down (repeats are ignored).
    public var onToggle: (() -> Void)?
    /// Key code used with Option to trigger `onToggle` (defaults to `kVK_ANSI_A`).
    public var toggleKeyCode: Int64 = HotkeyMonitor.toggleKeyCode
    /// Events are only reported while this returns true (e.g. the game is frontmost).
    public var isActive: () -> Bool = { true }

    private final class CallbackBox: @unchecked Sendable {
        weak var monitor: HotkeyMonitor?
        init(_ monitor: HotkeyMonitor) {
            self.monitor = monitor
        }
    }

    private nonisolated(unsafe) var tap: CFMachPort?
    private nonisolated(unsafe) var source: CFRunLoopSource?
    private nonisolated(unsafe) var callbackBox: Unmanaged<CallbackBox>?
    private var isDown = false
    private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "Hotkey")

    public init() {}

    deinit {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        callbackBox?.release()
    }

    public static var hasPermission: Bool {
        CGPreflightListenEventAccess()
    }

    /// Shows the system prompt (once) and returns the current state.
    @discardableResult
    public static func requestPermission() -> Bool {
        CGRequestListenEventAccess()
    }

    public var isRunning: Bool {
        tap != nil
    }

    /// Returns false without Input Monitoring permission.
    @discardableResult
    public func start() -> Bool {
        guard tap == nil else { return true }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        let retained = Unmanaged.passRetained(CallbackBox(self))
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .tailAppendEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: hotkeyCallback,
            userInfo: retained.toOpaque()
        )
        else {
            retained.release()
            logger.notice("Event tap not created – Input Monitoring missing")
            return false
        }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        callbackBox = retained
        return true
    }

    /// Idempotent; safe to call multiple times before release.
    public func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        callbackBox?.release()
        callbackBox = nil
        tap = nil
        source = nil
        setDown(false)
    }

    func handle(_ type: CGEventType, keyCode: Int64, isRepeat: Bool, flags: CGEventFlags) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            setDown(false)
        case .keyDown, .keyUp:
            guard !isRepeat else { return }
            if keyCode == Self.tabKeyCode {
                setDown(type == .keyDown && Self.isPlainTab(flags) && isActive())
            } else if keyCode == toggleKeyCode, type == .keyDown, Self.isToggleChord(flags), isActive() {
                onToggle?()
            }
        default:
            break
        }
    }

    /// No Command, Control or Option held (Shift+Tab still counts).
    nonisolated static func isPlainTab(_ flags: CGEventFlags) -> Bool {
        flags.isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate])
    }

    /// Option held, Command and Control not (⌥⇧A also counts).
    nonisolated static func isToggleChord(_ flags: CGEventFlags) -> Bool {
        flags.contains(.maskAlternate) && !flags.contains(.maskCommand) && !flags.contains(.maskControl)
    }

    private func setDown(_ down: Bool) {
        guard down != isDown else { return }
        isDown = down
        onTabChange?(down)
    }

    fileprivate nonisolated static func handleTapEvent(
        _ type: CGEventType,
        keyCode: Int64,
        isRepeat: Bool,
        flags: CGEventFlags,
        refcon: UnsafeMutableRawPointer?
    ) {
        guard let refcon else { return }
        let box = Unmanaged<CallbackBox>.fromOpaque(refcon).takeUnretainedValue()
        // The tap's run loop source is on the main run loop.
        MainActor.assumeIsolated {
            box.monitor?.handle(type, keyCode: keyCode, isRepeat: isRepeat, flags: flags)
        }
    }
}

private func hotkeyCallback(
    proxy _: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    let isKey = type == .keyDown || type == .keyUp
    // Read plain values here; the CGEvent itself must not cross into the actor.
    let keyCode = isKey ? event.getIntegerValueField(.keyboardEventKeycode) : 0
    let isRepeat = isKey ? event.getIntegerValueField(.keyboardEventAutorepeat) != 0 : false
    HotkeyMonitor.handleTapEvent(type, keyCode: keyCode, isRepeat: isRepeat, flags: event.flags, refcon: refcon)
    return Unmanaged.passUnretained(event)
}
