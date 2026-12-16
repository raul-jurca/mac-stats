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
        // `--search <text>` renders the app list as if the user had typed that.
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "--search"), index + 1 < args.count { model.appSearch = args[index + 1] }
        // Let a few readings arrive so the views show real values.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            // Rendering stays in this run loop turn, so no live reading can replace the sample.
            if DebugSampleData.isRequested { DebugSampleData.fill(model.store) }
            for (name, view, size) in views() {
                render(view, size: size, to: directory.appendingPathComponent("\(name).png"))
            }
            NSApp.terminate(nil)
        }
    }

    private static func render(_ view: AnyView, size: CGSize, to url: URL) {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark).environment(\.controlActiveState, .key))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let fitting = host.fittingSize
        if fitting.height > 0 { host.frame.size.height = max(fitting.height, 10) }
        window.setContentSize(host.frame.size)
        host.layoutSubtreeIfNeeded()
        // Always 2x, whatever display the Mac is using.
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width * 2),
                                         pixelsHigh: Int(host.bounds.height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
