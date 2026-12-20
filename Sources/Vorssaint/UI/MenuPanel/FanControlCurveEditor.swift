// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import QuartzCore
import SwiftUI

/// Self-contained Orbital Telemetry palette and surfaces for Fan Control.
/// Kept local to `FanControlCurveEditor.swift` so both the app target and
/// the `FanControlCard.swift` test extraction build without `Theme.swift`.
enum FanTelemetryTheme {
    static func fan(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x02 / 255, green: 0x80 / 255, blue: 0xC4 / 255)
            : Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
    }

    static func fanNSColor(for scheme: ColorScheme) -> NSColor {
        scheme == .light
            ? NSColor(srgbRed: 0x02 / 255.0, green: 0x80 / 255.0, blue: 0xC4 / 255.0, alpha: 1)
            : NSColor(srgbRed: 0x38 / 255.0, green: 0xBD / 255.0, blue: 0xF8 / 255.0, alpha: 1)
    }

    static func idleSteel(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x55 / 255, green: 0x60 / 255, blue: 0x7A / 255)
            : Color(red: 0x90 / 255, green: 0x9C / 255, blue: 0xB8 / 255)
    }

    static func idleSteelNSColor(for scheme: ColorScheme) -> NSColor {
        scheme == .light
            ? NSColor(srgbRed: 0x55 / 255.0, green: 0x60 / 255.0, blue: 0x7A / 255.0, alpha: 1)
            : NSColor(srgbRed: 0x90 / 255.0, green: 0x9C / 255.0, blue: 0xB8 / 255.0, alpha: 1)
    }

    static func emerald(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x0A / 255, green: 0x8A / 255, blue: 0x5F / 255)
            : Color(red: 0x34 / 255, green: 0xD3 / 255, blue: 0x99 / 255)
    }

    static func amber(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xD9 / 255, green: 0x6B / 255, blue: 0x08 / 255)
            : Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
    }

    static func red(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xC8 / 255, green: 0x1E / 255, blue: 0x2E / 255)
            : Color(red: 0xF8 / 255, green: 0x71 / 255, blue: 0x71 / 255)
    }

    static func thermal(celsius: Double, for scheme: ColorScheme) -> Color {
        if celsius < 45 { return fan(for: scheme) }
        if celsius < 62 { return emerald(for: scheme) }
        if celsius < 78 { return amber(for: scheme) }
        return red(for: scheme)
    }

    static func tileFill(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.045)
            : Color.white.opacity(0.055)
    }

    static func tileBorder(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color.black.opacity(0.065)
            : Color.white.opacity(0.09)
    }
}

/// Precision vector turbine dial backed by `CAShapeLayer` + `NotchDecorativeClock`.
/// Completely stationary (0% CPU/GPU) when `rpm <= 1`, Reduce Motion is enabled,
/// or the hosting view/window is hidden or occluded.
struct FanTurbineDial: View {
    let rpm: Double
    let isCooling: Bool
    var size: CGFloat = 38

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var isSpinning: Bool {
        rpm.isFinite && rpm > 1
    }

    private var isHighlighted: Bool {
        isCooling || isSpinning
    }

    var body: some View {
        let tintNS = isHighlighted
            ? FanTelemetryTheme.fanNSColor(for: colorScheme)
            : FanTelemetryTheme.idleSteelNSColor(for: colorScheme)
        let tint = isHighlighted
            ? FanTelemetryTheme.fan(for: colorScheme)
            : FanTelemetryTheme.idleSteel(for: colorScheme)

        ZStack {
            Circle()
                .fill(tint.opacity(isHighlighted ? 0.10 : 0.05))
                .frame(width: size, height: size)

            FanTurbineHost(rpm: rpm,
                           isHighlighted: isHighlighted,
                           reduceMotion: reduceMotion,
                           size: size,
                           tint: tintNS)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct FanTurbineHost: NSViewRepresentable {
    let rpm: Double
    let isHighlighted: Bool
    let reduceMotion: Bool
    let size: CGFloat
    let tint: NSColor

    func makeNSView(context: Context) -> FanTurbineNSView {
        FanTurbineNSView()
    }

    func updateNSView(_ view: FanTurbineNSView, context: Context) {
        view.configure(rpm: rpm,
                       isHighlighted: isHighlighted,
                       reduceMotion: reduceMotion,
                       size: size,
                       tint: tint)
    }

    static func dismantleNSView(_ view: FanTurbineNSView, coordinator: ()) {
        view.stop()
    }
}

private final class FanTurbineNSView: NSView {
    private let outerRingLayer = CAShapeLayer()
    private let ticksLayer = CAShapeLayer()
    private let rotorLayer = CALayer()
    private let bladesLayer = CAShapeLayer()
    private let hubLayer = CAShapeLayer()
    private let centerDotLayer = CAShapeLayer()

    private var rpm: Double = 0
    private var isHighlighted = false
    private var reduceMotion = false
    private var dialSize: CGFloat = 38
    private var configuredGeometrySize: CGFloat = 0
    private var tint: NSColor = .controlAccentColor

    private var currentAngle: CGFloat = 0
    private var lastStepTime: CFTimeInterval?
    private var visibilityObserver: NSObjectProtocol?
    private lazy var clock = NotchDecorativeClock { [weak self] time in self?.step(at: time) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setAccessibilityElement(false)

        outerRingLayer.fillColor = nil
        outerRingLayer.lineWidth = 1.15

        ticksLayer.fillColor = nil
        ticksLayer.lineWidth = 1.0
        ticksLayer.lineCap = .round

        bladesLayer.lineJoin = .round
        bladesLayer.lineWidth = 0.6

        hubLayer.lineWidth = 1.0

        layer?.addSublayer(ticksLayer)
        layer?.addSublayer(outerRingLayer)
        layer?.addSublayer(rotorLayer)
        rotorLayer.addSublayer(bladesLayer)
        rotorLayer.addSublayer(hubLayer)
        rotorLayer.addSublayer(centerDotLayer)
    }

    required init?(coder: NSCoder) { nil }

    deinit {
        clock.stop()
        if let visibilityObserver {
            NotificationCenter.default.removeObserver(visibilityObserver)
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(rpm: Double,
                   isHighlighted: Bool,
                   reduceMotion: Bool,
                   size: CGFloat,
                   tint: NSColor) {
        self.rpm = rpm.isFinite ? max(0, rpm) : 0
        self.isHighlighted = isHighlighted
        self.reduceMotion = reduceMotion
        self.dialSize = max(16, size)
        self.tint = tint
        updateAppearanceAndState()
    }

    func stop() {
        rpm = 0
        lastStepTime = nil
        clock.stop()
        if let visibilityObserver {
            NotificationCenter.default.removeObserver(visibilityObserver)
        }
        visibilityObserver = nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let visibilityObserver {
            NotificationCenter.default.removeObserver(visibilityObserver)
        }
        visibilityObserver = window.map { window in
            NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                self?.updateAppearanceAndState()
            }
        }
        updateAppearanceAndState()
    }

    override func viewDidHide() {
        super.viewDidHide()
        updateAppearanceAndState()
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        updateAppearanceAndState()
    }

    override func layout() {
        super.layout()
        updateAppearanceAndState()
    }

    private func shouldRotate() -> Bool {
        rpm > 1
            && !reduceMotion
            && !isHiddenOrHasHiddenAncestor
            && window?.isVisible == true
            && window?.occlusionState.contains(.visible) == true
    }

    private func updateAppearanceAndState() {
        let size = dialSize
        let box = CGRect(x: 0, y: 0, width: size, height: size)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        for layer in [ticksLayer, outerRingLayer, rotorLayer, bladesLayer, hubLayer, centerDotLayer] {
            layer.bounds = box
        }
        ticksLayer.position = center
        outerRingLayer.position = center
        rotorLayer.position = center
        let localCenter = CGPoint(x: size * 0.5, y: size * 0.5)
        bladesLayer.position = localCenter
        hubLayer.position = localCenter
        centerDotLayer.position = localCenter

        if configuredGeometrySize != size {
            configuredGeometrySize = size
            rebuildPaths(size: size)
        }

        outerRingLayer.strokeColor = tint.withAlphaComponent(isHighlighted ? 0.55 : 0.25).cgColor
        ticksLayer.strokeColor = tint.withAlphaComponent(isHighlighted ? 0.42 : 0.20).cgColor
        bladesLayer.fillColor = tint.withAlphaComponent(isHighlighted ? 0.85 : 0.48).cgColor
        bladesLayer.strokeColor = tint.withAlphaComponent(isHighlighted ? 0.95 : 0.55).cgColor
        hubLayer.fillColor = tint.withAlphaComponent(isHighlighted ? 0.22 : 0.14).cgColor
        hubLayer.strokeColor = tint.withAlphaComponent(isHighlighted ? 0.85 : 0.45).cgColor
        centerDotLayer.fillColor = tint.withAlphaComponent(isHighlighted ? 0.95 : 0.60).cgColor
        rotorLayer.transform = CATransform3DMakeRotation(currentAngle, 0, 0, 1)

        CATransaction.commit()

        if shouldRotate() {
            clock.start(in: self)
        } else {
            lastStepTime = nil
            clock.stop()
        }
    }

    private func rebuildPaths(size: CGFloat) {
        let center = CGPoint(x: size * 0.5, y: size * 0.5)
        let ringRadius = size * 0.415
        let tickInner = size * 0.445
        let tickOuter = size * 0.485

        outerRingLayer.path = CGPath(
            ellipseIn: CGRect(x: center.x - ringRadius,
                              y: center.y - ringRadius,
                              width: ringRadius * 2,
                              height: ringRadius * 2),
            transform: nil
        )

        let tickPath = CGMutablePath()
        for index in 0..<12 {
            let angle = CGFloat(index) * (.pi / 6.0)
            let cosA = cos(angle)
            let sinA = sin(angle)
            let inner = index.isMultiple(of: 3) ? tickInner - 0.8 : tickInner
            tickPath.move(to: CGPoint(x: center.x + inner * cosA, y: center.y + inner * sinA))
            tickPath.addLine(to: CGPoint(x: center.x + tickOuter * cosA, y: center.y + tickOuter * sinA))
        }
        ticksLayer.path = tickPath

        // Six swept impeller blades anchored at hubRadius and curving out to bladeTip.
        let hubRadius = size * 0.125
        let bladeTip = size * 0.345
        let bladePath = CGMutablePath()
        for index in 0..<6 {
            let base = CGFloat(index) * (.pi / 3.0)
            let rootLead = base - 0.16
            let rootTrail = base + 0.16
            let midRadius = (hubRadius + bladeTip) * 0.54
            let tipLead = base + 0.32
            let tipTrail = base + 0.56

            let p0 = CGPoint(x: center.x + hubRadius * cos(rootLead),
                             y: center.y + hubRadius * sin(rootLead))
            let c1 = CGPoint(x: center.x + midRadius * cos(base + 0.04),
                             y: center.y + midRadius * sin(base + 0.04))
            let p1 = CGPoint(x: center.x + bladeTip * cos(tipLead),
                             y: center.y + bladeTip * sin(tipLead))
            let c2 = CGPoint(x: center.x + midRadius * cos(base + 0.36),
                             y: center.y + midRadius * sin(base + 0.36))
            let p3 = CGPoint(x: center.x + hubRadius * cos(rootTrail),
                             y: center.y + hubRadius * sin(rootTrail))

            bladePath.move(to: p0)
            bladePath.addQuadCurve(to: p1, control: c1)
            bladePath.addArc(center: center,
                             radius: bladeTip,
                             startAngle: tipLead,
                             endAngle: tipTrail,
                             clockwise: false)
            bladePath.addQuadCurve(to: p3, control: c2)
            bladePath.closeSubpath()
        }
        bladesLayer.path = bladePath

        hubLayer.path = CGPath(
            ellipseIn: CGRect(x: center.x - hubRadius,
                              y: center.y - hubRadius,
                              width: hubRadius * 2,
                              height: hubRadius * 2),
            transform: nil
        )

        let dotRadius = size * 0.048
        centerDotLayer.path = CGPath(
            ellipseIn: CGRect(x: center.x - dotRadius,
                              y: center.y - dotRadius,
                              width: dotRadius * 2,
                              height: dotRadius * 2),
            transform: nil
        )
    }

    private func step(at time: CFTimeInterval) {
        guard clock.isRunning, shouldRotate() else {
            lastStepTime = nil
            clock.stop()
            return
        }
        // Keep angular velocity proportional to RPM while capping well below
        // the 6-blade symmetry strobe threshold at 30 Hz (~1.25 rev/sec max).
        let normalizedRPM = min(1.0, max(0.0, rpm / 6000.0))
        let revolutionsPerSecond = 0.28 + 0.97 * normalizedRPM
        if let previous = lastStepTime {
            let dt = max(0.0, min(0.1, time - previous))
            let deltaAngle = CGFloat(dt * revolutionsPerSecond * 2.0 * .pi)
            currentAngle = (currentAngle - deltaAngle).truncatingRemainder(dividingBy: 2.0 * .pi)
        }
        lastStepTime = time

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rotorLayer.transform = CATransform3DMakeRotation(currentAngle, 0, 0, 1)
        CATransaction.commit()
    }
}

/// Calibrated tachometer instrument tile for a single fan reading.
struct FanTachometerTile: View {
    let name: String
    let rpm: Double
    let minimumRPM: Double
    let maximumRPM: Double
    let targetRPM: Double?
    let rpmUnit: String
    let targetLabel: String?
    let compact: Bool
    let accessibilityValueText: String
    var interactiveLevel: Binding<Int>? = nil
    var interactiveStep: Int = FanControlPolicy.coolingLevelStep

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDraggingRail = false
    @State private var isHoveringRail = false

    private var isSpinning: Bool {
        rpm.isFinite && rpm > 1
    }

    private var rpmFraction: Double {
        guard rpm.isFinite, rpm > 1 else { return 0 }
        let span = maximumRPM - minimumRPM
        if span > 1 {
            if rpm < minimumRPM {
                return min(1, max(0.04, rpm / max(1, maximumRPM)))
            }
            return min(1, max(0.06, (rpm - minimumRPM) / span))
        }
        return min(1, max(0.04, rpm / 6000.0))
    }

    private var targetFraction: Double? {
        guard let targetRPM, targetRPM.isFinite else { return nil }
        let span = maximumRPM - minimumRPM
        guard span > 1 else { return min(1, max(0, targetRPM / 6000.0)) }
        return min(1, max(0, (targetRPM - minimumRPM) / span))
    }

    var body: some View {
        let cyan = FanTelemetryTheme.fan(for: colorScheme)
        let roundedRPM = Int(rpm.rounded())

        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            HStack(alignment: .firstTextBaseline, spacing: DS.Space.xxSmall) {
                Text(name)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if !compact, let targetLabel {
                    targetBadge(targetLabel, tint: cyan)
                }

                Spacer(minLength: DS.Space.xxSmall)

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(roundedRPM)")
                        .font(DS.Font.metricValue.monospacedDigit())
                        .foregroundStyle(isSpinning ? .primary : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Text(rpmUnit)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if compact, let targetLabel {
                targetBadge(targetLabel, tint: cyan)
            }

            tachometerBar(fraction: rpmFraction,
                          targetFraction: targetFraction,
                          spinning: isSpinning,
                          cyan: cyan)
        }
        .padding(.horizontal, DS.Space.small)
        .padding(.vertical, DS.Space.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .fill(FanTelemetryTheme.tileFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .strokeBorder(FanTelemetryTheme.tileBorder(for: colorScheme), lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(accessibilityValueText)
    }

    private func targetBadge(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(DS.Font.panelFloorEmphasis.monospacedDigit())
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(tint.opacity(0.14)))
            .overlay(Capsule().strokeBorder(tint.opacity(0.28), lineWidth: 0.6))
    }

    private func tachometerBar(fraction: Double,
                               targetFraction: Double?,
                               spinning: Bool,
                               cyan: Color) -> some View {
        let isInteractive = interactiveLevel != nil

        return GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let fillWidth = spinning ? max(4, width * CGFloat(fraction)) : 0
            let thumbRadius: CGFloat = isDraggingRail ? 5.5 : 4.5
            let levelFraction: Double? = interactiveLevel.map {
                let clamped = min(FanControlPolicy.maximumCoolingLevel,
                                  max(FanControlPolicy.minimumCoolingLevel, $0.wrappedValue))
                return Double(clamped) / 100.0
            }
            let glowWidth = levelFraction.map { $0 > 0 ? max(4, width * CGFloat($0)) : 0 } ?? 0

            ZStack(alignment: .leading) {
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))

                    if fillWidth > 0 {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [cyan.opacity(0.65), cyan],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: fillWidth)
                    }

                    if isDraggingRail, glowWidth > 0 {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [cyan.opacity(0.18), cyan.opacity(0.36)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: glowWidth)
                            .shadow(color: cyan.opacity(0.45), radius: 3)
                    }

                    // Subtle calibrated tick marks along the tachometer track.
                    Canvas { context, size in
                        for index in 1..<5 {
                            let x = size.width * CGFloat(index) / 5.0
                            var tick = Path()
                            tick.move(to: CGPoint(x: x, y: 0.5))
                            tick.addLine(to: CGPoint(x: x, y: size.height - 0.5))
                            context.stroke(
                                tick,
                                with: .color(Color.primary.opacity(colorScheme == .light ? 0.14 : 0.22)),
                                lineWidth: 0.75
                            )
                        }
                        if let targetFraction {
                            let targetX = min(size.width - 1.5, max(1.5, size.width * CGFloat(targetFraction)))
                            var marker = Path()
                            marker.move(to: CGPoint(x: targetX, y: 0))
                            marker.addLine(to: CGPoint(x: targetX, y: size.height))
                            context.stroke(
                                marker,
                                with: .color(Color.white.opacity(0.85)),
                                lineWidth: 1.5
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }
                .clipShape(Capsule())
                .overlay {
                    if isInteractive {
                        Capsule()
                            .strokeBorder(
                                cyan.opacity(isDraggingRail ? 0.72 : (isHoveringRail ? 0.48 : 0.18)),
                                lineWidth: isHoveringRail || isDraggingRail ? 1.0 : 0.7
                            )
                    }
                }
                .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: fraction)

                if let levelFraction {
                    let thumbX = max(thumbRadius, min(width - thumbRadius, width * CGFloat(levelFraction)))
                    Circle()
                        .fill(cyan)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.92), lineWidth: 1.2)
                        )
                        .shadow(color: cyan.opacity(isDraggingRail ? 0.55 : 0.25),
                                radius: isDraggingRail ? 3.5 : 1.5)
                        .frame(width: thumbRadius * 2, height: thumbRadius * 2)
                        .position(x: thumbX, y: geometry.size.height / 2)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle().inset(by: isInteractive ? -4 : 0))
            .onHover { hovering in
                guard isInteractive else { return }
                isHoveringRail = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard let levelBinding = interactiveLevel else { return }
                        if !isDraggingRail { isDraggingRail = true }
                        let clampedFraction = min(1.0, max(0.0, Double(value.location.x / width)))
                        let step = max(1, interactiveStep)
                        let rawLevel = clampedFraction * 100.0
                        let snappedUnclamped = Int((rawLevel / Double(step)).rounded()) * step
                        let snapped = min(FanControlPolicy.maximumCoolingLevel,
                                          max(FanControlPolicy.minimumCoolingLevel, snappedUnclamped))
                        if snapped != levelBinding.wrappedValue {
                            levelBinding.wrappedValue = snapped
                            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                        }
                    }
                    .onEnded { _ in
                        isDraggingRail = false
                    },
                including: isInteractive ? .all : .none
            )
            .onChange(of: isInteractive) { _, active in
                if !active {
                    isDraggingRail = false
                    isHoveringRail = false
                }
            }
        }
        .frame(height: isInteractive ? 8 : 5)
    }
}

/// Compact 3-up thermal sensor mini-tile with thermal-coded readout and heat bar.
struct FanThermalTile: View {
    let shortLabel: String
    let localizedName: String
    let celsius: Double?
    let formattedValue: String

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var heatFraction: Double {
        guard let celsius, celsius.isFinite else { return 0 }
        return min(1, max(0, (celsius - 25.0) / 70.0))
    }

    var body: some View {
        let activeColor = celsius.map { FanTelemetryTheme.thermal(celsius: $0, for: colorScheme) }
            ?? Color.secondary
        let coolColor = FanTelemetryTheme.fan(for: colorScheme)

        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            Text(shortLabel)
                .font(DS.Font.panelFloor)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(formattedValue)
                .font(DS.Font.metricCompact.monospacedDigit())
                .foregroundStyle(celsius != nil ? activeColor : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            GeometryReader { geometry in
                let width = max(1, geometry.size.width)
                let fillWidth = celsius != nil && heatFraction > 0.005
                    ? max(3.5, width * CGFloat(heatFraction))
                    : 0
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    if fillWidth > 0 {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [coolColor.opacity(0.8), activeColor],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: fillWidth)
                    }
                }
                .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: heatFraction)
            }
            .frame(height: 3)
        }
        .padding(.horizontal, DS.Space.small)
        .padding(.vertical, DS.Space.xSmall)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .fill(FanTelemetryTheme.tileFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                .strokeBorder(FanTelemetryTheme.tileBorder(for: colorScheme), lineWidth: 0.7)
        )
        .help(localizedName)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(localizedName)
        .accessibilityValue(formattedValue)
    }
}

struct FanControlCurveEditor: View {
    let strings: FanControlFeatureStrings
    @Binding var curves: [FanControlCurve]
    let snapshot: FanControlSnapshot
    let temperatureUnit: TemperatureUnit
    let disabled: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var hudAccent

    private func heatColor(_ celsius: Double) -> Color {
        if notchPresentation { return FanTelemetryTheme.thermal(celsius: celsius, for: colorScheme) }
        return celsius >= 78 ? PanelAccent.critical : hudAccent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            ForEach(curves.indices, id: \.self) { index in
                curveRule(at: index)
                if index < curves.count - 1 { Divider().opacity(0.55) }
            }

            if let source = nextAvailableSource {
                Button {
                    curves.append(FanControlCurve(
                        sensor: source,
                        points: FanControlConfiguration.defaultCurve.points
                    ))
                } label: {
                    Label(strings.addSensor, systemImage: "plus.circle")
                }
                .buttonStyle(.borderless)
                .controlSize(.small)
                .disabled(disabled)
            }
        }
    }

    @ViewBuilder
    private func curveRule(at curveIndex: Int) -> some View {
        let curve = curveBinding(at: curveIndex)
        let currentTemp = temperature(for: curve.wrappedValue.sensor)

        VStack(alignment: .leading, spacing: DS.Space.rowTitleGap) {
            HStack(spacing: DS.Space.xSmall) {
                Picker(strings.sensor, selection: curve.sensor) {
                    ForEach(sourceOptions(at: curveIndex)) { source in
                        Text(sourceName(source)).tag(source)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .disabled(disabled)

                Spacer(minLength: DS.Space.xxSmall)

                if let temperature = currentTemp {
                    let tempColor = heatColor(temperature)
                    if notchPresentation {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(tempColor)
                                .frame(width: 5, height: 5)
                            Text(formattedTemperature(temperature))
                                .font(DS.Font.panelFloorEmphasis.monospacedDigit())
                                .foregroundStyle(tempColor)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(tempColor.opacity(0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(tempColor.opacity(0.24), lineWidth: 0.5))
                    } else {
                        Text(formattedTemperature(temperature))
                            .font(DS.Font.hudValue)
                            .foregroundStyle(tempColor)
                    }
                }

                if curves.count > 1 {
                    Button {
                        curves.remove(at: curveIndex)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help(strings.removeSensor)
                    .accessibilityLabel(strings.removeSensor)
                    .disabled(disabled)
                }
            }

            FanControlCurveGraph(points: curve.points,
                                 currentTemperature: currentTemp,
                                 accessibilityLabel: strings.curveGraph,
                                 disabled: disabled)
                .frame(height: 98)

            HStack {
                Text(strings.temperature)
                Spacer()
                Text(strings.fanSpeed)
                Spacer().frame(width: 20)
            }
            .font(notchPresentation ? DS.Font.panelFloor : DS.Font.hudLabel)
            .textCase(notchPresentation ? nil : .uppercase)
            .foregroundStyle(notchPresentation ? Color.secondary : hudAccent)

            VStack(spacing: DS.Space.xxSmall) {
                ForEach(curve.wrappedValue.points.indices, id: \.self) { pointIndex in
                    pointRow(curveIndex: curveIndex, pointIndex: pointIndex)
                }
            }

            if curve.wrappedValue.points.count < FanControlPolicy.maximumCurvePointCount,
               FanControlPolicy.nextCurvePoint(for: curve.wrappedValue.points) != nil {
                Button {
                    guard let updated = FanControlPolicy.addingCurvePoint(to: curves[curveIndex].points) else { return }
                    curves[curveIndex].points = updated
                } label: {
                    Label(strings.addPoint, systemImage: "plus")
                }
                .buttonStyle(.borderless)
                .controlSize(.mini)
                .disabled(disabled)
            }
        }
    }

    private func pointRow(curveIndex: Int, pointIndex: Int) -> some View {
        let point = curves[curveIndex].points[pointIndex]
        let cyan = notchPresentation ? FanTelemetryTheme.fan(for: colorScheme) : hudAccent
        let tempColor = heatColor(Double(point.temperature))

        return HStack(spacing: DS.Space.xSmall) {
            Text(formattedTemperature(Double(point.temperature)))
                .font(DS.Font.panelFloorEmphasis.monospacedDigit())
                .foregroundStyle(tempColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .frame(minWidth: 44, alignment: .center)
                .background(tempColor.opacity(notchPresentation ? 0.11 : 0),
                            in: RoundedRectangle(cornerRadius: DS.Radius.keyCap, style: .continuous))
            Stepper(strings.temperature,
                    value: temperatureBinding(curveIndex: curveIndex,
                                              pointIndex: pointIndex),
                    in: temperatureRange(curveIndex: curveIndex, pointIndex: pointIndex))
                .labelsHidden()
                .controlSize(.mini)
                .accessibilityValue(formattedTemperature(Double(point.temperature)))
                .disabled(disabled)

            Spacer(minLength: DS.Space.xxSmall)

            Text("\(point.coolingLevel)%")
                .font(DS.Font.panelFloorEmphasis.monospacedDigit())
                .foregroundStyle(cyan)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .frame(minWidth: 38, alignment: .center)
                .background(cyan.opacity(notchPresentation ? 0.11 : 0),
                            in: RoundedRectangle(cornerRadius: DS.Radius.keyCap, style: .continuous))
            Stepper(strings.fanSpeed,
                    value: levelBinding(curveIndex: curveIndex,
                                        pointIndex: pointIndex),
                    in: levelRange(curveIndex: curveIndex, pointIndex: pointIndex),
                    step: FanControlPolicy.coolingLevelStep)
                .labelsHidden()
                .controlSize(.mini)
                .accessibilityValue("\(point.coolingLevel)%")
                .disabled(disabled)

            Button {
                var points = curves[curveIndex].points
                points.remove(at: pointIndex)
                curves[curveIndex].points = points
            } label: {
                Image(systemName: "xmark")
                    .font(DS.Font.panelFloorEmphasis)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .frame(width: 16)
            .help(strings.removePoint)
            .accessibilityLabel(strings.removePoint)
            .disabled(disabled
                      || curves[curveIndex].points.count <= FanControlPolicy.minimumCurvePointCount)
        }
        .padding(.horizontal, DS.Space.xSmall)
        .padding(.vertical, DS.Space.xxSmall)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .fill(FanTelemetryTheme.tileFill(for: colorScheme))
                .opacity(notchPresentation ? 1 : 0)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .strokeBorder(FanTelemetryTheme.tileBorder(for: colorScheme), lineWidth: 0.6)
                .opacity(notchPresentation ? 1 : 0)
        )
    }

    private func curveBinding(at index: Int) -> Binding<FanControlCurve> {
        Binding(
            get: { curves[index] },
            set: { curves[index] = $0 }
        )
    }

    private func temperatureBinding(curveIndex: Int, pointIndex: Int) -> Binding<Int> {
        Binding(
            get: { curves[curveIndex].points[pointIndex].temperature },
            set: { newValue in
                guard curves[curveIndex].points[pointIndex].temperature != newValue else { return }
                curves[curveIndex].points[pointIndex].temperature = newValue
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        )
    }

    private func levelBinding(curveIndex: Int, pointIndex: Int) -> Binding<Int> {
        Binding(
            get: { curves[curveIndex].points[pointIndex].coolingLevel },
            set: { newValue in
                guard curves[curveIndex].points[pointIndex].coolingLevel != newValue else { return }
                curves[curveIndex].points[pointIndex].coolingLevel = newValue
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        )
    }

    private func temperatureRange(curveIndex: Int, pointIndex: Int) -> ClosedRange<Int> {
        let points = curves[curveIndex].points
        let lower = pointIndex == 0
            ? FanControlPolicy.minimumCurveTemperature
            : points[pointIndex - 1].temperature + 1
        let upper = pointIndex == points.count - 1
            ? FanControlPolicy.maximumCurveTemperature
            : points[pointIndex + 1].temperature - 1
        return lower...max(lower, upper)
    }

    private func levelRange(curveIndex: Int, pointIndex: Int) -> ClosedRange<Int> {
        let points = curves[curveIndex].points
        let lower = pointIndex == 0
            ? FanControlPolicy.minimumCoolingLevel
            : points[pointIndex - 1].coolingLevel
        let upper = pointIndex == points.count - 1
            ? FanControlPolicy.maximumCoolingLevel
            : points[pointIndex + 1].coolingLevel
        return lower...max(lower, upper)
    }

    private func sourceOptions(at index: Int) -> [FanControlTemperatureSource] {
        let current = curves[index].sensor
        let detected = snapshot.availableTemperatureSources
        let base = detected.isEmpty ? Set(FanControlTemperatureSource.allCases) : detected
        let used = Set(curves.enumerated().compactMap { $0.offset == index ? nil : $0.element.sensor })
        return FanControlTemperatureSource.allCases.filter {
            ($0 == current || (base.contains($0) && !used.contains($0)))
        }
    }

    private var nextAvailableSource: FanControlTemperatureSource? {
        let used = Set(curves.map(\.sensor))
        let detected = snapshot.availableTemperatureSources
        let candidates = detected.isEmpty ? FanControlTemperatureSource.allCases
                                          : FanControlTemperatureSource.allCases.filter(detected.contains)
        return candidates.first { !used.contains($0) }
    }

    private func temperature(for source: FanControlTemperatureSource) -> Double? {
        snapshot.temperatures?.first { $0.source == source }?.celsius
    }

    private func formattedTemperature(_ celsius: Double) -> String {
        MetricFormat.temperature(celsius, unit: temperatureUnit)
    }

    private func sourceName(_ source: FanControlTemperatureSource) -> String {
        switch source {
        case .averageSoC: return strings.averageSoC
        case .hottestSoC: return strings.hottestSoC
        case .averageCPU: return strings.averageCPU
        case .hottestCPU: return strings.hottestCPU
        case .hottestGPU: return strings.hottestGPU
        }
    }
}

private struct FanControlCurveGraph: View {
    @Binding var points: [FanControlCurvePoint]
    let currentTemperature: Double?
    let accessibilityLabel: String
    let disabled: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var hudAccent
    @State private var draggedPoint: Int?

    private let paddingInset: CGFloat = 8

    var body: some View {
        let cyan = notchPresentation ? FanTelemetryTheme.fan(for: colorScheme) : hudAccent

        GeometryReader { geometry in
            let size = geometry.size
            let curvePath = Path { path in
                for (index, point) in points.enumerated() {
                    let pos = position(for: point, in: size)
                    index == 0 ? path.move(to: pos) : path.addLine(to: pos)
                }
            }
            let areaPath = Path { path in
                guard let first = points.first, let last = points.last else { return }
                let firstPos = position(for: first, in: size)
                let lastPos = position(for: last, in: size)
                let bottomY = size.height - paddingInset
                path.move(to: CGPoint(x: firstPos.x, y: bottomY))
                for point in points {
                    path.addLine(to: position(for: point, in: size))
                }
                path.addLine(to: CGPoint(x: lastPos.x, y: bottomY))
                path.closeSubpath()
            }

            ZStack {
                if notchPresentation {
                    RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                        .fill(FanTelemetryTheme.tileFill(for: colorScheme))
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                                .strokeBorder(FanTelemetryTheme.tileBorder(for: colorScheme), lineWidth: 0.7)
                        )
                }

                ForEach(0..<5, id: \.self) { index in
                    let fraction = CGFloat(index) / 4
                    Path { path in
                        let y = paddingInset + fraction * max(1, size.height - paddingInset * 2)
                        path.move(to: CGPoint(x: paddingInset, y: y))
                        path.addLine(to: CGPoint(x: size.width - paddingInset, y: y))
                    }
                    .stroke(notchPresentation ? Color.secondary.opacity(0.14) : Color.white.opacity(0.07),
                            lineWidth: 0.5)
                }

                if notchPresentation {
                    areaPath.fill(
                        LinearGradient(
                            colors: [cyan.opacity(0.20), cyan.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }

                curvePath.stroke(
                    cyan,
                    style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                )

                if let currentTemperature, currentTemperature.isFinite {
                    let indicatorPos = indicatorPosition(forTemperature: currentTemperature, in: size)
                    let thermalColor = notchPresentation
                        ? FanTelemetryTheme.thermal(celsius: currentTemperature, for: colorScheme)
                        : (currentTemperature >= 78 ? PanelAccent.critical : hudAccent)

                    Path { path in
                        path.move(to: CGPoint(x: indicatorPos.x, y: paddingInset))
                        path.addLine(to: CGPoint(x: indicatorPos.x, y: size.height - paddingInset))
                    }
                    .stroke(
                        thermalColor.opacity(0.55),
                        style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 3])
                    )

                    Circle()
                        .fill(thermalColor.opacity(0.28))
                        .frame(width: 12, height: 12)
                        .position(indicatorPos)

                    Circle()
                        .fill(thermalColor)
                        .overlay(Circle().stroke(Color.white.opacity(notchPresentation ? 0.92 : 0), lineWidth: 1))
                        .frame(width: 6, height: 6)
                        .position(indicatorPos)
                }

                ForEach(points.indices, id: \.self) { index in
                    let active = draggedPoint == index
                    ZStack {
                        if active {
                            Circle()
                                .fill(cyan.opacity(0.26))
                                .frame(width: 16, height: 16)
                        }
                        Circle()
                            .fill(cyan)
                            .overlay(Circle().stroke(Color.white.opacity(notchPresentation ? 0.92 : 0), lineWidth: 1))
                            .frame(width: active ? 10 : 8, height: active ? 10 : 8)
                    }
                    .position(position(for: points[index], in: size))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 3)
                .onChanged { value in
                    if draggedPoint == nil {
                        draggedPoint = nearestPoint(to: value.startLocation, in: size)
                    }
                    guard let draggedPoint else { return }
                    movePoint(at: draggedPoint, to: value.location, in: size)
                }
                .onEnded { _ in draggedPoint = nil }
                .exclusively(before: SpatialTapGesture().onEnded { value in
                    let location = value.location
                    let hitStyle = StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round)
                    let hitArea = curvePath.strokedPath(hitStyle)
                    let clickedTemperature = temperature(at: location.x, in: size)
                    guard hitArea.contains(location),
                          !points.contains(where: {
                              squaredDistance(position(for: $0, in: size), location) <= 36
                          }),
                          let updated = FanControlPolicy.addingCurvePoint(to: points,
                                                                        at: clickedTemperature) else { return }
                    points = updated
                    NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                }))
            .allowsHitTesting(!disabled)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private func position(for point: FanControlCurvePoint, in size: CGSize) -> CGPoint {
        position(forTemperature: Double(point.temperature), level: Double(point.coolingLevel), in: size)
    }

    private func position(forTemperature temp: Double, level: Double, in size: CGSize) -> CGPoint {
        let width = max(1, size.width - paddingInset * 2)
        let height = max(1, size.height - paddingInset * 2)
        let minTemp = Double(FanControlPolicy.minimumCurveTemperature)
        let maxTemp = Double(FanControlPolicy.maximumCurveTemperature)
        let clampedTemp = min(maxTemp, max(minTemp, temp))
        let x = (clampedTemp - minTemp) / max(1, maxTemp - minTemp)
        let clampedLevel = min(Double(FanControlPolicy.maximumCoolingLevel),
                               max(Double(FanControlPolicy.minimumCoolingLevel), level))
        let y = 1 - clampedLevel / Double(FanControlPolicy.maximumCoolingLevel)
        return CGPoint(x: paddingInset + CGFloat(x) * width,
                       y: paddingInset + CGFloat(y) * height)
    }

    private func indicatorPosition(forTemperature celsius: Double, in size: CGSize) -> CGPoint {
        let level = continuousCoolingLevel(at: celsius)
        return position(forTemperature: celsius, level: level, in: size)
    }

    private func continuousCoolingLevel(at celsius: Double) -> Double {
        guard let first = points.first, let last = points.last else {
            return Double(FanControlPolicy.minimumCoolingLevel)
        }
        if celsius <= Double(first.temperature) { return Double(first.coolingLevel) }
        if celsius >= Double(last.temperature) { return Double(last.coolingLevel) }
        for index in 1..<points.count {
            let upper = points[index]
            guard celsius <= Double(upper.temperature) else { continue }
            let lower = points[index - 1]
            let span = Double(upper.temperature - lower.temperature)
            guard span > 0 else { return Double(upper.coolingLevel) }
            let progress = (celsius - Double(lower.temperature)) / span
            return Double(lower.coolingLevel)
                + Double(upper.coolingLevel - lower.coolingLevel) * progress
        }
        return Double(last.coolingLevel)
    }

    private func nearestPoint(to location: CGPoint, in size: CGSize) -> Int? {
        points.indices.min { left, right in
            squaredDistance(position(for: points[left], in: size), location)
                < squaredDistance(position(for: points[right], in: size), location)
        }
    }

    private func squaredDistance(_ lhs: CGPoint, _ rhs: CGPoint) -> CGFloat {
        let x = lhs.x - rhs.x
        let y = lhs.y - rhs.y
        return x * x + y * y
    }

    private func temperature(at x: CGFloat, in size: CGSize) -> Int {
        let width = max(1, size.width - paddingInset * 2)
        let fraction = min(1, max(0, (x - paddingInset) / width))
        let temperatureRange = FanControlPolicy.maximumCurveTemperature
            - FanControlPolicy.minimumCurveTemperature
        return FanControlPolicy.minimumCurveTemperature
            + Int((fraction * CGFloat(temperatureRange)).rounded())
    }

    private func movePoint(at index: Int, to location: CGPoint, in size: CGSize) {
        guard points.indices.contains(index) else { return }
        let height = max(1, size.height - paddingInset * 2)
        let y = min(1, max(0, (location.y - paddingInset) / height))
        var temperature = temperature(at: location.x, in: size)
        var level = Int(((1 - y) * CGFloat(FanControlPolicy.maximumCoolingLevel)
                         / CGFloat(FanControlPolicy.coolingLevelStep)).rounded())
            * FanControlPolicy.coolingLevelStep

        if index > 0 {
            temperature = max(temperature, points[index - 1].temperature + 1)
            level = max(level, points[index - 1].coolingLevel)
        }
        if index + 1 < points.count {
            temperature = min(temperature, points[index + 1].temperature - 1)
            level = min(level, points[index + 1].coolingLevel)
        }
        temperature = min(FanControlPolicy.maximumCurveTemperature,
                          max(FanControlPolicy.minimumCurveTemperature, temperature))
        level = min(FanControlPolicy.maximumCoolingLevel,
                    max(FanControlPolicy.minimumCoolingLevel, level))
        let updated = FanControlCurvePoint(temperature: temperature, coolingLevel: level)
        if updated != points[index] {
            points[index] = updated
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }
}

/// Flat draggable cooling-level rail for the popover: accent fill and thumb on
/// a faint track, no border or glow.
struct FanManualRail: View {
    @Binding var level: Int
    let label: String
    var disabled = false
    var step = FanControlPolicy.coolingLevelStep

    @Environment(\.panelAccent) private var accent
    @State private var isDragging = false

    private var clampedLevel: Int {
        min(FanControlPolicy.maximumCoolingLevel, max(FanControlPolicy.minimumCoolingLevel, level))
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let fraction = CGFloat(clampedLevel) / 100
            let thumb: CGFloat = isDragging ? 14 : 12
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 6)
                Capsule()
                    .fill(accent)
                    .frame(width: max(6, width * fraction), height: 6)
                Circle()
                    .fill(accent)
                    .frame(width: thumb, height: thumb)
                    .offset(x: max(0, min(width - thumb, width * fraction - thumb / 2)))
            }
            .frame(width: width, height: geometry.size.height, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !disabled else { return }
                        isDragging = true
                        let fraction = min(1.0, max(0.0, Double(value.location.x / width)))
                        let stride = max(1, step)
                        let snapped = Int((fraction * 100 / Double(stride)).rounded()) * stride
                        let next = min(FanControlPolicy.maximumCoolingLevel,
                                       max(FanControlPolicy.minimumCoolingLevel, snapped))
                        if next != level {
                            level = next
                            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                        }
                    }
                    .onEnded { _ in isDragging = false }
            )
        }
        .frame(height: 18)
        .opacity(disabled ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(clampedLevel)%")
        .accessibilityAdjustableAction { direction in
            guard !disabled else { return }
            let delta = direction == .increment ? step : -step
            level = min(FanControlPolicy.maximumCoolingLevel,
                        max(FanControlPolicy.minimumCoolingLevel, clampedLevel + delta))
        }
    }
}
