import Foundation
import IOKit

/// Minimal client for the AppleSMC user client. UNDOCUMENTED: the struct layout and command
/// numbers come from long-standing community tools, not Apple. Works only outside the
/// App Sandbox. Everything that touches it must tolerate failure.
final class SMCConnection {
    typealias KeyInfo = SMCKeyInfo
    typealias KeyData = SMCKeyData

    private enum Command: UInt8 {
        case readKey = 5
        case keyFromIndex = 8
        case keyInfo = 9
    }

    private static let handleEventSelector: UInt32 = 2
    private var connection: io_connect_t = 0
    private var infoCache: [UInt32: KeyInfo] = [:]

    init?() {
        guard MemoryLayout<KeyData>.size == 80 else { return nil }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == kIOReturnSuccess else { return nil }
    }

    deinit {
        if connection != 0 { IOServiceClose(connection) }
    }

    var keyCount: Int? {
        read("#KEY").map { Int($0.bytes.prefix(4).reduce(0) { $0 << 8 | UInt32($1) }) }
    }

    func key(at index: Int) -> String? {
        var input = KeyData()
        input.data8 = Command.keyFromIndex.rawValue
        input.data32 = UInt32(index)
        return call(input).map { SMCKey.string($0.key) }
    }

    /// Raw type code (e.g. "flt ") and bytes.
    func read(_ key: String) -> (type: String, bytes: [UInt8])? {
        let code = SMCKey.code(key)
        guard let info = info(for: code), info.dataSize > 0 else { return nil }
        var input = KeyData()
        input.key = code
        input.keyInfo.dataSize = info.dataSize
        input.data8 = Command.readKey.rawValue
        guard let output = call(input) else { return nil }
        let bytes = withUnsafeBytes(of: output.bytes) { Array($0.prefix(Int(min(info.dataSize, 32)))) }
        return (SMCKey.string(info.dataType), bytes)
    }

    func value(_ key: String) -> Double? {
        read(key).flatMap { SMCValue.decode(type: $0.type, bytes: $0.bytes) }
    }

    private func info(for code: UInt32) -> KeyInfo? {
        if let cached = infoCache[code] { return cached }
        var input = KeyData()
        input.key = code
        input.data8 = Command.keyInfo.rawValue
        guard let output = call(input) else { return nil }
        infoCache[code] = output.keyInfo
        return output.keyInfo
    }

    private func call(_ input: KeyData) -> KeyData? {
        var input = input
        var output = KeyData()
        var outputSize = MemoryLayout<KeyData>.stride
        let result = IOConnectCallStructMethod(connection, Self.handleEventSelector,
                                               &input, MemoryLayout<KeyData>.stride, &output, &outputSize)
        guard result == kIOReturnSuccess, output.result == 0 else { return nil }
        return output
    }
}

struct SMCKeyInfo {
    var dataSize: UInt32 = 0
    var dataType: UInt32 = 0
    var dataAttributes: UInt8 = 0
}

/// Mirrors C `SMCKeyData_t` (80 bytes). Swift lays out the next field in the tail padding of
/// `SMCKeyInfo` (C does not), so the explicit padding below keeps `result` at offset 40.
struct SMCKeyData {
    var key: UInt32 = 0
    var vers: (UInt8, UInt8, UInt8, UInt8, UInt16) = (0, 0, 0, 0, 0)
    var pLimitData: (UInt16, UInt16, UInt32, UInt32, UInt32) = (0, 0, 0, 0, 0)
    var keyInfo = SMCKeyInfo()
    var keyInfoPadding: (UInt8, UInt8, UInt8) = (0, 0, 0)
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8)
        = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
}
