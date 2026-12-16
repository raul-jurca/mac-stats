import Foundation
import Testing
@testable import MonitorCore

@Suite struct AppListQueryTests {
    func app(_ name: String, impact: Double) -> AppUsage {
        AppUsage(id: "/\(name)", name: name, bundlePath: nil, pids: [1], cpuCores: 0, memory: 0, threads: 0,
                 diskReadPerSecond: 0, diskWritePerSecond: 0, watts: 0, impact: impact)
    }

    /// As the store delivers them: highest impact first.
    var apps: [AppUsage] {
        [app("Safari", impact: 0.5), app("mail", impact: 0.3), app("Știri", impact: 0.2), app("App 10", impact: 0.1), app("App 2", impact: 0.05)]
    }

    func names(_ sort: AppSort, search: String = "") -> [String] {
        AppListQuery(sort: sort, search: search).apply(to: apps).map(\.name)
    }

    @Test func defaultIsHighestUsageFirst() {
        #expect(AppSort() == AppSort(key: .usage, ascending: false))
        #expect(names(AppSort()) == ["Safari", "mail", "Știri", "App 10", "App 2"])
    }

    @Test func usageAscendingPutsTheLightestFirst() {
        #expect(names(AppSort(key: .usage, ascending: true)) == ["App 2", "App 10", "Știri", "mail", "Safari"])
    }

    @Test func nameSortIgnoresCaseAndOrdersNumbersNaturally() {
        #expect(names(AppSort(key: .name, ascending: true)) == ["App 2", "App 10", "mail", "Safari", "Știri"])
        #expect(names(AppSort(key: .name, ascending: false)) == ["Știri", "Safari", "mail", "App 10", "App 2"])
    }

    @Test func sameNameKeepsAFixedOrderWhateverTheUsage() {
        var a = app("node", impact: 0.1), b = app("node", impact: 0.2)
        a.id = "/a"; b.id = "/b"
        let query = AppListQuery(sort: AppSort(key: .name, ascending: true))
        #expect(query.apply(to: [b, a]).map(\.id) == ["/a", "/b"])
        #expect(query.apply(to: [a, b]).map(\.id) == ["/a", "/b"])
    }

    @Test func searchIgnoresCaseDiacriticsAndOuterSpaces() {
        #expect(names(AppSort(), search: " MAIL ") == ["mail"])
        #expect(names(AppSort(), search: "stiri") == ["Știri"])
        #expect(names(AppSort(), search: "   ").count == 5)
        #expect(names(AppSort(), search: "zzz").isEmpty)
    }

    @Test func searchKeepsTheChosenOrder() {
        #expect(names(AppSort(key: .name, ascending: true), search: "app") == ["App 2", "App 10"])
    }

    @Test func selectingTheCurrentKeyFlipsItAndANewKeyStartsAtItsNaturalDirection() {
        var sort = AppSort()
        sort.select(.usage)
        #expect(sort == AppSort(key: .usage, ascending: true))
        sort.select(.name)
        #expect(sort == AppSort(key: .name, ascending: true))
        sort.select(.name)
        #expect(sort == AppSort(key: .name, ascending: false))
        sort.select(.usage)
        #expect(sort == AppSort(key: .usage, ascending: false))
    }

    /// The bar compares with the busiest app of all, not the busiest one listed.
    @Test func impactBarIsRelativeToTheGivenTop() {
        let rows = AppRow.rows([app("mail", impact: 0.25)], context: AppContext(coreCount: 10, totalMemory: 1), topImpact: 0.5)
        #expect(rows[0].impactFraction == 0.5)
    }

    @Test func sortIsSavedAndOlderSettingsGetTheDefault() throws {
        var prefs = Preferences()
        prefs.appSort = AppSort(key: .name, ascending: false)
        let data = try JSONEncoder().encode(prefs)
        #expect(try JSONDecoder().decode(Preferences.self, from: data) == prefs)
        #expect(try JSONDecoder().decode(Preferences.self, from: Data("{}".utf8)).appSort == AppSort())
        let unknown = Data(#"{"appSort":{"key":"future","ascending":true}}"#.utf8)
        #expect(try JSONDecoder().decode(Preferences.self, from: unknown).appSort == AppSort())
    }
}
