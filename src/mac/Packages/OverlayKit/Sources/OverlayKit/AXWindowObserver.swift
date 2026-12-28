import ApplicationServices
import Foundation

/// Observes a target app's window move/resize/minimize events via Accessibility when granted.
/// Never prompts for Accessibility permission – callers use polling as a fallback.
@MainActor
public final class AXWindowObserver {
    private final class Box: @unchecked Sendable {
        weak var owner: AXWindowObserver?
        init(_ owner: AXWindowObserver) {
            self.owner = owner
        }
    }

    private nonisolated static let notifications: [String] = [
        kAXMovedNotification,
        kAXResizedNotification,
        kAXWindowMiniaturizedNotification,
        kAXWindowDeminiaturizedNotification,
        kAXFocusedWindowChangedNotification,
        kAXUIElementDestroyedNotification
    ]

    private nonisolated(unsafe) var observer: AXObserver?
    private nonisolated(unsafe) var appElement: AXUIElement?
    private nonisolated(unsafe) var box: Unmanaged<Box>?
    private var onChange: (@MainActor () -> Void)?

    public init() {}

    deinit {
        if let observer {
            if let appElement {
                for name in Self.notifications {
                    AXObserverRemoveNotification(observer, appElement, name as CFString)
                }
            }
            CFRunLoopRemoveSource(
                CFRunLoopGetMain(),
                AXObserverGetRunLoopSource(observer),
                .commonModes
            )
        }
        box?.release()
    }

    public var isActive: Bool {
        observer != nil
    }

    @discardableResult
    public func start(pid: pid_t, onChange: @escaping @MainActor () -> Void) -> Bool {
        stop()
        guard AXIsProcessTrusted() else { return false }
        var created: AXObserver?
        guard AXObserverCreate(pid, axWindowCallback, &created) == .success, let created else {
            return false
        }
        let retained = Unmanaged.passRetained(Box(self))
        let app = AXUIElementCreateApplication(pid)
        var added = 0
        for name in Self.notifications
            where AXObserverAddNotification(created, app, name as CFString, retained.toOpaque()) == .success {
            added += 1
        }
        guard added > 0 else {
            retained.release()
            return false
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observer = created
        appElement = app
        box = retained
        self.onChange = onChange
        return true
    }

    public func stop() {
        if let observer {
            if let appElement {
                for name in Self.notifications {
                    AXObserverRemoveNotification(observer, appElement, name as CFString)
                }
            }
            CFRunLoopRemoveSource(
                CFRunLoopGetMain(),
                AXObserverGetRunLoopSource(observer),
                .commonModes
            )
        }
        observer = nil
        appElement = nil
        onChange = nil
        box?.release()
        box = nil
    }

    private func notify() {
        onChange?()
    }

    fileprivate nonisolated static func handleCallback(refcon: UnsafeMutableRawPointer?) {
        guard let refcon else { return }
        let box = Unmanaged<Box>.fromOpaque(refcon).takeUnretainedValue()
        MainActor.assumeIsolated { box.owner?.notify() }
    }
}

private func axWindowCallback(
    _: AXObserver,
    _: AXUIElement,
    _: CFString,
    refcon: UnsafeMutableRawPointer?
) {
    // AXObserver's run loop source is attached to CFRunLoopGetMain().
    AXWindowObserver.handleCallback(refcon: refcon)
}
