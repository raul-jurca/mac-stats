import Testing
@testable import MonitorCore

@Suite struct SchedulePlanTests {
    @Test func nothingDisplayedMeansNoTimers() {
        let demand = Demand(menuBar: [], window: .closed, windowBar: Metric.defaultWindowBar, pauseWhenHidden: true)
        #expect(SchedulePlan(demand: demand, fastInterval: .one).intervals.isEmpty)
    }

    @Test func defaultMenuBarRunsFastAndSlowOnly() {
        let demand = Demand(menuBar: Metric.defaultMenuBar, window: .closed, windowBar: Metric.defaultWindowBar, pauseWhenHidden: true)
        let plan = SchedulePlan(demand: demand, fastInterval: .two)
        #expect(plan.intervals == [.fast: .seconds(2), .slow: .seconds(15)])
        #expect(plan.metrics == [.cpu, .memory, .battery])
    }

    @Test func visibleWindowAddsProcessesAndItsBarMetrics() {
        let demand = Demand(menuBar: [.cpu], window: .visible, windowBar: [.cpu, .temperature], pauseWhenHidden: true)
        let plan = SchedulePlan(demand: demand, fastInterval: .one)
        #expect(plan.intervals == [.fast: .seconds(1), .processes: .seconds(1), .sensors: .seconds(5)])
        // Details always show processor and memory.
        #expect(plan.metrics == [.cpu, .memory, .temperature])
    }

    @Test func hiddenWindowPausesUnlessTheUserTurnedPauseOff() {
        var demand = Demand(menuBar: [], window: .hidden, windowBar: [.cpu], pauseWhenHidden: true)
        #expect(SchedulePlan(demand: demand, fastInterval: .one).intervals.isEmpty)
        demand.pauseWhenHidden = false
        #expect(SchedulePlan(demand: demand, fastInterval: .one).intervals[.processes] == .seconds(1))
    }

    @Test func sensorsSlowDownWithTheFiveSecondInterval() {
        let demand = Demand(menuBar: [], window: .visible, windowBar: [.fans], pauseWhenHidden: true)
        #expect(SchedulePlan(demand: demand, fastInterval: .five).intervals[.sensors] == .seconds(10))
    }

    @Test func toleranceIsAtLeastTenPercent() {
        #expect(SchedulePlan.tolerance(for: .seconds(1)) == .milliseconds(100))
        #expect(SchedulePlan.tolerance(for: .seconds(15)) == .milliseconds(1500))
    }
}

@Suite struct DemandFromPreferencesTests {
    @Test func demandCarriesTheUsersChoices() {
        let prefs = Preferences(menuBar: [.gpu], windowBar: [.fans], fastInterval: .five, pauseWhenHidden: false)
        let demand = Demand(preferences: prefs, window: .hidden)
        #expect(demand == Demand(menuBar: [.gpu], window: .hidden, windowBar: [.fans], pauseWhenHidden: false))
    }
}
