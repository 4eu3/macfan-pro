import Foundation

struct SMCValue {
    let key: String
    let type: UInt32
    let size: UInt32
    let bytes: [UInt8]

    var doubleValue: Double {
        var value = Double.nan
        bytes.withUnsafeBufferPointer { buffer in
            if let base = buffer.baseAddress {
                value = smc_decode(type, base, size)
            }
        }
        return value
    }

    var typeString: String {
        let chars: [Character] = [
            Character(UnicodeScalar((type >> 24) & 0xff)!),
            Character(UnicodeScalar((type >> 16) & 0xff)!),
            Character(UnicodeScalar((type >> 8) & 0xff)!),
            Character(UnicodeScalar(type & 0xff)!)
        ]
        return String(chars).trimmingCharacters(in: .whitespaces)
    }
}

final class SMC {
    static let shared = SMC()

    private init() {}

    var isOpen: Bool { smc_is_open() != 0 }

    @discardableResult
    func open() -> Bool {
        smc_open() == 0
    }

    func read(_ key: String) -> SMCValue? {
        guard key.count == 4 else { return nil }
        var bytes = [UInt8](repeating: 0, count: 32)
        var size: UInt32 = 32
        var type: UInt32 = 0
        let result: Int32 = bytes.withUnsafeMutableBufferPointer { buffer in
            key.withCString { pointer in
                smc_read(pointer, buffer.baseAddress, &size, &type)
            }
        }
        guard result == 0, size > 0 else { return nil }
        let slice = Array(bytes.prefix(Int(size)))
        return SMCValue(key: key, type: type, size: size, bytes: slice)
    }

    func value(_ key: String) -> Double? {
        guard let reading = read(key) else { return nil }
        let value = reading.doubleValue
        return value.isFinite ? value : nil
    }

    @discardableResult
    func write(_ key: String, bytes: [UInt8], type: UInt32) -> Int32 {
        guard key.count == 4, !bytes.isEmpty else { return -1 }
        return bytes.withUnsafeBufferPointer { buffer in
            key.withCString { pointer in
                smc_write(pointer, buffer.baseAddress, UInt32(bytes.count), type)
            }
        }
    }

    func writeFloat(_ key: String, _ value: Double) -> Int32 {
        guard let existing = read(key) else { return -1 }
        var raw = Float(value)
        let data = withUnsafeBytes(of: &raw) { Array($0) }
        return write(key, bytes: data, type: existing.type)
    }

    func writeUInt8(_ key: String, _ value: UInt8) -> Int32 {
        guard let existing = read(key) else { return -1 }
        return write(key, bytes: [value], type: existing.type)
    }

    func allKeys() -> [String] {
        let count = Int(smc_key_count())
        guard count > 0 else { return [] }
        var keys: [String] = []
        keys.reserveCapacity(count)
        var buffer = [CChar](repeating: 0, count: 5)
        for index in 0..<count {
            let result = buffer.withUnsafeMutableBufferPointer { pointer in
                smc_key_at(UInt32(index), pointer.baseAddress)
            }
            if result == 0 {
                let key = String(cString: buffer)
                if key.count == 4 { keys.append(key) }
            }
        }
        return keys
    }

    func fanCount() -> Int {
        if let count = value("FNum"), count > 0, count < 10 {
            return Int(count.rounded())
        }
        return read("F0Ac") != nil ? 1 : 0
    }

    func fans() -> [FanInfo] {
        let count = fanCount()
        guard count > 0 else { return [] }
        return (0..<count).compactMap { index in
            let prefix = "F\(index)"
            guard let actual = value(prefix + "Ac") else { return nil }
            let target = value(prefix + "Tg") ?? actual
            let minimum = value(prefix + "Mn") ?? 1000
            let maximum = value(prefix + "Mx") ?? 6000
            let mode = value(prefix + "Md") ?? 0
            return FanInfo(
                index: index,
                name: count == 1 ? "Main Fan" : "Fan \(index + 1)",
                actualRPM: actual,
                targetRPM: target,
                minRPM: minimum,
                maxRPM: maximum,
                isManual: mode > 0.5
            )
        }
    }
}
