import Testing
@testable import MonitorCore

struct UpdateConfigurationTests {
    let key = "pfIShU4dEXqPd5ObYNfDBiQWcXozk7estwzTnF9BamQ=" // 32 bytes, base64

    @Test func aRealKeyAndAnHTTPSFeedEnableUpdates() {
        #expect(UpdateConfiguration(feedURL: "https://example.com/appcast.xml", publicKey: key).isEnabled)
    }

    @Test func thePlaceholderKeyDisablesUpdates() {
        #expect(!UpdateConfiguration(feedURL: "https://example.com/appcast.xml",
                                     publicKey: UpdateConfiguration.placeholderKey).isEnabled)
    }

    @Test func aMissingOrMalformedKeyDisablesUpdates() {
        #expect(!UpdateConfiguration(feedURL: "https://example.com/appcast.xml", publicKey: nil).isEnabled)
        #expect(!UpdateConfiguration(feedURL: "https://example.com/appcast.xml", publicKey: "abc").isEnabled)
    }

    @Test func aMissingOrPlainHTTPFeedDisablesUpdates() {
        #expect(!UpdateConfiguration(feedURL: nil, publicKey: key).isEnabled)
        #expect(!UpdateConfiguration(feedURL: "http://example.com/appcast.xml", publicKey: key).isEnabled)
    }
}
