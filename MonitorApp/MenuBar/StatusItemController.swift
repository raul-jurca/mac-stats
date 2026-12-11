import AppKit
import MonitorCore
import Observation
import SwiftUI

/// The status item, in AppKit: its title is set directly, and only when the text changes.
/// (A SwiftUI MenuBarExtra label re-renders to an image on every update, which measured
/// ~0.74% of a core at the 2 s interval: over the menu bar budget on its own.)
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    private let openWindow: () -> Void
    private var lastWidest = ""
    private let openSettings: () -> Void
    private let checkForUpdates: (() -> Void)?

    init(model: AppModel, openWindow: @escaping () -> Void, openSettings: @escaping () -> Void,
         checkForUpdates: (() -> Void)? = nil) {
        self.model = model
        self.openWindow = openWindow
        self.openSettings = openSettings
        self.checkForUpdates = checkForUpdates
        super.init()
        popover.behavior = .transient
        popover.delegate = self
        statusItem.button?.font = font
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover)
        statusItem.button?.setAccessibilityLabel(String(localized: "System monitor"))
        updateTitle()
    }

    private func updateTitle() {
        let (title, accessibility) = withObservationTracking {
            MenuBarText.make(store: model.store, preferences: model.preferences)
        } onChange: { [weak self] in
            DispatchQueue.main.async { self?.updateTitle() }
        }
        guard let button = statusItem.button else { return }
        if title.isEmpty {
            // No values chosen: the app's menu bar icon, so the item never disappears.
            guard button.image == nil else { return }
            let icon = NSImage(named: Glyph.menuBar.rawValue)
            icon?.isTemplate = true
            button.image = icon
            button.title = ""
            statusItem.length = NSStatusItem.squareLength
            lastWidest = ""
            button.setAccessibilityValue(accessibility)
            return
        }
        guard button.title != title else { return }
        button.image = nil
        // A fixed width per set of items (sized for "100%" in each), so a changing value never
        // re-lays out the menu bar: only the item's own snapshot is redrawn.
        let widest = MenuBarTitle.widest(title)
        if widest != lastWidest {
            lastWidest = widest
            let width = (widest as NSString).size(withAttributes: [.font: font]).width
            statusItem.length = ceil(width) + 12
        }
        button.title = title
        button.setAccessibilityValue(accessibility)
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            // The panel exists only while shown: a hidden SwiftUI panel would still re-render
            // on every reading.
            popover.contentViewController = NSHostingController(rootView: MenuBarPanel(
                model: model,
                openWindow: { [weak self] in self?.popover.performClose(nil); self?.openWindow() },
                openSettings: { [weak self] in self?.popover.performClose(nil); self?.openSettings() },
                checkForUpdates: checkForUpdates.map { check in { [weak self] in self?.popover.performClose(nil); check() } })
                .preferredColorScheme(.dark))
            // Activate first: an inactive accessory app gets no keystrokes, so the panel's
            // shortcuts and Tab navigation would go to the frontmost app.
            NSApp.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            button.highlight(true)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        statusItem.button?.highlight(false)
        popover.contentViewController = nil
    }
}

/// The status item text, e.g. "CPU 37%  RAM 70%  BAT 82%", and its spoken form.
enum MenuBarText {
    @MainActor
    static func make(store: Store, preferences: Preferences) -> (String, String) {
        let items = store.values.menuBarItems(preferences)
        guard !items.isEmpty else { return ("", String(localized: "System monitor")) }
        return (items.map { "\($0.short) \($0.percent)" }.joined(separator: "  "),
                items.map { "\(String(localized: $0.metric.title)) \($0.percent)" }.joined(separator: ", "))
    }
}
