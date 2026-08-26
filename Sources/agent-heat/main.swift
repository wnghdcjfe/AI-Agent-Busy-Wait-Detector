import AgentHeatCore
import Foundation

let usage = """

Usage:
  agent-heat scan [--json]
  agent-heat kill --pid <pid> --safe [--dry-run]

"""

enum CLIError: Error, CustomStringConvertible {
    case usage(String)

    var description: String {
        switch self {
        case let .usage(message):
            return message
        }
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())

do {
    try run(arguments: arguments)
} catch {
    fputs("agent-heat: \(error)\n", stderr)
    fputs(usage, stderr)
    exit(1)
}

func run(arguments: [String]) throws {
    guard let command = arguments.first else {
        try scan(json: false)
        return
    }

    switch command {
    case "scan":
        try scan(json: arguments.contains("--json"))
    case "kill":
        try kill(arguments: Array(arguments.dropFirst()))
    case "help", "--help", "-h":
        print(usage)
    default:
        throw CLIError.usage("Unknown command: \(command)")
    }
}

func scan(json: Bool) throws {
    let result = try AgentHeatScanner().scan()
    if json {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(result)
        print(String(data: data, encoding: .utf8) ?? "{}")
        return
    }

    print("Agent Heat Scan")
    print("Suspects: \(result.suspects.count)")
    print("Resource findings: \(result.resourceFindings.count)")
    print("Agent processes: \(result.agentProcesses.count)")
    if let load = result.health.loadAverages.first {
        print(String(format: "Load average: %.2f", load))
    }
    if let temp = result.health.batteryTemperatureCelsius {
        print(String(format: "Battery temp: %.1f C", temp))
    }
    if let swap = result.health.swapUsage {
        print(String(format: "Swap: %.0fM / %.0fM", swap.usedMegabytes, swap.totalMegabytes))
    }
    print("")

    if result.suspects.isEmpty {
        print("No AI-agent busy-wait suspects found.")
    } else {
        for suspect in result.suspects {
            print(format(suspect))
            print("")
        }
    }

    print("Resource pressure:")
    if result.resourceFindings.isEmpty {
        print("No high CPU or memory processes found.")
    } else {
        for finding in result.resourceFindings.prefix(10) {
            print(format(finding))
            print("")
        }
    }

    print("Claude/Codex usage:")
    if result.agentProcesses.isEmpty {
        print("No Claude/Codex processes found.")
    } else {
        for sample in result.agentProcesses.prefix(10) {
            print(formatAgentUsage(sample))
        }
    }

    print("Top CPU processes:")
    for sample in result.topProcesses.prefix(5) {
        print(String(format: "  %6d %6.1f%% %@", sample.pid, sample.cpuPercent, sample.command))
    }

    print("Top memory processes:")
    for sample in result.topMemoryProcesses.prefix(5) {
        print(String(format: "  %6d %7.0f MB %@", sample.pid, megabytes(sample.residentKilobytes), sample.command))
    }
}

func kill(arguments: [String]) throws {
    guard let pidIndex = arguments.firstIndex(of: "--pid"),
          arguments.indices.contains(arguments.index(after: pidIndex)),
          let pid = Int(arguments[arguments.index(after: pidIndex)]) else {
        throw CLIError.usage("kill requires --pid <pid>")
    }
    guard arguments.contains("--safe") else {
        throw CLIError.usage("kill requires --safe")
    }
    let dryRun = arguments.contains("--dry-run")
    try TerminationService().terminateSafely(pid: pid, dryRun: dryRun)
    print(dryRun ? "PID \(pid) passed safe termination checks." : "Sent TERM to PID \(pid).")
}

func format(_ suspect: BusyWaitFinding) -> String {
    let sample = suspect.sample
    let safe = suspect.safeToTerminate ? "safe TERM candidate" : "review manually"
    let reasons = suspect.reasons.map { "    - \($0)" }.joined(separator: "\n")
    return """
    PID \(sample.pid) score \(suspect.score) \(suspect.confidence.rawValue) - \(safe)
      CPU \(String(format: "%.1f", sample.cpuPercent))%, elapsed \(sample.elapsedSeconds)s
      \(sample.command)
    \(reasons)
    """
}

func format(_ finding: ResourcePressureFinding) -> String {
    let sample = finding.sample
    let kinds = finding.kinds.map(\.rawValue).joined(separator: ", ")
    let reasons = finding.reasons.map { "    - \($0)" }.joined(separator: "\n")
    return """
    PID \(sample.pid) score \(finding.score) \(finding.severity.rawValue) - review manually (\(kinds))
      CPU \(String(format: "%.1f", sample.cpuPercent))%, memory \(String(format: "%.0f", megabytes(sample.residentKilobytes))) MB, elapsed \(sample.elapsedSeconds)s
      \(sample.command)
    \(reasons)
    """
}

func megabytes(_ kilobytes: Int) -> Double {
    Double(kilobytes) / 1024
}

func formatAgentUsage(_ sample: ProcessSample) -> String {
    String(
        format: "  %6d CPU %6.1f%%  MEM %7.0f MB  %@",
        sample.pid,
        sample.cpuPercent,
        megabytes(sample.residentKilobytes),
        sample.command
    )
}
