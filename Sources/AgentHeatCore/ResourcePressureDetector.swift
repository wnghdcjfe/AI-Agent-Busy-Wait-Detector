import Foundation

public struct ResourcePressureDetector {
    private let cpuWarningPercent: Double
    private let cpuHighPercent: Double
    private let memoryWarningKilobytes: Int
    private let memoryHighKilobytes: Int
    private let memoryWarningPercent: Double
    private let memoryHighPercent: Double

    public init(
        cpuWarningPercent: Double = 50,
        cpuHighPercent: Double = 80,
        memoryWarningKilobytes: Int = 1_048_576,
        memoryHighKilobytes: Int = 2_097_152,
        memoryWarningPercent: Double = 10,
        memoryHighPercent: Double = 20
    ) {
        self.cpuWarningPercent = cpuWarningPercent
        self.cpuHighPercent = cpuHighPercent
        self.memoryWarningKilobytes = memoryWarningKilobytes
        self.memoryHighKilobytes = memoryHighKilobytes
        self.memoryWarningPercent = memoryWarningPercent
        self.memoryHighPercent = memoryHighPercent
    }

    public func detect(in samples: [ProcessSample]) -> [ResourcePressureFinding] {
        let childCounts = samples.reduce(into: [Int: Int]()) { counts, sample in
            counts[sample.ppid, default: 0] += 1
        }

        return samples
            .compactMap { finding(for: $0, childCount: childCounts[$0.pid, default: 0]) }
            .sorted {
                if $0.severity == $1.severity {
                    if $0.score == $1.score {
                        return $0.sample.cpuPercent > $1.sample.cpuPercent
                    }
                    return $0.score > $1.score
                }
                return $0.severity == .high
            }
    }

    private func finding(for sample: ProcessSample, childCount: Int) -> ResourcePressureFinding? {
        var score = 0
        var kinds: [ResourcePressureKind] = []
        var reasons: [String] = []

        if sample.cpuPercent >= cpuHighPercent {
            score += 45
            kinds.append(.cpu)
            reasons.append("CPU is high (\(formatPercent(sample.cpuPercent)))")
        } else if sample.cpuPercent >= cpuWarningPercent {
            score += 30
            kinds.append(.cpu)
            reasons.append("CPU is elevated (\(formatPercent(sample.cpuPercent)))")
        }

        if sample.residentKilobytes >= memoryHighKilobytes {
            score += 45
            kinds.append(.memory)
            reasons.append("memory RSS is high (\(formatMegabytes(sample.residentKilobytes)) MB)")
        } else if sample.residentKilobytes >= memoryWarningKilobytes {
            score += 30
            kinds.append(.memory)
            reasons.append("memory RSS is elevated (\(formatMegabytes(sample.residentKilobytes)) MB)")
        } else if sample.memoryPercent >= memoryHighPercent {
            score += 45
            kinds.append(.memory)
            reasons.append("memory share is high (\(formatPercent(sample.memoryPercent)))")
        } else if sample.memoryPercent >= memoryWarningPercent {
            score += 30
            kinds.append(.memory)
            reasons.append("memory share is elevated (\(formatPercent(sample.memoryPercent)))")
        }

        guard !kinds.isEmpty else { return nil }

        if sample.elapsedSeconds >= 600 {
            score += 10
            reasons.append("process has been running for \(formatDuration(sample.elapsedSeconds))")
        }

        if childCount == 0 {
            reasons.append("no child process is attached")
        } else {
            reasons.append("has \(childCount) child process(es)")
        }

        let agentEvidence = AgentCommandClassifier.agentEvidence(in: sample.command)
        if !agentEvidence.isEmpty {
            score += 10
            reasons.append("agent evidence: \(agentEvidence.joined(separator: ", "))")
        }

        let hasHighPressure = sample.cpuPercent >= cpuHighPercent
            || sample.residentKilobytes >= memoryHighKilobytes
            || sample.memoryPercent >= memoryHighPercent

        score = min(score, 100)
        let severity: ResourcePressureSeverity = score >= 45 || hasHighPressure ? .high : .medium

        return ResourcePressureFinding(
            sample: sample,
            score: score,
            severity: severity,
            kinds: kinds,
            reasons: reasons,
            childCount: childCount,
            agentEvidence: agentEvidence
        )
    }

    private func formatPercent(_ value: Double) -> String {
        String(format: "%.1f%%", value)
    }

    private func formatMegabytes(_ kilobytes: Int) -> String {
        String(format: "%.0f", Double(kilobytes) / 1024)
    }

    private func formatDuration(_ seconds: Int) -> String {
        let days = seconds / 86_400
        let hours = (seconds % 86_400) / 3_600
        let minutes = (seconds % 3_600) / 60
        if days > 0 {
            return "\(days)d \(hours)h"
        }
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}
