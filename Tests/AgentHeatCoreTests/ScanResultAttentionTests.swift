import Foundation
import Testing
@testable import AgentHeatCore

@Test func monitorAttentionUsesSafeBusyWaitAsFixState() {
    let result = scanResult(suspects: [
        BusyWaitFinding(
            sample: sample(pid: 1),
            score: 90,
            confidence: .high,
            reasons: [],
            childCount: 0,
            safeToTerminate: true
        )
    ])

    #expect(result.monitorAttentionLevel == .fix)
}

@Test func monitorAttentionUsesHighRiskSignalsAsWatchState() {
    let suspectResult = scanResult(suspects: [
        BusyWaitFinding(
            sample: sample(pid: 2),
            score: 60,
            confidence: .medium,
            reasons: [],
            childCount: 1,
            safeToTerminate: false
        )
    ])
    let pressureResult = scanResult(resourceFindings: [
        ResourcePressureFinding(
            sample: sample(pid: 3),
            score: 40,
            severity: .medium,
            kinds: [.cpu],
            reasons: [],
            childCount: 0,
            agentEvidence: []
        )
    ])

    #expect(suspectResult.monitorAttentionLevel == .watch)
    #expect(pressureResult.monitorAttentionLevel == .watch)
}

@Test func monitorAttentionIgnoresLowRiskSignals() {
    let result = scanResult(suspects: [
        BusyWaitFinding(
            sample: sample(pid: 4),
            score: 20,
            confidence: .low,
            reasons: [],
            childCount: 0,
            safeToTerminate: false
        )
    ])

    #expect(result.monitorAttentionLevel == .calm)
}

private func scanResult(
    suspects: [BusyWaitFinding] = [],
    resourceFindings: [ResourcePressureFinding] = []
) -> ScanResult {
    ScanResult(
        health: SystemHealth(
            timestamp: Date(timeIntervalSince1970: 0),
            loadAverages: [],
            thermalReport: "",
            memoryFreePercent: nil,
            swapUsage: nil,
            batteryTemperatureCelsius: nil
        ),
        suspects: suspects,
        resourceFindings: resourceFindings,
        topProcesses: [],
        topMemoryProcesses: []
    )
}

private func sample(pid: Int) -> ProcessSample {
    ProcessSample(
        pid: pid,
        ppid: 1,
        pgid: pid,
        cpuPercent: 0,
        memoryPercent: 0,
        residentKilobytes: 0,
        elapsedSeconds: 0,
        state: "S",
        command: "/usr/bin/true"
    )
}
