import Testing
@testable import MonitorCore

@Suite struct SMCDecodingTests {
    @Test func fourCharCodeRoundTrips() {
        #expect(SMCKey.code("TC0P") == 0x5443_3050)
        #expect(SMCKey.string(0x5443_3050) == "TC0P")
    }

    @Test func decodesFloatLittleEndian() {
        let bytes: [UInt8] = withUnsafeBytes(of: Float32(47.5).bitPattern.littleEndian, Array.init)
        #expect(SMCValue.decode(type: "flt ", bytes: bytes) == 47.5)
    }

    @Test func decodesSignedFixedPoint78() {
        #expect(SMCValue.decode(type: "sp78", bytes: [0x2F, 0x80]) == 47.5)
    }

    @Test func decodesUnsignedFixedPointE2() {
        #expect(SMCValue.decode(type: "fpe2", bytes: [0x1F, 0x40]) == 2000) // 0x1F40 >> 2
    }

    @Test func decodesUnsignedIntegers() {
        #expect(SMCValue.decode(type: "ui8 ", bytes: [2]) == 2)
        #expect(SMCValue.decode(type: "ui16", bytes: [0x01, 0x00]) == 256)
    }

    @Test func unknownTypeOrShortDataIsNil() {
        #expect(SMCValue.decode(type: "zzzz", bytes: [1, 2, 3, 4]) == nil)
        #expect(SMCValue.decode(type: "flt ", bytes: [1]) == nil)
    }
}

@Suite struct SensorClassificationTests {
    @Test func appleSiliconKeysMapToCategories() {
        #expect(TemperatureCategory(smcKey: "Tp09") == .cpu)
        #expect(TemperatureCategory(smcKey: "Te05") == .cpu)
        #expect(TemperatureCategory(smcKey: "Tg0f") == .gpu)
        #expect(TemperatureCategory(smcKey: "TB1T") == .battery)
        #expect(TemperatureCategory(smcKey: "TH0x") == .storage)
        #expect(TemperatureCategory(smcKey: "TaLP") == .other)
        #expect(TemperatureCategory(smcKey: "F0Ac") == nil)
    }

    @Test func implausibleTemperaturesAreRejected() {
        #expect(TemperatureReading.isPlausible(45))
        #expect(!TemperatureReading.isPlausible(0))
        #expect(!TemperatureReading.isPlausible(3)) // Tp01-style keys on M4 report 2-5: not temperatures
        #expect(!TemperatureReading.isPlausible(-12))
        #expect(!TemperatureReading.isPlausible(140))
    }

    @Test func selectionSkipsOtherAndCapsEachCategorySpreadEvenly() {
        let keys: [(key: String, category: TemperatureCategory)] =
            (0..<10).map { ("Tp\($0)x", .cpu) } + [("TB0T", .battery), ("TaLP", .other)]
        let picked = SensorSelection.pick(keys, perCategory: 4)
        #expect(picked.map(\.key) == ["Tp0x", "Tp3x", "Tp6x", "Tp9x", "TB0T"])
    }

    @Test func summaryAveragesEachCategory() {
        let readings = [
            TemperatureReading(key: "Tp01", category: .cpu, celsius: 50),
            TemperatureReading(key: "Tp02", category: .cpu, celsius: 60),
            TemperatureReading(key: "Tg01", category: .gpu, celsius: 40),
        ]
        let summary = SensorReadings(temperatures: readings, fans: [])
        #expect(summary.average(.cpu) == 55)
        #expect(summary.average(.gpu) == 40)
        #expect(summary.average(.battery) == nil)
    }
}

@Suite struct GPUStatisticsTests {
    @Test func readsDeviceUtilization() {
        #expect(GPUUsage(performanceStatistics: ["Device Utilization %": 37])?.fraction == 0.37)
    }

    @Test func missingKeyIsNil() {
        #expect(GPUUsage(performanceStatistics: ["Other": 1]) == nil)
    }
}

@Suite struct SMCLayoutTests {
    /// Offsets of C `SMCKeyData_t`; the kernel rejects any other layout.
    @Test func keyDataMatchesCLayout() {
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.keyInfo) == 28)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.result) == 40)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.data8) == 42)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.data32) == 44)
        #expect(MemoryLayout<SMCKeyData>.offset(of: \.bytes) == 48)
        #expect(MemoryLayout<SMCKeyData>.size == 80)
    }
}
