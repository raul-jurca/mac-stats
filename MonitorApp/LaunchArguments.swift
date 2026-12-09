import AppKit

/// Launch arguments used to drive the performance scenarios (docs/performance.md) without
/// clicking: `--show-window` opens the main window at launch, `--hide-after N` hides the app
/// after N seconds (the "window hidden" scenario).
enum LaunchArguments {
    static let showWindow = ProcessInfo.processInfo.arguments.contains("--show-window")

    static var hideAfter: TimeInterval? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--hide-after"), index + 1 < args.count else { return nil }
        return TimeInterval(args[index + 1])
    }

    @MainActor
    static func apply() {
        if let delay = hideAfter {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { NSApp.hide(nil) }
        }
    }
}
