// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// A small history graph: an oscilloscope-style smooth area curve with subtle
/// reticle guides, soft glow, and optional interactive hover scrubber. Hand-drawn
/// with `Canvas` so the app needs no charting framework (and stays clear of the
/// SwiftUI macro plugins the Command Line Tools cannot load).
///
/// `maxValue` fixes the vertical scale (CPU/memory use 1.0 for an absolute 0–100%
/// reading); when nil the graph auto-scales to its own peak (network, power).
struct Sparkline: View {
    var values: [Double]
    var color: Color
    var maxValue: Double? = nil
    var fillOpacity: Double = 0.16
    var lineWidth: CGFloat = 1.5
    var showsZeroBaseline = false
    var showsReticle: Bool = true
    var showsEndpointDot: Bool = true
    var formatValue: ((Double) -> String)? = nil

    @State private var hoverX: CGFloat?
    @State private var pillWidth: CGFloat = 44
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let baselineY = max(0.5, size.height - 0.5)
            let points = Self.points(for: values, maxValue: maxValue, in: size, baselineY: baselineY)
            let hoveredIndex: Int? = (formatValue != nil && points.count >= 2)
                ? hoverX.flatMap { Self.nearestIndex(forX: $0, count: values.count, width: size.width) }
                : nil

            if points.count >= 2 {
                let plot = Canvas { context, canvasSize in
                    if showsReticle {
                        let guideColor = Color.primary.opacity(0.055)
                        for ratio in [0.33, 0.66] {
                            let y = canvasSize.height * ratio
                            var guide = Path()
                            guide.move(to: CGPoint(x: 0, y: y))
                            guide.addLine(to: CGPoint(x: canvasSize.width, y: y))
                            context.stroke(guide, with: .color(guideColor), lineWidth: 0.75)
                        }
                    }

                    let curve = Self.smoothCurve(through: points)
                    var fillPath = curve
                    fillPath.addLine(to: CGPoint(x: points[points.count - 1].x, y: baselineY))
                    fillPath.addLine(to: CGPoint(x: points[0].x, y: baselineY))
                    fillPath.closeSubpath()

                    context.fill(
                        fillPath,
                        with: .linearGradient(
                            Gradient(colors: [color.opacity(fillOpacity), color.opacity(0)]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: 0, y: baselineY)
                        )
                    )

                    if showsZeroBaseline {
                        var baseline = Path()
                        baseline.move(to: CGPoint(x: 0, y: baselineY))
                        baseline.addLine(to: CGPoint(x: canvasSize.width, y: baselineY))
                        context.stroke(baseline, with: .color(Color.primary.opacity(0.10)), lineWidth: 1)
                    }

                    let strokeStyle = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                    let glowStyle = StrokeStyle(lineWidth: lineWidth * 2.5, lineCap: .round, lineJoin: .round)
                    context.stroke(curve, with: .color(color.opacity(0.18)), style: glowStyle)
                    context.stroke(curve, with: .color(color), style: strokeStyle)

                    if let hoveredIndex, points.indices.contains(hoveredIndex) {
                        let point = points[hoveredIndex]
                        var crosshair = Path()
                        crosshair.move(to: CGPoint(x: point.x, y: 0))
                        crosshair.addLine(to: CGPoint(x: point.x, y: canvasSize.height))
                        context.stroke(crosshair, with: .color(Color.primary.opacity(0.28)), lineWidth: 1)

                        let haloRect = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                        context.fill(Path(ellipseIn: haloRect), with: .color(color.opacity(0.26)))
                        let dotRect = CGRect(x: point.x - 2.25, y: point.y - 2.25, width: 4.5, height: 4.5)
                        context.fill(Path(ellipseIn: dotRect), with: .color(color))
                    } else if showsEndpointDot, let tip = points.last {
                        let haloRect = CGRect(x: tip.x - 3.5, y: tip.y - 3.5, width: 7, height: 7)
                        context.fill(Path(ellipseIn: haloRect), with: .color(color.opacity(0.22)))
                        let dotRect = CGRect(x: tip.x - 1.75, y: tip.y - 1.75, width: 3.5, height: 3.5)
                        context.fill(Path(ellipseIn: dotRect), with: .color(color))
                    }
                }

                if let formatValue {
                    plot
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let location):
                                hoverX = location.x
                            case .ended:
                                hoverX = nil
                            }
                        }
                        .overlay(alignment: .topLeading) {
                            if let hoveredIndex,
                               values.indices.contains(hoveredIndex),
                               points.indices.contains(hoveredIndex) {
                                let clampedX = min(
                                    max(2, points[hoveredIndex].x - pillWidth * 0.5),
                                    max(2, size.width - pillWidth - 2)
                                )
                                Text(formatValue(values[hoveredIndex]))
                                    .font(DS.Font.panelFloorEmphasis)
                                    .monospacedDigit()
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.5)
                                    )
                                    .background(
                                        GeometryReader { proxy in
                                            Color.clear.preference(key: SparklinePillWidthKey.self,
                                                                   value: proxy.size.width)
                                        }
                                    )
                                    .offset(x: clampedX, y: 2)
                                    .allowsHitTesting(false)
                            }
                        }
                        .onPreferenceChange(SparklinePillWidthKey.self) { width in
                            if abs(pillWidth - width) > 0.5 {
                                pillWidth = width
                            }
                        }
                } else {
                    plot
                }
            }
        }
    }

    private static func points(for values: [Double],
                               maxValue: Double?,
                               in size: CGSize,
                               baselineY: CGFloat) -> [CGPoint] {
        guard values.count >= 2, size.width > 0 else { return [] }
        let peak = max(maxValue ?? (values.max() ?? 1), 0.0001)
        let topY: CGFloat = 1.5
        let plotHeight = max(1, baselineY - topY)
        let lastIndex = values.count - 1
        return values.enumerated().map { index, value in
            let x = size.width * CGFloat(index) / CGFloat(lastIndex)
            let normalized = min(1, max(0, value / peak))
            let y = baselineY - plotHeight * CGFloat(normalized)
            return CGPoint(x: x, y: y)
        }
    }

    private static func smoothCurve(through points: [CGPoint]) -> Path {
        var path = Path()
        guard points.count >= 2 else { return path }
        path.move(to: points[0])
        if points.count == 2 {
            path.addLine(to: points[1])
            return path
        }
        for i in 1..<points.count {
            let previous = points[i - 1]
            let current = points[i]
            let midpoint = CGPoint(x: (previous.x + current.x) * 0.5,
                                   y: (previous.y + current.y) * 0.5)
            if i == 1 {
                path.addLine(to: midpoint)
            } else {
                path.addQuadCurve(to: midpoint, control: previous)
            }
        }
        path.addLine(to: points[points.count - 1])
        return path
    }

    private static func nearestIndex(forX x: CGFloat, count: Int, width: CGFloat) -> Int? {
        guard count >= 2, width > 0 else { return nil }
        let clamped = min(max(0, x), width)
        let step = width / CGFloat(count - 1)
        let raw = Int((clamped / step).rounded())
        return min(count - 1, max(0, raw))
    }
}

private struct SparklinePillWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 44
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

extension View {
    /// Marks the top of a graph with a dashed rule and names its value on that
    /// rule, so the number reads as the scale and not as a sample.
    func graphCeilingLabel(_ text: String) -> some View {
        modifier(GraphCeilingLabel(text: text))
    }
}

private struct GraphCeilingLabel: ViewModifier {
    @AppStorage(DefaultsKey.monitorGraphScale) private var visible = true
    let text: String

    func body(content: Content) -> some View {
        if visible {
            content
                .overlay {
                    GeometryReader { geometry in
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: 0.5))
                            path.addLine(to: CGPoint(x: geometry.size.width, y: 0.5))
                        }
                        .stroke(Color.primary.opacity(0.16),
                                style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    }
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .topTrailing) {
                    Text(text)
                        .font(DS.Font.panelFloor)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                        .padding(.trailing, 2)
                        .allowsHitTesting(false)
                }
        } else {
            content
        }
    }
}

/// Popover trace under a big number: a smooth curve through the samples, a fill
/// fading to nothing at the floor, a dotted floor and a glowing head on the
/// newest sample. The oldest samples fade in from the left. With fewer than
/// three samples it draws nothing, so a fresh panel never shows a flat stub.
/// Static `Canvas` drawing; it redraws only when the samples change.
struct HUDSparkline: View {
    var values: [Double]
    var color: Color
    /// Fixed top of the scale (floor at zero). Nil fits the visible window
    /// with headroom, so small moves still read as movement.
    var maxValue: Double? = nil
    /// Smallest span the fitted scale zooms to, in value units.
    var minimumSpan: Double = 0.08
    /// Newest samples kept on screen.
    var window: Int = 48

    @Environment(\.colorScheme) private var colorScheme

    static let minimumSamples = 3

    var body: some View {
        let samples = Array(values.suffix(window)).filter(\.isFinite)
        let onPale = colorScheme == .light
        if samples.count >= Self.minimumSamples {
            Canvas { context, size in
                Self.draw(samples, color: self.color, maxValue: self.maxValue, minimumSpan: self.minimumSpan,
                          onPale: onPale, in: &context, size: size)
            }
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0),
                                       .init(color: .black, location: 0.28)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .accessibilityHidden(true)
        } else {
            Color.clear
                .accessibilityHidden(true)
        }
    }

    private static func draw(_ samples: [Double],
                             color: Color,
                             maxValue: Double?,
                             minimumSpan: Double,
                             onPale: Bool,
                             in context: inout GraphicsContext,
                             size: CGSize) {
        guard let low = samples.min(), let high = samples.max(), size.width > 12 else { return }
        let floor: Double
        let ceiling: Double
        if let maxValue {
            floor = 0
            ceiling = max(maxValue, high, 0.0001)
        } else {
            let span = max(high - low, minimumSpan)
            floor = max(0, (high + low) / 2 - span * 0.75)
            ceiling = floor + span * 1.5
        }
        // Room for the head's halo on the right and top.
        let top: CGFloat = 5
        let bottom = size.height - 1.5
        let right = size.width - 6
        let last = samples.count - 1
        let points: [CGPoint] = samples.enumerated().map { index, value in
            let normalized = min(1, max(0, (value - floor) / max(ceiling - floor, 0.0001)))
            return CGPoint(x: right * CGFloat(index) / CGFloat(last),
                           y: bottom - (bottom - top) * CGFloat(normalized))
        }
        let curve = catmullRom(points, top: top, bottom: bottom)

        var area = curve
        area.addLine(to: CGPoint(x: points[last].x, y: bottom))
        area.addLine(to: CGPoint(x: points[0].x, y: bottom))
        area.closeSubpath()
        context.fill(area, with: .linearGradient(Gradient(colors: [color.opacity(onPale ? 0.26 : 0.32), color.opacity(0)]),
                                                 startPoint: CGPoint(x: 0, y: top),
                                                 endPoint: CGPoint(x: 0, y: bottom)))

        var floorLine = Path()
        floorLine.move(to: CGPoint(x: 0, y: bottom + 0.75))
        floorLine.addLine(to: CGPoint(x: right, y: bottom + 0.75))
        context.stroke(floorLine, with: .color(floorInk),
                       style: StrokeStyle(lineWidth: 0.75, dash: [1, 3]))

        context.stroke(curve, with: .color(color),
                       style: StrokeStyle(lineWidth: onPale ? 1.75 : 1.5, lineCap: .round, lineJoin: .round))

        // On a pale panel light cannot glow, so the head is a larger solid dot
        // in a soft tinted shadow instead of a small spark in a bright halo.
        let head = points[last]
        context.fill(Path(ellipseIn: CGRect(x: head.x - 6, y: head.y - 6, width: 12, height: 12)),
                     with: .radialGradient(Gradient(colors: [color.opacity(onPale ? 0.42 : 0.6), color.opacity(0)]),
                                           center: head, startRadius: 0, endRadius: 6))
        let dot: CGFloat = onPale ? 2.75 : 2
        context.fill(Path(ellipseIn: CGRect(x: head.x - dot, y: head.y - dot, width: dot * 2, height: dot * 2)),
                     with: .color(color))
        context.fill(Path(ellipseIn: CGRect(x: head.x - 0.9, y: head.y - 0.9, width: 1.8, height: 1.8)),
                     with: .color(Color.white.opacity(0.9)))
    }

    private static let floorInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.1, light: 0x12161C, 0.22)

    /// Catmull-Rom spline through every sample as cubic Béziers, with control
    /// points held inside the plot so the curve never overshoots the floor.
    private static func catmullRom(_ points: [CGPoint], top: CGFloat, bottom: CGFloat) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        guard points.count > 1 else { return path }
        func clamp(_ point: CGPoint) -> CGPoint {
            CGPoint(x: point.x, y: min(bottom, max(top, point.y)))
        }
        for index in 0..<(points.count - 1) {
            let p0 = points[max(0, index - 1)]
            let p1 = points[index]
            let p2 = points[index + 1]
            let p3 = points[min(points.count - 1, index + 2)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: clamp(c1), control2: clamp(c2))
        }
        return path
    }
}
