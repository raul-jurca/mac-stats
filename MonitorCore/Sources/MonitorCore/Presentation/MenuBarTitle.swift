/// The menu bar status item's text helpers.
public enum MenuBarTitle {
    /// The title with every number replaced by "100": the widest it can get with those items.
    /// The status item is sized for this, so a changing value never re-lays out the menu bar.
    public static func widest(_ title: String) -> String {
        title.replacing(/\d+/, with: "100")
    }
}
