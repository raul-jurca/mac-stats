import Testing
@testable import MonitorCore

@Suite struct FormattingTests {
    @Test func percentRoundsToWholeNumberAndClamps() {
        #expect(Format.percent(0.424) == "42%")
        #expect(Format.percent(0.425) == "43%")
        #expect(Format.percent(1.7) == "100%")
        #expect(Format.percent(-0.2) == "0%")
    }

    @Test func bytesUseBinaryUnitsWithOneDecimalAboveKilobyte() {
        #expect(Format.bytes(512) == "512 B")
        #expect(Format.bytes(1536) == "1.5 KB")
        #expect(Format.bytes(3 * 1024 * 1024 * 1024) == "3.0 GB")
    }

    @Test func rateAppendsPerSecond() {
        #expect(Format.rate(bytesPerSecond: 2048) == "2.0 KB/s")
    }

    @Test func temperatureHasNoDecimals() {
        #expect(Format.celsius(47.6) == "48 °C")
    }
}
