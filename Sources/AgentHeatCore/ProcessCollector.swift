import Foundation

public struct ProcessCollector {
    private let runner: CommandRunner

    public init(runner: CommandRunner = LiveCommandRunner()) {
        self.runner = runner
    }

    public func collect() throws -> [ProcessSample] {
        let output = try runner.run(
            "/bin/ps",
            ["-axo", "pid=,ppid=,pgid=,%cpu=,%mem=,rss=,etime=,stat=,command="]
        )
        return Self.parsePSOutput(output)
    }

    public static func parsePSOutput(_ output: String) -> [ProcessSample] {
        output
            .split(whereSeparator: \.isNewline)
            .compactMap { parsePSLine(String($0)) }
    }

    public static func parsePSLine(_ line: String) -> ProcessSample? {
        let fields = line.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: true)
        guard fields.count == 9,
              let pid = Int(fields[0]),
              let ppid = Int(fields[1]),
              let pgid = Int(fields[2]),
              let cpu = Double(fields[3]),
              let mem = Double(fields[4]),
              let rss = Int(fields[5]) else {
            return nil
        }

        return ProcessSample(
            pid: pid,
            ppid: ppid,
            pgid: pgid,
            cpuPercent: cpu,
            memoryPercent: mem,
            residentKilobytes: rss,
            elapsedSeconds: parseElapsed(String(fields[6])) ?? 0,
            state: String(fields[7]),
            command: String(fields[8])
        )
    }

    public static func parseElapsed(_ value: String) -> Int? {
        var dayPart = 0
        var timePart = value

        if let dash = value.firstIndex(of: "-") {
            dayPart = Int(value[..<dash]) ?? 0
            timePart = String(value[value.index(after: dash)...])
        }

        let pieces = timePart.split(separator: ":").compactMap { Int($0) }
        let seconds: Int
        switch pieces.count {
        case 2:
            seconds = pieces[0] * 60 + pieces[1]
        case 3:
            seconds = pieces[0] * 3600 + pieces[1] * 60 + pieces[2]
        default:
            return nil
        }

        return dayPart * 86_400 + seconds
    }
}

