import Testing
@testable import AgentHeatCore

@Test func detectsClaudeBusyWaitAsSafeTerminationCandidate() {
    let sample = ProcessSample(
        pid: 6482,
        ppid: 1,
        pgid: 6482,
        cpuPercent: 97.2,
        memoryPercent: 0,
        residentKilobytes: 1216,
        elapsedSeconds: 210_000,
        state: "Rs",
        command: "/bin/zsh -c source /Users/me/.claude/shell-snapshots/snapshot-zsh.sh 2>/dev/null || true && eval 'while kill -0 %1 2>/dev/null; do :; done 2>/dev/null; wait; echo \"done\"'"
    )

    let suspects = BusyWaitDetector().detect(in: [sample])

    #expect(suspects.count == 1)
    #expect(suspects[0].confidence == .high)
    #expect(suspects[0].safeToTerminate)
    #expect(suspects[0].score >= 80)
    #expect(suspects[0].reasons.contains { $0.contains("busy-wait evidence") })
}

@Test func doesNotMarkProcessWithChildrenAsSafe() {
    let parent = ProcessSample(
        pid: 100,
        ppid: 1,
        pgid: 100,
        cpuPercent: 99,
        memoryPercent: 0,
        residentKilobytes: 1000,
        elapsedSeconds: 5000,
        state: "R",
        command: "/bin/zsh -c source /tmp/claude-123 && while kill -0 %1; do :; done"
    )
    let child = ProcessSample(
        pid: 101,
        ppid: 100,
        pgid: 100,
        cpuPercent: 1,
        memoryPercent: 0,
        residentKilobytes: 1000,
        elapsedSeconds: 5000,
        state: "S",
        command: "/usr/bin/python worker.py"
    )

    let suspects = BusyWaitDetector().detect(in: [parent, child])

    #expect(suspects.first?.safeToTerminate == false)
    #expect(suspects.first?.childCount == 1)
}

@Test func excludesNonAgentBusyWaitFromSuspects() {
    let sample = ProcessSample(
        pid: 200,
        ppid: 1,
        pgid: 200,
        cpuPercent: 96,
        memoryPercent: 0,
        residentKilobytes: 1000,
        elapsedSeconds: 5000,
        state: "R",
        command: "/bin/zsh -c while kill -0 %1; do :; done"
    )

    let suspects = BusyWaitDetector().detect(in: [sample])

    #expect(suspects.isEmpty)
}

@Test func detectsCodexOrOMXEvidenceWhenBusyWaitIsPresent() {
    let sample = ProcessSample(
        pid: 300,
        ppid: 1,
        pgid: 300,
        cpuPercent: 82,
        memoryPercent: 0,
        residentKilobytes: 1000,
        elapsedSeconds: 7200,
        state: "R",
        command: "/bin/bash -c cd /Users/me/.omx-runs/run-1 && /opt/homebrew/lib/node_modules/@openai/codex/bin/codex; while kill -0 %1; do :; done"
    )

    let finding = BusyWaitDetector().detect(in: [sample]).first

    #expect(finding?.confidence == .high)
    #expect(finding?.safeToTerminate == true)
}

@Test func ignoresOrdinaryAgentProcessWithoutBusyWaitOrHighCPU() {
    let sample = ProcessSample(
        pid: 400,
        ppid: 1,
        pgid: 400,
        cpuPercent: 1,
        memoryPercent: 0.4,
        residentKilobytes: 120_000,
        elapsedSeconds: 7200,
        state: "S",
        command: "/Applications/Claude.app/Contents/MacOS/Claude"
    )

    let suspects = BusyWaitDetector().detect(in: [sample])

    #expect(suspects.isEmpty)
}
