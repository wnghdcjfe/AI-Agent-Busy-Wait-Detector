import AgentHeatCore
import AppKit
import Combine
import SwiftUI

@main
struct AgentHeatMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = MonitorModel()
    private let popover = NSPopover()
    private var statusItem: NSStatusItem?
    private var resultObserver: AnyCancellable?
    private var alivePulseTimer: Timer?
    private var alertPulseTimer: Timer?
    private var alertPulseCount = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.statusItem = statusItem

        if let button = statusItem.button {
            button.imagePosition = .imageOnly
            button.target = self
            button.action = #selector(togglePopover(_:))
        }
        updateStatusIcon(model.iconName)
        startAlivePulse()
        resultObserver = model.$result.sink { [weak self] _ in
            Task { @MainActor in
                self?.syncStatusItem()
            }
        }

        popover.behavior = .transient
        popover.contentSize = NSSize(width: 380, height: 620)
        popover.contentViewController = NSHostingController(
            rootView: MonitorMenuView(model: model)
                .frame(minWidth: 360)
        )
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(sender)
            return
        }

        model.refresh()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func applicationWillTerminate(_ notification: Notification) {
        alivePulseTimer?.invalidate()
        alertPulseTimer?.invalidate()
    }

    private func syncStatusItem() {
        updateStatusIcon(model.iconName)
        guard model.attentionLevel != .calm else {
            stopAlertPulse()
            setStatusAlpha(1.0, duration: 0.15)
            return
        }
        startAlertPulse()
    }

    private func startAlivePulse() {
        alivePulseTimer?.invalidate()
        alivePulseTimer = Timer.scheduledTimer(withTimeInterval: 12, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.pulseAlive()
            }
        }
        alivePulseTimer?.tolerance = 3
    }

    private func pulseAlive() {
        guard alertPulseTimer == nil else { return }
        if model.attentionLevel != .calm {
            updateStatusIcon("exclamationmark.triangle.fill")
        }
        setStatusAlpha(0.68, duration: 0.25)
        Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.updateStatusIcon(self?.model.iconName ?? "flame.circle")
                self?.setStatusAlpha(1.0, duration: 0.6)
            }
        }
    }

    private func startAlertPulse() {
        alertPulseTimer?.invalidate()
        alertPulseCount = 12
        advanceAlertPulse()
        alertPulseTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceAlertPulse()
            }
        }
        alertPulseTimer?.tolerance = 0.05
    }

    private func advanceAlertPulse() {
        guard alertPulseCount > 0 else {
            stopAlertPulse()
            return
        }
        alertPulseCount -= 1
        let showWarning = alertPulseCount.isMultiple(of: 2)
        updateStatusIcon(showWarning ? "exclamationmark.triangle.fill" : model.iconName)
        setStatusAlpha(showWarning ? 1.0 : 0.55, duration: 0.12)
    }

    private func stopAlertPulse() {
        alertPulseTimer?.invalidate()
        alertPulseTimer = nil
        alertPulseCount = 0
        updateStatusIcon(model.iconName)
    }

    private func updateStatusIcon(_ systemName: String) {
        guard let button = statusItem?.button else { return }
        button.image = NSImage(systemSymbolName: systemName, accessibilityDescription: model.title)
        button.image?.isTemplate = true
        button.toolTip = model.title
    }

    private func setStatusAlpha(_ alpha: CGFloat, duration: TimeInterval) {
        guard let button = statusItem?.button else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            button.animator().alphaValue = alpha
        }
    }
}

@MainActor
final class MonitorModel: ObservableObject {
    @Published var result: ScanResult?
    @Published var lastError: String?
    @Published var isRefreshing = false

    private let scanner = AgentHeatScanner()
    private let terminator = TerminationService()

    var attentionLevel: MonitorAttentionLevel {
        result?.monitorAttentionLevel ?? .calm
    }

    var title: String {
        switch attentionLevel {
        case .fix:
            return "Agent Heat: Fix"
        case .watch:
            return "Agent Heat: Watch"
        case .calm:
            return result == nil ? "Agent Heat" : "Agent Heat: OK"
        }
    }

    var iconName: String {
        attentionLevel == .calm ? "flame.circle" : "flame.circle.fill"
    }

    init() {
        refresh()
    }

    func refresh() {
        isRefreshing = true
        lastError = nil
        do {
            result = try scanner.scan()
        } catch {
            lastError = String(describing: error)
        }
        isRefreshing = false
    }

    func terminate(_ suspect: BusyWaitFinding) {
        do {
            try terminator.terminateSafely(pid: suspect.sample.pid)
            refresh()
        } catch {
            lastError = String(describing: error)
        }
    }
}

struct MonitorMenuView: View {
    @ObservedObject var model: MonitorModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if let error = model.lastError {
                Text(error)
                    .foregroundStyle(.red)
                    .font(.caption)
                    .textSelection(.enabled)
            }

            if let result = model.result {
                health(result.health)
                agentUsage(result.agentProcesses)
                suspects(result.suspects)
                resourcePressure(result.resourceFindings)
                topProcesses(result.topProcesses)
                topMemoryProcesses(result.topMemoryProcesses)
            } else {
                Text("No scan yet")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
    }

    private var header: some View {
        HStack {
            Label(model.title, systemImage: model.iconName)
                .font(.headline)
            Spacer()
            Button {
                model.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .disabled(model.isRefreshing)
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "xmark.circle")
            }
        }
    }

    private func health(_ health: SystemHealth) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
            if let load = health.loadAverages.first {
                GridRow {
                    Text("Load")
                    Text(String(format: "%.2f", load))
                        .foregroundStyle(.secondary)
                }
            }
            if let memoryFree = health.memoryFreePercent {
                GridRow {
                    Text("Memory free")
                    Text("\(memoryFree)%")
                        .foregroundStyle(.secondary)
                }
            }
            if let swap = health.swapUsage {
                GridRow {
                    Text("Swap")
                    Text(String(format: "%.0f / %.0f MB", swap.usedMegabytes, swap.totalMegabytes))
                        .foregroundStyle(.secondary)
                }
            }
            if let temp = health.batteryTemperatureCelsius {
                GridRow {
                    Text("Battery")
                    Text(String(format: "%.1f C", temp))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .font(.caption)
    }

    private func suspects(_ suspects: [BusyWaitFinding]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Busy-wait suspects")
                .font(.subheadline)
                .fontWeight(.semibold)

            if suspects.isEmpty {
                Text("No Claude/Codex busy-wait suspects found.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            } else {
                ForEach(suspects.prefix(5)) { suspect in
                    SuspectRow(suspect: suspect) {
                        model.terminate(suspect)
                    }
                }
            }
        }
    }

    private func agentUsage(_ samples: [ProcessSample]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Claude/Codex Usage")
                .font(.subheadline)
                .fontWeight(.semibold)
            if samples.isEmpty {
                Text("No Claude/Codex processes found.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            } else {
                ForEach(samples.prefix(5)) { sample in
                    HStack {
                        Text("\(sample.pid)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f%%", sample.cpuPercent))
                            .monospacedDigit()
                        Text(String(format: "%.0f MB", Double(sample.residentKilobytes) / 1024))
                            .monospacedDigit()
                        Text(sample.executableName)
                            .lineLimit(1)
                        Spacer()
                    }
                    .font(.caption)
                }
            }
        }
    }

    private func topProcesses(_ samples: [ProcessSample]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Top CPU")
                .font(.subheadline)
                .fontWeight(.semibold)
            ForEach(samples.prefix(5)) { sample in
                HStack {
                    Text("\(sample.pid)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.1f%%", sample.cpuPercent))
                        .monospacedDigit()
                    Text(sample.executableName)
                        .lineLimit(1)
                    Spacer()
                }
                .font(.caption)
            }
        }
    }

    private func resourcePressure(_ findings: [ResourcePressureFinding]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Resource pressure")
                .font(.subheadline)
                .fontWeight(.semibold)

            if findings.isEmpty {
                Text("No high CPU or memory processes found.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            } else {
                ForEach(findings.prefix(5)) { finding in
                    ResourcePressureRow(finding: finding)
                }
            }
        }
    }

    private func topMemoryProcesses(_ samples: [ProcessSample]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Top Memory")
                .font(.subheadline)
                .fontWeight(.semibold)
            ForEach(samples.prefix(5)) { sample in
                HStack {
                    Text("\(sample.pid)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.0f MB", Double(sample.residentKilobytes) / 1024))
                        .monospacedDigit()
                    Text(sample.executableName)
                        .lineLimit(1)
                    Spacer()
                }
                .font(.caption)
            }
        }
    }
}

struct SuspectRow: View {
    let suspect: BusyWaitFinding
    let terminate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("PID \(suspect.sample.pid)")
                    .monospacedDigit()
                    .fontWeight(.semibold)
                Text("score \(suspect.score)")
                    .foregroundStyle(.secondary)
                Spacer()
                if suspect.safeToTerminate {
                    Button("TERM") {
                        terminate()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            Text(suspect.sample.command)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .textSelection(.enabled)
            ForEach(suspect.reasons.prefix(3), id: \.self) { reason in
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .background(.quaternary)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct ResourcePressureRow: View {
    let finding: ResourcePressureFinding

    private var label: String {
        "\(finding.severity.rawValue) \(finding.kinds.map(\.rawValue).joined(separator: ", "))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("PID \(finding.sample.pid)")
                    .monospacedDigit()
                    .fontWeight(.semibold)
                Text(label)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Review")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Text(finding.sample.command)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .textSelection(.enabled)
            ForEach(finding.reasons.prefix(3), id: \.self) { reason in
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .background(.quaternary)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
