// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import QuartzCore
import SwiftUI

/// Lightweight trackpad haptic feedback helpers via AppKit's `NSHapticFeedbackManager`.
enum PanelHaptics {
    static func align() { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
    static func detent() { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }
    static func tap() { NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now) }
}

/// Subtle physical press response for panel controls; reduces to opacity-only
/// under Reduce Motion.
struct TactilePressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.94 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Four crisp L-shaped HUD corner brackets rendered in a single static Canvas pass.
struct HUDCornerReticle: View {
    var color: Color? = nil
    var length: CGFloat = 6
    var inset: CGFloat = 4
    var lineWidth: CGFloat = 1
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let strokeColor = color ?? PanelSurface.reticleStroke(for: colorScheme)
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let maxLen = max(0, (min(w, h) - inset * 2) * 0.4)
            let len = min(length, maxLen)
            guard len > 0.5 else { return }

            var path = Path()
            // Top-left
            path.move(to: CGPoint(x: inset, y: inset + len))
            path.addLine(to: CGPoint(x: inset, y: inset))
            path.addLine(to: CGPoint(x: inset + len, y: inset))
            // Top-right
            path.move(to: CGPoint(x: w - inset - len, y: inset))
            path.addLine(to: CGPoint(x: w - inset, y: inset))
            path.addLine(to: CGPoint(x: w - inset, y: inset + len))
            // Bottom-left
            path.move(to: CGPoint(x: inset, y: h - inset - len))
            path.addLine(to: CGPoint(x: inset, y: h - inset))
            path.addLine(to: CGPoint(x: inset + len, y: h - inset))
            // Bottom-right
            path.move(to: CGPoint(x: w - inset - len, y: h - inset))
            path.addLine(to: CGPoint(x: w - inset, y: h - inset))
            path.addLine(to: CGPoint(x: w - inset, y: h - inset - len))

            context.stroke(
                path,
                with: .color(strokeColor),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .square, lineJoin: .miter)
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 240° open cockpit dial with calibrated radial ticks, gradient arc, and
/// luminous tip beacon.
struct RadialGaugeRing: View {
    var fraction: Double
    var color: Color
    var size: CGFloat = 62
    var lineWidth: CGFloat = 5.5
    var centerValue: String
    var centerUnit: String? = nil
    var badgeSymbol: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var clampedFraction: Double {
        guard fraction.isFinite else { return 0 }
        return min(1, max(0, fraction))
    }

    var body: some View {
        ZStack {
            RadialGaugeDialCanvas(fraction: clampedFraction, color: color, lineWidth: lineWidth)
                .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0), value: clampedFraction)

            VStack(spacing: -1) {
                Text(centerValue)
                    .font(.system(size: max(11, size * 0.27), weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let centerUnit, !centerUnit.isEmpty {
                    Text(centerUnit)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, lineWidth + 4)

            if let badgeSymbol, !badgeSymbol.isEmpty {
                VStack {
                    Spacer()
                    Image(systemName: badgeSymbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(color.opacity(0.9))
                }
                .padding(.bottom, 1)
            }
        }
        .frame(width: size, height: size)
    }
}

private struct RadialGaugeDialCanvas: View, Animatable {
    var fraction: Double
    let color: Color
    let lineWidth: CGFloat

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    var body: some View {
        Canvas { context, canvasSize in
            let clamped = min(1, max(0, fraction))
            let center = CGPoint(x: canvasSize.width * 0.5, y: canvasSize.height * 0.5)
            let tickOuter = max(4, min(canvasSize.width, canvasSize.height) * 0.5 - 1)
            let ringRadius = max(4, tickOuter - 4.0 - lineWidth * 0.5)
            let startDeg = 150.0
            let sweepDeg = 240.0

            Self.drawTicks(in: &context, center: center, tickOuter: tickOuter,
                           startDeg: startDeg, sweepDeg: sweepDeg)
            Self.drawTrack(in: &context, center: center, radius: ringRadius,
                           lineWidth: lineWidth, startDeg: startDeg, sweepDeg: sweepDeg)
            if clamped > 0.002 {
                Self.drawActiveArc(in: &context, center: center, radius: ringRadius,
                                   lineWidth: lineWidth, color: color,
                                   startDeg: startDeg, sweepDeg: sweepDeg, fraction: clamped)
            }
            if clamped > 0.01 {
                Self.drawEndpointDot(in: &context, center: center, radius: ringRadius,
                                     lineWidth: lineWidth, color: color,
                                     tipDegrees: startDeg + sweepDeg * clamped)
            }
        }
        .accessibilityHidden(true)
    }

    private static func drawTicks(in context: inout GraphicsContext,
                                  center: CGPoint,
                                  tickOuter: CGFloat,
                                  startDeg: Double,
                                  sweepDeg: Double) {
        for i in 0..<17 {
            let isMajor = i % 4 == 0
            let angleRad = (startDeg + sweepDeg * Double(i) / 16.0) * .pi / 180.0
            let innerR = tickOuter - (isMajor ? 3.5 : 2.0)
            let cosA = CGFloat(cos(angleRad))
            let sinA = CGFloat(sin(angleRad))
            var tick = Path()
            tick.move(to: CGPoint(x: center.x + innerR * cosA, y: center.y + innerR * sinA))
            tick.addLine(to: CGPoint(x: center.x + tickOuter * cosA, y: center.y + tickOuter * sinA))
            context.stroke(
                tick,
                with: .color(Color.primary.opacity(isMajor ? 0.32 : 0.14)),
                style: StrokeStyle(lineWidth: isMajor ? 1.2 : 0.85, lineCap: .round)
            )
        }
    }

    private static func drawTrack(in context: inout GraphicsContext,
                                  center: CGPoint,
                                  radius: CGFloat,
                                  lineWidth: CGFloat,
                                  startDeg: Double,
                                  sweepDeg: Double) {
        var track = Path()
        track.addArc(center: center,
                     radius: radius,
                     startAngle: .degrees(startDeg),
                     endAngle: .degrees(startDeg + sweepDeg),
                     clockwise: false)
        context.stroke(
            track,
            with: .color(Color.primary.opacity(0.09)),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        )
    }

    private static func drawActiveArc(in context: inout GraphicsContext,
                                      center: CGPoint,
                                      radius: CGFloat,
                                      lineWidth: CGFloat,
                                      color: Color,
                                      startDeg: Double,
                                      sweepDeg: Double,
                                      fraction: Double) {
        let endDeg = startDeg + sweepDeg * fraction
        var activePath = Path()
        activePath.addArc(center: center,
                          radius: radius,
                          startAngle: .degrees(startDeg),
                          endAngle: .degrees(endDeg),
                          clockwise: false)
        let tipStop = max(0.04, fraction * (sweepDeg / 360.0))
        let gradient = Gradient(stops: [
            .init(color: color.opacity(0.72), location: 0),
            .init(color: color, location: tipStop)
        ])
        context.stroke(
            activePath,
            with: .conicGradient(gradient, center: center, angle: .degrees(startDeg)),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        )
    }

    private static func drawEndpointDot(in context: inout GraphicsContext,
                                        center: CGPoint,
                                        radius: CGFloat,
                                        lineWidth: CGFloat,
                                        color: Color,
                                        tipDegrees: Double) {
        let tipRad = tipDegrees * .pi / 180.0
        let tip = CGPoint(x: center.x + radius * CGFloat(cos(tipRad)),
                          y: center.y + radius * CGFloat(sin(tipRad)))
        let haloDiameter = lineWidth * 1.55
        let haloRect = CGRect(x: tip.x - haloDiameter * 0.5,
                              y: tip.y - haloDiameter * 0.5,
                              width: haloDiameter,
                              height: haloDiameter)
        context.fill(Path(ellipseIn: haloRect), with: .color(color.opacity(0.30)))

        let dotDiameter = lineWidth * 0.72
        let dotRect = CGRect(x: tip.x - dotDiameter * 0.5,
                             y: tip.y - dotDiameter * 0.5,
                             width: dotDiameter,
                             height: dotDiameter)
        context.fill(Path(ellipseIn: dotRect), with: .color(color))

        let coreDiameter = dotDiameter * 0.52
        let coreRect = CGRect(x: tip.x - coreDiameter * 0.5,
                              y: tip.y - coreDiameter * 0.5,
                              width: coreDiameter,
                              height: coreDiameter)
        context.fill(Path(ellipseIn: coreRect), with: .color(Color.white.opacity(0.9)))
    }
}

/// Compact capsule temperature readout with a thermal-coded indicator dot.
struct ThermalPill: View {
    var celsius: Double?
    var formatted: String
    var compact: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let thermalColor = celsius.map { PanelPalette.thermal(celsius: $0, for: colorScheme) } ?? .secondary
        HStack(spacing: compact ? 4 : 5) {
            Circle()
                .fill(thermalColor)
                .frame(width: 5.5, height: 5.5)
            Text(formatted)
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .foregroundStyle(celsius != nil ? thermalColor : .secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 2 : 3)
        .background(thermalColor.opacity(0.12), in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(thermalColor.opacity(0.22), lineWidth: 0.5)
        )
    }
}

/// Slim thermal gradient bar scaling smoothly between `minTemp` and `maxTemp`.
struct ThermalGradientBar: View {
    var celsius: Double
    var minTemp: Double = 25
    var maxTemp: Double = 95
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fraction: Double {
        guard celsius.isFinite else { return 0 }
        let span = max(1, maxTemp - minTemp)
        return min(1, max(0, (celsius - minTemp) / span))
    }

    var body: some View {
        let activeColor = PanelPalette.thermal(celsius: celsius, for: colorScheme)
        let coolColor = PanelPalette.thermal(celsius: minTemp, for: colorScheme)
        GeometryReader { geometry in
            let fillWidth = fraction > 0.005 ? max(3.5, geometry.size.width * CGFloat(fraction)) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                if fillWidth > 0 {
                    Capsule()
                        .fill(
                            LinearGradient(colors: [coolColor.opacity(0.82), activeColor],
                                           startPoint: .leading,
                                           endPoint: .trailing)
                        )
                        .frame(width: fillWidth)
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: fraction)
        }
        .frame(height: 3.5)
    }
}

/// Multi-segment capacity bar with recessed track and proportional capsules.
struct SegmentedCapacityBar: View {
    struct Segment: Identifiable {
        let id: String
        let fraction: Double
        let color: Color
    }

    let segments: [Segment]
    var height: CGFloat = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let active = segments.filter { $0.fraction.isFinite && $0.fraction > 0.004 }
        GeometryReader { geometry in
            let gap: CGFloat = 1.5
            let gapsWidth = active.count > 1 ? CGFloat(active.count - 1) * gap : 0
            let usableWidth = max(0, geometry.size.width - gapsWidth)
            let total = active.reduce(0.0) { $0 + max(0, $1.fraction) }
            let scale = total > 1.0 ? (1.0 / total) : 1.0

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                HStack(spacing: gap) {
                    ForEach(active) { segment in
                        let width = usableWidth * CGFloat(max(0, segment.fraction) * scale)
                        Capsule()
                            .fill(segment.color)
                            .frame(width: max(0, width))
                    }
                }
            }
            .clipShape(Capsule())
            .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0),
                       value: active.map(\.fraction))
        }
        .frame(height: height)
    }
}

/// Keep-awake / core-activity beacon with an AppKit/CALayer orbital ring stepped
/// by `NotchDecorativeClock` only while visible and unoccluded.
struct OrbitalCoreBeacon<Content: View>: View {
    let isActive: Bool
    let tint: Color
    var size: CGFloat = 40
    var progress: Double? = nil
    @ViewBuilder let icon: () -> Content

    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.notchPresentation) private var inNotch
    @Environment(\.colorScheme) private var colorScheme

    private var shouldAnimate: Bool {
        isActive && !reduceMotion && (inNotch || panelFocus.popoverIsVisible)
    }

    var body: some View {
        let _ = colorScheme
        ZStack {
            OrbitalRingHost(isActive: isActive,
                            animates: shouldAnimate,
                            size: size,
                            tint: NSColor(tint))
                .frame(width: size, height: size)

            if isActive, let progress, progress.isFinite {
                let clamped = min(1, max(0.02, progress))
                let arcSize = size * 0.80
                ZStack {
                    Circle()
                        .stroke(tint.opacity(0.16), lineWidth: 2.2)
                    Circle()
                        .trim(from: 0, to: clamped)
                        .stroke(tint, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0), value: clamped)
                }
                .frame(width: arcSize, height: arcSize)
            }

            Circle()
                .fill(tint.opacity(isActive ? 0.14 : 0.08))
                .overlay(
                    Circle()
                        .strokeBorder(tint.opacity(isActive ? 0.28 : 0.14), lineWidth: 0.75)
                )
                .frame(width: size * 0.68, height: size * 0.68)

            icon()
        }
        .frame(width: size, height: size)
    }
}

private struct OrbitalRingHost: NSViewRepresentable {
    let isActive: Bool
    let animates: Bool
    let size: CGFloat
    let tint: NSColor

    func makeNSView(context: Context) -> OrbitalRingNSView {
        OrbitalRingNSView()
    }

    func updateNSView(_ view: OrbitalRingNSView, context: Context) {
        view.configure(isActive: isActive, animates: animates, size: size, tint: tint)
    }

    static func dismantleNSView(_ view: OrbitalRingNSView, coordinator: ()) {
        view.stop()
    }
}

private final class OrbitalRingNSView: NSView {
    private let innerRing = CAShapeLayer()
    private let outerRing = CAShapeLayer()
    private let nodeHalo = CAShapeLayer()
    private let orbitalNode = CAShapeLayer()
    private var isActive = false
    private var animates = false
    private var ringSize: CGFloat = 40
    private var tint: NSColor = .controlAccentColor
    private var visibilityObserver: NSObjectProtocol?
    private var motionStart: CFTimeInterval = 0
    private lazy var clock = NotchDecorativeClock { [weak self] time in self?.step(at: time) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setAccessibilityElement(false)
        innerRing.fillColor = nil
        innerRing.lineWidth = 1
        outerRing.fillColor = nil
        outerRing.lineWidth = 1.5
        outerRing.lineCap = .round
        outerRing.lineDashPattern = [6, 4, 2, 4]
        layer?.addSublayer(innerRing)
        layer?.addSublayer(outerRing)
        outerRing.addSublayer(nodeHalo)
        outerRing.addSublayer(orbitalNode)
    }

    required init?(coder: NSCoder) { nil }

    deinit {
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(isActive: Bool, animates: Bool, size: CGFloat, tint: NSColor) {
        self.isActive = isActive
        self.animates = animates
        self.ringSize = size
        self.tint = tint
        updateLayers()
    }

    func stop() {
        animates = false
        updateLayers()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = window.map { window in
            NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                self?.updateLayers()
            }
        }
        updateLayers()
    }

    override func viewDidHide() { super.viewDidHide(); updateLayers() }
    override func viewDidUnhide() { super.viewDidUnhide(); updateLayers() }
    override func layout() { super.layout(); updateLayers() }

    private func updateLayers() {
        let moving = animates && !isHiddenOrHasHiddenAncestor
            && window?.isVisible == true && window?.occlusionState.contains(.visible) == true
        if moving, !clock.isRunning { motionStart = CACurrentMediaTime() }

        let size = max(12, ringSize)
        let box = CGRect(x: 0, y: 0, width: size, height: size)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let outerRadius = max(4, size * 0.46)
        let innerRadius = max(3, size * 0.39)

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        innerRing.bounds = box
        innerRing.position = center
        innerRing.path = CGPath(
            ellipseIn: CGRect(x: size * 0.5 - innerRadius,
                              y: size * 0.5 - innerRadius,
                              width: innerRadius * 2,
                              height: innerRadius * 2),
            transform: nil
        )
        innerRing.strokeColor = tint.withAlphaComponent(isActive ? 0.35 : 0.16).cgColor

        outerRing.bounds = box
        outerRing.position = center
        outerRing.path = CGPath(
            ellipseIn: CGRect(x: size * 0.5 - outerRadius,
                              y: size * 0.5 - outerRadius,
                              width: outerRadius * 2,
                              height: outerRadius * 2),
            transform: nil
        )
        outerRing.strokeColor = tint.withAlphaComponent(isActive ? 0.65 : 0.22).cgColor

        let nodeCenter = CGPoint(x: size * 0.5, y: size * 0.5 + outerRadius)
        let haloBox = CGRect(x: 0, y: 0, width: 6.5, height: 6.5)
        nodeHalo.bounds = haloBox
        nodeHalo.position = nodeCenter
        nodeHalo.path = CGPath(ellipseIn: haloBox, transform: nil)
        nodeHalo.fillColor = tint.withAlphaComponent(0.28).cgColor
        nodeHalo.isHidden = !isActive

        let nodeBox = CGRect(x: 0, y: 0, width: 3.2, height: 3.2)
        orbitalNode.bounds = nodeBox
        orbitalNode.position = nodeCenter
        orbitalNode.path = CGPath(ellipseIn: nodeBox, transform: nil)
        orbitalNode.fillColor = tint.cgColor
        orbitalNode.isHidden = !isActive

        show(at: moving ? CACurrentMediaTime() : nil)
        CATransaction.commit()

        if moving { clock.start(in: self) } else { clock.stop() }
    }

    private func show(at time: CFTimeInterval?) {
        guard let time else {
            outerRing.transform = CATransform3DIdentity
            return
        }
        let revolution = ((time - motionStart) / 14.0).truncatingRemainder(dividingBy: 1.0)
        let angle = CGFloat(revolution * 2.0 * .pi)
        outerRing.transform = CATransform3DMakeRotation(angle, 0, 0, 1)
    }

    private func step(at time: CFTimeInterval) {
        guard clock.isRunning else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        show(at: time)
        CATransaction.commit()
    }
}

/// Horizontal power-routing schematic linking Adapter -> System (-> Battery).
struct PowerFlowDiagram: View {
    let adapterWatts: Double?
    let adapterMaxWatts: Double?
    let adapterConnected: Bool
    let systemWatts: Double?
    let batteryWatts: Double?
    let chargePercent: Int?
    let hasBattery: Bool
    let adapterLabel: String
    let systemLabel: String
    let batteryLabel: String
    /// The battery reports charging even when the flow reading is missing.
    var batteryCharging: Bool = false
    /// No external power: the battery runs the Mac, whatever the flow reads.
    var onBattery: Bool = false
    var isSystemExpanded: Bool = false
    var onSystemTap: (() -> Void)? = nil
    /// Color of every lit node and conduit; nil uses the panel accent.
    var tint: Color? = nil
    /// Pulse speed multiplier; below 1 runs the flow slower (Low Power Mode).
    var flowSpeed: Double = 1

    @State private var systemNodeHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var inNotch
    @Environment(\.panelAccent) private var accent

    private static let idleTint = Color.white.opacity(0.4)

    var body: some View {
        if inNotch { notchBody } else { flatBody }
    }

    /// Popover look: no node fills or borders. A node is lit (accent) while
    /// power moves through it and dim only when idle; critical only for a nearly
    /// empty battery that is draining. Conduit glow grows with the watts.
    private var flatBody: some View {
        let batteryFlow = batteryWatts ?? 0
        let isCharging = batteryFlow > 0.1 || (batteryCharging && batteryFlow >= -0.1)
        let isDischarging = batteryFlow < -0.1 || (onBattery && !isCharging)
        let adapterActive = adapterConnected && (adapterWatts ?? 0) > 0.1
        let systemActive = (systemWatts ?? 0) > 0.1
        let lowBattery = isDischarging && (chargePercent ?? 100) < 20
        let light = tint ?? accent
        let batteryTint: Color = lowBattery
            ? PanelAccent.critical
            : ((isCharging || isDischarging) ? light : Self.idleTint)
        let dash = "\u{2014}"
        // The charge level is the hero gauge's readout; the node carries the flow.
        let batteryValue = (isCharging || isDischarging) && abs(batteryFlow) > 0.1
            ? MetricFormat.watts(abs(batteryFlow))
            : dash
        let batteryDetail: String? = chargePercent.map { "\($0)%" }

        return HStack(spacing: DS.Space.xxSmall) {
            nodeTile(
                symbol: "powerplug.portrait.fill",
                label: adapterLabel,
                value: adapterConnected ? (adapterWatts.map(MetricFormat.watts) ?? dash) : dash,
                subtitle: adapterConnected ? adapterMaxWatts.flatMap { $0 > 0 ? MetricFormat.wattsCompact($0) : nil } : nil,
                tint: adapterActive ? light : Self.idleTint,
                highlighted: false,
                valueDimmed: !adapterActive
            )

            EnergyConduitView(active: adapterActive, direction: .forward, color: light, rich: true,
                              intensity: Self.intensity(adapterWatts),
                              speed: flowSpeed)
                .frame(minWidth: 22, maxWidth: .infinity)

            systemNode(tint: systemActive ? light : Self.idleTint)

            if hasBattery {
                EnergyConduitView(active: isCharging || isDischarging,
                                  direction: isDischarging ? .backward : .forward,
                                  color: lowBattery ? PanelAccent.critical : light,
                                  rich: true,
                                  intensity: Self.intensity(abs(batteryFlow)),
                                  speed: flowSpeed)
                    .frame(minWidth: 22, maxWidth: .infinity)

                nodeTile(
                    symbol: Self.batterySymbol(percent: chargePercent, charging: isCharging),
                    label: batteryLabel,
                    value: batteryValue,
                    subtitle: batteryDetail,
                    tint: batteryTint,
                    highlighted: false,
                    valueDimmed: batteryValue == dash
                )
            }
        }
        .padding(.vertical, DS.Space.xSmall)
    }

    /// 0...1 light for a conduit: a trickle still glows, 40 W and up is full.
    private static func intensity(_ watts: Double?) -> Double {
        guard let watts, watts.isFinite, watts > 0.1 else { return 0 }
        return min(1, 0.3 + 0.7 * watts / 40)
    }

    /// Battery glyph matching the live level; the bolt variant while charging.
    private static func batterySymbol(percent: Int?, charging: Bool) -> String {
        guard let percent else { return charging ? "battery.100percent.bolt" : "battery.50percent" }
        if charging { return "battery.100percent.bolt" }
        switch percent {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }

    @ViewBuilder
    private var notchBody: some View {
        let adapterColor = adapterConnected
            ? PanelPalette.powerAdapter(for: colorScheme)
            : Color.secondary
        let systemColor = PanelPalette.powerSystem(for: colorScheme)
        let batteryFlow = batteryWatts ?? 0
        let isCharging = batteryFlow > 0.1
        let isDischarging = batteryFlow < -0.1
        let batteryColor: Color = isCharging
            ? PanelPalette.powerBattery(for: colorScheme)
            : (isDischarging ? PanelPalette.awakeActive(for: colorScheme) : .secondary)

        HStack(spacing: DS.Space.xxSmall) {
            nodeTile(
                symbol: "powerplug.fill",
                label: adapterLabel,
                value: adapterConnected ? (adapterWatts.map(MetricFormat.watts) ?? "--") : "--",
                subtitle: adapterConnected ? adapterMaxWatts.flatMap { $0 > 0 ? MetricFormat.wattsCompact($0) : nil } : nil,
                tint: adapterColor,
                highlighted: false
            )

            EnergyConduitView(
                active: adapterConnected && (adapterWatts ?? 0) > 0.1,
                direction: .forward,
                color: PanelPalette.powerAdapter(for: colorScheme)
            )
            .frame(minWidth: 22, maxWidth: .infinity)

            systemNode(tint: systemColor)

            if hasBattery {
                EnergyConduitView(
                    active: isCharging || isDischarging,
                    direction: isDischarging ? .backward : .forward,
                    color: isCharging
                        ? PanelPalette.powerBattery(for: colorScheme)
                        : PanelPalette.awakeActive(for: colorScheme)
                )
                .frame(minWidth: 22, maxWidth: .infinity)

                let batteryValue: String = (isCharging || isDischarging)
                    ? MetricFormat.watts(abs(batteryFlow))
                    : (chargePercent.map { "\($0)%" } ?? "--")
                let batterySubtitle: String? = (isCharging || isDischarging)
                    ? chargePercent.map { "\($0)%" }
                    : nil

                nodeTile(
                    symbol: isCharging ? "battery.100.bolt" : "battery.50",
                    label: batteryLabel,
                    value: batteryValue,
                    subtitle: batterySubtitle,
                    tint: batteryColor,
                    highlighted: false
                )
            }
        }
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

    @ViewBuilder
    private func systemNode(tint: Color) -> some View {
        let isInteractive = onSystemTap != nil
        let tile = nodeTile(
            symbol: inNotch ? "bolt.fill" : "laptopcomputer",
            label: systemLabel,
            value: systemWatts.map(MetricFormat.watts) ?? (inNotch ? "--" : "\u{2014}"),
            subtitle: nil,
            tint: tint,
            highlighted: true,
            interactive: isInteractive,
            valueDimmed: systemWatts == nil
        )
        if let onSystemTap {
            Button {
                PanelHaptics.tap()
                onSystemTap()
            } label: {
                tile
            }
            .buttonStyle(TactilePressStyle(scale: 0.96))
            .onHover { systemNodeHovered = $0 }
        } else {
            tile
        }
    }

    /// Icon plus value only. Names and ratings live in the tooltip and the
    /// accessibility label. The glyph is one solid tint (no hierarchical
    /// fade), so a lit node reads as lit.
    private func flatNodeTile(symbol: String,
                              label: String,
                              value: String,
                              subtitle: String?,
                              tint: Color,
                              valueDimmed: Bool) -> some View {
        let description = [label, subtitle].compactMap { $0 }.joined(separator: " ")
        return VStack(spacing: DS.Space.xSmall) {
            Image(systemName: symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(tint)
                .frame(height: 26)

            Text(value)
                .font(DS.Font.hudValue)
                .foregroundStyle(valueDimmed ? Self.idleTint : Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, DS.Space.xSmall)
        .padding(.vertical, DS.Space.xSmall)
        .frame(minWidth: 58)
        .contentShape(Rectangle())
        .help(description)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
        .accessibilityValue(value)
    }

    @ViewBuilder
    private func nodeTile(symbol: String,
                          label: String,
                          value: String,
                          subtitle: String?,
                          tint: Color,
                          highlighted: Bool,
                          interactive: Bool = false,
                          valueDimmed: Bool = false) -> some View {
        if inNotch {
            notchNodeTile(symbol: symbol, label: label, value: value, subtitle: subtitle,
                          tint: tint, highlighted: highlighted, interactive: interactive)
        } else {
            flatNodeTile(symbol: symbol, label: label, value: value,
                         subtitle: subtitle, tint: tint, valueDimmed: valueDimmed)
        }
    }

    private func notchNodeTile(symbol: String,
                               label: String,
                               value: String,
                               subtitle: String?,
                               tint: Color,
                               highlighted: Bool,
                               interactive: Bool) -> some View {
        let fillOpacity: Double = highlighted
            ? (interactive ? (isSystemExpanded ? 0.18 : (systemNodeHovered ? 0.15 : 0.11)) : 0.11)
            : 0
        let borderOpacity: Double = highlighted
            ? (interactive ? (isSystemExpanded ? 0.42 : (systemNodeHovered ? 0.36 : 0.28)) : 0.28)
            : 0
        let borderWidth: CGFloat = (interactive && (isSystemExpanded || systemNodeHovered)) ? 0.75 : 0.6

        return VStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
                .frame(height: 14)

            Text(value)
                .font(DS.Font.panelBody.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(subtitle ?? label)
                .font(DS.Font.panelFloor)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, DS.Space.xSmall)
        .padding(.vertical, DS.Space.xSmall)
        .frame(minWidth: 58)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .fill(highlighted ? tint.opacity(fillOpacity) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .strokeBorder(highlighted ? tint.opacity(borderOpacity) : Color.clear, lineWidth: borderWidth)
        )
        .overlay(alignment: .topTrailing) {
            if interactive {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(tint.opacity(systemNodeHovered || isSystemExpanded ? 0.9 : 0.65))
                    .rotationEffect(.degrees(isSystemExpanded ? 180 : 0))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isSystemExpanded)
                    .padding(.top, 4)
                    .padding(.trailing, 5)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous))
    }
}

private enum ConduitDirection {
    case forward
    case backward
}

private struct EnergyConduitView: View {
    let active: Bool
    let direction: ConduitDirection
    let color: Color
    /// Popover look: recessed track, bright core, soft glow and light pulses.
    var rich: Bool = false
    /// Popover glow strength, 0...1 (scales with the watts carried).
    var intensity: Double = 1
    /// Pulse speed multiplier; below 1 runs the pulses slower.
    var speed: Double = 1

    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.notchPresentation) private var inNotch
    @Environment(\.colorScheme) private var colorScheme

    private var shouldAnimate: Bool {
        active && !reduceMotion && (inNotch || panelFocus.popoverIsVisible)
    }

    var body: some View {
        let _ = colorScheme
        EnergyConduitHost(active: active,
                          animates: shouldAnimate,
                          direction: direction,
                          tint: NSColor(color),
                          rich: rich,
                          intensity: intensity,
                          speed: speed)
            .frame(height: rich ? 22 : 16)
    }
}

private struct EnergyConduitHost: NSViewRepresentable {
    let active: Bool
    let animates: Bool
    let direction: ConduitDirection
    let tint: NSColor
    var rich: Bool = false
    var intensity: Double = 1
    var speed: Double = 1

    func makeNSView(context: Context) -> EnergyConduitNSView {
        EnergyConduitNSView()
    }

    func updateNSView(_ view: EnergyConduitNSView, context: Context) {
        view.configure(active: active, animates: animates, direction: direction, tint: tint, rich: rich,
                       intensity: intensity, speed: speed)
    }

    static func dismantleNSView(_ view: EnergyConduitNSView, coordinator: ()) {
        view.stop()
    }
}

private final class EnergyConduitNSView: NSView {
    private let railLayer = CAShapeLayer()
    private let chevronLayer = CAShapeLayer()
    private let pulseHalo = CAShapeLayer()
    private let pulseDot = CAShapeLayer()
    private let glowLayer = CAShapeLayer()
    private let coreLayer = CAShapeLayer()
    private let richPulses: [CAShapeLayer] = (0..<3).map { _ in CAShapeLayer() }
    private var rich = false
    private var intensity: Double = 1
    private var speed: Double = 1
    private var active = false
    private var animates = false
    private var direction: ConduitDirection = .forward
    private var tint: NSColor = .controlAccentColor
    private var visibilityObserver: NSObjectProtocol?
    private var motionStart: CFTimeInterval = 0
    private lazy var clock = NotchDecorativeClock { [weak self] time in self?.step(at: time) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setAccessibilityElement(false)
        railLayer.fillColor = nil
        railLayer.lineWidth = 1.5
        railLayer.lineCap = .round
        chevronLayer.fillColor = nil
        chevronLayer.lineWidth = 1.25
        chevronLayer.lineCap = .round
        chevronLayer.lineJoin = .round
        glowLayer.fillColor = nil
        glowLayer.lineCap = .round
        coreLayer.fillColor = nil
        coreLayer.lineCap = .round
        layer?.addSublayer(railLayer)
        layer?.addSublayer(glowLayer)
        layer?.addSublayer(coreLayer)
        layer?.addSublayer(chevronLayer)
        layer?.addSublayer(pulseHalo)
        layer?.addSublayer(pulseDot)
        for pulse in richPulses {
            pulse.isHidden = true
            layer?.addSublayer(pulse)
        }
    }

    required init?(coder: NSCoder) { nil }

    deinit {
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(active: Bool, animates: Bool, direction: ConduitDirection, tint: NSColor, rich: Bool = false,
                   intensity: Double = 1, speed: Double = 1) {
        self.rich = rich
        self.intensity = min(1, max(0, intensity))
        self.speed = min(2, max(0.1, speed))
        self.active = active
        self.animates = animates
        self.direction = direction
        self.tint = tint
        updateLayers()
    }

    func stop() {
        animates = false
        updateLayers()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = window.map { window in
            NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                self?.updateLayers()
            }
        }
        updateLayers()
    }

    override func viewDidHide() { super.viewDidHide(); updateLayers() }
    override func viewDidUnhide() { super.viewDidUnhide(); updateLayers() }
    override func layout() { super.layout(); updateLayers() }

    private func updateLayers() {
        let moving = active && animates && !isHiddenOrHasHiddenAncestor
            && window?.isVisible == true && window?.occlusionState.contains(.visible) == true
        if moving, !clock.isRunning { motionStart = CACurrentMediaTime() }

        let inset: CGFloat = 3
        let startX = min(bounds.midX, bounds.minX + inset)
        let endX = max(bounds.midX, bounds.maxX - inset)
        let midY = bounds.midY

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        let rail = CGMutablePath()
        rail.move(to: CGPoint(x: startX, y: midY))
        rail.addLine(to: CGPoint(x: endX, y: midY))
        railLayer.path = rail
        railLayer.strokeColor = tint.withAlphaComponent(active ? 0.34 : 0.16).cgColor

        let chevrons = CGMutablePath()
        let span = endX - startX
        if span >= 10 {
            let sign: CGFloat = direction == .forward ? 1 : -1
            let halfH: CGFloat = 2.6
            let tipOffset: CGFloat = 2.6 * sign
            let positions: [CGFloat] = span >= 24 ? [0.35, 0.68] : [0.5]
            for ratio in positions {
                let cx = startX + span * ratio
                chevrons.move(to: CGPoint(x: cx - tipOffset, y: midY - halfH))
                chevrons.addLine(to: CGPoint(x: cx + tipOffset * 0.4, y: midY))
                chevrons.addLine(to: CGPoint(x: cx - tipOffset, y: midY + halfH))
            }
        }
        chevronLayer.path = chevrons
        chevronLayer.strokeColor = tint.withAlphaComponent(active ? 0.64 : 0.25).cgColor

        railLayer.lineWidth = rich ? 5 : 1.5
        glowLayer.isHidden = !(rich && active)
        coreLayer.isHidden = !rich
        chevronLayer.isHidden = rich
        if rich {
            railLayer.strokeColor = NSColor.black.withAlphaComponent(0.65).cgColor
            glowLayer.path = rail
            glowLayer.lineWidth = 6 + 4 * intensity
            glowLayer.strokeColor = tint.withAlphaComponent(0.12 + 0.2 * intensity).cgColor
            glowLayer.shadowColor = tint.cgColor
            glowLayer.shadowOpacity = Float(0.5 + 0.45 * intensity)
            glowLayer.shadowRadius = 3 + 5 * intensity
            glowLayer.shadowOffset = .zero
            coreLayer.path = rail
            coreLayer.lineWidth = active ? 2 : 1
            let bright = tint.blended(withFraction: 0.35, of: .white) ?? tint
            coreLayer.strokeColor = (active ? bright : tint.withAlphaComponent(0.14)).cgColor
            let pulseBox = CGRect(x: 0, y: 0, width: 9, height: 9)
            for pulse in richPulses {
                pulse.bounds = pulseBox
                pulse.path = CGPath(ellipseIn: pulseBox, transform: nil)
                pulse.fillColor = NSColor.white.blended(withFraction: 0.35, of: tint)?.cgColor ?? tint.cgColor
                pulse.shadowColor = tint.cgColor
                pulse.shadowOpacity = 1
                pulse.shadowRadius = 5
                pulse.shadowOffset = .zero
                pulse.isHidden = !moving
            }
        } else {
            for pulse in richPulses { pulse.isHidden = true }
        }

        let haloBox = CGRect(x: 0, y: 0, width: 8, height: 8)
        pulseHalo.bounds = haloBox
        pulseHalo.path = CGPath(ellipseIn: haloBox, transform: nil)
        pulseHalo.fillColor = tint.withAlphaComponent(0.28).cgColor
        pulseHalo.isHidden = !moving || rich

        let dotBox = CGRect(x: 0, y: 0, width: 4, height: 4)
        pulseDot.bounds = dotBox
        pulseDot.path = CGPath(ellipseIn: dotBox, transform: nil)
        pulseDot.fillColor = tint.cgColor
        pulseDot.isHidden = !moving || rich

        show(at: moving ? CACurrentMediaTime() : nil, startX: startX, endX: endX, midY: midY)
        CATransaction.commit()

        if moving { clock.start(in: self) } else { clock.stop() }
    }

    private func show(at time: CFTimeInterval?, startX: CGFloat, endX: CGFloat, midY: CGFloat) {
        guard let time else {
            pulseHalo.opacity = 0
            pulseDot.opacity = 0
            for pulse in richPulses { pulse.opacity = 0 }
            return
        }
        let raw = ((time - motionStart) / (1.35 / speed)).truncatingRemainder(dividingBy: 1.0)
        let progress = raw < 0 ? raw + 1 : raw
        if rich {
            for (index, pulse) in richPulses.enumerated() {
                var phase = progress + Double(index) / Double(richPulses.count)
                if phase >= 1 { phase -= 1 }
                let travel = direction == .forward ? phase : (1.0 - phase)
                pulse.position = CGPoint(x: startX + (endX - startX) * CGFloat(travel), y: midY)
                pulse.opacity = Float(sin(.pi * phase))
            }
            return
        }
        let travel = direction == .forward ? progress : (1.0 - progress)
        let x = startX + (endX - startX) * CGFloat(travel)
        let alpha = Float(sin(.pi * progress))
        pulseHalo.position = CGPoint(x: x, y: midY)
        pulseDot.position = CGPoint(x: x, y: midY)
        pulseHalo.opacity = alpha
        pulseDot.opacity = alpha
    }

    private func step(at time: CFTimeInterval) {
        guard clock.isRunning else { return }
        let inset: CGFloat = 3
        let startX = min(bounds.midX, bounds.minX + inset)
        let endX = max(bounds.midX, bounds.maxX - inset)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        show(at: time, startX: startX, endX: endX, midY: bounds.midY)
        CATransaction.commit()
    }
}

/// Crisp colored status dot with an optional AppKit/CALayer pulse ring stepped
/// by `NotchDecorativeClock`.
struct TacticalStatusDot: View {
    let color: Color
    var size: CGFloat = 6
    var pulsing: Bool = false

    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.notchPresentation) private var inNotch
    @Environment(\.colorScheme) private var colorScheme

    private var shouldPulse: Bool {
        pulsing && !reduceMotion && (inNotch || panelFocus.popoverIsVisible)
    }

    var body: some View {
        let _ = colorScheme
        ZStack {
            if shouldPulse {
                TacticalPulseRingHost(size: size, tint: NSColor(color))
                    .frame(width: size * 2.2, height: size * 2.2)
            }
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct TacticalPulseRingHost: NSViewRepresentable {
    let size: CGFloat
    let tint: NSColor

    func makeNSView(context: Context) -> TacticalPulseRingNSView {
        TacticalPulseRingNSView()
    }

    func updateNSView(_ view: TacticalPulseRingNSView, context: Context) {
        view.configure(size: size, tint: tint)
    }

    static func dismantleNSView(_ view: TacticalPulseRingNSView, coordinator: ()) {
        view.stop()
    }
}

private final class TacticalPulseRingNSView: NSView {
    private let ring = CAShapeLayer()
    private var dotSize: CGFloat = 6
    private var animates = true
    private var visibilityObserver: NSObjectProtocol?
    private var motionStart: CFTimeInterval = 0
    private lazy var clock = NotchDecorativeClock { [weak self] time in self?.step(at: time) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setAccessibilityElement(false)
        ring.fillColor = nil
        ring.lineWidth = 1
        layer?.addSublayer(ring)
    }

    required init?(coder: NSCoder) { nil }

    deinit {
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(size: CGFloat, tint: NSColor) {
        dotSize = size
        animates = true
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.strokeColor = tint.cgColor
        CATransaction.commit()
        updateLayers()
    }

    func stop() {
        animates = false
        updateLayers()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = window.map { window in
            NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                self?.updateLayers()
            }
        }
        updateLayers()
    }

    override func viewDidHide() { super.viewDidHide(); updateLayers() }
    override func viewDidUnhide() { super.viewDidUnhide(); updateLayers() }
    override func layout() { super.layout(); updateLayers() }

    private func updateLayers() {
        let moving = animates && !isHiddenOrHasHiddenAncestor
            && window?.isVisible == true && window?.occlusionState.contains(.visible) == true
        if moving, !clock.isRunning { motionStart = CACurrentMediaTime() }

        let box = CGRect(x: 0, y: 0, width: dotSize, height: dotSize)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.bounds = box
        ring.position = CGPoint(x: bounds.midX, y: bounds.midY)
        if ring.path?.boundingBox != box {
            ring.path = CGPath(ellipseIn: box, transform: nil)
        }
        ring.isHidden = !moving
        show(at: moving ? CACurrentMediaTime() : nil)
        CATransaction.commit()

        if moving { clock.start(in: self) } else { clock.stop() }
    }

    private func show(at time: CFTimeInterval?) {
        guard let time else {
            ring.transform = CATransform3DIdentity
            ring.opacity = 0
            return
        }
        let spread = NotchDecorativeClock.pulse(time - motionStart, period: 1.6)
        let scale = 1.0 + 0.9 * spread
        ring.transform = CATransform3DMakeScale(scale, scale, 1)
        ring.opacity = Float(0.6 * (1 - spread))
    }

    private func step(at time: CFTimeInterval) {
        guard clock.isRunning else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        show(at: time)
        CATransaction.commit()
    }
}

/// Compact `26 x 26` rounded panel icon button with hover tint and tactile press.
struct PanelIconButton: View {
    let systemImage: String
    let help: String
    var tint: Color? = nil
    var hoverTint: Color? = nil
    var isActive: Bool = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        let baseTint = tint ?? .accentColor
        let foreground: Color = isHovered
            ? (hoverTint ?? tint ?? .primary)
            : (isActive ? baseTint : (tint ?? .secondary))
        let fillTint = hoverTint ?? (isActive ? baseTint : .primary)
        let fillOpacity: Double = isHovered ? 0.14 : (isActive ? 0.11 : 0)

        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(foreground)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .fill(fillTint.opacity(fillOpacity))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .strokeBorder(fillTint.opacity(isHovered || isActive ? 0.22 : 0), lineWidth: 0.6)
                )
        }
        .buttonStyle(TactilePressStyle())
        .onHover { isHovered = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}
