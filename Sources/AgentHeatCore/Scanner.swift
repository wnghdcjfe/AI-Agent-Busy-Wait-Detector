import Foundation

public struct AgentHeatScanner {
    private let processCollector: ProcessCollector
    private let healthCollector: SystemHealthCollector
    private let detector: BusyWaitDetector
    private let resourceDetector: ResourcePressureDetector

    public init(
        processCollector: ProcessCollector = ProcessCollector(),
        healthCollector: SystemHealthCollector = SystemHealthCollector(),
        detector: BusyWaitDetector = BusyWaitDetector(),
        resourceDetector: ResourcePressureDetector = ResourcePressureDetector()
    ) {
        self.processCollector = processCollector
        self.healthCollector = healthCollector
        self.detector = detector
        self.resourceDetector = resourceDetector
    }

    public func scan() throws -> ScanResult {
        let samples = try processCollector.collect()
        let suspects = detector.detect(in: samples)
        let resourceFindings = resourceDetector.detect(in: samples)
        let topProcesses = samples
            .sorted { $0.cpuPercent > $1.cpuPercent }
            .prefix(10)
            .map { $0 }
        let topMemoryProcesses = samples
            .sorted { $0.residentKilobytes > $1.residentKilobytes }
            .prefix(10)
            .map { $0 }
        let agentProcesses = samples
            .filter { !AgentCommandClassifier.agentEvidence(in: $0.command).isEmpty }
            .sorted {
                if $0.cpuPercent == $1.cpuPercent {
                    return $0.residentKilobytes > $1.residentKilobytes
                }
                return $0.cpuPercent > $1.cpuPercent
            }
            .prefix(10)
            .map { $0 }

        return ScanResult(
            health: healthCollector.collect(),
            suspects: suspects,
            resourceFindings: resourceFindings,
            agentProcesses: agentProcesses,
            topProcesses: topProcesses,
            topMemoryProcesses: topMemoryProcesses
        )
    }
}
