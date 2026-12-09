import AppKit
import MonitorCore
import SwiftUI

/// Reports the main window's real visibility to the model: visible, hidden (minimized, covered,
/// on another Space, app hidden) or closed. This is what pauses the process list when nobody
/// can see it. Also shows the app in the Dock only while the window is open.
struct WindowVisibilityReporter: NSViewRepresentable {
    let model: AppModel

    func makeNSView(context: Context) -> NSView {
        let view = ReporterView()
        view.onChange = { state in
            model.windowState = state
            NSApp.setActivationPolicy(state == .closed ? .accessory : .regular)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    final class ReporterView: NSView {
        var onChange: ((WindowState) -> Void)?
        private weak var observedWindow: NSWindow?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            if let old = observedWindow {
                center.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: old)
                center.removeObserver(self, name: NSWindow.willCloseNotification, object: old)
            }
            observedWindow = window
            guard let window else { return }
            center.addObserver(self, selector: #selector(occlusionChanged), name: NSWindow.didChangeOcclusionStateNotification, object: window)
            center.addObserver(self, selector: #selector(willClose), name: NSWindow.willCloseNotification, object: window)
            occlusionChanged()
        }

        @objc private func occlusionChanged() {
            guard let window else { return }
            onChange?(window.occlusionState.contains(.visible) ? .visible : .hidden)
        }

        @objc private func willClose() {
            onChange?(.closed)
        }
    }
}
