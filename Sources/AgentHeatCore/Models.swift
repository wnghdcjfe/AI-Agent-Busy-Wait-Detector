import Foundation

public struct ProcessSample: Codable, Equatable, Identifiable {
    public var id: Int { pid }

    public let pid: Int
    public let ppid: Int
    public let pgid: Int
    public let cpuPercent: Double
    public let memoryPercent: Double
    public let residentKilobytes: Int
    public let elapsedSeconds: Int
    public let state: String
    public let command: String

    public init(
        pid: Int,
        ppid: Int,
        pgid: Int,
        cpuPercent: Double,
        memoryPercent: Double,
        residentKilobytes: Int,
        elapsedSeconds: Int,
        state: String,
        command: String
    ) {
        self.pid = pid
        self.ppid = ppid
        self.pgid = pgid
        self.cpuPercent = cpuPercent
        self.memoryPercent = memoryPercent
        self.residentKilobytes = residentKilobytes
        self.elapsedSeconds = elapsedSeconds
        self.state = state
        self.command = command
    }

    public var executableName: String {
        let firstToken = command.split(separator: " ").first.map(String.init) ?? command
        return URL(fileURLWithPath: firstToken).lastPathComponent
    }
}

public enum FindingConfidence: String, Codable, Equatable {
    case high
    case medium
    case low
}

public struct BusyWaitFinding: Codable, Equatable, Identifiable {
    public var id: Int { sample.pid }

    public let sample: ProcessSample
    public let score: Int
    public let confidence: FindingConfidence
    public let reasons: [String]
    public let childCount: Int
    public let safeToTerminate: Bool
    public let suggestedSignal: String

    public init(
        sample: ProcessSample,
        score: Int,
        confidence: FindingConfidence,
        reasons: [String],
        childCount: Int,
        safeToTerminate: Bool,
        suggestedSignal: String = "TERM"
    ) {
        self.sample = sample
        self.score = score
        self.confidence = confidence
        self.reasons = reasons
        self.childCount = childCount
        self.safeToTerminate = safeToTerminate
        self.suggestedSignal = suggestedSignal
    }
}

public enum ResourcePressureKind: String, Codable, Equatable {
    case cpu
    case memory
}

public enum ResourcePressureSeverity: String, Codable, Equatable {
    case high
    case medium
}

public struct ResourcePressureFinding: Codable, Equatable, Identifiable {
    public var id: Int { sample.pid }

    public let sample: ProcessSample
    public let score: Int
    public let severity: ResourcePressureSeverity
    public let kinds: [ResourcePressureKind]
    public let reasons: [String]
    public let childCount: Int
    public let agentEvidence: [String]
    public let reviewOnly: Bool

    public init(
        sample: ProcessSample,
        score: Int,
        severity: ResourcePressureSeverity,
        kinds: [ResourcePressureKind],
        reasons: [String],
        childCount: Int,
        agentEvidence: [String],
        reviewOnly: Bool = true
    ) {
        self.sample = sample
        self.score = score
        self.severity = severity
        self.kinds = kinds
        self.reasons = reasons
        self.childCount = childCount
        self.agentEvidence = agentEvidence
        self.reviewOnly = reviewOnly
    }
}

public struct SwapUsage: Codable, Equatable {
    public let totalMegabytes: Double
    public let usedMegabytes: Double
    public let freeMegabytes: Double
}

public struct SystemHealth: Codable, Equatable {
    public let timestamp: Date
    public let loadAverages: [Double]
    public let thermalReport: String
    public let memoryFreePercent: Int?
    public let swapUsage: SwapUsage?
    public let batteryTemperatureCelsius: Double?

    public init(
        timestamp: Date,
        loadAverages: [Double],
        thermalReport: String,
        memoryFreePercent: Int?,
        swapUsage: SwapUsage?,
        batteryTemperatureCelsius: Double?
    ) {
        self.timestamp = timestamp
        self.loadAverages = loadAverages
        self.thermalReport = thermalReport
        self.memoryFreePercent = memoryFreePercent
        self.swapUsage = swapUsage
        self.batteryTemperatureCelsius = batteryTemperatureCelsius
    }
}

public struct ScanResult: Codable, Equatable {
    public let health: SystemHealth
    public let suspects: [BusyWaitFinding]
    public let resourceFindings: [ResourcePressureFinding]
    public let agentProcesses: [ProcessSample]
    public let topProcesses: [ProcessSample]
    public let topMemoryProcesses: [ProcessSample]

    public init(
        health: SystemHealth,
        suspects: [BusyWaitFinding],
        resourceFindings: [ResourcePressureFinding] = [],
        agentProcesses: [ProcessSample] = [],
        topProcesses: [ProcessSample],
        topMemoryProcesses: [ProcessSample] = []
    ) {
        self.health = health
        self.suspects = suspects
        self.resourceFindings = resourceFindings
        self.agentProcesses = agentProcesses
        self.topProcesses = topProcesses
        self.topMemoryProcesses = topMemoryProcesses
    }
}

public enum MonitorAttentionLevel: Equatable {
    case calm
    case watch
    case fix
}

public extension ScanResult {
    var monitorAttentionLevel: MonitorAttentionLevel {
        if suspects.contains(where: { $0.safeToTerminate }) {
            return .fix
        }
        if suspects.contains(where: { $0.confidence == .high || $0.confidence == .medium })
            || !resourceFindings.isEmpty {
            return .watch
        }
        return .calm
    }
}
