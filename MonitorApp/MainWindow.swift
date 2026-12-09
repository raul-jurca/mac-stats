import SwiftUI

/// Placeholder; the main window is built in phase 3.
struct MainWindow: Scene {
    static let id = "main"
    let model: AppModel

    var body: some Scene {
        Window("Mac Stats", id: Self.id) {
            Text("Active apps").padding(40)
        }
    }
}
