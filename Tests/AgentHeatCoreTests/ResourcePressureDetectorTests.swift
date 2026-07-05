import Testing
@testable import AgentHeatCore

@Test func detectsHighCPUAgentProcessWithoutBusyWaitAsResourcePressureFinding() {
    let sample = ProcessSample(
        pid: 510,
        ppid: 1,
        pgid: 510,
        cpuPercent: 91.4,
        memoryPercent: 1.2,
        residentKilobytes: 250_000,
        elapsedSeconds: 1_800,
        state: "R",
        command: "/Applications/Claude.app/Contents/MacOS/Claude --type=utility"
    )

    let finding = ResourcePressureDetector().detect(in: [sample]).first

    #expect(finding?.severity == .high)
    #expect(finding?.kinds == [.cpu])
    #expect(finding?.reviewOnly == true)
    #expect(finding?.agentEvidence.contains("claude.app") == true)
    #expect(finding?.reasons.contains { $0.contains("CPU is high") } == true)
}

@Test func detectsHighMemoryAgentProcessWithoutBusyWaitAsResourcePressureFinding() {
    let sample = ProcessSample(
        pid: 511,
        ppid: 1,
        pgid: 511,
        cpuPercent: 4.8,
        memoryPercent: 18.6,
        residentKilobytes: 7_800_000,
        elapsedSeconds: 3_600,
        state: "S",
        command: "/opt/homebrew/lib/node_modules/@openai/codex/bin/codex"
    )

    let finding = ResourcePressureDetector().detect(in: [sample]).first

    #expect(finding?.severity == .high)
    #expect(finding?.kinds == [.memory])
    #expect(finding?.reviewOnly == true)
    #expect(finding?.agentEvidence.contains("@openai/codex") == true)
    #expect(finding?.reasons.contains { $0.contains("memory RSS is high") } == true)
    #expect(finding?.reasons.contains { $0.contains("busy-wait evidence") } == false)
}

@Test func excludesOrdinaryLowResourceAgentProcessFromResourcePressureFindings() {
    let sample = ProcessSample(
        pid: 513,
        ppid: 1,
        pgid: 513,
        cpuPercent: 7.5,
        memoryPercent: 1.1,
        residentKilobytes: 380_000,
        elapsedSeconds: 7_200,
        state: "S",
        command: "/Applications/Claude.app/Contents/MacOS/Claude"
    )

    let findings = ResourcePressureDetector().detect(in: [sample])

    #expect(findings.isEmpty)
}

@Test func detectsGenericHighResourceProcessWithoutAgentEvidence() {
    let sample = ProcessSample(
        pid: 514,
        ppid: 1,
        pgid: 514,
        cpuPercent: 83.0,
        memoryPercent: 2.2,
        residentKilobytes: 3_100_000,
        elapsedSeconds: 900,
        state: "R",
        command: "/Applications/Example.app/Contents/MacOS/Example"
    )

    let finding = ResourcePressureDetector().detect(in: [sample]).first

    #expect(finding?.severity == .high)
    #expect(finding?.kinds == [.cpu, .memory])
    #expect(finding?.agentEvidence.isEmpty == true)
    #expect(finding?.reviewOnly == true)
}

@Test func resourcePressureDoesNotChangeBusyWaitSafeTerminationRules() {
    let resourceOnly = ProcessSample(
        pid: 512,
        ppid: 1,
        pgid: 512,
        cpuPercent: 96.0,
        memoryPercent: 12.0,
        residentKilobytes: 5_200_000,
        elapsedSeconds: 7_200,
        state: "R",
        command: "/bin/zsh -c cd /Users/me/.omx-runs/run-2 && codex"
    )
    let busyWait = ProcessSample(
        pid: 520,
        ppid: 1,
        pgid: 520,
        cpuPercent: 88.0,
        memoryPercent: 0.2,
        residentKilobytes: 1_200,
        elapsedSeconds: 9_000,
        state: "R",
        command: "/bin/zsh -c source /tmp/claude-1 && while kill -0 %1; do :; done"
    )

    let resourceFindings = ResourcePressureDetector().detect(in: [resourceOnly, busyWait])
    let busyWaitFindings = BusyWaitDetector().detect(in: [resourceOnly, busyWait])

    #expect(resourceFindings.contains { $0.sample.pid == 512 })
    #expect(resourceFindings.contains { $0.sample.pid == 520 })
    #expect(busyWaitFindings.contains { $0.sample.pid == 520 && $0.safeToTerminate })
    #expect(busyWaitFindings.contains { $0.sample.pid == 512 && !$0.safeToTerminate })
    #expect(busyWaitFindings
        .first { $0.sample.pid == 512 }?
        .reasons.contains { $0.contains("busy-wait evidence") } == false)
}
