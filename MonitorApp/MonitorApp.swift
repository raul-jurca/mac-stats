import MonitorCore
import SwiftUI

// Minimal entry point wiring the engine to a menu bar label. Phase 2 (menu bar panel,
// toggles, launch at login) and phase 3 (main window) build on this.

@MainActor
final class AppModel {
    let store = Store()
    private var scheduler: Scheduler?
    var demand = Demand(menuBar: Metric.defaultMenuBar, window: .closed,
                        windowBar: Metric.defaultWindowBar, pauseWhenHidden: true) {
        didSet { scheduler?.update(demand, fastInterval: fastInterval) }
    }
    var fastInterval: FastInterval = .two {
        didSet { scheduler?.update(demand, fastInterval: fastInterval) }
    }

    init() {
        let store = store
        scheduler = Scheduler { reading in
            Task { @MainActor in store.apply(reading) }
        }
        scheduler?.update(demand, fastInterval: fastInterval)
    }
}

@main
struct MonitorApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            Button("Quit") { NSApplication.shared.terminate(nil) }
        } label: {
            MenuBarLabel(store: model.store, metrics: model.demand.menuBar)
        }
    }
}

struct MenuBarLabel: View {
    let store: Store
    let metrics: Set<Metric>

    var body: some View {
        Text(parts.joined(separator: "  ")).monospacedDigit()
    }

    private var parts: [String] {
        [Metric.cpu, .memory, .gpu, .storage, .battery].filter(metrics.contains).compactMap { metric in
            let value: Double? = switch metric {
            case .cpu: store.cpu?.total.total
            case .memory: store.memory?.fraction
            case .gpu: store.gpu?.fraction
            case .storage: store.storage?.fraction
            case .battery: store.battery?.fraction
            default: nil
            }
            return value.map { "\(label(metric)) \(Format.percent($0))" }
        }
    }

    private func label(_ metric: Metric) -> String {
        switch metric {
        case .cpu: "CPU"
        case .memory: "MEM"
        case .gpu: "GPU"
        case .storage: "SSD"
        case .battery: "BAT"
        default: ""
        }
    }
}
