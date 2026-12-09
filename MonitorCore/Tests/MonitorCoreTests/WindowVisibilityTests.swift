import Testing
@testable import MonitorCore

struct WindowVisibilityTests {
    @Test func occlusionReportsVisibleOrHidden() {
        var visibility = WindowVisibility()
        #expect(visibility.occlusionChanged(visible: true) == .visible)
        #expect(visibility.occlusionChanged(visible: false) == .hidden)
    }

    @Test func closingIsFinalEvenIfAnOcclusionChangeFollows() {
        // The order-out after a close can post an occlusion change; it must not revive the window.
        var visibility = WindowVisibility()
        _ = visibility.occlusionChanged(visible: true)
        #expect(visibility.willClose() == .closed)
        #expect(visibility.occlusionChanged(visible: false) == nil)
        #expect(visibility.occlusionChanged(visible: true) == nil)
    }
}

struct ActivationPolicyTests {
    @Test func theDockIconShowsOnlyWhileAnAppWindowIsOpen() {
        #expect(ActivationPolicyChoice(openWindows: 0) == .accessory)
        #expect(ActivationPolicyChoice(openWindows: 1) == .regular)
        #expect(ActivationPolicyChoice(openWindows: 2) == .regular)
    }
}
