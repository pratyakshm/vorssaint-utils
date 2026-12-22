// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

enum MetricDetailKind: String, Equatable, Identifiable {
    case cpu, gpu, memory, network, disk, battery, power, fan, connectedDevices

    var id: String { rawValue }

    var panelSection: PanelSectionID {
        switch self {
        case .cpu, .gpu, .memory, .connectedDevices:
            return .system
        case .network:
            return .network
        case .disk:
            return .disk
        case .battery, .power:
            return .power
        case .fan:
            return .fanControl
        }
    }

    var symbolName: String {
        switch self {
        case .cpu: return "cpu"
        case .gpu: return "rectangle.connected.to.line.below"
        case .memory: return "memorychip"
        case .network: return "network"
        case .disk: return "internaldrive"
        case .battery: return "battery.100"
        case .power: return "powerplug.fill"
        case .fan: return "fanblades"
        case .connectedDevices: return "cable.connector"
        }
    }

    var monitorNeeds: SystemMonitorPanelNeeds {
        switch self {
        case .cpu:
            return SystemMonitorPanelNeeds(cpu: true, cpuTemperature: true)
        case .gpu:
            return SystemMonitorPanelNeeds(gpu: true, gpuTemperature: true)
        case .memory:
            return SystemMonitorPanelNeeds(memory: true)
        case .network:
            return SystemMonitorPanelNeeds(network: true)
        case .disk:
            return SystemMonitorPanelNeeds(disk: true)
        case .battery:
            if PowerSampler.hasInternalBattery {
                return SystemMonitorPanelNeeds(power: true,
                                               battery: true,
                                               peripheralBattery: true,
                                               batteryTemperature: true)
            }
            return SystemMonitorPanelNeeds(peripheralBattery: true)
        case .power:
            return SystemMonitorPanelNeeds(power: true)
        case .fan:
            return SystemMonitorPanelNeeds(fanSpeed: true)
        case .connectedDevices:
            return SystemMonitorPanelNeeds(connectedDevices: true)
        }
    }

    func title(_ s: Strings) -> String {
        switch self {
        case .cpu: return s.cpuLabel
        case .gpu: return s.gpuLabel
        case .memory: return s.memorySection
        case .network: return s.networkSection
        case .disk: return s.diskSection
        case .battery: return s.batteryLabel
        case .power: return s.powerSection
        case .fan: return FeatureStrings.fanControl(L10n.shared.language).menuBarTitle
        case .connectedDevices: return FeatureStrings.connectedDevices(L10n.shared.language).title
        }
    }

    var processKind: BreakdownKind? {
        switch self {
        case .cpu: return .cpu
        case .gpu: return .gpu
        case .memory: return .memory
        case .power: return .energy
        case .network: return .network
        case .disk, .battery, .fan, .connectedDevices: return nil
        }
    }
}

extension MenuBarMetric {
    var detailKind: MetricDetailKind {
        switch self {
        case .cpu, .cpuTemperature:
            return .cpu
        case .gpu, .gpuTemperature:
            return .gpu
        case .memory:
            return .memory
        case .network:
            return .network
        case .diskUsage, .diskActivity:
            return .disk
        case .battery, .batteryTemperature, .peripheralBattery:
            return .battery
        case .batteryTime, .power:
            return .power
        case .fanSpeed:
            return .fan
        case .connectedDevices:
            return .connectedDevices
        }
    }
}

/// Quiet text: the system tertiary ink, which is too faint on the pale
/// popover, so light mode takes the panel's secondary ink instead.
struct PanelTertiaryInk: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        environment.colorScheme == .light
            ? AnyShapeStyle(HUDInk.secondary)
            : AnyShapeStyle(HierarchicalShapeStyle.tertiary)
    }
}

extension ShapeStyle where Self == PanelTertiaryInk {
    static var panelTertiary: PanelTertiaryInk { PanelTertiaryInk() }
}

struct ActivityMonitorButton: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        Button {
            let fallback = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
            let url = NSWorkspace.shared
                .urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") ?? fallback
            NSWorkspace.shared.open(url)
        } label: {
            Image(systemName: "arrow.up.forward.app")
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.primary.opacity(isHovered ? 0.1 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(l10n.s.monitorOpenActivityMonitor)
        .accessibilityLabel(l10n.s.monitorOpenActivityMonitor)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }
}

struct MetricDetailView: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var monitor = SystemMonitor.shared
    @ObservedObject private var speed = SpeedTest.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var hudAccent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(DefaultsKey.temperatureUnit) private var temperatureUnit = TemperatureUnit.celsius.rawValue
    @AppStorage(DefaultsKey.monitorInterval) private var monitorInterval = 2
    @AppStorage(DefaultsKey.networkSpeedUnit) private var speedUnit = NetworkSpeedUnit.bytes
    let kind: MetricDetailKind
    @State private var processRows: [ProcessUsage] = []
    @State private var processRowsLoading = false
    @State private var lastProcessRefresh = Date.distantPast
    @State private var refreshSerial = 0
    @State private var networkMonitoringActive = false
    private let processLimit = 15

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.cardStack) {
            summaryCard
            detailCard
            if kind == .network {
                speedTestCard
            }
            if kind.processKind != nil {
                processCard
            }
        }
        .onAppear {
            if kind == .network {
                startNetworkMonitoringIfNeeded()
            }
            refreshProcessRows(force: true, delay: 0.2)
        }
        .onChange(of: kind) { oldKind, newKind in
            if oldKind == .network, newKind != .network {
                stopNetworkMonitoringIfNeeded()
            } else if oldKind != .network, newKind == .network {
                startNetworkMonitoringIfNeeded()
            }
            refreshProcessRows(force: true, delay: 0.2)
        }
        .onReceive(monitor.$snapshot) { _ in refreshProcessRows(force: false) }
        .onDisappear {
            refreshSerial &+= 1
            processRows = []
            processRowsLoading = false
            stopNetworkMonitoringIfNeeded()
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            if let fraction = summaryFraction {
                HStack(alignment: .center, spacing: DS.Space.medium) {
                    RadialGaugeRing(fraction: fraction,
                                    color: summaryColor,
                                    size: 68,
                                    centerValue: primaryValue)
                    VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
                        Text(kind.title(l10n.s))
                            .font(DS.Font.cardTitle)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        summaryStatusView
                    }
                    Spacer(minLength: 0)
                }
            } else {
                HStack(alignment: .center, spacing: DS.Space.medium) {
                    ZStack {
                        Circle()
                            .fill(summaryColor.opacity(0.14))
                        if notchPresentation {
                            Circle()
                                .strokeBorder(summaryColor.opacity(0.28), lineWidth: 0.75)
                        }
                        Image(systemName: kind.symbolName)
                            .font(DS.Font.metricValue)
                            .foregroundStyle(summaryColor)
                    }
                    .frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: DS.Space.micro) {
                        Text(kind.title(l10n.s))
                            .font(DS.Font.panelFloorEmphasis)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(primaryValue)
                            .font(DS.Font.heroValue)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: primaryValue)
                        Text(secondaryValue)
                            .font(DS.Font.panelFloorEmphasis)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
            }
            graph
        }
        .panelCard()
        .overlay {
            if notchPresentation { HUDCornerReticle(color: summaryColor.opacity(0.28), length: 7, inset: 5, lineWidth: 1) }
        }
    }

    private var summaryFraction: Double? {
        let snapshot = monitor.snapshot
        switch kind {
        case .cpu:
            return snapshot.cpuUsage ?? 0
        case .gpu:
            return snapshot.gpuUsage ?? 0
        case .memory:
            let memoryValue = MonitorMemoryMetric.current.value(in: snapshot)
            guard let used = memoryValue, let total = snapshot.memoryTotal, total > 0 else { return 0 }
            return Double(used) / Double(total)
        case .disk:
            return primaryDisk(from: snapshot.disk)?.usedFraction ?? 0
        case .battery:
            if PowerSampler.hasInternalBattery {
                return snapshot.power?.chargePercent.map { Double($0) / 100.0 } ?? 0
            }
            return PeripheralBatterySupport.sorted(snapshot.peripheralBatteries).first
                .map { Double($0.percent) / 100.0 } ?? 0
        case .network, .power, .fan, .connectedDevices:
            return nil
        }
    }

    @ViewBuilder
    private var summaryStatusView: some View {
        let snapshot = monitor.snapshot
        switch kind {
        case .cpu:
            if let temp = snapshot.cpuTemperature {
                thermalReadout(temp, compact: false)
            } else {
                Text(secondaryValue)
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
            }
        case .gpu:
            if let temp = snapshot.gpuTemperature {
                thermalReadout(temp, compact: false)
            } else {
                Text(secondaryValue)
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
            }
        case .memory:
            pressureReadout(snapshot.memoryPressure)
            Text(secondaryValue)
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
        case .battery:
            Text(secondaryValue)
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            if PowerSampler.hasInternalBattery, let temp = snapshot.batteryTemperature {
                thermalReadout(temp, compact: true)
            }
        default:
            Text(secondaryValue)
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }

    /// Notch keeps the capsule; the popover shows plain text, critical when hot.
    @ViewBuilder
    private func thermalReadout(_ celsius: Double, compact: Bool) -> some View {
        if notchPresentation {
            ThermalPill(celsius: celsius, formatted: formatTemperature(celsius), compact: compact)
        } else {
            Text(formatTemperature(celsius))
                .font(DS.Font.hudLabel)
                .monospacedDigit()
                .foregroundStyle(celsius >= 78 ? PanelAccent.critical : hudAccent)
                .lineLimit(1)
        }
    }

    /// Popover: pressure only appears when it is not normal.
    @ViewBuilder
    private func pressureReadout(_ pressure: MemoryPressure) -> some View {
        if notchPresentation {
            PressureIndicator(pressure: pressure)
        } else if pressure == .warning {
            PanelTag("\(l10n.s.memoryPressure) \(l10n.s.pressureWarning)", color: PanelAccent.critical)
        } else if pressure == .critical {
            PanelTag("\(l10n.s.memoryPressure) \(l10n.s.pressureCritical)", color: PanelAccent.critical)
        }
    }

    @ViewBuilder
    private var graph: some View {
        switch kind {
        case .cpu:
            historyGraph(monitor.snapshot.cpuHistory, color: summaryColor)
        case .gpu:
            historyGraph(monitor.snapshot.gpuHistory, color: summaryColor)
        case .memory:
            historyGraph(MonitorMemoryMetric.current.history(in: monitor.snapshot),
                         color: summaryColor)
        case .network:
            networkGraph
        case .disk:
            diskGraph
        case .battery:
            if PowerSampler.hasInternalBattery {
                historyGraph(monitor.snapshot.batteryHistory, color: summaryColor)
            }
        case .power:
            let peak = MetricFormat.graphCeiling(monitor.snapshot.systemPowerHistory.max() ?? 0, unitStep: 1000)
            historyGraph(monitor.snapshot.systemPowerHistory, color: summaryColor, maxValue: peak,
                         ceilingLabel: MetricFormat.watts(peak),
                         formatValue: { MetricFormat.watts($0) })
        case .fan, .connectedDevices:
            EmptyView()
        }
    }

    @ViewBuilder
    private func historyGraph(_ values: [Double], color: Color, maxValue: Double = 1,
                              ceilingLabel: String = MetricFormat.percent(1),
                              formatValue: @escaping (Double) -> String = { MetricFormat.percent($0) }) -> some View {
        if values.count >= 2 {
            Sparkline(values: values,
                      color: color,
                      maxValue: maxValue,
                      showsZeroBaseline: true,
                      formatValue: formatValue)
                .frame(height: 38)
                .graphCeilingLabel(ceilingLabel)
        }
    }

    /// The quieter of two traces sharing one popover graph.
    private var secondTraceColor: Color {
        hudAccent.opacity(colorScheme == .light ? 0.7 : 0.55)
    }

    @ViewBuilder
    private var networkGraph: some View {
        let down = monitor.snapshot.netDownHistory
        let up = monitor.snapshot.netUpHistory
        if down.count >= 2 || up.count >= 2 {
            let inBits = speedUnit == .bits
            let peak = MetricFormat.networkGraphCeiling(max(down.max() ?? 0, up.max() ?? 0, 1),
                                                        inBits: inBits)
            ZStack {
                Sparkline(values: down,
                          color: notchPresentation ? PanelPalette.compute(for: colorScheme) : hudAccent,
                          maxValue: peak,
                          showsZeroBaseline: true,
                          formatValue: { MetricFormat.networkRate($0, inBits: inBits) })
                Sparkline(values: up,
                          color: notchPresentation ? PanelPalette.memory(for: colorScheme) : secondTraceColor,
                          maxValue: peak,
                          fillOpacity: 0.08)
            }
            .frame(height: 38)
            .graphCeilingLabel(MetricFormat.networkRate(peak, inBits: inBits))
        }
    }

    @ViewBuilder
    private var diskGraph: some View {
        let read = monitor.snapshot.diskReadHistory
        let write = monitor.snapshot.diskWriteHistory
        if read.count >= 2 || write.count >= 2 {
            let peak = MetricFormat.graphCeiling(max(read.max() ?? 0, write.max() ?? 0, 1), unitStep: 1024)
            ZStack {
                Sparkline(values: read,
                          color: summaryColor,
                          maxValue: peak,
                          showsZeroBaseline: true,
                          formatValue: { MetricFormat.bytesPerSec($0) })
                Sparkline(values: write,
                          color: notchPresentation ? PanelPalette.powerHealth(for: colorScheme) : secondTraceColor,
                          maxValue: peak,
                          fillOpacity: 0.08)
            }
            .frame(height: 38)
            .graphCeilingLabel(MetricFormat.bytesPerSec(peak))
        }
    }

    private var detailCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            ForEach(detailGroups) { group in
                switch group {
                case .tiles(_, let rows):
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: DS.Space.small),
                            GridItem(.flexible(), spacing: DS.Space.small),
                        ],
                        spacing: DS.Space.small
                    ) {
                        ForEach(rows) { row in
                            detailTile(row)
                        }
                    }
                case .fullWidth(let row):
                    detailRow(row)
                }
            }
        }
        .panelCard()
    }

    private var detailGroups: [MetricDetailGroup] {
        var groups: [MetricDetailGroup] = []
        var pendingTiles: [MetricDetailRow] = []

        func flushTiles() {
            guard !pendingTiles.isEmpty else { return }
            let id = pendingTiles.map(\.id).joined(separator: "|")
            groups.append(.tiles(id: id, rows: pendingTiles))
            pendingTiles.removeAll()
        }

        for item in detailRows {
            if item.isFullWidth {
                flushTiles()
                groups.append(.fullWidth(item))
            } else {
                pendingTiles.append(item)
            }
        }
        flushTiles()
        return groups
    }

    private var speedTestCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            HStack(spacing: DS.Space.rowTitleGap) {
                if speed.isRunning {
                    ProgressView().controlSize(.small)
                    Text(l10n.s.speedTestTesting)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                } else {
                    Button {
                        speed.start()
                    } label: {
                        Label(speed.downloadMbps == nil ? l10n.s.speedTestRun : l10n.s.speedTestAgain,
                              systemImage: "gauge.with.dots.needle.67percent")
                            .font(DS.Font.panelFloor)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                Spacer()
                if let down = speed.downloadMbps, let up = speed.uploadMbps {
                    Text("↓\(mbps(down)) ↑\(mbps(up)) Mbps")
                        .font(DS.Font.panelFloorEmphasis)
                        .monospacedDigit()
                }
            }
            if case .failed = speed.phase {
                Text(l10n.s.speedTestFailed)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(notchPresentation ? PanelMetricColor.orange(for: colorScheme) : PanelAccent.critical)
            } else if let latency = speed.latencyMs {
                Text("\(l10n.s.speedTestLatency): \(Int(latency.rounded())) ms")
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.panelTertiary)
            }
        }
        .panelCard()
    }

    private var processCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.rowTitleGap) {
            HStack(spacing: DS.Space.xSmall) {
                Text(processTitle)
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.panelTertiary)
                Spacer(minLength: 0)
                ActivityMonitorButton()
            }
            if processRows.isEmpty {
                Text(processRowsLoading ? l10n.s.breakdownMeasuring : emptyProcessText)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.panelTertiary)
            } else {
                ForEach(processRows) { row in
                    ProcessUsageRow(row: row, value: processValue(row))
                }
            }
        }
        .panelCard()
    }

    private var detailRows: [MetricDetailRow] {
        let snapshot = monitor.snapshot
        switch kind {
        case .cpu:
            return [
                row(l10n.s.usageSection, snapshot.cpuUsage.map(MetricFormat.percent) ?? l10n.s.networkMeasuring),
                row(l10n.s.temperatures, snapshot.cpuTemperature.map(formatTemperature) ?? l10n.s.monitorUnavailable),
                row(l10n.s.systemUptime, SystemSection.uptimeString()),
            ]
        case .gpu:
            return [
                row(l10n.s.usageSection, snapshot.gpuUsage.map(MetricFormat.percent) ?? l10n.s.networkMeasuring),
                row(l10n.s.temperatures, snapshot.gpuTemperature.map(formatTemperature) ?? l10n.s.monitorUnavailable),
            ]
        case .memory:
            let metric = MonitorMemoryMetric.current
            let memoryValue = metric.value(in: snapshot)
            let used = memoryValue.map(formatMemory) ?? l10n.s.networkMeasuring
            let total = snapshot.memoryTotal.map(formatMemory) ?? "-"
            var rows = [
                row(metric.title(in: l10n.s), "\(used) / \(total)"),
                row(l10n.s.memoryPressure, pressureText(snapshot.memoryPressure), showsPressure: true),
            ]
            if let compressed = snapshot.memoryCompressed {
                rows.append(row(l10n.s.memoryCompressed, formatMemory(compressed)))
            }
            if let cached = snapshot.memoryCached {
                rows.append(row(l10n.s.memoryCachedFiles, formatMemory(cached)))
            }
            if let swapUsed = snapshot.memorySwapUsed {
                rows.append(row(l10n.s.memorySwapUsed, formatMemory(swapUsed)))
            }
            return rows
        case .network:
            return [
                row(l10n.s.networkDownload,
                    snapshot.netDownBytesPerSec.map { MetricFormat.networkRate($0) } ?? l10n.s.networkMeasuring),
                row(l10n.s.networkUpload,
                    snapshot.netUpBytesPerSec.map { MetricFormat.networkRate($0) } ?? l10n.s.networkMeasuring),
                row(l10n.s.networkThisSession, sessionNetworkText(snapshot), isFullWidth: true),
            ]
        case .disk:
            guard let disk = primaryDisk(from: snapshot.disk) else {
                return [row(l10n.s.diskSection, l10n.s.diskNoDisks, isFullWidth: true)]
            }
            let activity = diskActivity(from: snapshot.disk)
            var rows: [MetricDetailRow] = [
                row(disk.name, "\(MetricFormat.percent(disk.usedFraction)) \(l10n.s.diskUsed)"),
                row(l10n.s.diskAvailable, MetricFormat.diskBytes(disk.freeBytes)),
            ]
            if let purgeable = disk.purgeableBytes, purgeable >= 500_000_000 {
                rows.append(row(l10n.s.diskPurgeable, MetricFormat.diskBytes(purgeable)))
            }
            rows.append(contentsOf: [
                row(l10n.s.diskRead, activity.map { MetricFormat.bytesPerSec($0.read) } ?? l10n.s.networkMeasuring),
                row(l10n.s.diskWrite, activity.map { MetricFormat.bytesPerSec($0.write) } ?? l10n.s.networkMeasuring),
            ])
            return rows
        case .battery:
            let power = snapshot.power
            var rows: [MetricDetailRow] = []
            if PowerSampler.hasInternalBattery {
                rows.append(contentsOf: [
                    row(l10n.s.batteryCharge, power?.chargePercent.map { "\($0)%" } ?? l10n.s.networkMeasuring),
                    row(l10n.s.powerBattery, batteryFlowText(power)),
                    row(l10n.s.temperatures, snapshot.batteryTemperature.map(formatTemperature) ?? l10n.s.monitorUnavailable),
                    row(l10n.s.powerHealth, power?.healthPercent.map { "\(Int($0.rounded()))%" } ?? "-"),
                    row(l10n.s.powerCycles, power?.cycleCount.map(String.init) ?? "-"),
                ])
            }
            if snapshot.peripheralBatteries.isEmpty {
                rows.append(row(l10n.s.monitorShowPeripheralBattery,
                                l10n.s.peripheralBatteryNoDevices,
                                wrapsValue: true,
                                isFullWidth: true))
            } else {
                for device in PeripheralBatterySupport.sorted(snapshot.peripheralBatteries).prefix(5) {
                    rows.append(row(device.name, "\(device.percent)%", isFullWidth: true))
                }
            }
            return rows
        case .power:
            let power = snapshot.power
            var rows = [
                row(l10n.s.powerSystem, power?.systemWatts.map(MetricFormat.watts) ?? l10n.s.networkMeasuring),
                row(l10n.s.powerAdapter, adapterText(power)),
            ]
            if PowerSampler.hasInternalBattery {
                rows.append(row(l10n.s.powerBattery, batteryFlowText(power)))
                if let power, power.hasBattery,
                   !power.externalConnected, !power.isCharging {
                    let strings = FeatureStrings.batteryTime(l10n.language)
                    rows.append(row(strings.title,
                                    power.timeRemainingSeconds.flatMap(BatteryTimeSupport.formatted)
                                        ?? strings.calculating))
                }
            }
            return rows
        case .fan:
            let strings = FeatureStrings.fanControl(l10n.language)
            guard !snapshot.fanSpeeds.isEmpty else {
                return [row(strings.menuBarTitle, l10n.s.monitorUnavailable, isFullWidth: true)]
            }
            return snapshot.fanSpeeds.enumerated().map { index, rpm in
                row(String(format: strings.fanNameFormat, index + 1),
                    String(format: strings.rpmFormat, Int(rpm.rounded())))
            }
        case .connectedDevices:
            let strings = FeatureStrings.connectedDevices(l10n.language)
            guard !snapshot.connectedDevices.isEmpty else {
                return [row(strings.noDevices, "", isFullWidth: true)]
            }
            return snapshot.connectedDevices.map { device in
                row(id: device.id,
                    device.name.isEmpty ? strings.unnamedDevice : device.name,
                    device.vendorName ?? "",
                    symbolName: "cable.connector",
                    isFullWidth: true)
            }
        }
    }

    private var primaryValue: String {
        let snapshot = monitor.snapshot
        switch kind {
        case .cpu:
            return snapshot.cpuUsage.map(MetricFormat.percent) ?? "-"
        case .gpu:
            return snapshot.gpuUsage.map(MetricFormat.percent) ?? "-"
        case .memory:
            let memoryValue = MonitorMemoryMetric.current.value(in: snapshot)
            guard let used = memoryValue, let total = snapshot.memoryTotal, total > 0 else { return "-" }
            return MetricFormat.percent(Double(used) / Double(total))
        case .network:
            return snapshot.netDownBytesPerSec.map { MetricFormat.networkRateCompact($0) } ?? "-"
        case .disk:
            return primaryDisk(from: snapshot.disk).map { MetricFormat.percent($0.usedFraction) } ?? "-"
        case .battery:
            if PowerSampler.hasInternalBattery {
                return snapshot.power?.chargePercent.map { "\($0)%" } ?? "-"
            }
            return PeripheralBatterySupport.sorted(snapshot.peripheralBatteries).first
                .map { "\($0.percent)%" } ?? "-"
        case .power:
            return snapshot.power?.systemWatts.map(MetricFormat.wattsCompact) ?? "-"
        case .fan:
            let strings = FeatureStrings.fanControl(l10n.language)
            guard let rpm = snapshot.fanSpeeds.first else { return "-" }
            return String(format: strings.rpmFormat, Int(rpm.rounded()))
        case .connectedDevices:
            return "\(snapshot.connectedDevices.count)"
        }
    }

    private var secondaryValue: String {
        let snapshot = monitor.snapshot
        switch kind {
        case .cpu:
            return snapshot.cpuTemperature.map(formatTemperature) ?? l10n.s.temperatures
        case .gpu:
            return snapshot.gpuTemperature.map(formatTemperature) ?? l10n.s.temperatures
        case .memory:
            let memoryValue = MonitorMemoryMetric.current.value(in: snapshot)
            guard let used = memoryValue, let total = snapshot.memoryTotal else { return l10n.s.memoryPressure }
            return "\(formatMemory(used)) / \(formatMemory(total))"
        case .network:
            return "\(l10n.s.networkUpload) \(snapshot.netUpBytesPerSec.map { MetricFormat.networkRateCompact($0) } ?? "-")"
        case .disk:
            guard let disk = primaryDisk(from: snapshot.disk) else { return l10n.s.diskNoDisks }
            return "\(MetricFormat.diskBytes(disk.freeBytes)) \(l10n.s.diskAvailable)"
        case .battery:
            if PowerSampler.hasInternalBattery {
                return powerStateText(BatteryPowerSupport.state(
                    isCharging: snapshot.power?.isCharging ?? false,
                    externalConnected: snapshot.power?.externalConnected ?? false,
                    hasBattery: true))
            }
            return PeripheralBatterySupport.sorted(snapshot.peripheralBatteries).first?.name
                ?? l10n.s.peripheralBatteryNoDevices
        case .power:
            return powerSubtitle(snapshot.power)
        case .fan:
            let strings = FeatureStrings.fanControl(l10n.language)
            return snapshot.fanSpeeds.isEmpty
                ? strings.menuBarTitle
                : String(format: strings.fanNameFormat, 1)
        case .connectedDevices:
            let count = snapshot.connectedDevices.count
            let strings = FeatureStrings.connectedDevices(l10n.language)
            return strings.formattedCount(count)
        }
    }

    private var summaryColor: Color {
        if !notchPresentation { return hudAccent }
        switch kind {
        case .cpu, .network:
            return PanelPalette.compute(for: colorScheme)
        case .gpu:
            return PanelPalette.gpu(for: colorScheme)
        case .memory:
            return PanelPalette.memory(for: colorScheme)
        case .disk:
            return PanelPalette.awakeActive(for: colorScheme)
        case .battery:
            return PanelPalette.powerBattery(for: colorScheme)
        case .power:
            return PanelPalette.powerSystem(for: colorScheme)
        case .fan, .connectedDevices:
            return PanelPalette.fan(for: colorScheme)
        }
    }

    private var emptyProcessText: String {
        switch kind {
        case .power: return l10n.s.energyAppsIdle
        case .network: return l10n.s.networkAppsIdle
        default: return l10n.s.breakdownMeasuring
        }
    }

    private var processTitle: String {
        switch kind {
        case .power: return l10n.s.energyAppsTitle
        case .network: return l10n.s.networkApps
        default: return l10n.s.usageSection
        }
    }

    private func detailTile(_ row: MetricDetailRow) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.micro) {
            Text(row.title)
                .font(DS.Font.panelFloor)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(row.value)
                .font(DS.Font.metricCompact)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.Space.small)
        .padding(.vertical, DS.Space.xSmall)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .fill(PanelSurface.tileFill(for: colorScheme))
        )
        .overlay {
            if notchPresentation {
                RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                    .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7)
            }
        }
    }

    @ViewBuilder
    private func detailRow(_ row: MetricDetailRow) -> some View {
        if row.wrapsValue {
            VStack(alignment: .leading, spacing: DS.Space.rowTextStack) {
                Text(row.title)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
                Text(row.value)
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            HStack(spacing: DS.Space.rowTitleGap) {
                if let symbolName = row.symbolName {
                    Image(systemName: symbolName)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(summaryColor)
                        .frame(width: 14)
                }
                Text(row.title)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if row.showsPressure, case .memory = kind {
                    PressureIndicator(pressure: monitor.snapshot.memoryPressure)
                } else {
                    Text(row.value)
                        .font(DS.Font.panelFloorEmphasis)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
    }

    private func row(id: String? = nil,
                     _ title: String,
                     _ value: String,
                     showsPressure: Bool = false,
                     wrapsValue: Bool = false,
                     symbolName: String? = nil,
                     isFullWidth: Bool = false) -> MetricDetailRow {
        MetricDetailRow(id: id ?? title,
                        title: title,
                        value: value,
                        showsPressure: showsPressure,
                        wrapsValue: wrapsValue,
                        symbolName: symbolName,
                        isFullWidth: isFullWidth || showsPressure || wrapsValue || symbolName != nil)
    }

    private func refreshProcessRows(force: Bool, delay: TimeInterval = 0) {
        guard let processKind = kind.processKind else { return }
        if force {
            if let cached = ProcessUsageService.shared.cachedTop(processKind, limit: processLimit) {
                processRows = cached
                processRowsLoading = false
            } else {
                processRows = []
                processRowsLoading = true
            }
        }
        guard force || Date().timeIntervalSince(lastProcessRefresh) >= processKind.processRefreshInterval(
            configuredMonitorInterval: monitorInterval
        ) * 0.8
        else { return }

        refreshSerial &+= 1
        let serial = refreshSerial
        let sampleInterval = percentageSampleInterval
        let cpuPercentage = monitor.snapshot.cpuUsage.map { $0 * 100 }
        let gpuPercentage = monitor.snapshot.gpuUsage.map { $0 * 100 }
        let run = {
            guard self.refreshSerial == serial,
                  self.kind.processKind == processKind else { return }
            self.lastProcessRefresh = Date()
            self.processRowsLoading = self.processRows.isEmpty
            DispatchQueue.global(qos: .utility).async {
                let rows = ProcessUsageService.shared.top(processKind,
                                                          limit: processLimit,
                                                          sampleInterval: sampleInterval,
                                                          cpuPercentage: cpuPercentage,
                                                          gpuPercentage: gpuPercentage)
                let isWarmingUp = processKind == .network && ProcessUsageService.shared.networkMonitoringIsWarmingUp
                DispatchQueue.main.async {
                    guard self.refreshSerial == serial,
                          self.kind.processKind == processKind else { return }
                    self.processRowsLoading = rows.isEmpty && isWarmingUp
                    if !rows.isEmpty || self.processRows.isEmpty {
                        self.processRows = rows
                    }
                    if rows.isEmpty && isWarmingUp {
                        self.refreshProcessRows(force: true, delay: 1.0)
                    }
                }
            }
        }
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: run)
        } else {
            run()
        }
    }

    private var percentageSampleInterval: TimeInterval {
        TimeInterval(Defaults.sanitizedMonitorInterval(monitorInterval))
    }

    private func startNetworkMonitoringIfNeeded() {
        guard !networkMonitoringActive else { return }
        networkMonitoringActive = true
        ProcessUsageService.shared.startNetworkMonitoring()
    }

    private func stopNetworkMonitoringIfNeeded() {
        guard networkMonitoringActive else { return }
        networkMonitoringActive = false
        ProcessUsageService.shared.stopNetworkMonitoring()
    }

    private func processValue(_ row: ProcessUsage) -> String {
        switch kind {
        case .memory:
            return formatMemory(UInt64(row.value))
        case .network:
            let down = row.networkDownBytesPerSec ?? 0
            let up = row.networkUpBytesPerSec ?? 0
            return "↓\(MetricFormat.networkRateCompact(down)) ↑\(MetricFormat.networkRateCompact(up))"
        default:
            return String(format: "%.1f%%", locale: MetricFormat.locale, row.value)
        }
    }

    private func primaryDisk(from reading: DiskReading?) -> DiskDeviceReading? {
        guard let devices = reading?.devices, !devices.isEmpty else { return nil }
        return devices.first(where: { $0.isInternal }) ?? devices.first
    }

    private func diskActivity(from reading: DiskReading?) -> (read: Double, write: Double)? {
        let devices = reading?.uniqueIODevices ?? []
        guard !devices.isEmpty else { return nil }
        let readValues = devices.compactMap(\.readBytesPerSec)
        let writeValues = devices.compactMap(\.writeBytesPerSec)
        guard !readValues.isEmpty || !writeValues.isEmpty else { return nil }
        return (readValues.reduce(0, +), writeValues.reduce(0, +))
    }

    private func formatTemperature(_ celsius: Double) -> String {
        MetricFormat.temperature(celsius, unit: displayTemperatureUnit)
    }

    private var displayTemperatureUnit: TemperatureUnit {
        TemperatureUnit(rawValue: temperatureUnit) ?? .celsius
    }

    private func formatMemory(_ bytes: UInt64) -> String {
        Self.memoryFormatter.string(fromByteCount: Int64(bytes))
    }

    private func pressureText(_ pressure: MemoryPressure) -> String {
        switch pressure {
        case .normal: return l10n.s.pressureNormal
        case .warning: return l10n.s.pressureWarning
        case .critical: return l10n.s.pressureCritical
        case .unknown: return "-"
        }
    }

    private func sessionNetworkText(_ snapshot: SystemSnapshot) -> String {
        guard let down = snapshot.netTotalDown, let up = snapshot.netTotalUp else { return "-" }
        return "↓\(MetricFormat.bytes(down))  ↑\(MetricFormat.bytes(up))"
    }

    private func adapterText(_ power: PowerReading?) -> String {
        guard let power else { return "-" }
        if power.externalConnected, let adapter = power.adapterWatts {
            return MetricFormat.watts(adapter)
        }
        if power.externalConnected { return l10n.s.powerPluggedIn }
        return "-"
    }

    private func batteryFlowText(_ power: PowerReading?) -> String {
        guard let flow = power?.batteryWatts else { return "-" }
        let label = flow >= 0 ? l10n.s.powerCharging : l10n.s.powerOnBattery
        return "\(MetricFormat.watts(abs(flow))) · \(label)"
    }

    private func powerSubtitle(_ power: PowerReading?) -> String {
        guard let power else { return l10n.s.powerUnavailable }
        if power.externalConnected { return l10n.s.powerPluggedIn }
        if power.hasBattery { return l10n.s.powerOnBattery }
        return l10n.s.powerUnavailable
    }

    private func powerStateText(_ state: BatteryPowerSupport.State) -> String {
        switch state {
        case .charging: return l10n.s.powerCharging
        case .externalPower: return l10n.s.powerPluggedIn
        case .onBattery: return l10n.s.powerOnBattery
        case .unavailable: return l10n.s.powerUnavailable
        }
    }

    private func mbps(_ value: Double) -> String {
        value >= 100 ? String(format: "%.0f", locale: MetricFormat.locale, value)
                     : String(format: "%.1f", locale: MetricFormat.locale, value)
    }

    private static let memoryFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        return formatter
    }()
}

private struct MetricDetailRow: Identifiable {
    let id: String
    let title: String
    let value: String
    var showsPressure = false
    var wrapsValue = false
    var symbolName: String?
    var isFullWidth = false
}

private enum MetricDetailGroup: Identifiable {
    case tiles(id: String, rows: [MetricDetailRow])
    case fullWidth(MetricDetailRow)

    var id: String {
        switch self {
        case .tiles(let id, _): return id
        case .fullWidth(let row): return "full:\(row.id)"
        }
    }
}
