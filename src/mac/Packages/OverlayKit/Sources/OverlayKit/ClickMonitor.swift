import AppKit

/// Reports where the left mouse button goes down in **other** apps (the overlays are click-through, so
/// that is the game). Listen-only: a global monitor receives a copy and cannot alter or send input.
/// Unlike keys, mouse events need no Input Monitoring permission.
///
/// Meant to run only while something on screen waits for the click – between clicks it costs nothing.
@MainActor
public final class ClickMonitor {
    private nonisolated(unsafe) var monitor: Any?

    public init() {}

    deinit {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    public var isRunning: Bool {
        monitor != nil
    }

    /// `onClick` gets the position in screen coordinates (AppKit, origin bottom-left).
    public func start(onClick: @escaping @MainActor (CGPoint) -> Void) {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { _ in
            MainActor.assumeIsolated { onClick(NSEvent.mouseLocation) }
        }
    }

    public func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}
