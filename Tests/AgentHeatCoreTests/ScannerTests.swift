import Testing
@testable import AgentHeatCore

private struct StubCommandRunner: CommandRunner {
    func run(_ launchPath: String, _ arguments: [String]) throws -> String {
        if launchPath == "/bin/ps" {
            return """
            900 1 900 91.0 1.0 250000 30:00 R /Applications/Claude.app/Contents/MacOS/Claude
            901 1 901 4.0 18.0 7800000 01:00:00 S /opt/homebrew/lib/node_modules/@openai/codex/bin/codex
            902 1 902 1.0 0.2 1200 02:00 S /usr/bin/true
            903 1 903 0.5 0.1 240000 03:00 S claude --print hello
            """
        }
        if launchPath == "/usr/bin/uptime" {
            return "10:27 up 4 days, load averages: 6.19 8.31 7.04"
        }
        if launchPath == "/usr/sbin/sysctl", arguments == ["vm.swapusage"] {
            return "vm.swapusage: total = 8192.00M  used = 1024.00M  free = 7168.00M  (encrypted)"
        }
        return ""
    }
}

@Test func scannerIncludesResourceFindingsAndTopMemoryProcesses() throws {
    let runner = StubCommandRunner()
    let scanner = AgentHeatScanner(
        processCollector: ProcessCollector(runner: runner),
        healthCollector: SystemHealthCollector(runner: runner)
    )

    let result = try scanner.scan()

    #expect(result.resourceFindings.map(\.sample.pid).contains(900))
    #expect(result.resourceFindings.map(\.sample.pid).contains(901))
    #expect(result.agentProcesses.map(\.pid) == [900, 901, 903])
    #expect(result.topMemoryProcesses.first?.pid == 901)
    #expect(result.topProcesses.first?.pid == 900)
}
