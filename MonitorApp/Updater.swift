import AppKit
import MonitorCore
import Sparkle

/// Sparkle updates (plan section 2, direct distribution). Starts only in builds that carry a
/// real EdDSA public key and an https feed (see `UpdateConfiguration`); otherwise it does
/// nothing and the "Check for Updates…" command is hidden. Automatic checks (once a day) need
/// the user's permission, which Sparkle asks for on the second launch.
@MainActor
final class Updater {
    private let controller: SPUStandardUpdaterController?

    init(configuration: UpdateConfiguration = UpdateConfiguration(bundle: .main)) {
        controller = configuration.isEnabled
            ? SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
            : nil
    }

    var isAvailable: Bool { controller != nil }

    /// Sparkle asks for permission on the second launch; this is the user's answer, which
    /// Settings can change at any time. Sparkle stores it in the app's preferences.
    var automaticallyChecks: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    func checkForUpdates() {
        // A menu bar app is not active by default; bring Sparkle's window to the front.
        NSApp.activate()
        controller?.checkForUpdates(nil)
    }
}
