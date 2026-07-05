import Foundation

public struct SystemHealthCollector {
    private let runner: CommandRunner

    public init(runner: CommandRunner = LiveCommandRunner()) {
        self.runner = runner
    }

    public func collect() -> SystemHealth {
        let uptime = (try? runner.run("/usr/bin/uptime", [])) ?? ""
        let thermal = (try? runner.run("/usr/bin/pmset", ["-g", "therm"])) ?? "Thermal report unavailable"
        let vmStat = (try? runner.run("/usr/bin/vm_stat", [])) ?? ""
        let memoryBytes = (try? runner.run("/usr/sbin/sysctl", ["-n", "hw.memsize"])) ?? ""
        let swap = (try? runner.run("/usr/sbin/sysctl", ["vm.swapusage"])) ?? ""
        let battery = (try? runner.run("/usr/sbin/ioreg", ["-r", "-n", "AppleSmartBattery", "-d", "1"])) ?? ""

        return SystemHealth(
            timestamp: Date(),
            loadAverages: Self.parseLoadAverages(uptime),
            thermalReport: thermal.trimmingCharacters(in: .whitespacesAndNewlines),
            memoryFreePercent: Self.parseVMStatFreePercent(vmStat, totalBytesOutput: memoryBytes),
            swapUsage: Self.parseSwapUsage(swap),
            batteryTemperatureCelsius: Self.parseBatteryTemperatureCelsius(battery)
        )
    }

    public static func parseLoadAverages(_ output: String) -> [Double] {
        guard let range = output.range(of: "load averages:") else { return [] }
        return output[range.upperBound...]
            .split(separator: " ")
            .compactMap { Double($0.trimmingCharacters(in: CharacterSet(charactersIn: ","))) }
    }

    public static func parseMemoryFreePercent(_ output: String) -> Int? {
        let marker = "System-wide memory free percentage:"
        guard let range = output.range(of: marker) else { return nil }
        let suffix = output[range.upperBound...]
        return suffix
            .split(separator: " ")
            .compactMap { Int($0.trimmingCharacters(in: CharacterSet(charactersIn: "%"))) }
            .first
    }

    public static func parseVMStatFreePercent(_ vmStat: String, totalBytesOutput: String) -> Int? {
        guard let pageSize = parseVMStatPageSize(vmStat),
              let freePages = parseVMStatPageCount(named: "Pages free", in: vmStat),
              let totalBytes = UInt64(totalBytesOutput.trimmingCharacters(in: .whitespacesAndNewlines)),
              totalBytes > 0 else {
            return nil
        }

        let speculativePages = parseVMStatPageCount(named: "Pages speculative", in: vmStat) ?? 0
        let freeBytes = UInt64(freePages + speculativePages) * UInt64(pageSize)
        return Int((Double(freeBytes) / Double(totalBytes) * 100).rounded())
    }

    private static func parseVMStatPageSize(_ output: String) -> Int? {
        let pattern = #"page size of ([0-9]+) bytes"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)),
              let value = value(at: 1, in: output, match: match) else {
            return nil
        }
        return Int(value)
    }

    private static func parseVMStatPageCount(named name: String, in output: String) -> Int? {
        let escapedName = NSRegularExpression.escapedPattern(for: name)
        let pattern = #"\#(escapedName):\s+([0-9]+)\."#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)),
              let value = value(at: 1, in: output, match: match) else {
            return nil
        }
        return Int(value)
    }

    public static func parseSwapUsage(_ output: String) -> SwapUsage? {
        let pattern = #"total = ([0-9.]+)M\s+used = ([0-9.]+)M\s+free = ([0-9.]+)M"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)),
              match.numberOfRanges == 4,
              let total = value(at: 1, in: output, match: match),
              let used = value(at: 2, in: output, match: match),
              let free = value(at: 3, in: output, match: match) else {
            return nil
        }
        return SwapUsage(totalMegabytes: total, usedMegabytes: used, freeMegabytes: free)
    }

    public static func parseBatteryTemperatureCelsius(_ output: String) -> Double? {
        let pattern = #""Temperature"\s*=\s*([0-9]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)),
              let raw = value(at: 1, in: output, match: match) else {
            return nil
        }

        return raw / 10.0 - 273.15
    }

    private static func value(at index: Int, in output: String, match: NSTextCheckingResult) -> Double? {
        guard let range = Range(match.range(at: index), in: output) else { return nil }
        return Double(output[range])
    }
}
