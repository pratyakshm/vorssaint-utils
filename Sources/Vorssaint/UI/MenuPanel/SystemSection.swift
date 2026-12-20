// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Which per-app breakdown is expanded in the System section.
enum BreakdownKind {
    case cpu, gpu, memory, energy, network

    func processRefreshInterval(configuredMonitorInterval: Int) -> TimeInterval {
        switch self {
        case .cpu, .gpu, .energy:
            return TimeInterval(Defaults.sanitizedMonitorInterval(configuredMonitorInterval))
        case .memory, .network:
            return 4
        }
    }
}

/// The "System" section of the panel: component temperatures, hardware usage
/// and memory pressure, only the readings that matter, presented cleanly.
/// Tapping CPU, GPU or Memory expands the top consumers of that resource;
/// CPU also shows the load of each core.
struct SystemSection: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var monitor = SystemMonitor.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelAccent) private var hudAccent
    var collapsible = true
    let showConnectedDevices: () -> Void
    @State private var expanded: BreakdownKind?
    @State private var alertsExpanded = false
    @State private var cpuAppsExpanded = true
    @State private var breakdownRows: [ProcessUsage] = []
    @State private var breakdownIsLoading = false
    @State private var lastBreakdownRefresh = Date.distantPast
    private let breakdownLimit = 15
    @AppStorage(DefaultsKey.monitorInterval) private var monitorInterval = 2
    @AppStorage(DefaultsKey.monitorGraphCPU) private var graphCPU = true
    @AppStorage(DefaultsKey.monitorGraphGPU) private var graphGPU = true
    @AppStorage(DefaultsKey.monitorGraphMemory) private var graphMemory = true
    @AppStorage(DefaultsKey.temperatureUnit) private var temperatureUnit = TemperatureUnit.celsius.rawValue
    @AppStorage(DefaultsKey.monitorSysTemps) private var sysTemps = true
    @AppStorage(DefaultsKey.monitorSysCPU) private var sysCPU = true
    @AppStorage(DefaultsKey.monitorSysCPUCores) private var sysCPUCores = true
    @AppStorage(DefaultsKey.monitorSysGPU) private var sysGPU = true
    @AppStorage(DefaultsKey.monitorSysMemory) private var sysMemory = true
    @AppStorage(DefaultsKey.monitorSysAlerts) private var sysAlerts = true
    @AppStorage(DefaultsKey.monitorSysUptime) private var sysUptime = true
    @AppStorage(DefaultsKey.monitorSysConnectedDevices) private var sysConnectedDevices = true
    @AppStorage(DefaultsKey.panelSystemOrder) private var systemOrderRaw = ""
    @State private var draggingBlock: Block?
    @State private var hoveredHero: BreakdownKind?
    @State private var connectedDevicesHovered = false

    var body: some View {
        PanelSection(.system, title: l10n.s.systemSection, collapsible: collapsible,
                     supportsEditing: true,
                     resetAction: resetPanelDefaults) { editing in
            VStack(alignment: .leading, spacing: DS.Space.cardStack) {
                let currentBlocks = blocks(editing: editing)
                ForEach(Array(currentBlocks.enumerated()), id: \.element) { index, block in
                    if index > 0 { Divider() }
                    PanelReorderableItem(item: block,
                                         isEnabled: editing,
                                         order: blockOrderBinding,
                                         dragging: $draggingBlock) {
                        HStack(alignment: .top, spacing: DS.Space.rowTitleGap) {
                            if editing {
                                PanelDragHandle()
                            }
                            blockContent(block, editing: editing)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                if !editing, notchPresentation, showsBottomUtilityStrip {
                    if !currentBlocks.isEmpty { Divider() }
                    bottomUtilityStrip
                }
                if !editing, !notchPresentation {
                    hudUtilityStrip
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0), value: expanded)
            .panelCard()
        }
        .onReceive(monitor.$snapshot) { _ in
            guard let kind = expanded,
                  Date().timeIntervalSince(lastBreakdownRefresh) >= kind.processRefreshInterval(
                      configuredMonitorInterval: monitorInterval
                  ) * 0.8
            else { return }
            refreshBreakdown()
        }
        .onDisappear {
            expanded = nil
            breakdownRows = []
            breakdownIsLoading = false
        }
    }

    /// Card subsections, in order, filtered by the per-item toggles (and whether a
    /// battery exists). Drives divider interleaving so only rendered blocks get one.
    private enum Block: String, PanelOrderItem { case temps, usage, memory, alerts, uptime, connectedDevices }

    // Hub availability per metric family: an unavailable metric leaves the
    // card entirely, including the edit-mode hidden rows.
    private var cpuAvailable: Bool { AppFeature.monitorCPU.isAvailable }
    private var gpuAvailable: Bool { AppFeature.monitorGPU.isAvailable }
    private var memoryAvailable: Bool { AppFeature.monitorMemory.isAvailable }

    private var usageVisible: Bool {
        (sysCPU && cpuAvailable) || (sysGPU && gpuAvailable)
    }

    private var showsBottomUtilityStrip: Bool {
        sysUptime || (sysConnectedDevices && AppFeature.connectedDevices.isAvailable) || usageVisible || sysMemory
    }

    private var visibleBlocks: [Block] {
        orderedBlocks.filter { isBlockAvailable($0) && isVisible($0) }
    }

    private func blocks(editing: Bool) -> [Block] {
        editing ? orderedBlocks.filter(isBlockAvailable) : visibleBlocks
    }

    private func isBlockAvailable(_ block: Block) -> Bool {
        switch block {
        case .temps, .usage: return cpuAvailable || gpuAvailable
        case .memory: return memoryAvailable
        case .connectedDevices: return AppFeature.connectedDevices.isAvailable
        case .alerts, .uptime: return true
        }
    }

    private var orderedBlocks: [Block] {
        _ = systemOrderRaw
        // Alert rules are configured in Settings. Keeping them out of the panel
        // avoids presenting the same controls twice.
        return PanelLayout.itemOrder(Block.self, key: DefaultsKey.panelSystemOrder).filter { $0 != .alerts }
    }

    private var blockOrderBinding: Binding<[Block]> {
        Binding {
            orderedBlocks
        } set: { newValue in
            PanelLayout.setItemOrder(newValue, key: DefaultsKey.panelSystemOrder)
        }
    }

    /// Popover: the big-number row, meta grid and memory share one block, so the
    /// memory, uptime and connected-devices blocks never render on their own.
    private var hudVisible: Bool { usageVisible || (sysMemory && memoryAvailable) }

    private func isVisible(_ block: Block) -> Bool {
        if !notchPresentation {
            switch block {
            case .usage: return hudVisible
            case .temps: return (sysTemps || sysUptime) && !hudVisible
            case .memory, .alerts, .uptime, .connectedDevices: return false
            }
        }
        switch block {
        case .temps: return sysTemps && !usageVisible
        case .usage: return usageVisible
        case .memory: return sysMemory
        case .alerts: return sysAlerts
        case .uptime, .connectedDevices: return false
        }
    }

    private func resetPanelDefaults() {
        PanelLayout.resetItemOrder(key: DefaultsKey.panelSystemOrder)
        systemOrderRaw = ""
        sysTemps = true
        sysCPU = true
        sysCPUCores = true
        sysGPU = true
        sysMemory = true
        sysAlerts = true
        sysUptime = true
        sysConnectedDevices = true
    }

    @ViewBuilder
    private func blockContent(_ block: Block, editing: Bool) -> some View {
        switch block {
        case .temps:
            if notchPresentation { temperatureGrid(editing: editing) }
            else if editing { hudTemperatureEditRow }
            else { hudMetaGrid }
        case .usage:
            if notchPresentation || editing { usageRows(editing: editing) } else { hudBlock }
        case .memory:
            if notchPresentation { memoryRows(editing: editing) } else { hudMemoryEditRow }
        case .alerts: alertRows(editing: editing)
        case .uptime: uptimeRow(editing: editing)
        case .connectedDevices: connectedDevicesRow(editing: editing)
        }
    }

    // MARK: Bottom utility strip

    private var bottomUtilityStrip: some View {
        HStack(spacing: DS.Space.small) {
            if sysUptime {
                let uptime = Self.uptimeString()
                HStack(spacing: DS.Space.xxSmall) {
                    Image(systemName: "clock")
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                    Text(uptime)
                        .font(DS.Font.panelFloorEmphasis)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .help("\(l10n.s.systemUptime) \(uptime)")
            }
            Spacer(minLength: DS.Space.small)
            if sysConnectedDevices, AppFeature.connectedDevices.isAvailable {
                let strings = FeatureStrings.connectedDevices(l10n.language)
                let count = monitor.snapshot.connectedDevices.count
                Button {
                    PanelHaptics.tap()
                    showConnectedDevices()
                } label: {
                    HStack(spacing: DS.Space.xxSmall) {
                        Image(systemName: "cable.connector")
                            .font(DS.Font.panelFloor)
                            .foregroundStyle(PanelPalette.fan(for: colorScheme))
                        Text("\(count)")
                            .font(DS.Font.panelFloorEmphasis)
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.right")
                            .font(DS.Font.panelFloor)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, DS.Space.small)
                    .padding(.vertical, DS.Space.xxSmall)
                    .background(
                        Capsule()
                            .fill(connectedDevicesHovered
                                  ? PanelSurface.rowHoverFill(for: colorScheme)
                                  : PanelSurface.tileFill(for: colorScheme))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(TactilePressStyle())
                .onHover { connectedDevicesHovered = $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: connectedDevicesHovered)
                .help(strings.title)
                .accessibilityLabel(strings.title)
                .accessibilityValue(strings.formattedCount(count))
            }
            ActivityMonitorButton()
        }
    }

    // MARK: Connected devices

    /// Opens the device list. While editing it is only a row to reorder or
    /// hide, like the usage rows, so a drag cannot open the detail.
    @ViewBuilder
    private func connectedDevicesRow(editing: Bool) -> some View {
        let strings = FeatureStrings.connectedDevices(l10n.language)
        if !sysConnectedDevices {
            PanelHiddenItemRow(title: strings.title, systemImage: "cable.connector",
                               isVisible: $sysConnectedDevices)
        } else if editing {
            connectedDevicesRowContent(title: strings.title, isInteractive: false) {
                PanelInlineHideButton(isVisible: $sysConnectedDevices)
            }
        } else {
            Button(action: showConnectedDevices) {
                connectedDevicesRowContent(title: strings.title, isInteractive: true) {
                    EmptyView()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(strings.title)
            .accessibilityValue(strings.formattedCount(monitor.snapshot.connectedDevices.count))
        }
    }

    private func connectedDevicesRowContent<Trailing: View>(title: String, isInteractive: Bool,
                                                             @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: DS.Space.rowTitleGap) {
            Label(title, systemImage: "cable.connector")
                .font(DS.Font.panelFloorEmphasis)
            Spacer(minLength: 0)
            Text("\(monitor.snapshot.connectedDevices.count)")
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Image(systemName: "chevron.right")
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(.secondary)
                .opacity(isInteractive ? 1 : 0.35)
            trailing()
        }
    }

    // MARK: HUD (popover)

    private var hudBlock: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            HStack(alignment: .top, spacing: DS.Space.small) {
                if sysCPU, cpuAvailable {
                    hudColumn(kind: .cpu,
                              symbol: "cpu",
                              label: l10n.s.cpuLabel,
                              number: hudPercentNumber(monitor.snapshot.cpuUsage),
                              unit: "%",
                              isHigh: (monitor.snapshot.cpuUsage ?? 0) >= 0.9,
                              history: graphCPU ? monitor.snapshot.cpuHistory : [])
                }
                if sysGPU, gpuAvailable {
                    hudColumn(kind: .gpu,
                              symbol: "rectangle.connected.to.line.below",
                              label: l10n.s.gpuLabel,
                              number: hudPercentNumber(monitor.snapshot.gpuUsage),
                              unit: "%",
                              isHigh: (monitor.snapshot.gpuUsage ?? 0) >= 0.9,
                              history: graphGPU ? monitor.snapshot.gpuHistory : [])
                }
                if sysMemory, memoryAvailable {
                    let memory = hudMemoryParts
                    hudColumn(kind: .memory,
                              symbol: "memorychip",
                              label: l10n.s.memorySection,
                              number: memory.number,
                              unit: memory.unit,
                              isHigh: monitor.snapshot.memoryPressure == .critical,
                              history: graphMemory ? MonitorMemoryMetric.current.history(in: monitor.snapshot) : [],
                              historySpan: 0.03,
                              help: memory.help)
                }
            }
            if let pressure = hudPressureText {
                PanelTag(pressure, color: PanelAccent.critical)
            }
            if expanded == .cpu, sysCPU, cpuAvailable {
                cpuDetailDrawer
            } else if expanded == .gpu, sysGPU, gpuAvailable {
                gpuDetailDrawer
            } else if expanded == .memory, sysMemory, memoryAvailable {
                breakdownList(for: .memory)
                    .padding(DS.Space.small)
                    .background(
                        RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                            .fill(PanelSurface.tileFill(for: colorScheme))
                    )
            }
            hudMetaGrid
        }
    }

    /// One big number with a small accent icon above and a live trace below.
    /// The whole column opens the per-app breakdown for `kind`. The number sits
    /// in a fixed-height box, so a shrunken memory figure keeps the traces of
    /// all three columns on one line.
    private func hudColumn(kind: BreakdownKind,
                           symbol: String,
                           label: String,
                           number: String,
                           unit: String,
                           isHigh: Bool,
                           history: [Double],
                           historySpan: Double = 0.08,
                           help: String? = nil) -> some View {
        let isExpanded = expanded == kind
        let tint = isHigh ? PanelAccent.critical : hudAccent
        return Button {
            toggleBreakdown(kind)
        } label: {
            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                Image(systemName: symbol)
                    .font(DS.Font.hudIcon)
                    .foregroundStyle(isExpanded ? hudAccent : hudAccent.opacity(0.7))
                    .frame(height: 12, alignment: .leading)
                    .accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline, spacing: DS.Space.xxSmall) {
                    Text(number)
                        .font(DS.Font.hudHero)
                        .foregroundStyle(isHigh ? PanelAccent.critical : Color.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: number)
                    if !unit.isEmpty {
                        Text(unit)
                            .font(DS.Font.hudLabel)
                            .foregroundStyle(Color.white.opacity(0.45))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40, alignment: .bottomLeading)
                HUDSparkline(values: history, color: tint, minimumSpan: historySpan)
                    .frame(height: 22)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressStyle())
        .help(help ?? label)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(unit == "%" ? "\(number)%" : "\(number) \(unit)")
        .accessibilityAddTraits(.isButton)
    }

    private func hudPercentNumber(_ fraction: Double?) -> String {
        fraction.map { String(format: "%.0f", locale: MetricFormat.locale, $0 * 100) } ?? "-"
    }

    /// Used memory split into a number and its unit ("10.4" and "GB"); the
    /// total goes in the tooltip. Gigabytes keep one decimal from 10 GB up, so
    /// the figure fits its column at full size like the percentages beside it.
    private var hudMemoryParts: (number: String, unit: String, help: String) {
        let snapshot = monitor.snapshot
        guard let used = MonitorMemoryMetric.current.value(in: snapshot) else { return ("-", "", "") }
        let help = snapshot.memoryTotal.map { "\(hudFormatMemory(used)) / \(hudFormatMemory($0))" } ?? ""
        let gigabytes = Double(used) / 1_073_741_824
        if gigabytes >= 1 {
            let format = gigabytes >= 10 ? "%.1f" : "%.2f"
            let unit = hudFormatMemory(used).split(whereSeparator: { $0.isWhitespace }).last.map(String.init) ?? "GB"
            return (String(format: format, locale: MetricFormat.locale, gigabytes), unit, help)
        }
        let parts = hudFormatMemory(used).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard parts.count >= 2, let unit = parts.last else { return (hudFormatMemory(used), "", help) }
        return (parts.dropLast().joined(separator: " "), unit, help)
    }

    /// Pressure is only worth a line when it is not normal.
    private var hudPressureText: String? {
        guard sysMemory, memoryAvailable else { return nil }
        switch monitor.snapshot.memoryPressure {
        case .warning: return "\(l10n.s.memoryPressure) \(l10n.s.pressureWarning)"
        case .critical: return "\(l10n.s.memoryPressure) \(l10n.s.pressureCritical)"
        case .normal, .unknown: return nil
        }
    }

    @ViewBuilder
    private var hudMetaGrid: some View {
        let items = hudMetaItems
        if !items.isEmpty {
            PanelMetaGrid(items: items)
        }
    }

    private var hudMetaItems: [PanelMetaItem] {
        let snapshot = monitor.snapshot
        var items: [PanelMetaItem] = []
        if sysTemps {
            if cpuAvailable {
                items.append(hudTemperatureItem(label: l10n.s.cpuLabel, celsius: snapshot.cpuTemperature))
            }
            if gpuAvailable {
                items.append(hudTemperatureItem(label: l10n.s.gpuLabel, celsius: snapshot.gpuTemperature))
            }
        }
        if sysMemory, memoryAvailable {
            let hud = FeatureStrings.systemHUD(l10n.language)
            items.append(PanelMetaItem(icon: "rectangle.compress.vertical",
                                       label: hud.compressed,
                                       value: snapshot.memoryCompressed.map(hudFormatMemory) ?? "-",
                                       help: l10n.s.memoryCompressed))
            items.append(PanelMetaItem(icon: "internaldrive",
                                       label: hud.cached,
                                       value: snapshot.memoryCached.map(hudFormatMemory) ?? "-",
                                       help: l10n.s.memoryCachedFiles))
            items.append(PanelMetaItem(icon: "arrow.left.arrow.right",
                                       label: hud.swap,
                                       value: snapshot.memorySwapUsed.map(hudFormatMemory) ?? "-",
                                       help: l10n.s.memorySwapUsed))
        }
        if sysUptime {
            items.append(PanelMetaItem(icon: "clock",
                                       label: l10n.s.monitorItemUptime,
                                       value: Self.uptimeString(),
                                       help: "\(l10n.s.systemUptime) \(Self.uptimeString())"))
        }
        return items
    }

    private func hudTemperatureItem(label: String, celsius: Double?) -> PanelMetaItem {
        PanelMetaItem(icon: "thermometer.medium",
                      label: label,
                      value: celsius.map { MetricFormat.temperature($0, unit: displayTemperatureUnit) } ?? "-",
                      valueColor: (celsius ?? 0) >= 78 ? PanelAccent.critical : nil)
    }

    @ViewBuilder
    private var hudTemperatureEditRow: some View {
        if !sysTemps {
            PanelHiddenItemRow(title: l10n.s.temperatures, systemImage: "thermometer.medium",
                               isVisible: $sysTemps)
        } else {
            HStack(spacing: DS.Space.xSmall) {
                subsectionLabel(l10n.s.temperatures)
                Spacer(minLength: 0)
                PanelInlineHideButton(isVisible: $sysTemps)
            }
        }
    }

    @ViewBuilder
    private var hudMemoryEditRow: some View {
        if !sysMemory {
            PanelHiddenItemRow(title: l10n.s.memorySection, systemImage: "memorychip.fill",
                               isVisible: $sysMemory)
        } else {
            HStack(spacing: DS.Space.xSmall) {
                subsectionLabel(l10n.s.memorySection)
                Spacer(minLength: 0)
                PanelInlineHideButton(isVisible: $sysMemory)
            }
        }
    }

    /// Connected devices (plain accent icon and count) and the Activity
    /// Monitor shortcut, trailing.
    private var hudUtilityStrip: some View {
        HStack(spacing: DS.Space.small) {
            if sysConnectedDevices, AppFeature.connectedDevices.isAvailable {
                let strings = FeatureStrings.connectedDevices(l10n.language)
                let count = monitor.snapshot.connectedDevices.count
                Button {
                    PanelHaptics.tap()
                    showConnectedDevices()
                } label: {
                    HStack(spacing: DS.Space.xxSmall) {
                        Image(systemName: "cable.connector")
                            .font(DS.Font.hudIcon)
                            .foregroundStyle(hudAccent)
                        Text("\(count)")
                            .font(DS.Font.hudLabel)
                            .monospacedDigit()
                            .foregroundStyle(Color.white)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressStyle())
                .help(strings.title)
                .accessibilityLabel(strings.title)
                .accessibilityValue(strings.formattedCount(count))
            }
            Spacer(minLength: 0)
            ActivityMonitorButton()
        }
    }

    // MARK: Per-app breakdown

    private func toggleBreakdown(_ kind: BreakdownKind) {
        PanelHaptics.tap()
        if expanded == kind {
            expanded = nil
            breakdownRows = []
            breakdownIsLoading = false
        } else {
            expanded = kind
            breakdownRows = ProcessUsageService.shared.cachedTop(kind, limit: breakdownLimit) ?? []
            refreshBreakdown()
        }
    }

    /// Opening the folded CPU apps list starts from the same recent reading
    /// expanding a row does, not from rows kept while it was folded.
    private func toggleCPUApps() {
        cpuAppsExpanded.toggle()
        if cpuAppsExpanded {
            breakdownRows = ProcessUsageService.shared.cachedTop(.cpu, limit: breakdownLimit) ?? []
        }
        refreshBreakdown()
    }

    private func refreshBreakdown() {
        guard let kind = expanded, kind != .cpu || !sysCPUCores || cpuAppsExpanded else { return }
        lastBreakdownRefresh = Date()
        breakdownIsLoading = breakdownRows.isEmpty
        let sampleInterval = percentageSampleInterval
        let cpuPercentage = monitor.snapshot.cpuUsage.map { $0 * 100 }
        let gpuPercentage = monitor.snapshot.gpuUsage.map { $0 * 100 }
        DispatchQueue.global(qos: .utility).async {
            let rows = ProcessUsageService.shared.top(kind,
                                                      limit: breakdownLimit,
                                                      sampleInterval: sampleInterval,
                                                      cpuPercentage: cpuPercentage,
                                                      gpuPercentage: gpuPercentage)
            DispatchQueue.main.async {
                guard expanded == kind else { return }
                breakdownIsLoading = false
                if !rows.isEmpty || breakdownRows.isEmpty {
                    breakdownRows = rows
                }
            }
        }
    }

    private var percentageSampleInterval: TimeInterval {
        TimeInterval(Defaults.sanitizedMonitorInterval(monitorInterval))
    }

    @ViewBuilder
    private func breakdownList(for kind: BreakdownKind) -> some View {
        if expanded == kind {
            VStack(alignment: .leading, spacing: DS.Space.micro) {
                if breakdownRows.isEmpty {
                    Text(breakdownIsLoading ? l10n.s.breakdownMeasuring : emptyBreakdownText(for: kind))
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, DS.Space.xSmall)
                        .padding(.vertical, DS.Space.xxSmall)
                } else {
                    ForEach(breakdownRows) { row in
                        ProcessUsageRow(row: row,
                                        value: breakdownValue(row, for: kind),
                                        iconSize: 14,
                                        leadingPadding: 0)
                    }
                }
            }
        }
    }

    private func emptyBreakdownText(for kind: BreakdownKind) -> String {
        kind == .energy ? l10n.s.energyAppsIdle : l10n.s.breakdownMeasuring
    }

    private func breakdownValue(_ row: ProcessUsage, for kind: BreakdownKind) -> String {
        kind == .memory ? formatMemory(UInt64(row.value))
                        : String(format: "%.1f%%", locale: MetricFormat.locale, row.value)
    }

    // MARK: Temperatures

    @ViewBuilder
    private func temperatureGrid(editing: Bool) -> some View {
        if !sysTemps {
            PanelHiddenItemRow(title: l10n.s.temperatures,
                               systemImage: "thermometer.medium",
                               isVisible: $sysTemps)
        } else {
            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                HStack(spacing: DS.Space.xSmall) {
                    subsectionLabel(l10n.s.temperatures)
                    Spacer(minLength: 0)
                    if editing {
                        PanelInlineHideButton(isVisible: $sysTemps)
                    }
                }
                HStack(spacing: DS.Space.small) {
                    if cpuAvailable {
                        temperatureTile(icon: "cpu",
                                        label: l10n.s.cpuLabel,
                                        celsius: monitor.snapshot.cpuTemperature,
                                        accent: PanelPalette.compute(for: colorScheme))
                    }
                    if gpuAvailable {
                        temperatureTile(icon: "memorychip",
                                        label: l10n.s.gpuLabel,
                                        celsius: monitor.snapshot.gpuTemperature,
                                        accent: PanelPalette.gpu(for: colorScheme))
                    }
                }
                if monitor.snapshot.cpuTemperature == nil,
                   monitor.snapshot.gpuTemperature == nil {
                    Text(l10n.s.monitorUnavailable)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private func temperatureTile(icon: String, label: String, celsius: Double?, accent: Color) -> some View {
        let formatted = celsius.map { MetricFormat.temperature($0, unit: displayTemperatureUnit) } ?? "-"
        return VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            HStack(spacing: DS.Space.xxSmall) {
                Image(systemName: icon)
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(accent)
                Text(label)
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                ThermalPill(celsius: celsius, formatted: formatted, compact: true)
            }
            if let celsius {
                ThermalGradientBar(celsius: celsius)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Space.small)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .fill(PanelSurface.tileFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7)
        )
    }

    private var displayTemperatureUnit: TemperatureUnit {
        TemperatureUnit(rawValue: temperatureUnit) ?? .celsius
    }

    // MARK: Hardware usage

    @ViewBuilder
    private func usageRows(editing: Bool) -> some View {
        if editing {
            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                subsectionLabel(l10n.s.usageSection)
                if sysCPU, cpuAvailable {
                    usageRow(label: l10n.s.cpuLabel, fraction: monitor.snapshot.cpuUsage,
                             kind: .cpu, editing: true, visible: $sysCPU)
                } else if cpuAvailable {
                    PanelHiddenItemRow(title: l10n.s.cpuLabel, systemImage: "cpu", isVisible: $sysCPU)
                }
                if sysGPU, gpuAvailable {
                    usageRow(label: l10n.s.gpuLabel, fraction: monitor.snapshot.gpuUsage,
                             kind: .gpu, editing: true, visible: $sysGPU)
                } else if gpuAvailable {
                    PanelHiddenItemRow(title: l10n.s.gpuLabel, systemImage: "memorychip", isVisible: $sysGPU)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: DS.Space.small) {
                HStack(alignment: .top, spacing: DS.Space.small) {
                    if sysCPU, cpuAvailable {
                        computeHeroCard(kind: .cpu,
                                        icon: "cpu",
                                        label: l10n.s.cpuLabel,
                                        fraction: monitor.snapshot.cpuUsage,
                                        temperature: sysTemps ? monitor.snapshot.cpuTemperature : nil,
                                        history: graphCPU ? monitor.snapshot.cpuHistory : [],
                                        accent: PanelPalette.compute(for: colorScheme))
                    }
                    if sysGPU, gpuAvailable {
                        computeHeroCard(kind: .gpu,
                                        icon: "memorychip",
                                        label: l10n.s.gpuLabel,
                                        fraction: monitor.snapshot.gpuUsage,
                                        temperature: sysTemps ? monitor.snapshot.gpuTemperature : nil,
                                        history: graphGPU ? monitor.snapshot.gpuHistory : [],
                                        accent: PanelPalette.gpu(for: colorScheme))
                    }
                }

                if expanded == .cpu, sysCPU, cpuAvailable {
                    cpuDetailDrawer
                } else if expanded == .gpu, sysGPU, gpuAvailable {
                    gpuDetailDrawer
                }
            }
        }
    }

    private func computeHeroCard(kind: BreakdownKind,
                                 icon: String,
                                 label: String,
                                 fraction: Double?,
                                 temperature: Double?,
                                 history: [Double],
                                 accent: Color) -> some View {
        let isExpanded = expanded == kind
        let isHovered = hoveredHero == kind
        let shape = RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
        let percentageText = fraction.map {
            String(format: "%.0f%%", locale: MetricFormat.locale, $0 * 100)
        } ?? "-"

        return Button {
            toggleBreakdown(kind)
        } label: {
            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                HStack(spacing: DS.Space.xxSmall) {
                    Image(systemName: icon)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(accent)
                    Text(label)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 2)
                    if let temperature {
                        ThermalPill(celsius: temperature,
                                    formatted: MetricFormat.temperature(temperature, unit: displayTemperatureUnit),
                                    compact: true)
                    }
                    Image(systemName: "chevron.right")
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isExpanded)
                }

                VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
                    Text(percentageText)
                        .font(DS.Font.heroValue)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: percentageText)
                    if history.count < 2 {
                        UsageBar(fraction: fraction ?? 0, tint: accent)
                    }
                }

                if history.count >= 2 {
                    Sparkline(values: history,
                              color: accent,
                              maxValue: 1,
                              showsZeroBaseline: true,
                              formatValue: { MetricFormat.percent($0) })
                        .frame(height: 38)
                }
            }
            .padding(DS.Space.small)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                shape.fill(
                    isExpanded
                        ? accent.opacity(colorScheme == .light ? 0.09 : 0.12)
                        : (isHovered ? PanelSurface.rowHoverFill(for: colorScheme) : PanelSurface.tileFill(for: colorScheme))
                )
            )
            .overlay(
                shape.strokeBorder(
                    isExpanded ? accent.opacity(0.45) : PanelSurface.tileBorder(for: colorScheme),
                    lineWidth: isExpanded ? 1 : 0.7
                )
            )
            .overlay {
                if isExpanded {
                    if notchPresentation { HUDCornerReticle(color: accent.opacity(0.55), length: 6, inset: 4, lineWidth: 1) }
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(TactilePressStyle())
        .onHover { hovering in
            hoveredHero = hovering ? kind : (hoveredHero == kind ? nil : hoveredHero)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }

    private var cpuDetailDrawer: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            if sysCPUCores, !monitor.snapshot.cpuCoreUsage.isEmpty {
                CPUCoreMatrix(usage: monitor.snapshot.cpuCoreUsage)
            }
            if sysCPUCores {
                Button {
                    PanelHaptics.tap()
                    toggleCPUApps()
                } label: {
                    HStack(spacing: DS.Space.xSmall) {
                        Image(systemName: "chevron.right")
                            .font(DS.Font.panelFloorEmphasis)
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(cpuAppsExpanded ? 90 : 0))
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: cpuAppsExpanded)
                        subsectionLabel(FeatureStrings.cpuCores(l10n.language).apps)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, DS.Space.xxSmall)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if !sysCPUCores || cpuAppsExpanded {
                breakdownList(for: .cpu)
            }
        }
        .padding(DS.Space.small)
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

    private var gpuDetailDrawer: some View {
        breakdownList(for: .gpu)
            .padding(DS.Space.small)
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

    // MARK: Uptime

    @ViewBuilder
    private func uptimeRow(editing: Bool) -> some View {
        if !sysUptime {
            PanelHiddenItemRow(title: l10n.s.monitorItemUptime, systemImage: "clock", isVisible: $sysUptime)
        } else {
            HStack(spacing: DS.Space.xSmall) {
                Image(systemName: "clock")
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
                Text("\(l10n.s.systemUptime) \(Self.uptimeString())")
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
                Spacer()
                if editing {
                    PanelInlineHideButton(isVisible: $sysUptime)
                }
            }
        }
    }

    static func uptimeString() -> String {
        let total = SystemInfo.wallClockUptimeSeconds() ?? Int(ProcessInfo.processInfo.systemUptime)
        return MetricFormat.uptime(total)
    }

    private static let memoryFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        return formatter
    }()

    private func usageRow(label: String, fraction: Double?, kind: BreakdownKind,
                          editing: Bool, visible: Binding<Bool>) -> some View {
        Group {
            if editing {
                usageRowContent(label: label, fraction: fraction, kind: kind, isInteractive: false) {
                    PanelInlineHideButton(isVisible: visible)
                }
            } else {
                Button {
                    toggleBreakdown(kind)
                } label: {
                    usageRowContent(label: label, fraction: fraction, kind: kind, isInteractive: true) {
                        EmptyView()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func usageRowContent<Trailing: View>(label: String, fraction: Double?,
                                                 kind: BreakdownKind, isInteractive: Bool,
                                                 @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: DS.Space.rowTitleGap) {
            Image(systemName: "chevron.right")
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(expanded == kind ? 90 : 0))
                .opacity(isInteractive ? 1 : 0.35)
            Text(label)
                .font(DS.Font.panelFloor)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 52, alignment: .leading)
            UsageBar(fraction: fraction ?? 0,
                     tint: notchPresentation
                        ? (kind == .gpu ? PanelPalette.gpu(for: colorScheme) : PanelPalette.compute(for: colorScheme))
                        : hudAccent)
            Text(fraction.map { String(format: "%.0f%%", locale: MetricFormat.locale, $0 * 100) } ?? "-")
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .frame(width: 38, alignment: .trailing)
            trailing()
        }
    }

    // MARK: Memory

    @ViewBuilder
    private func memoryRows(editing: Bool) -> some View {
        if !sysMemory {
            PanelHiddenItemRow(title: l10n.s.memorySection,
                               systemImage: "memorychip.fill",
                               isVisible: $sysMemory)
        } else {
            VStack(alignment: .leading, spacing: DS.Space.small) {
                if editing {
                    HStack(spacing: DS.Space.xSmall) {
                        memoryHeaderContent(isInteractive: false)
                        PanelInlineHideButton(isVisible: $sysMemory)
                    }
                } else {
                    Button {
                        toggleBreakdown(.memory)
                    } label: {
                        memoryHeaderContent(isInteractive: true)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactilePressStyle())
                }

                memoryCapacityBar

                HStack(spacing: DS.Space.xSmall) {
                    memoryStatWell(label: l10n.s.memoryCompressed,
                                   bytes: monitor.snapshot.memoryCompressed,
                                   dotColor: PanelPalette.awakeActive(for: colorScheme))
                    memoryStatWell(label: l10n.s.memoryCachedFiles,
                                   bytes: monitor.snapshot.memoryCached,
                                   dotColor: PanelPalette.gpu(for: colorScheme))
                    memoryStatWell(label: l10n.s.memorySwapUsed,
                                   bytes: monitor.snapshot.memorySwapUsed,
                                   dotColor: PanelPalette.powerSystem(for: colorScheme))
                }

                let memoryHistory = MonitorMemoryMetric.current.history(in: monitor.snapshot)
                if graphMemory, memoryHistory.count >= 2 {
                    Sparkline(values: memoryHistory,
                              color: PanelPalette.memory(for: colorScheme),
                              maxValue: 1,
                              showsZeroBaseline: true,
                              formatValue: { MetricFormat.percent($0) })
                        .frame(height: 28)
                        .graphCeilingLabel(MetricFormat.percent(1))
                }

                if expanded == .memory {
                    breakdownList(for: .memory)
                        .padding(DS.Space.small)
                        .background(
                            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                                .fill(PanelSurface.tileFill(for: colorScheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                                .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7)
                        )
                }
            }
        }
    }

    private func memoryHeaderContent(isInteractive: Bool) -> some View {
        HStack(spacing: DS.Space.xSmall) {
            Image(systemName: "memorychip.fill")
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(PanelPalette.memory(for: colorScheme))
            Text(l10n.s.memorySection)
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(.primary)
                .lineLimit(1)
            PressureIndicator(pressure: monitor.snapshot.memoryPressure)
            Spacer(minLength: 4)
            let memoryValue = MonitorMemoryMetric.current.value(in: monitor.snapshot)
            if let used = memoryValue, let total = monitor.snapshot.memoryTotal {
                Text("\(formatMemory(used)) / \(formatMemory(total))")
                    .font(DS.Font.metricCompact)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            if isInteractive {
                Image(systemName: "chevron.right")
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(expanded == .memory ? 90 : 0))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: expanded == .memory)
            }
        }
    }

    @ViewBuilder
    private var memoryCapacityBar: some View {
        let memoryValue = MonitorMemoryMetric.current.value(in: monitor.snapshot)
        let total = Double(monitor.snapshot.memoryTotal ?? 0)
        if total > 0 {
            let used = Double(memoryValue ?? 0)
            let compressed = Double(monitor.snapshot.memoryCompressed ?? 0)
            let cached = Double(monitor.snapshot.memoryCached ?? 0)
            let active = max(0, used - compressed)
            SegmentedCapacityBar(segments: [
                .init(id: "active", fraction: active / total, color: PanelPalette.memory(for: colorScheme)),
                .init(id: "compressed", fraction: compressed / total, color: PanelPalette.awakeActive(for: colorScheme)),
                .init(id: "cached", fraction: cached / total, color: PanelPalette.gpu(for: colorScheme)),
            ])
        }
    }

    private func memoryStatWell(label: String, bytes: UInt64?, dotColor: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.micro) {
            HStack(spacing: DS.Space.xxSmall) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 5, height: 5)
                Text(label)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Text(bytes.map(formatMemory) ?? "-")
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.Space.xSmall)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .fill(PanelSurface.tileFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.6)
        )
    }

    private func subsectionLabel(_ text: String) -> some View {
        Text(text)
            .font(DS.Font.panelFloorEmphasis)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func alertRows(editing: Bool) -> some View {
        let text = FeatureStrings.monitorAlerts(l10n.language)
        if !sysAlerts {
            PanelHiddenItemRow(title: text.section,
                               systemImage: "bell.badge",
                               isVisible: $sysAlerts)
        } else {
            VStack(alignment: .leading, spacing: DS.Space.rowTitleGap) {
                HStack(spacing: DS.Space.xSmall) {
                    Button {
                        alertsExpanded.toggle()
                    } label: {
                        HStack(spacing: DS.Space.rowTitleGap) {
                            Image(systemName: "chevron.right")
                                .font(DS.Font.panelFloorEmphasis)
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(alertsExpanded ? 90 : 0))
                                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: alertsExpanded)
                            subsectionLabel(text.section)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if editing {
                        PanelInlineHideButton(isVisible: $sysAlerts)
                    }
                }
                if alertsExpanded {
                    MonitorAlertsControls(compact: true)
                }
            }
        }
    }

    private func formatMemory(_ bytes: UInt64) -> String {
        Self.memoryFormatter.string(fromByteCount: Int64(bytes))
    }

    /// Popover figures: "0 KB" rather than "Zero KB", so every cell reads as a number.
    private static let hudMemoryFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.allowsNonnumericFormatting = false
        return formatter
    }()

    private func hudFormatMemory(_ bytes: UInt64) -> String {
        Self.hudMemoryFormatter.string(fromByteCount: Int64(bytes))
    }
}

/// Thin capacity bar for CPU/GPU usage.
struct UsageBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let fraction: Double
    var tint: Color? = nil

    private var clampedFraction: Double {
        guard fraction.isFinite else { return 0 }
        return min(1, max(0, fraction))
    }

    var body: some View {
        GeometryReader { proxy in
            let fillWidth = clampedFraction > 0.005 ? max(4, proxy.size.width * clampedFraction) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                if fillWidth > 0 {
                    Capsule()
                        .fill(tint ?? barColor)
                        .frame(width: fillWidth)
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: clampedFraction)
        }
        .frame(height: 4.5)
    }

    private var barColor: Color {
        switch fraction {
        case ..<0.6: return PanelPalette.compute(for: colorScheme)
        case ..<0.85: return PanelPalette.awakeActive(for: colorScheme)
        default: return PanelMetricColor.red(for: colorScheme)
        }
    }
}

/// Traffic-light pill for memory pressure: green = normal, yellow = caution,
/// red = critical.
struct PressureIndicator: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme
    let pressure: MemoryPressure

    var body: some View {
        HStack(spacing: DS.Space.xxSmall) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
                .shadow(color: color.opacity(0.55), radius: 2)
            Text(label)
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(color)
        }
        .padding(.horizontal, DS.Space.xSmall)
        .padding(.vertical, 2)
        .background(Capsule().fill(color.opacity(0.13)))
        .overlay(
            Capsule()
                .strokeBorder(color.opacity(0.24), lineWidth: 0.5)
        )
    }

    private var color: Color {
        switch pressure {
        case .normal: return PanelPalette.memory(for: colorScheme)
        case .warning: return PanelPalette.awakeActive(for: colorScheme)
        case .critical: return PanelMetricColor.red(for: colorScheme)
        case .unknown: return .secondary
        }
    }

    private var label: String {
        switch pressure {
        case .normal: return l10n.s.pressureNormal
        case .warning: return l10n.s.pressureWarning
        case .critical: return l10n.s.pressureCritical
        case .unknown: return "-"
        }
    }
}
