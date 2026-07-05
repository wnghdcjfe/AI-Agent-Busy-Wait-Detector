import Foundation

public protocol CommandRunner {
    func run(_ launchPath: String, _ arguments: [String]) throws -> String
}

public enum CommandRunnerError: Error, CustomStringConvertible {
    case nonZeroExit(path: String, arguments: [String], status: Int32, output: String)
    case invalidOutput

    public var description: String {
        switch self {
        case let .nonZeroExit(path, arguments, status, output):
            return "\(path) \(arguments.joined(separator: " ")) exited with \(status): \(output)"
        case .invalidOutput:
            return "Command produced invalid output"
        }
    }
}

public struct LiveCommandRunner: CommandRunner {
    public init() {}

    public func run(_ launchPath: String, _ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        let output = String(data: data, encoding: .utf8) ?? ""
        guard process.terminationStatus == 0 else {
            throw CommandRunnerError.nonZeroExit(
                path: launchPath,
                arguments: arguments,
                status: process.terminationStatus,
                output: output
            )
        }
        return output
    }
}
