import Darwin
import Foundation

public enum TerminationError: Error, CustomStringConvertible {
    case processNotFound(Int)
    case notSafeToTerminate(Int)
    case signalFailed(Int, errno: Int32)

    public var description: String {
        switch self {
        case let .processNotFound(pid):
            return "Process \(pid) was not found in the latest scan"
        case let .notSafeToTerminate(pid):
            return "Process \(pid) did not pass safe termination checks"
        case let .signalFailed(pid, errno):
            return "Failed to signal process \(pid), errno \(errno)"
        }
    }
}

public struct TerminationService {
    private let collector: ProcessCollector
    private let detector: BusyWaitDetector

    public init(
        collector: ProcessCollector = ProcessCollector(),
        detector: BusyWaitDetector = BusyWaitDetector()
    ) {
        self.collector = collector
        self.detector = detector
    }

    public func terminateSafely(pid: Int, dryRun: Bool = false) throws {
        let samples = try collector.collect()
        let suspects = detector.detect(in: samples)
        guard let suspect = suspects.first(where: { $0.sample.pid == pid }) else {
            throw TerminationError.processNotFound(pid)
        }
        guard suspect.safeToTerminate else {
            throw TerminationError.notSafeToTerminate(pid)
        }
        guard !dryRun else { return }

        if Darwin.kill(pid_t(pid), SIGTERM) != 0 {
            throw TerminationError.signalFailed(pid, errno: errno)
        }
    }
}
