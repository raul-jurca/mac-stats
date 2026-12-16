import Foundation

/// The order of the app list. Usage is the impact score the store already sorts by.
public struct AppSort: Equatable, Sendable, Codable {
    public enum Key: String, Sendable, Codable, CaseIterable {
        case name, usage

        /// The direction people expect first: A to Z, and the heaviest app on top.
        var startsAscending: Bool { self == .name }
    }

    public var key: Key
    public var ascending: Bool

    public init(key: Key = .usage, ascending: Bool = false) {
        self.key = key
        self.ascending = ascending
    }

    /// Choosing the current key again reverses it; another key starts at its natural direction.
    public mutating func select(_ key: Key) {
        self = AppSort(key: key, ascending: key == self.key ? !ascending : key.startsAscending)
    }
}

/// Which apps the list shows, and in what order.
public struct AppListQuery: Equatable, Sendable {
    public var sort: AppSort
    public var search: String

    public init(sort: AppSort = AppSort(), search: String = "") {
        self.sort = sort
        self.search = search
    }

    /// `apps` must be sorted by impact, highest first, as `ProcessSnapshot.apps` is. The default
    /// order therefore costs nothing; only sorting by name sorts on each reading.
    public func apply(to apps: [AppUsage]) -> [AppUsage] {
        let term = search.trimmingCharacters(in: .whitespaces)
        let found = term.isEmpty ? apps : apps.filter { $0.name.localizedStandardContains(term) }
        switch sort.key {
        case .usage:
            return sort.ascending ? found.reversed() : found
        case .name:
            // The id settles equal names, so they do not swap places as their usage changes.
            let sorted = found.sorted {
                let order = $0.name.localizedStandardCompare($1.name)
                return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
            }
            return sort.ascending ? sorted : sorted.reversed()
        }
    }
}
