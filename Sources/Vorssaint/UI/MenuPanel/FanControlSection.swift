// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import QuartzCore
import SwiftUI

struct FanControlSection: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = FanControlService.shared
    @AppStorage(DefaultsKey.fanControlMode) private var modeRaw = FanControlMode.system.rawValue
    @AppStorage(DefaultsKey.fanControlCoolingLevel) private var coolingLevel =
        FanControlPolicy.defaultCoolingLevel
    @AppStorage(DefaultsKey.fanControlCurves) private var curvesStorage =
        FanControlConfiguration.defaultCurvesStorage
    @AppStorage(DefaultsKey.fanControlResume) private var resume = false
    @AppStorage(DefaultsKey.temperatureUnit) private var temperatureUnit =
        TemperatureUnit.celsius.rawValue
    var collapsible = true
    var fallbackFanSpeeds: [Double] = []

    private var strings: FanControlFeatureStrings {
        FeatureStrings.fanControl(l10n.language)
    }

    var body: some View {
        PanelSection(.fanControl, title: strings.title, collapsible: collapsible) {
            if let preview = previewSnapshot {
                previewCard(preview)
            } else {
                FanControlCardContent(strings: strings,
                                      betaLabel: l10n.s.betaBadge,
                                      snapshot: service.snapshot,
                                      fallbackFanSpeeds: fallbackFanSpeeds,
                                      accessState: service.accessState,
                                      error: service.error,
                                      isWorking: service.isWorking,
                                      systemControlUnconfirmed: service.awaitingSystemControl,
                                      interruption: service.interruption,
                                      mode: modeBinding,
                                      coolingLevel: $coolingLevel,
                                      curves: curvesBinding,
                                      resume: $resume,
                                      temperatureUnit: displayTemperatureUnit,
                                      authorize: service.authorize,
                                      applyConfiguration: service.applyConfiguration,
                                      stopCooling: service.returnToSystem)
                    .panelCard()
                    .onAppear { service.panelDidAppear() }
                    .onDisappear { service.panelDidDisappear() }
                    .onChange(of: resume) { _, _ in service.resumePreferenceDidChange() }
            }
        }
    }

    /// Dev snapshot probe only: fake fans under manual control. Nothing talks
    /// to the helper and no binding writes to preferences.
    private var previewSnapshot: FanControlSnapshot? {
        #if VORSSAINT_DEVELOPMENT
        return PanelSnapshotPreview.fan
        #else
        return nil
        #endif
    }

    private func previewCard(_ preview: FanControlSnapshot) -> some View {
        FanControlCardContent(strings: strings,
                              betaLabel: l10n.s.betaBadge,
                              snapshot: preview,
                              fallbackFanSpeeds: [],
                              accessState: .enabled,
                              error: nil,
                              isWorking: false,
                              systemControlUnconfirmed: false,
                              interruption: nil,
                              mode: .constant(preview.configuration?.mode ?? .manual),
                              coolingLevel: .constant(preview.coolingLevel ?? FanControlPolicy.defaultCoolingLevel),
                              curves: .constant([FanControlConfiguration.defaultCurve]),
                              resume: .constant(false),
                              temperatureUnit: displayTemperatureUnit,
                              authorize: {},
                              applyConfiguration: { _ in },
                              stopCooling: {})
            .panelCard()
    }

    private var modeBinding: Binding<FanControlMode> {
        Binding(
            get: { FanControlMode(rawValue: modeRaw) ?? .system },
            set: { selection in
                modeRaw = selection.rawValue
                if selection == .system { service.forgetResume() }
            }
        )
    }

    private var curvesBinding: Binding<[FanControlCurve]> {
        Binding(
            get: {
                FanControlConfiguration.decodeCurves(curvesStorage)
                    ?? [FanControlConfiguration.defaultCurve]
            },
            set: { curves in
                if let encoded = FanControlConfiguration.encodeCurves(curves) {
                    curvesStorage = encoded
                }
            }
        )
    }

    private var displayTemperatureUnit: TemperatureUnit {
        TemperatureUnit(rawValue: temperatureUnit) ?? .celsius
    }
}

struct FanControlCardContent: View {
    let strings: FanControlFeatureStrings
    let betaLabel: String
    let snapshot: FanControlSnapshot
    let fallbackFanSpeeds: [Double]
    let accessState: FanControlService.AccessState
    let error: FanControlErrorCode?
    let isWorking: Bool
    let systemControlUnconfirmed: Bool
    let interruption: FanControlInterruption?
    @Binding var mode: FanControlMode
    @Binding var coolingLevel: Int
    @Binding var curves: [FanControlCurve]
    @Binding var resume: Bool
    let temperatureUnit: TemperatureUnit
    let authorize: () -> Void
    let applyConfiguration: (FanControlConfiguration) -> Void
    let stopCooling: () -> Void

    @SwiftUI.Environment(\.colorScheme) private var colorScheme
    @SwiftUI.Environment(\.notchPresentation) private var notchPresentation
    @SwiftUI.Environment(\.panelAccent) private var accent
    /// The cooling level under the dragged gauge pointer, until release.
    @State private var dragLevel: Int?
    /// The choice the gauge shows while the helper and the fans catch up.
    @State private var chosen: ChosenSpeed? = ChosenSpeed.latest
    /// The curve editor is a cover over the card, not an inline section.
    @State private var showCurveCover = false

    var body: some View {
        if notchPresentation {
            notchBody
        } else {
            hudBody
        }
    }

    /// The island keeps the instrument tiles; the popover uses `hudBody`.
    private var notchBody: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            statusHeader

            if !fallbackFanSpeeds.isEmpty,
               snapshot.fans.isEmpty || error == .helperUnavailable {
                fallbackFanRows
            } else if !snapshot.fans.isEmpty {
                fanRows
            }

            if error != .helperUnavailable, error != .controlFailed {
                temperatureSummary
            }

            if let message = stateMessage {
                stateBanner(message)
            }

            if canConfigure {
                modePicker
                switch mode {
                case .system:
                    EmptyView()
                case .manual:
                    manualControl
                case .curve:
                    FanControlCurveEditor(strings: strings,
                                          curves: $curves,
                                          snapshot: snapshot,
                                          temperatureUnit: temperatureUnit,
                                          disabled: isWorking)
                    if !curveCanRun {
                        Text(strings.curveUnavailable)
                            .font(DS.Font.panelFloor)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            action

            if canConfigure, mode != .system {
                Toggle(strings.resumeAfterRestart, isOn: $resume)
                    .font(DS.Font.sectionHeader)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
            }
        }
    }

    @ViewBuilder
    private var temperatureSummary: some View {
        let readings = snapshot.temperatures ?? []
        let targets: [(source: FanControlTemperatureSource, short: String, name: String)] = [
            (.hottestSoC, "SoC", strings.hottestSoC),
            (.hottestCPU, "CPU", strings.hottestCPU),
            (.hottestGPU, "GPU", strings.hottestGPU)
        ]

        let tiles: [(id: FanControlTemperatureSource, short: String, name: String, celsius: Double?, value: String)] = targets.compactMap { target in
            if let reading = readings.first(where: { $0.source == target.source }) {
                return (target.source,
                        target.short,
                        target.name,
                        reading.celsius,
                        MetricFormat.temperature(reading.celsius, unit: temperatureUnit))
            }
            if target.source == .hottestGPU, snapshot.gpuPoweredDown == true {
                return (target.source, target.short, target.name, nil, strings.gpuIdle)
            }
            return nil
        }

        if !tiles.isEmpty {
            HStack(spacing: DS.Space.xSmall) {
                ForEach(tiles, id: \.id) { tile in
                    FanThermalTile(shortLabel: tile.short,
                                   localizedName: tile.name,
                                   celsius: tile.celsius,
                                   formattedValue: tile.value)
                }
            }
        }
    }

    private func stateBanner(_ message: String) -> some View {
        let tint: Color = messageIsError
            ? FanTelemetryTheme.red(for: colorScheme)
            : FanTelemetryTheme.fan(for: colorScheme)
        let iconName: String = {
            if messageIsError { return "exclamationmark.triangle.fill" }
            if error == .authorizationRequired
                || accessState == .notRegistered
                || accessState == .requiresApproval {
                return "lock.fill"
            }
            return "info.circle.fill"
        }()

        return HStack(alignment: .top, spacing: DS.Space.xSmall) {
            Image(systemName: iconName)
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(messageIsError ? tint : .secondary)
                .padding(.top, 1)
                .accessibilityHidden(true)

            Text(message)
                .font(DS.Font.panelFloor)
                .foregroundStyle(messageIsError ? tint : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, DS.Space.small)
        .padding(.vertical, DS.Space.xSmall)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .fill(messageIsError ? tint.opacity(0.10) : FanTelemetryTheme.tileFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .strokeBorder(
                    messageIsError ? tint.opacity(0.26) : FanTelemetryTheme.tileBorder(for: colorScheme),
                    lineWidth: 0.7
                )
        )
    }

    private var modePicker: some View {
        Picker(strings.mode, selection: $mode) {
            Text(strings.systemControl).tag(FanControlMode.system)
            Text(strings.manualControl).tag(FanControlMode.manual)
            Text(strings.customCurve).tag(FanControlMode.curve)
        }
        .pickerStyle(.segmented)
        .controlSize(.small)
        .disabled(isWorking)
    }

    private var manualControl: some View {
        let cyan = FanTelemetryTheme.fan(for: colorScheme)
        let presets = [25, 50, 75, 100]

        return VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            HStack(spacing: DS.Space.xSmall) {
                Text(strings.coolingIntensity)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(selectedCoolingLevel)%")
                    .font(DS.Font.panelFloorEmphasis.monospacedDigit())
                    .foregroundStyle(cyan)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(cyan.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(cyan.opacity(0.28), lineWidth: 0.6))
            }

            Slider(value: coolingLevelBinding,
                   in: Double(FanControlPolicy.minimumCoolingLevel)...Double(FanControlPolicy.maximumCoolingLevel),
                   step: Double(FanControlPolicy.coolingLevelStep))
                .controlSize(.small)
                .tint(cyan)
                .disabled(isWorking)

            HStack(spacing: DS.Space.xSmall) {
                ForEach(presets, id: \.self) { preset in
                    let isSelected = selectedCoolingLevel == preset
                    Button {
                        coolingLevel = preset
                        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                    } label: {
                        Text("\(preset)%")
                            .font(DS.Font.panelFloorEmphasis.monospacedDigit())
                            .foregroundStyle(isSelected ? cyan : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                                    .fill(isSelected ? cyan.opacity(0.16) : FanTelemetryTheme.tileFill(for: colorScheme))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                                    .strokeBorder(
                                        isSelected ? cyan.opacity(0.42) : FanTelemetryTheme.tileBorder(for: colorScheme),
                                        lineWidth: 0.7
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(isWorking)
                }
            }
        }
    }

    private var statusHeader: some View {
        let cooling = snapshot.isCooling && !systemControlUnconfirmed
        let cyan = FanTelemetryTheme.fan(for: colorScheme)
        let badgeTint = systemControlUnconfirmed
            ? FanTelemetryTheme.amber(for: colorScheme)
            : cyan

        return HStack(spacing: DS.Space.small) {
            FanTurbineDial(rpm: primaryRPM, isCooling: cooling, size: 38)

            Text(statusText)
                .font(DS.Font.panelTitle.monospacedDigit())
                .foregroundStyle(cooling ? cyan : .primary)
                .lineLimit(2)
                .accessibilityIdentifier("fanControl.status")

            Spacer(minLength: DS.Space.xSmall)

            HStack(spacing: DS.Space.xSmall) {
                Text(betaLabel)
                    .font(DS.Font.badge)
                    .foregroundStyle(badgeTint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(badgeTint.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(badgeTint.opacity(0.28), lineWidth: 0.6))
            }
        }
    }

    @ViewBuilder
    private var fanRows: some View {
        if snapshot.fans.count == 2 {
            HStack(spacing: DS.Space.xSmall) {
                ForEach(snapshot.fans) { fan in
                    fanTile(for: fan, compact: true)
                }
            }
        } else {
            VStack(spacing: DS.Space.xSmall) {
                ForEach(snapshot.fans) { fan in
                    fanTile(for: fan, compact: false)
                }
            }
        }
    }

    @ViewBuilder
    private var fallbackFanRows: some View {
        if fallbackFanSpeeds.count == 2 {
            HStack(spacing: DS.Space.xSmall) {
                ForEach(fallbackFanSpeeds.indices, id: \.self) { index in
                    fallbackFanTile(index: index, rpm: fallbackFanSpeeds[index], compact: true)
                }
            }
        } else {
            VStack(spacing: DS.Space.xSmall) {
                ForEach(fallbackFanSpeeds.indices, id: \.self) { index in
                    fallbackFanTile(index: index, rpm: fallbackFanSpeeds[index], compact: false)
                }
            }
        }
    }

    private func fanTile(for fan: FanControlFanReading, compact: Bool) -> some View {
        let name = String(format: strings.fanNameFormat, fan.index + 1)
        let currentText = String(format: strings.currentRPMFormat, Int(fan.actualRPM.rounded()))
        let targetText = fan.isManuallyControlled
            ? String(format: strings.targetRPMFormat, Int(fan.targetRPM.rounded()))
            : nil
        let targetPill = targetText.map { compactTargetLabel($0) }
        let accessibilityValue = [currentText, targetText]
            .compactMap { $0 }
            .joined(separator: ", ")

        return FanTachometerTile(
            name: name,
            rpm: fan.actualRPM,
            minimumRPM: fan.minimumRPM,
            maximumRPM: fan.maximumRPM,
            targetRPM: fan.isManuallyControlled ? fan.targetRPM : nil,
            rpmUnit: rpmUnitLabel,
            targetLabel: targetPill,
            compact: compact,
            accessibilityValueText: accessibilityValue,
            interactiveLevel: (canConfigure && mode == .manual && !isWorking) ? $coolingLevel : nil
        )
    }

    private func fallbackFanTile(index: Int, rpm: Double, compact: Bool) -> some View {
        let name = String(format: strings.fanNameFormat, index + 1)
        let currentText = String(format: strings.currentRPMFormat, Int(rpm.rounded()))

        return FanTachometerTile(
            name: name,
            rpm: rpm,
            minimumRPM: 0,
            maximumRPM: 6000,
            targetRPM: nil,
            rpmUnit: rpmUnitLabel,
            targetLabel: nil,
            compact: compact,
            accessibilityValueText: currentText
        )
    }

    private var rpmUnitLabel: String {
        let unit = strings.rpmFormat
            .replacingOccurrences(of: "%d", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return unit.isEmpty ? "RPM" : unit
    }

    private func compactTargetLabel(_ fullTargetText: String) -> String {
        let unit = rpmUnitLabel
        let suffix = " " + unit
        if fullTargetText.hasSuffix(suffix) {
            return String(fullTargetText.dropLast(suffix.count))
        }
        return fullTargetText
    }

    private var primaryRPM: Double {
        if let maxFanRPM = snapshot.fans.map(\.actualRPM).max() {
            return maxFanRPM
        }
        if !fallbackFanSpeeds.isEmpty, snapshot.fans.isEmpty || error == .helperUnavailable {
            return fallbackFanSpeeds.max() ?? 0
        }
        return 0
    }

    @ViewBuilder
    private var action: some View {
        let cyan = FanTelemetryTheme.fan(for: colorScheme)

        if error == .noFans || error == .unsupportedHardware || error == .alreadyControlled {
            EmptyView()
        } else if accessState == .notRegistered, !snapshot.fans.isEmpty {
            prominentActionButton(strings.allowControl, tint: cyan, action: authorize)
        } else if accessState == .requiresApproval, !snapshot.fans.isEmpty {
            prominentActionButton(strings.openSettings, tint: cyan, action: authorize)
        } else if accessState == .enabled, controlsCanAppear {
            switch mode {
            case .system:
                if snapshot.isCooling {
                    prominentActionButton(strings.returnToSystem, tint: cyan) {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        stopCooling()
                    }
                    .disabled(isWorking)
                }
            case .manual:
                prominentActionButton(strings.applyManual, tint: cyan) {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    coolingLevel = selectedCoolingLevel
                    applyConfiguration(.manual(level: selectedCoolingLevel))
                }
                .disabled(isWorking || systemControlUnconfirmed)
            case .curve:
                prominentActionButton(strings.applyCurve, tint: cyan) {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    applyConfiguration(.curve(curves))
                }
                .disabled(isWorking || systemControlUnconfirmed || !curveCanRun)
            }
        }
    }

    private func prominentActionButton(_ title: String,
                                       tint: Color,
                                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Font.panelBody.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 3)
        }
        .buttonStyle(.borderedProminent)
        .tint(tint)
        .controlSize(.small)
        .accessibilityLabel(title)
    }

    private var statusText: String {
        if systemControlUnconfirmed { return strings.controlUnconfirmed }
        guard snapshot.isCooling else { return strings.systemControl }
        let level = snapshot.coolingLevel ?? FanControlPolicy.defaultCoolingLevel
        switch snapshot.configuration?.mode ?? .manual {
        case .system:
            return strings.systemControl
        case .manual:
            return "\(strings.manualControl) · \(level)%"
        case .curve:
            let activeCurves = snapshot.configuration?.curves ?? []
            let temperature = activeCurves.count == 1
                ? snapshot.temperatures?.first { $0.source == activeCurves[0].sensor }?.celsius
                : nil
            if let temperature {
                return "\(strings.customCurve) · \(MetricFormat.temperature(temperature, unit: temperatureUnit)) · \(level)%"
            }
            return "\(strings.customCurve) · \(level)%"
        }
    }

    private var stateMessage: String? {
        if error == .noFans { return strings.noFans }
        if accessState == .unavailable { return strings.unsupported }
        switch error {
        case .alreadyControlled: return strings.alreadyControlled
        case .unsupportedHardware: return strings.unsupported
        case .helperUnavailable: return strings.helperUnavailable
        case .controlFailed where !systemControlUnconfirmed: return strings.failed
        case .authorizationRequired: return strings.approvalCaption
        case .controlFailed, .noFans, .none: break
        }
        if accessState == .notRegistered, !snapshot.fans.isEmpty { return strings.approvalCaption }
        if accessState == .requiresApproval { return strings.approvalCaption }
        if systemControlUnconfirmed { return strings.awaitingSystemControl }
        guard !snapshot.isCooling else { return nil }
        switch interruption {
        case .dismissed: return nil
        case .applyFailed: return strings.applyFailed
        case .resumeFailed: return strings.failed
        case .stopped(nil): return strings.controlStopped
        case .stopped(.temperatureUnavailable): return strings.temperatureUnavailable
        case .stopped: return strings.safetyStopped
        case nil: return snapshot.stopReason == nil ? nil : strings.controlStopped
        }
    }

    private var messageIsError: Bool {
        switch error {
        case .alreadyControlled, .unsupportedHardware, .helperUnavailable, .controlFailed:
            return true
        default:
            break
        }
        switch interruption {
        case .stopped, .applyFailed, .resumeFailed: return !snapshot.isCooling
        case .dismissed, .none: return false
        }
    }

    private var controlsCanAppear: Bool {
        !snapshot.fans.isEmpty
            && (error == nil || error == .controlFailed || snapshot.isCooling)
    }

    private var canConfigure: Bool {
        controlsCanAppear && accessState == .enabled
    }

    private var selectedCoolingLevel: Int {
        let clamped = min(max(coolingLevel, FanControlPolicy.minimumCoolingLevel),
                          FanControlPolicy.maximumCoolingLevel)
        let remainder = clamped % FanControlPolicy.coolingLevelStep
        return remainder == 0 ? clamped : clamped + FanControlPolicy.coolingLevelStep - remainder
    }

    private var coolingLevelBinding: Binding<Double> {
        Binding(
            get: { Double(selectedCoolingLevel) },
            set: {
                let next = Int($0.rounded())
                if next != selectedCoolingLevel {
                    NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                }
                coolingLevel = next
            }
        )
    }

    private var curveCanRun: Bool {
        guard FanControlPolicy.validCurves(curves) else { return false }
        let available = snapshot.availableTemperatureSources
        return curves.allSatisfy { available.contains($0.sensor) }
    }

    // MARK: Popover HUD

    /// The gauge is the whole control. Drag it to set a manual speed, tap it
    /// to hand the fans back to the system; the curve editor opens from the
    /// button under the grid. The gauge reads live RPM, except right after a
    /// choice, when it shows the chosen speed until the fans are near it.
    private var hudBody: some View {
        VStack(alignment: .leading, spacing: DS.Space.heroGap) {
            VStack(alignment: .leading, spacing: DS.Space.large) {
                hero

                // An earlier failure is stale once a new choice is on its way.
                if shownChoice == nil, let message = stateMessage {
                    hudStateMessage(message)
                }
            }

            VStack(alignment: .leading, spacing: DS.Space.large) {
                PanelMetaGrid(items: metaItems)

                hudAction

                if canConfigure {
                    flatActionButton(strings.customCurveButton, filled: false, enabled: true) {
                        PanelHaptics.tap()
                        showCurveCover = true
                    }
                }
            }
        }
        .overlay {
            if showCurveCover, canConfigure {
                PanelDetailCover(title: strings.customCurve,
                                 onClose: { showCurveCover = false }) {
                    curveCoverContent
                }
            }
        }
        .onChange(of: canConfigure) { _, can in
            if !can { showCurveCover = false }
        }
        .background(alignment: .top) {
            // Drawn clear, not hidden, so it stays in the accessibility tree.
            Text(statusText)
                .font(DS.Font.hudLabel)
                .foregroundStyle(Color.clear)
                .lineLimit(1)
                .allowsHitTesting(false)
                .accessibilityIdentifier("fanControl.status")
        }
    }

    private var curveCoverContent: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            FanControlCurveEditor(strings: strings,
                                  curves: $curves,
                                  snapshot: snapshot,
                                  temperatureUnit: temperatureUnit,
                                  disabled: false)
            if !curveCanRun {
                Text(strings.curveUnavailable)
                    .font(DS.Font.hudLabel)
                    .foregroundStyle(PanelAccent.critical)
                    .fixedSize(horizontal: false, vertical: true)
            }
            flatActionButton(strings.applyCurve, filled: true,
                             enabled: !systemControlUnconfirmed && curveCanRun) {
                PanelHaptics.align()
                if mode != .curve { mode = .curve }
                applyConfiguration(.curve(curves))
                show(.curve, level: curveLevel)
                showCurveCover = false
            }
            HStack(spacing: DS.Space.small) {
                PanelTag(strings.resumeAfterRestart, color: HUDInk.secondary, lines: 2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DS.Space.small)
                Toggle(strings.resumeAfterRestart, isOn: $resume)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(accent)
            }
        }
    }

    private var isAppControlling: Bool {
        snapshot.isCooling && !systemControlUnconfirmed
    }

    private var usesFallbackFans: Bool {
        !fallbackFanSpeeds.isEmpty && (snapshot.fans.isEmpty || error == .helperUnavailable)
    }

    private var fanReadings: [(rpm: Double, maximum: Double)] {
        if usesFallbackFans {
            return fallbackFanSpeeds.map { (rpm: $0, maximum: 6000.0) }
        }
        return snapshot.fans.map { (rpm: $0.actualRPM, maximum: $0.maximumRPM) }
    }

    private var averageRPM: Double? {
        let readings = fanReadings
        guard !readings.isEmpty else { return nil }
        let average = readings.map { $0.rpm }.reduce(0, +) / Double(readings.count)
        return average.isFinite ? average : nil
    }

    private var heroValue: Double? {
        let readings = fanReadings
        guard let current = averageRPM else { return nil }
        let maximum = readings.map { $0.maximum }.reduce(0, +) / Double(readings.count)
        guard maximum.isFinite, maximum > 1 else { return nil }
        return min(1, max(0, current / maximum))
    }

    private var heroReadout: String? {
        guard let average = averageRPM else { return nil }
        let rounded = Int(average.rounded())
        return rounded > 0 ? "\(rounded)" : nil
    }

    /// System-managed fans light the dial blue; a custom speed (manual or
    /// curve) runs the Keep Awake ramp from green through amber to red.
    private var fanTint: Color {
        if let level = dragLevel { return PanelGaugeRamp.color(for: Double(level) / 100) }
        if let choice = shownChoice {
            guard choice.mode != .system else { return FanTelemetryTheme.fan(for: colorScheme) }
            return PanelGaugeRamp.color(for: Double(choice.level) / 100)
        }
        if isAppControlling {
            let level = snapshot.coolingLevel ?? FanControlPolicy.defaultCoolingLevel
            return PanelGaugeRamp.color(for: Double(level) / 100)
        }
        return FanTelemetryTheme.fan(for: colorScheme)
    }

    /// The target fan speed for a cooling level.
    private func targetRPM(_ level: Int) -> Double? {
        guard let range = fanRange else { return nil }
        return range.minimum + (range.maximum - range.minimum) * Double(level) / 100
    }

    /// The speed on the gauge instead of the live one: under the dragged
    /// pointer, or just chosen. Nil shows live RPM.
    private var pickedRPM: Double? {
        if let level = dragLevel { return targetRPM(level) }
        return shownChoice?.rpm
    }

    private var hero: some View {
        let picked = pickedRPM
        let readout = picked.map { rpmText($0) } ?? heroReadout
        return HeroGauge(value: picked.map(dialFraction) ?? heroValue,
                         isOn: picked != nil || isAppControlling || averageRPM != nil,
                         readout: readout,
                         unit: readout != nil ? rpmUnitLabel : nil,
                         caption: dragLevel != nil ? strings.manualControl : nil,
                         scale: heroScale,
                         tint: fanTint,
                         accessibilityLabel: strings.title,
                         accessibilityValue: readout.map { "\($0) \(rpmUnitLabel)" },
                         action: heroAction,
                         drag: canDragSpeed ? HeroGauge.Drag(changed: dragSpeed, ended: commitDraggedSpeed) : nil)
            .disabled(systemControlUnconfirmed && accessState == .enabled && !snapshot.isCooling)
            .frame(maxWidth: .infinity)
    }

    /// Authorize, or hand the fans back to the system on a tap.
    private var heroAction: (() -> Void)? {
        if error == .noFans || error == .unsupportedHardware || error == .alreadyControlled {
            return nil
        }
        if accessState == .notRegistered || accessState == .requiresApproval {
            return snapshot.fans.isEmpty ? nil : authorize
        }
        guard accessState == .enabled, controlsCanAppear else { return nil }
        return {
            let wasSystem = mode == .system && !snapshot.isCooling
            if mode != .system { mode = .system }
            guard !wasSystem else { return }
            stopCooling()
            show(.system, level: 0)
        }
    }

    private var canDragSpeed: Bool {
        canConfigure && !systemControlUnconfirmed && !usesFallbackFans
    }

    /// Average fan range, for mapping a cooling level onto the RPM dial.
    private var fanRange: (minimum: Double, maximum: Double)? {
        guard !snapshot.fans.isEmpty else { return nil }
        let count = Double(snapshot.fans.count)
        let minimum = snapshot.fans.map(\.minimumRPM).reduce(0, +) / count
        let maximum = snapshot.fans.map(\.maximumRPM).reduce(0, +) / count
        guard minimum.isFinite, maximum.isFinite, maximum > minimum, maximum > 1 else { return nil }
        return (minimum, maximum)
    }

    /// Where a target RPM sits on the dial, so the needle lands on the speed
    /// the fans will reach.
    private func dialFraction(_ rpm: Double) -> Double {
        guard let range = fanRange else { return 0 }
        return min(1, max(0, rpm / range.maximum))
    }

    /// Snaps the dragged fraction to a level in 10 percent detents.
    private func dragSpeed(_ fraction: Double) {
        var raw = fraction * 100
        if let range = fanRange {
            raw = (fraction * range.maximum - range.minimum) / (range.maximum - range.minimum) * 100
        }
        let level = min(FanControlPolicy.maximumCoolingLevel,
                        max(FanControlPolicy.minimumCoolingLevel, Int((raw / 10).rounded()) * 10))
        guard level != dragLevel else { return }
        PanelHaptics.detent()
        dragLevel = level
    }

    private func commitDraggedSpeed() {
        guard let level = dragLevel else { return }
        dragLevel = nil
        applyManual(level: level)
    }

    /// Switches to Manual and applies it through the normal apply path.
    private func applyManual(level: Int) {
        PanelHaptics.align()
        if mode != .manual { mode = .manual }
        coolingLevel = level
        applyConfiguration(.manual(level: level))
        show(.manual, level: level)
    }

    /// The level the chosen curves ask for at the current temperatures.
    private var curveLevel: Int {
        FanControlPolicy.curveCoolingLevel(curves: curves,
                                           temperatures: snapshot.temperatures ?? [],
                                           gpuPoweredDown: snapshot.gpuPoweredDown == true)
            ?? snapshot.coolingLevel
            ?? selectedCoolingLevel
    }

    /// Puts a choice on the gauge at once; the helper and the fans follow.
    private func show(_ mode: FanControlMode, level: Int) {
        let choice = ChosenSpeed(mode: mode, level: level,
                                 rpm: mode == .system ? nil : targetRPM(level))
        ChosenSpeed.latest = choice
        chosen = choice
    }

    /// The choice still on the gauge, or nil once live readings take over.
    private var shownChoice: ChosenSpeed? {
        guard let chosen else { return nil }
        let failed = error != nil || systemControlUnconfirmed
        return chosen.isShown(over: snapshot, isWorking: isWorking, failed: failed) ? chosen : nil
    }

    /// The last speed the user picked. It stands in for live readings while
    /// the helper applies it and the fans spin up, and is judged only when the
    /// card redraws for a new snapshot, so it needs no timer. Once dropped it
    /// never comes back, so the needle cannot flip between the two.
    final class ChosenSpeed {
        /// From the helper's reply to giving up on the fans getting close.
        static let spinUpLimit: TimeInterval = 15
        /// From the choice itself, whatever the helper does.
        static let totalLimit: TimeInterval = 40
        /// Share of the fan range that counts as arrived.
        static let arrival = 0.06
        /// Outlives the card, so a tab switch during an apply shows no old value.
        static var latest: ChosenSpeed?

        let mode: FanControlMode
        private(set) var level: Int
        private(set) var rpm: Double?
        private let chosenAt: TimeInterval
        private var wasSent = false
        private var acceptedAt: TimeInterval?
        private var isDropped = false

        init(mode: FanControlMode, level: Int, rpm: Double?, now: TimeInterval = CACurrentMediaTime()) {
            self.mode = mode
            self.level = level
            self.rpm = rpm
            chosenAt = now
        }

        func isShown(over snapshot: FanControlSnapshot, isWorking: Bool, failed: Bool,
                     now: TimeInterval = CACurrentMediaTime()) -> Bool {
            guard !isDropped else { return false }
            if isWorking { wasSent = true }
            // Until the request shows up, the readings predate the choice.
            guard wasSent || now - chosenAt >= 1 else { return true }
            if failed || now - chosenAt >= Self.totalLimit {
                isDropped = true
            } else if !isWorking {
                isDropped = hasArrived(snapshot, now: now)
            }
            return !isDropped
        }

        /// The helper has answered, so the snapshot now describes this choice.
        private func hasArrived(_ snapshot: FanControlSnapshot, now: TimeInterval) -> Bool {
            guard mode != .system, snapshot.isCooling, !snapshot.fans.isEmpty else { return true }
            let accepted = acceptedAt ?? now
            acceptedAt = accepted
            // The helper's own target wins: a curve may have moved meanwhile.
            level = snapshot.coolingLevel ?? level
            let targets = snapshot.fans.filter { $0.isManuallyControlled }.map { $0.targetRPM }
            if !targets.isEmpty { rpm = targets.reduce(0, +) / Double(targets.count) }
            guard let rpm, now - accepted < Self.spinUpLimit else { return true }
            let count = Double(snapshot.fans.count)
            let live = snapshot.fans.map { $0.actualRPM }.reduce(0, +) / count
            let range = snapshot.fans.map { $0.maximumRPM - $0.minimumRPM }.reduce(0, +) / count
            return abs(live - rpm) <= range * Self.arrival
        }
    }

    private func hudStateMessage(_ message: String) -> some View {
        let iconName: String = {
            if messageIsError { return "exclamationmark.triangle.fill" }
            if error == .authorizationRequired
                || accessState == .notRegistered
                || accessState == .requiresApproval {
                return "lock.fill"
            }
            return "info.circle.fill"
        }()
        let tint: Color = messageIsError ? PanelAccent.critical : HUDInk.secondary

        return HStack(alignment: .top, spacing: DS.Space.xSmall) {
            Image(systemName: iconName)
                .font(DS.Font.hudIcon)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(message)
                .font(messageIsError ? DS.Font.hudLabel : DS.Font.panelFloor)
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rpmText(_ value: Double) -> String {
        value.isFinite ? "\(Int(value.rounded()))" : "\u{2014}"
    }

    private var targetValue: String {
        if let choice = shownChoice {
            return choice.rpm.map { rpmText($0) } ?? "\u{2014}"
        }
        guard isAppControlling else { return "\u{2014}" }
        let targets = snapshot.fans.filter { $0.isManuallyControlled }.map { $0.targetRPM }
        guard !targets.isEmpty else { return "\u{2014}" }
        return rpmText(targets.reduce(0, +) / Double(targets.count))
    }

    /// Same cell as the System grid's temperatures: thermometer and the chip name.
    private func temperatureItem(label: String,
                                 help: String,
                                 source: FanControlTemperatureSource) -> PanelMetaItem {
        if let reading = (snapshot.temperatures ?? []).first(where: { $0.source == source }) {
            return PanelMetaItem(icon: "thermometer.medium",
                                 label: label,
                                 value: MetricFormat.temperature(reading.celsius, unit: temperatureUnit),
                                 valueColor: reading.celsius >= 78 ? PanelAccent.critical : nil,
                                 help: help)
        }
        if source == .hottestGPU, snapshot.gpuPoweredDown == true {
            return PanelMetaItem(icon: "thermometer.medium", label: label, value: strings.gpuIdle,
                                 help: help, dimmed: true)
        }
        return PanelMetaItem(icon: "thermometer.medium", label: label, value: "\u{2014}",
                             help: help, dimmed: true)
    }

    /// The status line above already names the running mode and level, so the
    /// grid carries target, temperatures and per-fan speeds only.
    private var metaItems: [PanelMetaItem] {
        let dash = "\u{2014}"
        var items = [
            PanelMetaItem(label: strings.hudTarget, value: targetValue,
                          help: compactTargetHelp, dimmed: targetValue == dash),
            temperatureItem(label: strings.hudCPU, help: strings.hottestCPU, source: .hottestCPU),
            temperatureItem(label: strings.hudGPU, help: strings.hottestGPU, source: .hottestGPU)
        ]
        let readings = fanReadings
        let maxLabel = strings.hudMax + " " + rpmUnitLabel
        if readings.count >= 2 {
            for index in 0..<2 {
                items.append(PanelMetaItem(icon: "fanblades",
                                           label: String(format: strings.fanNameFormat, index + 1),
                                           value: rpmText(readings[index].rpm)))
            }
            let maximum = readings.map { $0.maximum }.reduce(0, +) / Double(readings.count)
            items.append(PanelMetaItem(label: maxLabel, value: rpmText(maximum)))
        } else if let only = readings.first {
            if usesFallbackFans {
                items.append(PanelMetaItem(icon: "fanblades",
                                           label: String(format: strings.fanNameFormat, 1),
                                           value: rpmText(only.rpm)))
            } else {
                items.append(PanelMetaItem(label: maxLabel, value: rpmText(only.maximum)))
            }
        }
        return items
    }

    private var compactTargetHelp: String {
        targetValue == "\u{2014}" ? strings.systemControl : String(format: strings.targetRPMFormat, Int(targetValue) ?? 0)
    }

    /// "0" and the top of the fan range in thousands ("6K"), under the hero's arc ends.
    private var heroScale: (start: String, end: String)? {
        let readings = fanReadings
        guard !readings.isEmpty else { return nil }
        let maximum = readings.map { $0.maximum }.reduce(0, +) / Double(readings.count)
        guard maximum.isFinite, maximum >= 1000 else { return nil }
        let thousands = maximum / 1000
        let rounded = (thousands * 10).rounded() / 10
        let text = rounded == rounded.rounded()
            ? String(format: "%.0fK", rounded)
            : String(format: "%.1fK", locale: MetricFormat.locale, rounded)
        return ("0", text)
    }

    @ViewBuilder
    private var hudAction: some View {
        if error == .noFans || error == .unsupportedHardware || error == .alreadyControlled {
            EmptyView()
        } else if accessState == .notRegistered, !snapshot.fans.isEmpty {
            flatActionButton(strings.allowControl, filled: true, enabled: true, action: authorize)
        } else if accessState == .requiresApproval, !snapshot.fans.isEmpty {
            flatActionButton(strings.openSettings, filled: true, enabled: true, action: authorize)
        }
    }

    private func flatActionButton(_ title: String,
                                  filled: Bool,
                                  enabled: Bool,
                                  action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Font.hudLabel)
                .tracking(0.5)
                .textCase(.uppercase)
                .foregroundStyle(filled ? HUDInk.onAccent : accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.xSmall)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .fill(filled ? accent : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(title)
    }
}
