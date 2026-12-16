import AppKit
import SwiftUI

/// The main window in AppKit, created on demand and released when closed, so a closed window
/// costs no memory or redraws.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private var window: NSWindow?

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 900),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = "Mac Stats"
            window.titlebarAppearsTransparent = true
            window.appearance = NSAppearance(named: .darkAqua)
            window.backgroundColor = .black
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 760, height: 560)
            let content = NSHostingController(rootView: MainWindowRoot(model: model))
            // The window's size limits are set here. By default the hosting controller derives them
            // from the content again after every layout change: over half of the window's cost when
            // the list is sorted by name (docs/performance.md).
            content.sizingOptions = []
            window.contentViewController = content
            window.setContentSize(NSSize(width: 1280, height: 900))
            window.setFrameAutosaveName("MainWindow")
            if window.frame.origin == .zero { window.center() }
            window.delegate = self
            self.window = window
        }
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        // The reporter inside the content sets .closed; drop the window so its views are freed.
        DispatchQueue.main.async { self.window = nil }
    }
}
