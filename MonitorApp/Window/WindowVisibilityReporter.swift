import AppKit
import MonitorCore
import SwiftUI

/// Reports the main window's real visibility to the model: visible, hidden (minimized, covered,
/// on another Space, app hidden) or closed. This is what pauses the process list when nobody
/// can see it. (The Dock icon is the app delegate's: it counts all of the app's windows.)
struct WindowVisibilityReporter: NSViewRepresentable {
    let model: AppModel

    func makeNSView(context: Context) -> NSView {
        let view = ReporterView()
        view.onChange = { state in model.windowState = state }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    final class ReporterView: NSView {
        var onChange: ((WindowState) -> Void)?
        private weak var observedWindow: NSWindow?
        private var visibility = WindowVisibility()

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stopObserving()
            observedWindow = window
            let center = NotificationCenter.default
            guard let window else { return }
            center.addObserver(self, selector: #selector(occlusionChanged), name: NSWindow.didChangeOcclusionStateNotification, object: window)
            center.addObserver(self, selector: #selector(willClose), name: NSWindow.willCloseNotification, object: window)
            occlusionChanged()
        }

        private func stopObserving() {
            guard let old = observedWindow else { return }
            let center = NotificationCenter.default
            center.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: old)
            center.removeObserver(self, name: NSWindow.willCloseNotification, object: old)
            observedWindow = nil
        }

        @objc private func occlusionChanged() {
            guard let window, let state = visibility.occlusionChanged(visible: window.occlusionState.contains(.visible)) else { return }
            onChange?(state)
        }

        @objc private func willClose() {
            // Final: later occlusion changes from the order-out are ignored.
            stopObserving()
            onChange?(visibility.willClose())
        }
    }
}
