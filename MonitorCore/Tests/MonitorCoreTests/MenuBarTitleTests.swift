import Testing
@testable import MonitorCore

struct MenuBarTitleTests {
    @Test func widestReplacesEveryNumberWithTheLargestPercent() {
        #expect(MenuBarTitle.widest("CPU 7%  RAM 64%  BAT 100%") == "CPU 100%  RAM 100%  BAT 100%")
    }

    @Test func widestIsTheSameForAnyValuesOfTheSameItems() {
        #expect(MenuBarTitle.widest("CPU 3%  RAM 9%") == MenuBarTitle.widest("CPU 99%  RAM 50%"))
    }
}
