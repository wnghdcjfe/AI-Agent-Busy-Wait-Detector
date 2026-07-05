import Testing
@testable import AgentHeatCore

@Test func parsesPSLineWithCommandArguments() {
    let line = "38385 1 38385 97.3 0.0 1200 02-02:45:40 Rs /bin/zsh -c source /Users/me/.claude/shell-snapshots/snapshot.sh"
    let sample = ProcessCollector.parsePSLine(line)

    #expect(sample?.pid == 38385)
    #expect(sample?.ppid == 1)
    #expect(sample?.pgid == 38385)
    #expect(sample?.cpuPercent == 97.3)
    #expect(sample?.residentKilobytes == 1200)
    #expect(sample?.elapsedSeconds == 182_740)
    #expect(sample?.state == "Rs")
    #expect(sample?.command.contains("/bin/zsh -c source") == true)
}

@Test func parsesElapsedFormats() {
    #expect(ProcessCollector.parseElapsed("02-10:30:18") == 210_618)
    #expect(ProcessCollector.parseElapsed("18:36:27") == 66_987)
    #expect(ProcessCollector.parseElapsed("00:59") == 59)
}
