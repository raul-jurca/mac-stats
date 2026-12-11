import Foundation
import Testing
@testable import MonitorCore

struct GlyphTests {
    /// The asset catalog the app and the widgets ship (MonitorIcons/Assets.xcassets).
    static let catalog = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("MonitorIcons/Assets.xcassets")

    func imageSetExists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: Self.catalog.appendingPathComponent("\(name).imageset/Contents.json").path)
    }

    @Test func everyMetricHasItsOwnGlyphInTheCatalog() {
        for metric in Metric.allCases {
            #expect(imageSetExists(metric.glyph), "missing \(metric.glyph) for \(metric)")
        }
        #expect(Set(Metric.allCases.map(\.glyph)).count == Metric.allCases.count)
    }

    @Test func everyInterfaceGlyphIsInTheCatalog() {
        for name in Glyph.allCases.map(\.rawValue) {
            #expect(imageSetExists(name), "missing \(name)")
        }
    }

    @Test func metricsUseTheirNamedGlyphs() {
        #expect(Metric.cpu.glyph == "glyph-processor")
        #expect(Metric.gpu.glyph == "glyph-graphics")
        #expect(Metric.fans.glyph == "glyph-fans")
    }

    @Test func detailMetersUseTheMatchingGlyphs() {
        #expect(AppDetail.MeterKind.processor.glyph == Metric.cpu.glyph)
        #expect(AppDetail.MeterKind.memory.glyph == Metric.memory.glyph)
        #expect(AppDetail.MeterKind.energy.glyph == Glyph.energy.rawValue)
        #expect(AppDetail.MeterKind.disk.glyph == Metric.storage.glyph)
    }
}
