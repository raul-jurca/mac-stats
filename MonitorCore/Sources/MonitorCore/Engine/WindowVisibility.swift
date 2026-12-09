/// The main window's visibility as its notifications arrive. Closing is final: AppKit can post
/// an occlusion change during the order-out that follows a close, and that must not turn a
/// closed window back into a hidden one (which would keep its timers and the Dock icon).
public struct WindowVisibility: Sendable {
    private var closed = false

    public init() {}

    /// The new state, or nil when the change should be ignored.
    public mutating func occlusionChanged(visible: Bool) -> WindowState? {
        closed ? nil : (visible ? .visible : .hidden)
    }

    public mutating func willClose() -> WindowState {
        closed = true
        return .closed
    }
}

/// Dock icon and app menu only while one of the app's windows (main window, Settings) is open;
/// otherwise the app lives in the menu bar alone.
public enum ActivationPolicyChoice: Sendable, Equatable {
    case regular, accessory

    public init(openWindows: Int) {
        self = openWindows > 0 ? .regular : .accessory
    }
}
