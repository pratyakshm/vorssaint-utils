// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The "Power" section: Orbital Telemetry layout with a battery & health hero
/// card, a live power-routing schematic with system wattage oscilloscope, and an
/// expandable top-energy-apps + peripheral battery card. Rows that the hardware
/// cannot report stay hidden; a Mac that reports nothing shows a short note.
struct PowerSection: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var monitor = SystemMonitor.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelAccent) private var accent
    @ObservedObject private var lowPower = LowPowerModeController.shared
    var collapsible = true
    @AppStorage(DefaultsKey.monitorGraphPower) private var showGraph = true
    @AppStorage(DefaultsKey.monitorSysBattery) private var showCharge = true
    @AppStorage(DefaultsKey.monitorPwrTemperature) private var showTemperature = true
    @AppStorage(DefaultsKey.monitorPwrPeripherals) private var showPeripherals = false
    @AppStorage(DefaultsKey.monitorGraphBattery) private var graphBattery = true
    @AppStorage(DefaultsKey.temperatureUnit) private var temperatureUnit = TemperatureUnit.celsius.rawValue
    @AppStorage(DefaultsKey.monitorPwrSystem) private var pwrSystem = true
    @AppStorage(DefaultsKey.monitorPwrAdapter) private var pwrAdapter = true
    @AppStorage(DefaultsKey.monitorPwrBattery) private var pwrBattery = true
    @AppStorage(DefaultsKey.monitorPwrTimeRemaining) private var pwrTimeRemaining = true
    @AppStorage(DefaultsKey.monitorPwrHealth) private var pwrHealth = true
    @AppStorage(DefaultsKey.panelPowerOrder) private var powerOrderRaw = ""
    @State private var draggingBlock: Block?
    @State private var energyAppsExpanded = false

    var body: some View {
        PanelSection(.power, title: l10n.s.powerSection, collapsible: collapsible,
                     supportsEditing: true,
                     resetAction: resetPanelDefaults) { editing in
            if editing {
                editModeCard
            } else {
                normalModeContent
            }
        }
    }

    // MARK: - Normal Mode (3-Card Orbital Telemetry Layout)

    @ViewBuilder
    private var normalModeContent: some View {
        let hasHero = notchPresentation
            ? showsHeroCard
            : (monitor.snapshot.power.map { !$0.isEmpty } ?? false)
        let hasRouting = showsRoutingCard
        let hasPeripherals = isVisible(.peripherals)

        if !hasHero && !hasRouting && !hasPeripherals {
            Text(l10n.s.powerUnavailable)
                .font(DS.Font.panelFloor)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .panelCard()
        } else {
            VStack(alignment: .leading, spacing: DS.Space.small) {
                if hasHero {
                    if notchPresentation {
                        batteryHeroCard(hasRoutingCard: hasRouting)
                    } else {
                        popoverHeroCard
                    }
                }
                if hasRouting {
                    routingAndWattageCard
                }
                appsAndPeripheralsCard(hasPeripherals: hasPeripherals)
            }
            .overlay {
                if !notchPresentation, energyAppsExpanded {
                    PanelDetailCover(title: l10n.s.energyAppsTitle,
                                     onClose: { energyAppsExpanded = false }) {
                        EnergyAppsList()
                    }
                }
            }
        }
    }

    private var showsHeroCard: Bool {
        isVisible(.charge) || isVisible(.temperature) || isVisible(.health) || isVisible(.remaining)
    }

    private var showsRoutingCard: Bool {
        isVisible(.system) || isVisible(.adapter) || isVisible(.battery)
    }

    private var batteryHistoryHasVariance: Bool {
        let history = monitor.snapshot.batteryHistory
        guard history.count >= 2, let lo = history.min(), let hi = history.max() else { return false }
        return (hi - lo) >= 0.015
    }

    // MARK: - Popover hero (gauge + meta grid)

    /// Low Power Mode lights the dial amber, charging lights it in the accent,
    /// and a battery that is neither reads in neutral white with no glow.
    /// Low Power Mode lights the dial amber; with it off the dial stays blue
    /// whether or not a charger is attached.
    private var powerTint: Color {
        lowPower.isEnabled
            ? PanelAccent.amber.color
            : PanelPalette.powerAdapter(for: colorScheme)
    }

    /// Low Power Mode draws less power, so its flow pulses move more slowly.
    private var powerFlowSpeed: Double {
        lowPower.isEnabled ? 0.55 : 1
    }

    private var popoverHeroCard: some View {
        let power = monitor.snapshot.power
        let strings = FeatureStrings.lowPower(l10n.language)
        let charge: Int? = (power?.hasBattery ?? false) ? power?.chargePercent : nil
        let lpmOn = lowPower.isEnabled
        let controller = lowPower
        let toggle: (() -> Void)? = charge != nil ? { controller.toggle() } : nil
        let tint: Color? = charge == nil ? nil : powerTint
        let stateValue = [charge.map { "\($0)%" }, lpmOn ? strings.short : nil]
            .compactMap { $0 }
            .joined(separator: ", ")

        return VStack(spacing: DS.Space.heroGap) {
            VStack(spacing: DS.Space.large) {
                HeroGauge(value: charge.map { Double($0) / 100 },
                          isOn: true,
                          readout: charge.map { "\($0)" } ?? power?.systemWatts.map(MetricFormat.watts),
                          unit: charge != nil ? "%" : nil,
                          caption: nil,
                          scale: charge != nil ? ("0", "100") : nil,
                          tint: tint,
                          glows: true,
                          accessibilityLabel: strings.title,
                          accessibilityValue: stateValue.isEmpty ? nil : stateValue,
                          action: toggle)
                    .help(strings.title)
                    .frame(maxWidth: .infinity)

                if lowPower.failed, charge != nil {
                    PanelTag(strings.failed, color: PanelAccent.critical)
                }
            }

            PanelMetaGrid(items: popoverMetaItems(power: power, strings: strings))
        }
        .frame(maxWidth: .infinity)
        .panelCard()
    }

    private func popoverMetaItems(power: PowerReading?, strings: LowPowerStrings) -> [PanelMetaItem] {
        let dash = "\u{2014}"
        let external = power?.externalConnected ?? false
        let hasBattery = power?.hasBattery ?? false
        var items: [PanelMetaItem] = [
            PanelMetaItem(icon: external ? "powerplug.fill" : "battery.100",
                          label: strings.source,
                          value: (external ? strings.ac : l10n.s.powerBattery).uppercased())
        ]
        if hasBattery {
            if pwrTimeRemaining {
                let remaining = power?.timeRemainingSeconds.flatMap(BatteryTimeSupport.formatted)
                items.append(PanelMetaItem(label: strings.time,
                                           value: remaining ?? dash,
                                           dimmed: remaining == nil))
            }
            if showTemperature {
                let unit = TemperatureUnit(rawValue: temperatureUnit) ?? .celsius
                items.append(PanelMetaItem(icon: "thermometer.medium",
                                           label: strings.temp,
                                           value: monitor.snapshot.batteryTemperature
                                               .map { MetricFormat.temperature($0, unit: unit) } ?? dash))
            }
            if pwrHealth {
                // No service-recommended flag is read; below 80% is the threshold
                // macOS itself uses to suggest service.
                let health = power?.healthPercent
                items.append(PanelMetaItem(icon: "heart.fill",
                                           label: strings.health,
                                           value: health.map { "\(Int($0.rounded()))%" } ?? dash,
                                           valueColor: (health ?? 100) < 80 ? PanelAccent.critical : nil))
                items.append(PanelMetaItem(label: l10n.s.powerCycles,
                                           value: power?.cycleCount.map { "\($0)" } ?? dash))
            }
        }
        if pwrAdapter {
            let rating = power?.adapterMaxWatts
            items.append(PanelMetaItem(label: l10n.s.powerAdapter,
                                       value: rating.map(MetricFormat.watts) ?? dash,
                                       dimmed: rating == nil))
        }
        return items
    }

    @ViewBuilder
    private func batteryHeroCard(hasRoutingCard: Bool) -> some View {
        let power = monitor.snapshot.power
        let charge = power?.chargePercent
        let heroTint = charge.map(chargeTint) ?? PanelPalette.powerBattery(for: colorScheme)
        let showBatterySparkline = graphBattery && batteryHistoryHasVariance

        VStack(alignment: .leading, spacing: DS.Space.small) {
            HStack(alignment: .center, spacing: DS.Space.medium) {
                if showCharge, let charge {
                    RadialGaugeRing(
                        fraction: Double(charge) / 100.0,
                        color: heroTint,
                        size: 68,
                        lineWidth: 6,
                        centerValue: "\(charge)%",
                        badgeSymbol: batteryUsageSymbol
                    )
                }

                VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                    HStack(spacing: DS.Space.xSmall) {
                        Text(batteryStateTitle(power))
                            .font(DS.Font.panelTitle)
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if pwrTimeRemaining, let power, power.hasBattery,
                           !power.externalConnected, !power.isCharging {
                            let strings = FeatureStrings.batteryTime(l10n.language)
                            let remaining = power.timeRemainingSeconds.flatMap(BatteryTimeSupport.formatted)
                            remainingTimeBadge(value: remaining ?? "...",
                                               isCalculating: remaining == nil,
                                               strings: strings,
                                               tint: heroTint)
                        }
                    }

                    if (!showBatterySparkline || (!hasRoutingCard && pwrBattery)),
                       let power, power.hasBattery {
                        netFlowPill(power: power)
                    }

                    let hasTemp = showTemperature && monitor.snapshot.batteryTemperature != nil
                    let hasHealth = pwrHealth && power?.healthPercent != nil
                    if hasTemp || hasHealth {
                        HStack(spacing: DS.Space.xSmall) {
                            if showTemperature, let temp = monitor.snapshot.batteryTemperature {
                                let unit = TemperatureUnit(rawValue: temperatureUnit) ?? .celsius
                                let formattedTemp = MetricFormat.temperature(temp, unit: unit)
                                ThermalPill(celsius: temp, formatted: formattedTemp, compact: true)
                                    .help(l10n.s.monitorShowBatteryTemperature)
                                    .accessibilityLabel("\(l10n.s.monitorShowBatteryTemperature): \(formattedTemp)")
                            }
                            if pwrHealth, let health = power?.healthPercent {
                                healthPill(percent: health, cycles: power?.cycleCount)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if showBatterySparkline {
                Sparkline(
                    values: monitor.snapshot.batteryHistory,
                    color: heroTint,
                    maxValue: 1,
                    fillOpacity: 0.14,
                    showsReticle: false,
                    showsEndpointDot: true,
                    formatValue: { MetricFormat.percent($0) }
                )
                .frame(height: 22)
            }
        }
        .panelCard()
        .overlay {
            if notchPresentation { HUDCornerReticle(color: heroTint.opacity(0.26), inset: 6) }
        }
    }

    @ViewBuilder
    private func netFlowPill(power: PowerReading) -> some View {
        let style: (symbol: String, text: String, color: Color, help: String)? = {
            if let flow = power.batteryWatts, abs(flow) > 0.1 {
                if flow > 0 {
                    let watts = MetricFormat.watts(flow)
                    return ("arrow.up.right", "+\(watts)", PanelPalette.powerBattery(for: colorScheme),
                            "\(l10n.s.powerCharging) · \(watts)")
                } else {
                    let watts = MetricFormat.watts(abs(flow))
                    return ("arrow.down.right", "-\(watts)", PanelPalette.awakeActive(for: colorScheme),
                            "\(l10n.s.powerOnBattery) · \(watts)")
                }
            } else if power.externalConnected {
                let label = power.chargePercent.map { "\(l10n.s.powerPluggedIn) · \($0)%" } ?? l10n.s.powerPluggedIn
                return ("checkmark.circle.fill", label, PanelPalette.awakeIdle(for: colorScheme), label)
            }
            return nil
        }()

        if let style {
            HStack(spacing: DS.Space.xxSmall) {
                Image(systemName: style.symbol)
                    .font(DS.Font.panelFloorEmphasis)
                Text(style.text)
                    .font(DS.Font.panelFloorEmphasis)
                    .monospacedDigit()
                    .lineLimit(1)
                    .contentTransition(reduceMotion ? .identity : .numericText())
            }
            .foregroundStyle(style.color)
            .padding(.horizontal, DS.Space.xSmall)
            .padding(.vertical, DS.Space.micro)
            .background(style.color.opacity(0.12), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(style.color.opacity(0.22), lineWidth: 0.5)
            )
            .help(style.help)
            .accessibilityLabel(style.help)
        }
    }

    private func remainingTimeBadge(value: String,
                                    isCalculating: Bool,
                                    strings: BatteryTimeFeatureStrings,
                                    tint: Color) -> some View {
        let helpText = isCalculating ? strings.calculating : "\(strings.title) · \(strings.systemEstimate)"
        return HStack(spacing: 3) {
            Image(systemName: "clock")
                .font(DS.Font.panelFloorEmphasis)
            Text(value)
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(tint.opacity(0.22), lineWidth: 0.5)
        )
        .help(helpText)
        .accessibilityLabel(isCalculating ? strings.calculating : "\(strings.title): \(value)")
    }

    private func healthPill(percent: Double, cycles: Int?) -> some View {
        let healthColor = PanelPalette.powerHealth(for: colorScheme)
        let roundedPercent = "\(Int(percent.rounded()))%"
        let label = cycles.map { "\(roundedPercent) · \($0)" } ?? roundedPercent
        let helpText = cycles.map { "\(l10n.s.powerHealth) · \($0) \(l10n.s.powerCycles)" } ?? l10n.s.powerHealth

        return HStack(spacing: 4) {
            Image(systemName: "heart.fill")
                .font(DS.Font.panelFloorEmphasis)
            Text(label)
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundStyle(healthColor)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(healthColor.opacity(0.12), in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(healthColor.opacity(0.22), lineWidth: 0.5)
        )
        .help(helpText)
        .accessibilityLabel(helpText)
    }

    @ViewBuilder
    private var routingAndWattageCard: some View {
        let power = monitor.snapshot.power
        VStack(alignment: .leading, spacing: DS.Space.small) {
            PowerFlowDiagram(
                adapterWatts: pwrAdapter ? power?.adapterWatts : nil,
                adapterMaxWatts: pwrAdapter ? power?.adapterMaxWatts : nil,
                adapterConnected: pwrAdapter && (power?.externalConnected ?? false),
                systemWatts: pwrSystem ? power?.systemWatts : nil,
                batteryWatts: pwrBattery ? power?.batteryWatts : nil,
                chargePercent: pwrBattery ? power?.chargePercent : nil,
                hasBattery: pwrBattery && (power?.hasBattery ?? false),
                adapterLabel: l10n.s.powerAdapter,
                systemLabel: l10n.s.powerSystem,
                batteryLabel: l10n.s.powerBattery,
                batteryCharging: power?.isCharging ?? false,
                onBattery: (power?.hasBattery ?? false) && !(power?.externalConnected ?? true),
                adapterKnown: pwrAdapter && power != nil,
                isSystemExpanded: energyAppsExpanded,
                // The popover's energy-apps row below is the one toggle for the list.
                onSystemTap: notchPresentation ? {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        energyAppsExpanded.toggle()
                    }
                } : nil,
                tint: powerTint,
                flowSpeed: powerFlowSpeed
            )

            if pwrSystem, showGraph,
               monitor.snapshot.systemPowerHistory.count >= (notchPresentation ? 2 : HUDSparkline.minimumSamples) {
                let peak = MetricFormat.graphCeiling(monitor.snapshot.systemPowerHistory.max() ?? 0,
                                                     unitStep: 1000)
                Sparkline(
                    values: monitor.snapshot.systemPowerHistory,
                    color: notchPresentation ? PanelPalette.powerSystem(for: colorScheme) : powerTint,
                    maxValue: peak,
                    showsZeroBaseline: true,
                    formatValue: { MetricFormat.watts($0) }
                )
                .frame(height: 36)
                .graphCeilingLabel(MetricFormat.watts(peak))
            }
        }
        .panelCard()
    }

    private func appsAndPeripheralsCard(hasPeripherals: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            EnergyAppsBreakdown(expanded: $energyAppsExpanded, opensDetail: true)

            if hasPeripherals {
                if notchPresentation {
                    Divider()
                    peripheralGrid
                } else {
                    peripheralList
                }
            }
        }
        .panelCard()
    }

    /// Popover peripherals: a small accent label, then plain rows. No chips, bars or borders.
    private var peripheralList: some View {
        let devices = PeripheralBatterySupport.sorted(monitor.snapshot.peripheralBatteries)
        let extra = max(0, devices.count - 6)
        return VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            PanelTag(l10n.s.monitorShowPeripheralBattery)
            ForEach(devices.prefix(6)) { device in
                HStack(spacing: DS.Space.rowTitleGap) {
                    Image(systemName: peripheralIcon(for: device.kind))
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(HUDInk.idle)
                        .frame(width: 14)
                    Text(device.name)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(HUDInk.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: DS.Space.xxSmall)
                    Text("\(device.percent)%")
                        .font(DS.Font.hudValue)
                        .foregroundStyle(device.percent < 20 ? PanelAccent.critical : HUDInk.primary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(device.name), \(device.percent)%")
            }
            if extra > 0 {
                Text("+\(extra)")
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(HUDInk.idle)
            }
        }
    }

    private var peripheralGrid: some View {
        let devices = PeripheralBatterySupport.sorted(monitor.snapshot.peripheralBatteries)
        let visible = Array(devices.prefix(6))
        let extra = max(0, devices.count - visible.count)
        let columns = [
            GridItem(.flexible(), spacing: DS.Space.xSmall),
            GridItem(.flexible(), spacing: DS.Space.xSmall)
        ]

        return VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            subsectionLabel(l10n.s.monitorShowPeripheralBattery)
            LazyVGrid(columns: columns, spacing: DS.Space.xSmall) {
                ForEach(visible) { device in
                    peripheralChip(for: device)
                }
            }
            if extra > 0 {
                Text("+\(extra)")
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func peripheralChip(for device: PeripheralBatteryDevice) -> some View {
        let tint = chargeTint(device.percent)
        return VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            HStack(spacing: DS.Space.xSmall) {
                Image(systemName: peripheralIcon(for: device.kind))
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
                Text(device.name)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: DS.Space.xxSmall)
                Text("\(device.percent)%")
                    .font(DS.Font.panelFloorEmphasis)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }

            GeometryReader { geometry in
                let fraction = min(1, max(0, Double(device.percent) / 100.0))
                let fillWidth = fraction > 0.005 ? max(3, geometry.size.width * CGFloat(fraction)) : 0
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    if fillWidth > 0 {
                        Capsule()
                            .fill(tint)
                            .frame(width: fillWidth)
                    }
                }
            }
            .frame(height: 3)
        }
        .padding(.horizontal, DS.Space.small)
        .padding(.vertical, DS.Space.xSmall)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .fill(PanelSurface.tileFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7)
        )
        .help("\(device.name) · \(device.percent)%")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(device.name), \(device.percent)%")
    }

    // MARK: - Edit Mode (Reorderable & Toggleable Blocks)

    private var editModeCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.cardStack) {
            if blocks(editing: true).isEmpty {
                Text(l10n.s.powerUnavailable)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
            }
            ForEach(Array(blocks(editing: true).enumerated()), id: \.element) { index, block in
                if index > 0 { Divider() }
                PanelReorderableItem(item: block,
                                     isEnabled: true,
                                     order: blockOrderBinding,
                                     dragging: $draggingBlock) {
                    HStack(alignment: .top, spacing: DS.Space.rowTitleGap) {
                        PanelDragHandle()
                        blockContent(block, editing: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .panelCard()
    }

    private enum Block: String, PanelOrderItem { case charge, temperature, system, adapter, battery, remaining, health, peripherals }

    private var orderedBlocks: [Block] {
        _ = powerOrderRaw
        return PanelLayout.itemOrder(Block.self, key: DefaultsKey.panelPowerOrder)
    }

    private var blockOrderBinding: Binding<[Block]> {
        Binding {
            orderedBlocks
        } set: { newValue in
            PanelLayout.setItemOrder(newValue, key: DefaultsKey.panelPowerOrder)
        }
    }

    private func blocks(editing: Bool) -> [Block] {
        let available = orderedBlocks.filter(isAvailable)
        return available.filter { isVisible($0) || (editing && !isEnabled($0)) }
    }

    private func isAvailable(_ block: Block) -> Bool {
        switch block {
        case .system, .adapter, .peripherals: return true
        case .charge, .temperature, .battery, .remaining, .health: return PowerSampler.hasInternalBattery
        }
    }

    private func isEnabled(_ block: Block) -> Bool {
        switch block {
        case .charge: return showCharge
        case .temperature: return showTemperature
        case .system: return pwrSystem
        case .adapter: return pwrAdapter
        case .battery: return pwrBattery
        case .remaining: return pwrTimeRemaining
        case .health: return pwrHealth
        case .peripherals: return showPeripherals
        }
    }

    private func isVisible(_ block: Block) -> Bool {
        switch block {
        case .charge: return showCharge && monitor.snapshot.power?.chargePercent != nil
        case .temperature: return showTemperature && monitor.snapshot.batteryTemperature != nil
        case .peripherals: return showPeripherals && !monitor.snapshot.peripheralBatteries.isEmpty
        default: break
        }
        guard let power = monitor.snapshot.power, !power.isEmpty else { return false }
        switch block {
        case .charge, .temperature, .peripherals: return false
        case .system: return pwrSystem && power.systemWatts != nil
        case .adapter: return pwrAdapter && power.externalConnected && power.adapterWatts != nil
        case .battery: return pwrBattery && power.hasBattery && power.batteryWatts != nil
        case .remaining:
            return pwrTimeRemaining && power.hasBattery
                && !power.externalConnected && !power.isCharging
        case .health: return pwrHealth && power.healthPercent != nil
        }
    }

    @ViewBuilder
    private func blockContent(_ block: Block, editing: Bool) -> some View {
        let power = monitor.snapshot.power
        switch block {
        case .charge:
            if showCharge {
                if let charge = power?.chargePercent {
                    row(icon: batteryUsageSymbol,
                        color: notchPresentation ? chargeTint(charge) : accent,
                        label: l10n.s.batteryLabel, value: "\(charge)%",
                        visible: $showCharge, editing: editing)
                }
            } else if editing {
                PanelHiddenItemRow(title: l10n.s.batteryCharge, systemImage: "battery.100", isVisible: $showCharge)
            }
        case .temperature:
            if showTemperature, let value = monitor.snapshot.batteryTemperature {
                row(icon: "thermometer.medium", color: .secondary,
                    label: l10n.s.monitorShowBatteryTemperature,
                    value: MetricFormat.temperature(value, unit: TemperatureUnit(rawValue: temperatureUnit) ?? .celsius),
                    visible: $showTemperature, editing: editing)
            } else if editing && !showTemperature {
                PanelHiddenItemRow(title: l10n.s.monitorShowBatteryTemperature,
                                   systemImage: "thermometer.medium", isVisible: $showTemperature)
            }
        case .peripherals:
            if showPeripherals, !monitor.snapshot.peripheralBatteries.isEmpty {
                peripheralBatteryRows(editing: editing)
            } else if editing && !showPeripherals {
                PanelHiddenItemRow(title: l10n.s.monitorShowPeripheralBattery,
                                   systemImage: MenuBarMetric.peripheralBattery.symbolName,
                                   isVisible: $showPeripherals)
            }
        case .system:
            if pwrSystem, let watts = power?.systemWatts {
                row(icon: "bolt.fill",
                    color: notchPresentation ? PanelPalette.powerSystem(for: colorScheme) : accent,
                    label: l10n.s.powerSystem, value: MetricFormat.watts(watts),
                    visible: $pwrSystem, editing: editing)
            } else if editing && !pwrSystem {
                PanelHiddenItemRow(title: l10n.s.powerSystem,
                                   systemImage: "bolt.fill",
                                   isVisible: $pwrSystem)
            }
        case .adapter:
            if pwrAdapter, let power, power.externalConnected, let adapter = power.adapterWatts {
                row(icon: "powerplug.fill",
                    color: notchPresentation ? PanelPalette.powerAdapter(for: colorScheme) : accent,
                    label: l10n.s.powerAdapter, value: MetricFormat.watts(adapter),
                    caption: adapterCaption(power),
                    visible: $pwrAdapter, editing: editing)
            } else if editing && !pwrAdapter {
                PanelHiddenItemRow(title: l10n.s.powerAdapter,
                                   systemImage: "powerplug.fill",
                                   isVisible: $pwrAdapter)
            }
        case .battery:
            if pwrBattery, power?.hasBattery == true, let flow = power?.batteryWatts {
                row(icon: flow >= 0 ? "battery.100.bolt" : "battery.50",
                    color: flow >= 0
                        ? (notchPresentation ? PanelPalette.powerBattery(for: colorScheme) : accent)
                        : .secondary,
                    label: l10n.s.powerBattery,
                    value: MetricFormat.watts(abs(flow)),
                    caption: flow >= 0 ? l10n.s.powerCharging : l10n.s.powerOnBattery,
                    visible: $pwrBattery, editing: editing)
            } else if editing && !pwrBattery {
                PanelHiddenItemRow(title: l10n.s.powerBattery,
                                   systemImage: "battery.100.bolt",
                                   isVisible: $pwrBattery)
            }
        case .health:
            if pwrHealth, let power, let health = power.healthPercent {
                row(icon: "heart.fill",
                    color: notchPresentation ? PanelPalette.powerHealth(for: colorScheme) : accent,
                    label: l10n.s.powerHealth,
                    value: "\(Int(health.rounded()))%",
                    caption: power.cycleCount.map { "\($0) \(l10n.s.powerCycles)" },
                    visible: $pwrHealth, editing: editing)
            } else if editing && !pwrHealth {
                PanelHiddenItemRow(title: l10n.s.powerHealth,
                                   systemImage: "heart.fill",
                                   isVisible: $pwrHealth)
            }
        case .remaining:
            if pwrTimeRemaining, let power, power.hasBattery,
               !power.externalConnected, !power.isCharging {
                let strings = FeatureStrings.batteryTime(l10n.language)
                let value = power.timeRemainingSeconds.flatMap(BatteryTimeSupport.formatted)
                row(icon: "clock",
                    color: notchPresentation ? PanelPalette.powerBattery(for: colorScheme) : accent,
                    label: strings.title,
                    value: value ?? "...",
                    caption: value == nil ? strings.calculating : strings.systemEstimate,
                    visible: $pwrTimeRemaining, editing: editing)
            } else if editing && !pwrTimeRemaining {
                PanelHiddenItemRow(title: FeatureStrings.batteryTime(l10n.language).title,
                                   systemImage: "clock",
                                   isVisible: $pwrTimeRemaining)
            }
        }
    }

    private func peripheralBatteryRows(editing: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            HStack(spacing: DS.Space.xSmall) {
                subsectionLabel(l10n.s.monitorShowPeripheralBattery)
                Spacer(minLength: 0)
                if editing {
                    PanelInlineHideButton(isVisible: $showPeripherals)
                }
            }
            ForEach(PeripheralBatterySupport.sorted(monitor.snapshot.peripheralBatteries).prefix(6)) { device in
                HStack(spacing: DS.Space.rowTitleGap) {
                    Image(systemName: peripheralIcon(for: device.kind))
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                        .frame(width: 10)
                    Text(device.name)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    Text("\(device.percent)%")
                        .font(DS.Font.panelFloorEmphasis)
                        .monospacedDigit()
                }
            }
            let extra = max(0, monitor.snapshot.peripheralBatteries.count - 6)
            if extra > 0 {
                Text("+\(extra)")
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Helpers

    private func subsectionLabel(_ text: String) -> some View {
        Text(text).font(DS.Font.panelFloorEmphasis).foregroundStyle(.secondary)
    }

    private func batteryStateTitle(_ power: PowerReading?) -> String {
        switch BatteryPowerSupport.state(isCharging: power?.isCharging ?? false,
                                         externalConnected: power?.externalConnected ?? false,
                                         hasBattery: power?.hasBattery ?? true) {
        case .charging: return l10n.s.powerCharging
        case .externalPower: return l10n.s.powerPluggedIn
        case .onBattery: return l10n.s.powerOnBattery
        case .unavailable: return l10n.s.batteryLabel
        }
    }

    /// External power earns the bolt whether or not a charge is running, so a
    /// Mac held at a limit is not drawn as one on its own battery.
    private var batteryUsageSymbol: String {
        switch BatteryPowerSupport.state(isCharging: monitor.snapshot.power?.isCharging ?? false,
                                         externalConnected: monitor.snapshot.power?.externalConnected ?? false,
                                         hasBattery: monitor.snapshot.power?.hasBattery ?? true) {
        case .charging, .externalPower: return "bolt.fill"
        case .onBattery, .unavailable: return "battery.100"
        }
    }

    private func peripheralIcon(for kind: PeripheralBatteryKind) -> String {
        switch kind {
        case .keyboard: return "keyboard"
        case .mouse: return "computermouse"
        case .trackpad: return "rectangle.and.hand.point.up.left"
        case .audio: return "headphones"
        case .device: return "battery.100"
        }
    }

    private func chargeTint(_ charge: Int) -> Color {
        if charge < 20 { return PanelMetricColor.red(for: colorScheme) }
        if charge < 40 { return PanelPalette.awakeActive(for: colorScheme) }
        return PanelPalette.powerBattery(for: colorScheme)
    }

    private func resetPanelDefaults() {
        PanelLayout.resetItemOrder(key: DefaultsKey.panelPowerOrder)
        powerOrderRaw = ""
        showCharge = true
        showTemperature = true
        pwrSystem = true
        pwrAdapter = true
        pwrBattery = true
        pwrTimeRemaining = true
        pwrHealth = true
        showPeripherals = false
    }

    private func adapterCaption(_ power: PowerReading) -> String {
        if let rated = power.adapterMaxWatts {
            return String(format: l10n.s.powerAdapterMaxFormat, MetricFormat.watts(rated))
        }
        return l10n.s.powerPluggedIn
    }

    private func row(icon: String, color: Color, label: String, value: String, caption: String? = nil,
                     visible: Binding<Bool>, editing: Bool) -> some View {
        HStack(spacing: DS.Space.rowTitleGap) {
            Image(systemName: icon)
                .font(DS.Font.panelFloor)
                .foregroundStyle(color)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: DS.Space.rowTextStack) {
                Text(label)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(Color.primary.opacity(0.74))
                if let caption {
                    Text(caption)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Text(value)
                .font(DS.Font.rowIcon)
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())
                .frame(minWidth: 44, alignment: .trailing)
            if editing {
                PanelInlineHideButton(isVisible: visible)
            }
        }
    }
}

private struct EnergyAppsBreakdown: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var monitor = SystemMonitor.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var accent
    @AppStorage(DefaultsKey.monitorInterval) private var monitorInterval = 2
    @Binding var expanded: Bool
    /// In the popover, the breakdown opens as a cover over the section rather
    /// than growing in place, so the panel height never changes.
    var opensDetail: Bool = false
    @State private var isHovered = false
    @State private var rows: [ProcessUsage] = []
    @State private var loading = false
    @State private var lastRefresh = Date.distantPast
    @State private var requestID = UUID()

    private var showsInlineRows: Bool {
        expanded && !(opensDetail && !notchPresentation)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            Button {
                PanelHaptics.tap()
                if opensDetail && !notchPresentation {
                    expanded = true
                    return
                }
                let toggleExpansion = {
                    expanded.toggle()
                }
                if reduceMotion {
                    toggleExpansion()
                } else {
                    withAnimation(.spring(duration: 0.24, bounce: 0)) {
                        toggleExpansion()
                    }
                }
            } label: {
                if notchPresentation { notchLabel } else { popoverLabel }
            }
            .buttonStyle(TactilePressStyle())
            .onHover { isHovered = $0 }
            .accessibilityLabel(l10n.s.energyAppsTitle)

            if showsInlineRows {
                if rows.isEmpty {
                    Text(loading ? l10n.s.breakdownMeasuring : l10n.s.energyAppsIdle)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, DS.Space.xSmall)
                } else {
                    VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
                        ForEach(rows) { row in
                            ProcessUsageRow(row: row,
                                            value: String(format: "%.1f%%", locale: MetricFormat.locale, row.value),
                                            iconSize: 14, leadingPadding: 4)
                        }
                    }
                }
            }
        }
        .onChange(of: expanded) { _, isExpanded in
            guard !opensDetail || notchPresentation else { return }
            requestID = UUID()
            if isExpanded {
                rows = ProcessUsageService.shared.cachedTop(.energy, limit: 15) ?? []
                refresh()
            } else {
                rows = []
                loading = false
            }
        }
        .onReceive(monitor.$snapshot) { _ in
            guard expanded, !loading,
                  Date().timeIntervalSince(lastRefresh) >= Double(Defaults.sanitizedMonitorInterval(monitorInterval))
            else { return }
            refresh()
        }
        .onDisappear {
            expanded = false
            requestID = UUID()
            rows = []
            loading = false
        }
    }

    /// Popover row: the whole visible row is the hit area, no border or fill.
    private var popoverLabel: some View {
        HStack(spacing: DS.Space.xSmall) {
            Image(systemName: "bolt.fill")
                .font(DS.Font.hudIcon)
                .foregroundStyle(accent)
                .frame(width: 12, alignment: .leading)
            PanelTag(l10n.s.energyAppsTitle, fits: true)
            Spacer(minLength: DS.Space.small)
            Image(systemName: "chevron.right")
                .font(DS.Font.hudIcon)
                .foregroundStyle(HUDInk.idle)
                .rotationEffect(.degrees(expanded ? 90 : 0))
        }
        .padding(.vertical, DS.Space.xxSmall)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var notchLabel: some View {
        HStack(spacing: DS.Space.rowTitleGap) {
            Image(systemName: "bolt.fill")
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(PanelPalette.awakeActive(for: colorScheme))
                .frame(width: 14)
            Text(l10n.s.energyAppsTitle)
                .font(DS.Font.panelBody.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: DS.Space.small)
            Image(systemName: "chevron.right")
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(expanded ? 90 : 0))
        }
        .padding(.horizontal, DS.Space.xSmall)
        .padding(.vertical, DS.Space.xxSmall)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .fill(isHovered ? PanelSurface.rowHoverFill(for: colorScheme) : Color.clear)
        )
        .contentShape(Rectangle())
    }

    private func refresh() {
        lastRefresh = Date()
        loading = true
        let currentRequest = requestID
        let interval = Double(Defaults.sanitizedMonitorInterval(monitorInterval))
        DispatchQueue.global(qos: .utility).async {
            let result = ProcessUsageService.shared.top(.energy, limit: 15, sampleInterval: interval)
            DispatchQueue.main.async {
                guard expanded, requestID == currentRequest else { return }
                loading = false
                if !result.isEmpty || rows.isEmpty { rows = result }
            }
        }
    }
}

/// The energy-app list shown in the popover's detail cover. Same rows as the
/// inline breakdown, with its own fetch so it loads while open.
private struct EnergyAppsList: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.monitorInterval) private var monitorInterval = 2
    @State private var rows: [ProcessUsage] = []
    @State private var loading = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            if rows.isEmpty {
                Text(loading ? l10n.s.breakdownMeasuring : l10n.s.energyAppsIdle)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(rows) { row in
                    ProcessUsageRow(row: row,
                                    value: String(format: "%.1f%%", locale: MetricFormat.locale, row.value),
                                    iconSize: 14, leadingPadding: 0)
                }
            }
        }
        .onAppear {
            rows = ProcessUsageService.shared.cachedTop(.energy, limit: 15) ?? []
            loading = rows.isEmpty
            refresh()
        }
    }

    private func refresh() {
        let interval = Double(Defaults.sanitizedMonitorInterval(monitorInterval))
        DispatchQueue.global(qos: .utility).async {
            let result = ProcessUsageService.shared.top(.energy, limit: 15, sampleInterval: interval)
            DispatchQueue.main.async {
                loading = false
                if !result.isEmpty || rows.isEmpty { rows = result }
            }
        }
    }
}
