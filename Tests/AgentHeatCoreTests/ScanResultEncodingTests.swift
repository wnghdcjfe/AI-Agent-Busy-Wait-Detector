import Foundation
import Testing
@testable import AgentHeatCore

@Test func encodesSuspectsArrayForCLIContract() throws {
    let result = ScanResult(
        health: SystemHealth(
            timestamp: Date(timeIntervalSince1970: 0),
            loadAverages: [1.0, 2.0, 3.0],
            thermalReport: "No warning",
            memoryFreePercent: 50,
            swapUsage: nil,
            batteryTemperatureCelsius: 38.0
        ),
        suspects: [],
        resourceFindings: [],
        agentProcesses: [],
        topProcesses: [],
        topMemoryProcesses: []
    )

    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let data = try encoder.encode(result)
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

    #expect(object["suspects"] != nil)
    #expect(object["resourceFindings"] != nil)
    #expect(object["agentProcesses"] != nil)
    #expect(object["topMemoryProcesses"] != nil)
    #expect(object["findings"] == nil)
}
