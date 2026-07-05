import Foundation

public struct BusyWaitDetector {
    public init() {}

    public func detect(in samples: [ProcessSample]) -> [BusyWaitFinding] {
        let childCounts = samples.reduce(into: [Int: Int]()) { counts, sample in
            counts[sample.ppid, default: 0] += 1
        }

        return samples
            .compactMap { finding(for: $0, childCount: childCounts[$0.pid, default: 0]) }
            .sorted {
                if $0.score == $1.score {
                    return $0.sample.cpuPercent > $1.sample.cpuPercent
                }
                return $0.score > $1.score
            }
    }

    private func finding(for sample: ProcessSample, childCount: Int) -> BusyWaitFinding? {
        let command = sample.command.lowercased()
        let shell = isShell(sample)
        let agentEvidence = AgentCommandClassifier.agentEvidence(in: command)
        let busyWaitEvidence = busyWaitEvidence(in: command)
        let orphan = sample.ppid == 1
        let noChildren = childCount == 0
        let longRunning = sample.elapsedSeconds >= 600
        let highCPU = sample.cpuPercent >= 25

        var score = 0
        var reasons: [String] = []

        if sample.cpuPercent >= 80 {
            score += 30
            reasons.append("CPU is near one full core (\(formatPercent(sample.cpuPercent)))")
        } else if highCPU {
            score += 20
            reasons.append("CPU is elevated (\(formatPercent(sample.cpuPercent)))")
        } else if sample.cpuPercent >= 10 {
            score += 10
            reasons.append("CPU is non-trivial (\(formatPercent(sample.cpuPercent)))")
        }

        if sample.elapsedSeconds >= 3600 {
            score += 15
            reasons.append("process has been running for \(formatDuration(sample.elapsedSeconds))")
        } else if longRunning {
            score += 8
            reasons.append("process has been running for more than 10 minutes")
        }

        if orphan {
            score += 10
            reasons.append("parent is launchd (PPID 1)")
        }

        if noChildren {
            score += 15
            reasons.append("no child process is attached")
        } else {
            reasons.append("has \(childCount) child process(es)")
        }

        if shell {
            score += 10
            reasons.append("process is a shell wrapper")
        }

        if !agentEvidence.isEmpty {
            score += 20
            reasons.append("agent evidence: \(agentEvidence.joined(separator: ", "))")
        }

        if !busyWaitEvidence.isEmpty {
            score += 30
            reasons.append("busy-wait evidence: \(busyWaitEvidence.joined(separator: ", "))")
        }

        score = min(score, 100)

        let relevant = !agentEvidence.isEmpty
            && (!busyWaitEvidence.isEmpty || (shell && highCPU && longRunning))
        guard relevant else { return nil }

        let confidence: FindingConfidence
        if score >= 80 && !agentEvidence.isEmpty && !busyWaitEvidence.isEmpty {
            confidence = .high
        } else if score >= 55 {
            confidence = .medium
        } else {
            confidence = .low
        }

        let safeToTerminate = score >= 80
            && shell
            && noChildren
            && !agentEvidence.isEmpty
            && !busyWaitEvidence.isEmpty

        return BusyWaitFinding(
            sample: sample,
            score: score,
            confidence: confidence,
            reasons: reasons,
            childCount: childCount,
            safeToTerminate: safeToTerminate
        )
    }

    public func isSafeToTerminate(_ finding: BusyWaitFinding) -> Bool {
        finding.safeToTerminate
    }

    private func isShell(_ sample: ProcessSample) -> Bool {
        let executable = sample.executableName.lowercased()
        if ["zsh", "bash", "sh", "fish"].contains(executable) {
            return true
        }
        let command = sample.command.lowercased()
        return ["/bin/zsh", "/bin/bash", "/bin/sh", "/usr/bin/env zsh", "/usr/bin/env bash"]
            .contains { command.contains($0) }
    }

    private func busyWaitEvidence(in command: String) -> [String] {
        [
            "while kill -0",
            "do :; done",
            "kill -0 %",
            "while true; do :",
            "while :; do :"
        ].filter { command.contains($0) }
    }

    private func formatPercent(_ value: Double) -> String {
        String(format: "%.1f%%", value)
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
