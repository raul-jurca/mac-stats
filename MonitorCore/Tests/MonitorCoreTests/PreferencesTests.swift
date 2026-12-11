import Foundation
import Testing
@testable import MonitorCore

@Suite struct PreferencesTests {
    func freshDefaults() -> UserDefaults {
        let name = "prefs-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func defaultsMatchThePlan() {
        let prefs = Preferences()
        #expect(prefs.menuBar == [.cpu, .memory, .battery])
        #expect(prefs.windowBar == [.cpu, .memory, .gpu, .temperature, .battery])
        #expect(prefs.fastInterval == .five)
        #expect(prefs.pauseWhenHidden)
    }

    @Test func menuBarAcceptsOnlyItsFiveChoices() {
        var prefs = Preferences()
        prefs.toggleMenuBar(.temperature)
        #expect(!prefs.menuBar.contains(.temperature))
        prefs.toggleMenuBar(.gpu)
        #expect(prefs.menuBar.contains(.gpu))
        prefs.toggleMenuBar(.gpu)
        #expect(!prefs.menuBar.contains(.gpu))
    }

    @Test func restoringMenuBarDefaultsLeavesOtherSettingsAlone() {
        var prefs = Preferences()
        prefs.menuBar = [.storage]
        prefs.fastInterval = .one
        prefs.restoreMenuBarDefaults()
        #expect(prefs.menuBar == Metric.defaultMenuBar)
        #expect(prefs.fastInterval == .one)
    }

    @Test func displayOrderFollowsTheDesign() {
        #expect(Metric.menuBarOrder == [.cpu, .memory, .gpu, .storage, .battery])
        #expect(Preferences(menuBar: [.battery, .cpu, .storage]).orderedMenuBar == [.cpu, .storage, .battery])
        #expect(Preferences(windowBar: [.fans, .cpu, .network]).orderedWindowBar == [.cpu, .network, .fans])
    }

    @Test func storeRoundTripsThroughUserDefaults() {
        let defaults = freshDefaults()
        var prefs = Preferences()
        prefs.menuBar = [.gpu]
        prefs.pauseWhenHidden = false
        PreferencesStore(defaults: defaults).save(prefs)
        #expect(PreferencesStore(defaults: defaults).load() == prefs)
    }

    @Test func corruptOrMissingDataFallsBackToDefaults() {
        let defaults = freshDefaults()
        #expect(PreferencesStore(defaults: defaults).load() == Preferences())
        defaults.set(Data("not json".utf8), forKey: PreferencesStore.key)
        #expect(PreferencesStore(defaults: defaults).load() == Preferences())
    }

    @Test func unknownMetricNamesFromANewerVersionAreIgnored() {
        let defaults = freshDefaults()
        let json = #"{"menuBar":["cpu","thermalPressure"],"windowBar":["memory"],"fastInterval":1,"pauseWhenHidden":true}"#
        defaults.set(Data(json.utf8), forKey: PreferencesStore.key)
        let prefs = PreferencesStore(defaults: defaults).load()
        #expect(prefs.menuBar == [.cpu])
        #expect(prefs.fastInterval == .one)
    }

    @Test func aMissingOrUnknownIntervalFallsBackToTheDefault() {
        for json in [#"{"menuBar":["cpu"],"windowBar":["memory"],"pauseWhenHidden":true}"#,
                     #"{"menuBar":["cpu"],"windowBar":["memory"],"fastInterval":3,"pauseWhenHidden":true}"#] {
            let defaults = freshDefaults()
            defaults.set(Data(json.utf8), forKey: PreferencesStore.key)
            #expect(PreferencesStore(defaults: defaults).load().fastInterval == .five)
        }
    }
}
