#if DEBUG
import AppKit
import MonitorCore
import SwiftUI

/// Debug-only: `Mac Stats --render-snapshots <dir>` renders the app's views offscreen with live
/// data into PNG files, then quits. Used to check the interface without screen recording access.
@MainActor
enum DebugSnapshots {
    static var outputDirectory: URL? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--render-snapshots"), index + 1 < args.count else { return nil }
        return URL(fileURLWithPath: args[index + 1], isDirectory: true)
    }

    static func run(model: AppModel, views: @escaping @MainActor () -> [(String, AnyView, CGSize)]) {
        guard let directory = outputDirectory else { return }
        model.windowState = .visible
        model.panelOpen = true
        if ProcessInfo.processInfo.arguments.contains("--simulate-missing-sensors") {
            model.preferences.windowBar = Set(Metric.allCases)
        }
        // Let a few readings arrive so the views show real values.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for (name, view, size) in views() {
                render(view, size: size, to: directory.appendingPathComponent("\(name).png"))
            }
            NSApp.terminate(nil)
        }
    }

    private static func render(_ view: AnyView, size: CGSize, to url: URL) {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let fitting = host.fittingSize
        if fitting.height > 0 { host.frame.size.height = max(fitting.height, 10) }
        window.setContentSize(host.frame.size)
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
