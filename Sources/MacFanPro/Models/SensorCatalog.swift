import Foundation

enum SensorCatalog {
    static func definitions(for hardware: HardwareInfo, smc: SMC = .shared, genericMode: Bool = false) -> [SensorDefinition] {
        var defs: [SensorDefinition] = []
        let identifier = hardware.identifier
        let chip = hardware.chipName

        let isM4 = chip.contains("M4") || identifier == "Mac16,10" || identifier == "Mac16,11"
        let isM3 = chip.contains("M3")
        let isM2 = chip.contains("M2")
        let isM1 = chip.contains("M1")

        var efficiencyPool: [String] = []
        var performancePool: [String] = []
        var gpuPool: [String] = []

        if isM4 {
            efficiencyPool = ["Te05", "Te09", "Te0H", "Te0S", "Te0U", "Te0W", "Te04", "Te08", "Te0G", "Te0R"]
            performancePool = ["Tp01", "Tp05", "Tp09", "Tp0D", "Tp0V", "Tp0Y", "Tp0b", "Tp0e", "Tp0U", "Tp0X", "Tp0a", "Tp0d"]
            gpuPool = ["Tg0D", "Tg0H", "Tg0L", "Tg0P", "Tg0V", "Tg0Y", "Tg0e", "Tg0k", "Tg0n", "Tg0C", "Tg0G", "Tg0K"]
        } else if isM3 {
            efficiencyPool = ["Te05", "Te0L", "Te0P", "Te0S"]
            performancePool = ["Tf04", "Tf09", "Tf0A", "Tf0B", "Tf0D", "Tf0E", "Tf44", "Tf49", "Tf4A", "Tf4B", "Tf4D", "Tf4E"]
            gpuPool = ["Tf14", "Tf18", "Tf19", "Tf1A", "Tf24", "Tf28", "Tf29", "Tf2A"]
        } else if isM2 {
            efficiencyPool = ["Tp1h", "Tp1t", "Tp1p", "Tp1l"]
            performancePool = ["Tp01", "Tp05", "Tp09", "Tp0D", "Tp0X", "Tp0b", "Tp0f", "Tp0j"]
            gpuPool = ["Tg0f", "Tg0j", "Tg0n", "Tg0r"]
        } else if isM1 {
            efficiencyPool = ["Tp09", "Tp0T"]
            performancePool = ["Tp01", "Tp05", "Tp0D", "Tp0H", "Tp0L", "Tp0P", "Tp0X", "Tp0b"]
            gpuPool = ["Tg05", "Tg0D", "Tg0L", "Tg0T"]
        } else {
            efficiencyPool = ["Te05", "Te09", "Te0H", "Te0S"]
            performancePool = ["Tp01", "Tp05", "Tp09", "Tp0D"]
            gpuPool = ["Tg0G", "Tg0K", "Tg0O", "Tg0U", "Tg0d"]
        }

        func present(_ keys: [String]) -> [String] {
            keys.filter { key in
                guard let value = smc.value(key), value.isFinite, value >= 5, value <= 120 else { return false }
                return true
            }
        }

        let efficiencyKeys = Array(present(efficiencyPool).prefix(max(1, hardware.efficiencyCores)))
        for (index, key) in efficiencyKeys.enumerated() {
            defs.append(SensorDefinition(key: key, name: "Efficiency Core \(index + 1)", category: .cpu, role: .cpu, isAverage: true))
        }

        let performanceKeys = Array(present(performancePool).prefix(max(1, hardware.performanceCores)))
        for (index, key) in performanceKeys.enumerated() {
            defs.append(SensorDefinition(key: key, name: "Performance Core \(index + 1)", category: .cpu, role: .cpu, isAverage: true))
        }

        let availableGPUKeys = present(gpuPool)
        let desiredGPUCount: Int
        if isM4 && identifier == "Mac16,10" {
            desiredGPUCount = 5
        } else if isM4 {
            desiredGPUCount = 8
        } else {
            desiredGPUCount = min(availableGPUKeys.count, 8)
        }
        let gpuCount = min(availableGPUKeys.count, desiredGPUCount)
        for key in Array(availableGPUKeys.prefix(gpuCount)) {
            defs.append(SensorDefinition(key: key, name: "GPU Cluster", category: .gpu, role: .gpu, isAverage: true))
        }

        let secondary: [(String, String, SensorCategory)] = [
            ("TH0p", "Internal Ambient", .enclosure),
            ("TH0x", "Ethernet", .logicBoard),
            ("Tm0p", "Memory Proximity", .memory),
            ("Tm1p", "Memory Proximity", .memory),
            ("TPSD", "Power Supply", .powerSupply),
            ("TPSP", "Power Supply Proximity", .powerSupply),
            ("TW0P", "Wireless Proximity", .wireless),
            ("TH0a", "SSD", .hardDrive),
            ("TH0b", "SSD (NAND I/O)", .hardDrive)
        ]
        for (key, name, category) in secondary {
            if let value = smc.value(key), value.isFinite, value >= 5, value <= 120 {
                defs.append(SensorDefinition(key: key, name: name, category: category, role: .other))
            }
        }

        if defs.isEmpty {
            // Generic fallback: discover every plausible temperature key.
            let allKeys = smc.allKeys()
            for key in allKeys.sorted() where key.hasPrefix("T") {
                guard let value = smc.value(key), value.isFinite, value >= 5, value <= 120 else { continue }
                defs.append(SensorDefinition(key: key, name: key, category: .other, role: .other, isGeneric: true))
            }
        }

        if genericMode {
            let known = Set(defs.map { $0.key })
            for key in smc.allKeys().sorted() where key.hasPrefix("T") && !known.contains(key) {
                guard let value = smc.value(key), value.isFinite, value >= 5, value <= 120 else { continue }
                defs.append(SensorDefinition(key: key, name: key, category: .other, role: .other, isGeneric: true))
            }
        }

        return defs
    }

    static func value(for metric: String, readings: [SensorReading]) -> Double? {
        switch metric {
        case "averageComputer":
            let values = readings.map(\.celsius).filter { $0 > 0 }
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        case "highestCPU":
            return readings.filter { $0.role == .cpu }.map(\.celsius).max()
        case "averageCPU":
            let values = readings.filter { $0.role == .cpu }.map(\.celsius)
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        case "highestGPU":
            return readings.filter { $0.role == .gpu }.map(\.celsius).max()
        case "averageGPU":
            let values = readings.filter { $0.role == .gpu }.map(\.celsius)
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        case "averageRPM":
            return nil
        default:
            if metric.hasPrefix("key:") {
                let key = String(metric.dropFirst(4))
                return readings.first(where: { $0.id == key })?.celsius
            }
            return nil
        }
    }

    static func metricTitle(_ metric: String, readings: [SensorReading]) -> String {
        switch metric {
        case "averageComputer": return "Computer Average"
        case "highestCPU": return "Highest"
        case "averageCPU": return "Average CPU"
        case "highestGPU": return "Highest GPU"
        case "averageGPU": return "Average GPU"
        default:
            if metric.hasPrefix("key:") {
                let key = String(metric.dropFirst(4))
                return readings.first(where: { $0.id == key })?.name ?? key
            }
            return metric
        }
    }

    static func menuChoices(readings: [SensorReading]) -> [(id: String, title: String)] {
        var result: [(String, String)] = [
            ("averageComputer", "Computer Average"),
            ("highestCPU", "Highest"),
            ("averageCPU", "Average CPU"),
            ("highestGPU", "Highest GPU"),
            ("averageGPU", "Average GPU")
        ]
        for reading in readings where reading.role == .cpu {
            result.append(("key:\(reading.id)", reading.name))
        }
        for reading in readings where reading.role == .gpu && reading.name == "GPU Cluster" {
            result.append(("key:\(reading.id)", "\(reading.name) (\(reading.id))"))
        }
        return result
    }

    static func ruleChoices(readings: [SensorReading]) -> [(id: String, title: String)] {
        var result: [(String, String)] = [
            ("highestCPU", "Highest CPU"),
            ("averageCPU", "Average CPU"),
            ("highestGPU", "Highest GPU"),
            ("averageGPU", "Average GPU"),
            ("averageComputer", "Computer Average")
        ]
        result += readings.map { ($0.id, $0.name) }
        return result
    }
}
