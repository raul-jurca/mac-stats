import MonitorCore
import SwiftUI

/// "By total impact": running apps, highest impact first. The top 30 are listed until the user
/// asks for all, which keeps each refresh cheap.
struct AppListSection: View {
    @Bindable var model: AppModel
    @State private var showAll = false
    static let initialLimit = 30

    var body: some View {
        let apps = model.store.processes?.apps ?? []
        let rows = AppRow.rows(showAll ? apps : Array(apps.prefix(Self.initialLimit)), context: .current)
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    GlyphImage(name: Glyph.apps.rawValue, size: 20).foregroundStyle(Theme.secondaryText)
                    Text("By total impact")
                }
                    .font(.system(size: 20, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Select an app for details")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 8)
            if rows.isEmpty {
                Text(model.isPaused ? "Paused while the window is hidden" : "Reading running apps…")
                    .foregroundStyle(Theme.secondaryText)
                    .padding(8)
            }
            LazyVStack(spacing: 2) {
                ForEach(rows) { row in
                    AppRowView(row: row, selected: row.id == model.selectedAppID(in: apps)) {
                        model.selectedApp = row.id
                    }
                }
            }
            if apps.count > Self.initialLimit {
                Button(showAll ? "Show fewer" : "Show all \(apps.count)") { showAll.toggle() }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.accentText)
                    .padding(.horizontal, 8)
            }
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.downArrow) { moveSelection(by: 1, in: rows) }
        .onKeyPress(.upArrow) { moveSelection(by: -1, in: rows) }
        .accessibilityHint(Text("Use the up and down arrow keys to change the selected app"))
    }

    private func moveSelection(by step: Int, in rows: [AppRow]) -> KeyPress.Result {
        guard !rows.isEmpty else { return .ignored }
        let current = rows.firstIndex { $0.id == model.selectedAppID(in: model.store.processes?.apps ?? []) } ?? 0
        let next = min(max(current + step, 0), rows.count - 1)
        model.selectedApp = rows[next].id
        return .handled
    }
}

struct AppRowView: View {
    let row: AppRow
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AppIcon(name: row.name, initials: row.initials, bundlePath: row.bundlePath, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.name)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)
                    Text("PID \(String(row.pid)) · " + String(localized: "\(row.threads) threads"))
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondaryText)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 6) {
                    Text(row.cpuText)
                        .font(.system(size: 17, weight: .semibold))
                        .monospacedDigit()
                    PercentBar(fraction: row.impactFraction)
                }
                .frame(width: 84)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .frame(minHeight: 60)
            .background(selected ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(row.name))
        .accessibilityValue(Text("Processor \(row.cpuText), PID \(String(row.pid))"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// The app's Finder icon, or the design's initials tile for processes outside an app bundle.
struct AppIcon: View {
    let name: String
    let initials: String
    let bundlePath: String?
    let size: CGFloat

    var body: some View {
        Group {
            if let bundlePath, let image = IconCache.shared.icon(for: bundlePath) {
                Image(nsImage: image).resizable().interpolation(.high)
            } else {
                Text(initials)
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(Theme.accentText)
                    .frame(width: size, height: size)
                    .background(Theme.accent.opacity(0.22), in: RoundedRectangle(cornerRadius: size / 4))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Icons are loaded once per bundle; the list redraws every tick and must not hit the disk.
@MainActor
final class IconCache {
    static let shared = IconCache()
    private var icons: [String: NSImage] = [:]

    func icon(for bundlePath: String) -> NSImage? {
        if let icon = icons[bundlePath] { return icon }
        guard FileManager.default.fileExists(atPath: bundlePath) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: bundlePath)
        icon.size = NSSize(width: 64, height: 64)
        icons[bundlePath] = icon
        return icon
    }
}
