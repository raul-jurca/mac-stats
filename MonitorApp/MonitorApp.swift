import MonitorCore
import SwiftUI

@main
struct MonitorApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarPanel(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)

        MainWindow(model: model)
    }

    init() {
        #if DEBUG
        let model = model
        DispatchQueue.main.async {
            DebugSnapshots.run(model: model, views: [
                ("menubar-label", AnyView(MenuBarLabel(model: model).padding(6).background(Color.black)), CGSize(width: 360, height: 30)),
                ("menubar-panel", AnyView(MenuBarPanel(model: model).background(Theme.card)), CGSize(width: 320, height: 600)),
                ("window", AnyView(MainWindowContent(model: model, editingBar: true)), CGSize(width: 1280, height: 900)),
                ("infobar", AnyView(InfoBar(model: model, editing: .constant(false)).frame(width: 1240).padding(10).background(Color.black)), CGSize(width: 1260, height: 100)),
                ("footprint", AnyView(FootprintCard(model: model).frame(width: 400).padding(10).background(Color.black)), CGSize(width: 420, height: 400)),
                ("details", AnyView(AppDetailsPanel(model: model).frame(width: 820).padding(10).background(Color.black)), CGSize(width: 840, height: 900)),
            ])
        }
        #endif
    }
}
