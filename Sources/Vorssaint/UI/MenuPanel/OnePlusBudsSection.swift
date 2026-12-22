// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The "OnePlus Buds" tab, popover only: the buds and their case with the
/// charge of each, noise control, two switches, the equalizer and the Mac's
/// sound output.
struct OnePlusBudsSection: View {
    private typealias Codec = OnePlusBudsProtocol

    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var buds = OnePlusBudsService.shared
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var equalizerIsOpen = false
    @State private var outputIsOpen = false
    @State private var viewer = UUID()
    var collapsible = true

    private var strings: OnePlusBudsStrings { FeatureStrings.onePlusBuds(l10n.language) }
    private var hud: KeepAwakeHUDStrings { FeatureStrings.keepAwakeHUD(l10n.language) }
    private var isConnected: Bool { buds.phase == .connected }

    /// A short reconnect keeps the last readings on screen instead of
    /// swapping the whole tab out and back.
    private var showsControls: Bool {
        isConnected || ((buds.phase == .connecting || buds.phase == .idle) && buds.hasReading)
    }

    var body: some View {
        PanelSection(.buds, title: PanelSectionID.buds.title(l10n.s), collapsible: collapsible) {
            VStack(alignment: .leading, spacing: DS.Space.large) {
                // One model in every state, so the buds light up in place.
                hero
                if showsControls {
                    controls
                        .disabled(!isConnected)
                        .transition(.panelReveal)
                } else {
                    disconnected
                        .transition(.opacity)
                }
                if !outputs.isEmpty { outputRow }
            }
            .frame(maxWidth: .infinity)
            .animation(reduceMotion ? nil : .panelReveal, value: showsControls)
            .panelCard(interactive: false)
        }
        .onAppear {
            updateVisibility(panelFocus.popoverIsVisible)
            mixer.refreshApps()
        }
        .onChange(of: panelFocus.popoverIsVisible) { _, visible in updateVisibility(visible) }
        .onDisappear { buds.setVisible(false, viewer: viewer) }
    }

    /// The popover keeps its content after closing, so being on screen takes both.
    private func updateVisibility(_ popoverVisible: Bool) {
        buds.setVisible(popoverVisible, viewer: viewer)
        if !popoverVisible {
            equalizerIsOpen = false
            outputIsOpen = false
        }
    }

    // MARK: Hero

    /// Each object stands over its own charge, so nothing has to be labelled
    /// left or right.
    private var hero: some View {
        VStack(spacing: DS.Space.xxSmall) {
            BudsModelView(pose: .set, isLit: isConnected,
                          caseIsCharging: buds.batteries.caseBattery?.charging == true)
                .frame(height: 124)
                .accessibilityHidden(true)
            if showsControls {
                HStack(spacing: 0) {
                    charge(strings.left, buds.batteries.left)
                    charge(strings.caseLabel, buds.batteries.caseBattery)
                    charge(strings.right, buds.batteries.right)
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func charge(_ name: String, _ battery: OnePlusBudsProtocol.Battery?) -> some View {
        let charging = battery?.charging == true
        let low = battery.map { isLow($0.level) } ?? false
        let ink: InstrumentInk = battery == nil ? .engraved : .reading(low ? PanelAccent.critical : nil)
        return HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text(battery.map { "\($0.level)" } ?? "\u{2014}")
                .font(DS.Font.hudMetaValue)
                .instrumentInk(ink)
                .contentTransition(.numericText())
            if battery != nil {
                Text("%")
                    .font(DS.Font.hudLabel)
                    .foregroundStyle(HUDInk.secondary)
            }
        }
        // Hung off the number, so charging never pushes it off center.
        .overlay(alignment: .leading) {
            if charging {
                Image(systemName: "bolt.fill")
                    .font(DS.Font.hudIcon)
                    .foregroundStyle(accent)
                    .offset(x: -13)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .panelTooltip(name, [FeatureStrings.panelHelp(l10n.language).charge, charging ? strings.charging : nil]
            .compactMap { $0 }.joined(separator: " "))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue([battery.map { "\($0.level)%" }, charging ? strings.charging : nil]
            .compactMap { $0 }.joined(separator: ", "))
    }

    // MARK: Connected

    private var controls: some View {
        VStack(alignment: .leading, spacing: DS.Space.xLarge) {
            noiseControl
            PanelMetaGrid(items: [
                featureItem(strings.dual, .dualConnection, icon: "laptopcomputer.and.iphone",
                            isOn: buds.dualConnection, help: strings.dualHelp),
                featureItem(strings.game, .gameMode, icon: "gamecontroller",
                            isOn: buds.gameMode, help: strings.gameHelp),
            ], columns: 2)
            PanelDisclosure(title: strings.equalizer, icon: "slider.vertical.3", isOpen: $equalizerIsOpen) {
                rowValue(presetTitle)
            } content: {
                equalizerPage
            }
        }
    }

    private func rowValue(_ text: String) -> some View {
        Text(text)
            .font(DS.Font.panelTitle)
            .foregroundStyle(HUDInk.primary)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    private func isLow(_ level: Int) -> Bool { level < 20 }

    private func shortName(_ mode: OnePlusBudsProtocol.NoiseMode) -> String {
        switch mode {
        case .cancellation: return strings.cancellation
        case .off: return hud.off
        case .transparency: return strings.transparency
        }
    }

    private func modeHelp(_ mode: OnePlusBudsProtocol.NoiseMode) -> String {
        let explained = FeatureStrings.panelHelp(l10n.language)
        switch mode {
        case .cancellation: return explained.cancellation
        case .off: return explained.noiseOff
        case .transparency: return explained.transparency
        }
    }

    private func fullName(_ mode: OnePlusBudsProtocol.NoiseMode) -> String {
        mode == .cancellation ? strings.noiseCancellation : shortName(mode)
    }

    private func featureItem(_ label: String, _ feature: OnePlusBudsProtocol.Feature, icon: PanelIcon,
                             isOn: Bool, help: String) -> PanelMetaItem {
        PanelMetaItem(icon: icon,
                      label: label,
                      value: (isOn ? hud.on : hud.off).uppercased(),
                      isOn: isOn,
                      action: {
                          PanelHaptics.detent()
                          buds.setFeature(feature, on: !isOn)
                      },
                      help: help)
    }

    // MARK: Noise control

    private var noiseControl: some View {
        VStack(spacing: DS.Space.medium) {
            HStack(spacing: DS.Space.small) {
                ForEach(Codec.NoiseMode.allCases, id: \.self) { mode in
                    modeButton(mode)
                }
            }
            // The row keeps its place in every mode, so choosing one moves
            // nothing; a refusal is explained where the row would be.
            strengthRow
                .opacity(buds.needsBothInEar ? 0 : (buds.noise.mode == .cancellation ? 1 : 0.35))
                .disabled(buds.noise.mode != .cancellation)
                .overlay {
                    if buds.needsBothInEar {
                        PanelTag(strings.bothInEar, color: PanelAccent.critical, lines: 2, fits: true)
                            .multilineTextAlignment(.center)
                    }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: buds.noise.mode)
        }
    }

    private func modeButton(_ mode: OnePlusBudsProtocol.NoiseMode) -> some View {
        let selected = buds.noise.mode == mode
        let tint = selected ? accent : HUDInk.idle
        return Button {
            guard !selected else { return }
            PanelHaptics.detent()
            buds.setNoiseMode(mode)
        } label: {
            VStack(spacing: DS.Space.xSmall) {
                NoiseModeArt(mode: mode, tint: tint)
                PanelTag(shortName(mode), color: tint, fits: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressStyle())
        .panelTooltip(fullName(mode), modeHelp(mode))
        .accessibilityLabel(fullName(mode))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var strengthRow: some View {
        HStack(spacing: DS.Space.small) {
            ForEach(Codec.Strength.allCases, id: \.self) { level in
                strengthButton(level)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(strings.strength)
    }

    private func strengthButton(_ level: OnePlusBudsProtocol.Strength) -> some View {
        let selected = buds.strength == level
        return Button {
            guard !selected else { return }
            PanelHaptics.detent()
            buds.setStrength(level)
        } label: {
            VStack(spacing: DS.Space.xxSmall) {
                PanelTag(strengthName(level), color: selected ? accent : HUDInk.idle, fits: true)
                Rectangle()
                    .fill(selected ? accent : HUDInk.faint)
                    .frame(height: 2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.Space.xxSmall)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func strengthName(_ level: OnePlusBudsProtocol.Strength) -> String {
        switch level {
        case .auto: return hud.auto
        case .low: return strings.low
        case .mid: return strings.mid
        case .high: return strings.high
        }
    }

    // MARK: Equalizer

    private var presetTitle: String {
        guard let id = buds.presetID else { return "\u{2014}" }
        return presetTitle(id)
    }

    private func presetTitle(_ id: UInt8) -> String {
        if let name = buds.presets.first(where: { $0.id == id })?.name, !name.isEmpty { return name }
        if id == Codec.customPresetID { return strings.customCurve }
        return String(format: strings.presetFormat, Int(id))
    }

    /// Only presets the buds have reported, plus the custom one this tab
    /// writes: nothing in the protocol lists the built-in ones, and they have
    /// no names, so they go by number.
    private var presetIDs: [UInt8] {
        var ids = buds.seenPresetIDs.union(buds.presets.map(\.id))
        ids.insert(Codec.customPresetID)
        if let current = buds.presetID { ids.insert(current) }
        return ids.sorted()
    }

    private var equalizerPage: some View {
        VStack(alignment: .leading, spacing: DS.Space.large) {
            VStack(spacing: 0) {
                ForEach(presetIDs, id: \.self) { id in
                    choiceRow(presetTitle(id), icon: nil, selected: buds.presetID == id) {
                        buds.selectPreset(id)
                    }
                }
            }
            VStack(alignment: .leading, spacing: DS.Space.small) {
                PanelTag(strings.customCurve)
                BudsEqualizer(gains: buds.customGains) { buds.saveCustomGains($0) }
            }
        }
        .disabled(!isConnected)
    }

    private func choiceRow(_ title: String, icon: String?, selected: Bool,
                           action: @escaping () -> Void) -> some View {
        Button {
            PanelHaptics.detent()
            action()
        } label: {
            HStack(spacing: DS.Space.small) {
                if let icon {
                    Image(systemName: icon)
                        .font(DS.Font.rowIcon)
                        .frame(width: 20)
                }
                Text(title)
                    .font(DS.Font.panelTitle)
                    .lineLimit(1)
                Spacer(minLength: DS.Space.small)
                if selected {
                    Image(systemName: "checkmark")
                        .font(DS.Font.panelFloorEmphasis)
                }
            }
            .foregroundStyle(selected ? accent : HUDInk.primary)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Sound output

    private var outputs: [MixerOutputDevice] { mixer.outputDevices.filter(\.canBeDefaultOutput) }

    private var currentOutput: MixerOutputDevice? {
        outputs.first { $0.uid == mixer.currentOutputDeviceUID }
    }

    private func outputIcon(_ device: MixerOutputDevice?) -> String {
        guard let device else { return "speaker.slash" }
        if device.isAirPlay { return "airplayaudio" }
        return device.isHeadphones ? "headphones" : "speaker.wave.2.fill"
    }

    private var outputRow: some View {
        PanelDisclosure(title: l10n.s.mixerSystemOutputTitle, icon: outputIcon(currentOutput),
                        isOpen: $outputIsOpen) {
            rowValue(currentOutput?.name ?? l10n.s.mixerOutputUnavailable)
            if let volume = mixer.systemOutputVolume {
                Text("\(MixerRoutingSupport.displayPercent(forVolume: volume))%")
                    .font(DS.Font.hudSecondary)
                    .foregroundStyle(HUDInk.secondary)
                    .fixedSize()
            }
        } content: {
            outputPage
        }
    }

    private var volume: Binding<Double> {
        Binding(get: { mixer.systemOutputVolume ?? 0 },
                set: { mixer.requestOutputAdjustment(volume: $0) })
    }

    private var outputPage: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            if mixer.systemOutputVolume != nil {
                HStack(spacing: DS.Space.small) {
                    Image(systemName: mixer.systemOutputMuted == true ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(DS.Font.rowIcon)
                        .foregroundStyle(HUDInk.secondary)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    Slider(value: volume, in: 0...1)
                        .controlSize(.small)
                        .tint(accent)
                        .accessibilityLabel(l10n.s.mixerSystemOutputTitle)
                }
            }
            VStack(spacing: 0) {
                ForEach(outputs) { device in
                    choiceRow(device.name, icon: outputIcon(device),
                              selected: device.uid == mixer.currentOutputDeviceUID) {
                        mixer.setUniversalOutputDeviceUID(device.uid)
                    }
                }
            }
            if let error = mixer.outputSwitchError {
                PanelTag(String(format: l10n.s.mixerSystemOutputErrorFormat, error),
                         color: PanelAccent.critical, lines: 3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Not connected

    private var disconnected: some View {
        let state = message
        return VStack(spacing: DS.Space.medium) {
            Text(state.text)
                .font(DS.Font.panelBody)
                .foregroundStyle(HUDInk.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let title = state.button, let action = state.action {
                Button {
                    PanelHaptics.tap()
                    action()
                } label: {
                    PanelTag(title)
                        .padding(.horizontal, DS.Space.large)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressStyle())
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var message: (text: String, button: String?, action: (() -> Void)?) {
        switch buds.phase {
        case .bluetoothOff:
            return (strings.bluetoothOff, strings.openSettings, { Self.openSettings("com.apple.BluetoothSettings") })
        case .denied:
            return (strings.denied, strings.openSettings,
                    { Self.openSettings("com.apple.preference.security?Privacy_Bluetooth") })
        case .notConnected:
            return (strings.notConnected, strings.connect, { buds.connect() })
        case .idle, .connecting, .connected:
            return (strings.connecting, nil, nil)
        }
    }

    private static func openSettings(_ pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }
}

/// An ear in the middle and sound coming at it from both sides: stopped by a
/// shield, let through a dotted one, or not touched at all.
private struct NoiseModeArt: View {
    let mode: OnePlusBudsProtocol.NoiseMode
    let tint: Color

    private static let size = CGSize(width: 76, height: 44)
    private static let shieldRadius: CGFloat = 17

    var body: some View {
        ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                context.stroke(Self.waves(center, radii: mode == .transparency ? [13, 23, 30] : [23, 30]),
                               with: .color(tint.opacity(mode == .off ? 0.35 : 0.7)),
                               style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                guard mode != .off else { return }
                let shield = Path(ellipseIn: CGRect(x: center.x - Self.shieldRadius, y: center.y - Self.shieldRadius,
                                                    width: Self.shieldRadius * 2, height: Self.shieldRadius * 2))
                let style = mode == .cancellation
                    ? StrokeStyle(lineWidth: 2.5)
                    : StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.5, 4.8])
                context.stroke(shield, with: .color(tint), style: style)
            }
            Image(systemName: "ear")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(tint)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }

    private static func waves(_ center: CGPoint, radii: [CGFloat]) -> Path {
        var path = Path()
        for radius in radii {
            for middle in [0.0, 180.0] {
                let start = Angle.degrees(middle - 26)
                let radians = CGFloat(start.radians)
                path.move(to: CGPoint(x: center.x + cos(radians) * radius,
                                      y: center.y + sin(radians) * radius))
                path.addArc(center: center, radius: radius, startAngle: start,
                            endAngle: .degrees(middle + 26), clockwise: false)
            }
        }
        return path
    }
}

/// The custom preset's six bands. A drag sets the band under the pointer in
/// 1 dB steps, and the release saves the curve once.
private struct BudsEqualizer: View {
    let gains: [Int]
    let onSave: ([Int]) -> Void

    @Environment(\.panelAccent) private var accent
    @State private var draft: [Int]?

    private static let height: CGFloat = 120
    private static let inset: CGFloat = 8
    private static let bands = OnePlusBudsProtocol.eqBands
    private static let limit = CGFloat(OnePlusBudsProtocol.gainRange.upperBound)

    private var shown: [Int] { draft ?? gains }

    var body: some View {
        VStack(spacing: DS.Space.xxSmall) {
            row { Self.gainText(gain($0)) }
                .foregroundStyle(HUDInk.primary)
            GeometryReader { proxy in
                curve
                    .contentShape(Rectangle())
                    .gesture(drag(in: proxy.size))
            }
            .frame(height: Self.height)
            row { Self.bandText(Self.bands[$0]) }
                .foregroundStyle(HUDInk.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityChildren {
            ForEach(Self.bands.indices, id: \.self) { band in
                Rectangle()
                    .accessibilityLabel("\(Self.bandText(Self.bands[band])) Hz")
                    .accessibilityValue("\(Self.gainText(gain(band))) dB")
                    .accessibilityAdjustableAction { direction in step(band, direction) }
            }
        }
    }

    private func row(_ text: @escaping (Int) -> String) -> some View {
        HStack(spacing: 0) {
            ForEach(Self.bands.indices, id: \.self) { band in
                Text(text(band))
                    .font(DS.Font.panelFloor.monospacedDigit())
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var curve: some View {
        let values = shown
        let color = accent
        return Canvas { context, size in
            let middle = Self.y(0, in: size)
            var grid = Path()
            for gain in [-Self.limit, 0, Self.limit] {
                let y = Self.y(gain, in: size)
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(grid, with: .color(HUDInk.faint), lineWidth: 0.7)

            let points = values.prefix(Self.bands.count).enumerated().map { index, gain in
                CGPoint(x: Self.x(index, in: size), y: Self.y(CGFloat(gain), in: size))
            }
            var stems = Path()
            var line = Path()
            var dots = Path()
            for (index, point) in points.enumerated() {
                stems.move(to: CGPoint(x: point.x, y: middle))
                stems.addLine(to: point)
                if index == 0 { line.move(to: point) } else { line.addLine(to: point) }
                dots.addEllipse(in: CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8))
            }
            context.stroke(stems, with: .color(color.opacity(0.35)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            context.fill(dots, with: .color(color))
        }
    }

    private static func x(_ band: Int, in size: CGSize) -> CGFloat {
        size.width * (CGFloat(band) + 0.5) / CGFloat(bands.count)
    }

    private static func y(_ gain: CGFloat, in size: CGSize) -> CGFloat {
        let travel = size.height / 2 - inset
        return size.height / 2 - gain / limit * travel
    }

    private func drag(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let travel = size.height / 2 - Self.inset
                guard size.width > 0, travel > 0 else { return }
                let position = Int((value.location.x / size.width * CGFloat(Self.bands.count)).rounded(.down))
                let band = min(Self.bands.count - 1, max(0, position))
                let gain = Int(((size.height / 2 - value.location.y) / travel * Self.limit).rounded())
                assign(band, to: gain)
            }
            .onEnded { _ in
                guard let curve = draft else { return }
                draft = nil
                if curve != gains { onSave(curve) }
            }
    }

    private func gain(_ band: Int) -> Int { shown.indices.contains(band) ? shown[band] : 0 }

    private func assign(_ band: Int, to value: Int) {
        var next = shown
        let value = OnePlusBudsProtocol.clamped(value)
        guard next.indices.contains(band) else { return }
        if next[band] != value { PanelHaptics.detent() }
        next[band] = value
        draft = next
    }

    private func step(_ band: Int, _ direction: AccessibilityAdjustmentDirection) {
        guard gains.indices.contains(band) else { return }
        var next = gains
        switch direction {
        case .increment: next[band] += 1
        case .decrement: next[band] -= 1
        @unknown default: return
        }
        next[band] = OnePlusBudsProtocol.clamped(next[band])
        if next != gains { onSave(next) }
    }

    private static func gainText(_ gain: Int) -> String { gain > 0 ? "+\(gain)" : "\(gain)" }

    private static func bandText(_ hertz: Int) -> String {
        hertz >= 1000 ? "\(hertz / 1000)k" : "\(hertz)"
    }
}
