import Foundation

struct FanInfo: Identifiable, Equatable {
    let index: Int
    let name: String
    var actualRPM: Double
    var targetRPM: Double
    var minRPM: Double
    var maxRPM: Double
    var isManual: Bool

    var id: Int { index }

    static let fallback = FanInfo(
        index: 0,
        name: "Main Fan",
        actualRPM: 1000,
        targetRPM: 1000,
        minRPM: 1000,
        maxRPM: 4900,
        isManual: false
    )
}

enum SensorCategory: String, CaseIterable, Identifiable, Codable {
    case all
    case cpu
    case gpu
    case enclosure
    case hardDrive
    case logicBoard
    case memory
    case powerSupply
    case wireless
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .cpu: return "CPU"
        case .gpu: return "GPU"
        case .enclosure: return "Enclosure"
        case .hardDrive: return "Hard Drive"
        case .logicBoard: return "Logic Board"
        case .memory: return "Memory"
        case .powerSupply: return "Power Supply"
        case .wireless: return "Wireless"
        case .other: return "Sensors"
        }
    }

    var symbolName: String {
        switch self {
        case .all: return "rectangle.grid.1x2"
        case .cpu: return "cpu"
        case .gpu: return "rectangle.3.group"
        case .enclosure: return "shippingbox"
        case .hardDrive: return "internaldrive"
        case .logicBoard: return "memorychip"
        case .memory: return "square.stack.3d.up"
        case .powerSupply: return "bolt"
        case .wireless: return "wifi"
        case .other: return "thermometer.medium"
        }
    }

    var sidebarCategories: [SensorCategory] {
        [.all, .cpu, .gpu, .enclosure, .hardDrive, .logicBoard, .memory, .powerSupply, .wireless]
    }
}

enum SensorRole: String, Codable {
    case cpu
    case gpu
    case other
}

struct SensorDefinition {
    let key: String
    let name: String
    let category: SensorCategory
    let role: SensorRole
    let isAverage: Bool
    let isGeneric: Bool

    init(key: String, name: String, category: SensorCategory, role: SensorRole = .other, isAverage: Bool = false, isGeneric: Bool = false) {
        self.key = key
        self.name = name
        self.category = category
        self.role = role
        self.isAverage = isAverage
        self.isGeneric = isGeneric
    }
}

struct SensorReading: Identifiable, Equatable {
    let id: String
    let name: String
    let category: SensorCategory
    let role: SensorRole
    var celsius: Double
    var maxCelsius: Double
    var isGeneric: Bool = false

    var displayValue: String { String(format: "%.0f", celsius) }
}

struct HardwareInfo {
    let identifier: String
    let chipName: String
    let performanceCores: Int
    let efficiencyCores: Int
    let memoryBytes: UInt64

    var marketingName: String {
        switch identifier {
        case "Mac16,10", "Mac16,11": return "Mac mini (2024)"
        case "Mac14,3": return "Mac mini (2023)"
        case "Mac14,12": return "Mac mini (2023)"
        case "Macmini9,1": return "Mac mini (M1, 2020)"
        case "Macmini8,1": return "Mac mini (2018)"
        case let id where id.hasPrefix("MacBookPro"): return "MacBook Pro"
        case let id where id.hasPrefix("MacBookAir"): return "MacBook Air"
        case let id where id.hasPrefix("Mac"): return "Mac"
        default: return identifier
        }
    }

    var chipDisplayName: String {
        if !chipName.isEmpty { return chipName }
        return "Apple Silicon"
    }

    static func current() -> HardwareInfo {
        HardwareInfo(
            identifier: sysctlString("hw.model") ?? "Mac",
            chipName: sysctlString("machdep.cpu.brand_string") ?? "",
            performanceCores: max(1, Int(sysctlInt("hw.perflevel0.logicalcpu") ?? 4)),
            efficiencyCores: max(0, Int(sysctlInt("hw.perflevel1.logicalcpu") ?? 0)),
            memoryBytes: UInt64(sysctlInt64("hw.memsize") ?? 0)
        )
    }
}

private func sysctlString(_ name: String) -> String? {
    var size = 0
    guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
    var buffer = [CChar](repeating: 0, count: size + 1)
    guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
    return String(cString: buffer)
}

private func sysctlInt(_ name: String) -> Int64? {
    var value: Int64 = 0
    var size = MemoryLayout<Int64>.size
    guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
    return value
}

private func sysctlInt64(_ name: String) -> Int64? {
    sysctlInt(name)
}

struct Metrics {
    var averageComputer: Double?
    var highestCPU: Double?
    var averageCPU: Double?
    var highestGPU: Double?
    var averageGPU: Double?
    var fanRPM: Double?

    static let empty = Metrics()
}
