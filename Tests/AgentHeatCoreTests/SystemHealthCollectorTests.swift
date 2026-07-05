import Testing
@testable import AgentHeatCore

@Test func parsesSwapUsage() {
    let output = "vm.swapusage: total = 8192.00M  used = 6799.38M  free = 1392.62M  (encrypted)"
    let swap = SystemHealthCollector.parseSwapUsage(output)

    #expect(swap?.totalMegabytes == 8192)
    #expect(swap?.usedMegabytes == 6799.38)
    #expect(swap?.freeMegabytes == 1392.62)
}

@Test func parsesBatteryTemperature() {
    let output = #"""
      "CurrentCapacity" = 100
      "Temperature" = 3111
      "CycleCount" = 393
    """#

    let temp = SystemHealthCollector.parseBatteryTemperatureCelsius(output)

    #expect(temp != nil)
    #expect(abs((temp ?? 0) - 37.95) < 0.01)
}

@Test func parsesLoadAverages() {
    let load = SystemHealthCollector.parseLoadAverages("10:27 up 4 days, load averages: 6.19 8.31 7.04")

    #expect(load == [6.19, 8.31, 7.04])
}

@Test func parsesVMStatFreePercent() {
    let vmStat = """
    Mach Virtual Memory Statistics: (page size of 16384 bytes)
    Pages free:                               100.
    Pages speculative:                         28.
    Pages active:                            900.
    """

    let percent = SystemHealthCollector.parseVMStatFreePercent(
        vmStat,
        totalBytesOutput: "\(1024 * 16384)"
    )

    #expect(percent == 13)
}
