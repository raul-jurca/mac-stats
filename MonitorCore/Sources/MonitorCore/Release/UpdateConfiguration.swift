import Foundation

/// Whether Sparkle updates can run, from the Info.plist keys `SUFeedURL` and `SUPublicEDKey`.
/// Builds without a real signing key (development, ad-hoc) skip the updater entirely, instead of
/// showing Sparkle's "the updater failed to start" alert.
public struct UpdateConfiguration: Equatable, Sendable {
    /// The value project.yml ships with until `scripts/release/generate-keys.sh` is run.
    public static let placeholderKey = "REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY"

    public let feedURL: String?
    public let publicKey: String?

    public init(feedURL: String?, publicKey: String?) {
        self.feedURL = feedURL
        self.publicKey = publicKey
    }

    public init(bundle: Bundle) {
        self.init(feedURL: bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String,
                  publicKey: bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String)
    }

    public var isEnabled: Bool {
        guard let feedURL, let url = URL(string: feedURL), url.scheme == "https", url.host != nil else { return false }
        // An EdDSA (ed25519) public key: 32 bytes, base64.
        guard let publicKey, let data = Data(base64Encoded: publicKey), data.count == 32 else { return false }
        return true
    }
}
