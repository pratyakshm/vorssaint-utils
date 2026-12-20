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
