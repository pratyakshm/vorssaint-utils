// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Small uppercase accent label. Replaces pills and capsules: no background,
/// no border, just saturated text. Every label in the popover uses this one
/// size (`DS.Font.hudLabel`, 11 pt medium).
struct PanelTag: View {
    let text: String
    var color: Color? = nil
    var lines: Int = 1
    /// Lets a long translation shrink slightly instead of truncating.
    var fits: Bool = false
    @Environment(\.panelAccent) private var accent

    init(_ text: String, color: Color? = nil, lines: Int = 1, fits: Bool = false) {
        self.text = text
        self.color = color
        self.lines = lines
        self.fits = fits
    }

    var body: some View {
        Text(text)
            .font(DS.Font.hudLabel)
            .tracking(0.5)
            .foregroundStyle(color ?? accent)
            .textCase(.uppercase)
            .lineLimit(lines)
            .minimumScaleFactor(fits ? 0.85 : 1)
    }
}

/// One cell of a `PanelMetaGrid`. An icon with an empty label shows only the
/// icon (an illustration instead of text).
struct PanelMetaItem: Identifiable {
    let id = UUID()
    var icon: String?
    var label: String
    var value: String
    /// Non-nil makes the cell a toggle: on tints accent, off dims.
    var isOn: Bool?
    var action: (() -> Void)?
    var valueColor: Color?
    var help: String?
    /// An information cell with nothing to report right now (its feature is
    /// off): label and value dim like an off toggle.
    var dimmed: Bool

    init(icon: String? = nil,
         label: String,
         value: String,
         isOn: Bool? = nil,
         action: (() -> Void)? = nil,
         valueColor: Color? = nil,
         help: String? = nil,
         dimmed: Bool = false) {
        self.icon = icon
        self.label = label
        self.value = value
        self.isOn = isOn
        self.action = action
        self.valueColor = valueColor
        self.help = help
        self.dimmed = dimmed
    }
}

/// Three columns, up to two rows of label-over-value cells. No cell chrome;
/// only spacing separates them. Columns match a three-up `HStack` with
/// `DS.Space.small` spacing, so a row of big numbers above lines up with them.
struct PanelMetaGrid: View {
    let items: [PanelMetaItem]
    /// Adds extra space after this many rows (1-based), to set an info row
    /// apart from a toggle row without lines or borders.
    var breakAfterRow: Int?
    @Environment(\.panelAccent) private var accent

    private static let dimTint = Color.white.opacity(0.35)
    private static let columns = Array(
        repeating: GridItem(.flexible(), spacing: DS.Space.small, alignment: .topLeading),
        count: 3
    )

    init(items: [PanelMetaItem], breakAfterRow: Int? = nil) {
        self.items = items
        self.breakAfterRow = breakAfterRow
    }

    private func grid(_ slice: ArraySlice<PanelMetaItem>) -> some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: DS.Space.medium) {
            ForEach(Array(slice)) { item in
                cell(item)
            }
        }
    }

    var body: some View {
        let capped = items.prefix(6)
        if let breakAfterRow, breakAfterRow > 0, capped.count > breakAfterRow * 3 {
            let cut = capped.startIndex + breakAfterRow * 3
            VStack(alignment: .leading, spacing: DS.Space.large) {
                grid(capped[capped.startIndex..<cut])
                grid(capped[cut...])
            }
        } else {
            grid(capped)
        }
    }

    @ViewBuilder
    private func cell(_ item: PanelMetaItem) -> some View {
        if let action = item.action {
            Button(action: action) {
                cellContent(item)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(item.help ?? "")
            .accessibilityHint(item.help ?? "")
        } else {
            cellContent(item)
                .help(item.help ?? "")
        }
    }

    private func cellContent(_ item: PanelMetaItem) -> some View {
        let dimmed = item.isOn == false || item.dimmed
        let tint: Color = dimmed ? Self.dimTint : accent
        let valueTint: Color = item.valueColor
            ?? (dimmed ? Self.dimTint : (item.isOn == true ? accent : Color.white))
        return VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            if item.label.isEmpty, let icon = item.icon {
                Image(systemName: icon)
                    .font(DS.Font.hudValue)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            } else {
                HStack(spacing: DS.Space.xxSmall) {
                    if let icon = item.icon {
                        Image(systemName: icon)
                            .font(DS.Font.hudIcon)
                            .foregroundStyle(tint)
                            .fixedSize()
                            .frame(minWidth: 12, alignment: .leading)
                            .accessibilityHidden(true)
                    }
                    PanelTag(item.label, color: tint, fits: true)
                }
            }
            Text(item.value)
                .font(DS.Font.hudValue)
                .foregroundStyle(valueTint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// 270 degree arc, open at the bottom, starting at the lower left.
private struct GaugeArc: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard progress > 0 else { return path }
        let radius = min(rect.width, rect.height) / 2
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY),
                    radius: radius,
                    startAngle: .degrees(135),
                    endAngle: .degrees(135 + 270 * min(1, progress)),
                    clockwise: false)
        return path
    }
}

/// Tapered needle along +x between two radii; the parent rotates it. It never
/// reaches the center, so it cannot cross the readout.
private struct GaugePointer: Shape {
    var innerRadius: CGFloat
    var outerRadius: CGFloat
    var baseWidth: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let half = baseWidth / 2
        path.move(to: CGPoint(x: center.x + innerRadius, y: center.y - half))
        path.addLine(to: CGPoint(x: center.x + outerRadius, y: center.y - 0.45))
        path.addQuadCurve(to: CGPoint(x: center.x + outerRadius, y: center.y + 0.45),
                          control: CGPoint(x: center.x + outerRadius + 0.8, y: center.y))
        path.addLine(to: CGPoint(x: center.x + innerRadius, y: center.y + half))
        path.closeSubpath()
        return path
    }
}

/// Machined metal ring around the dial. No inputs, so SwiftUI never redraws it
/// when the gauge value changes.
private struct GaugeBezel: View {
    let size: CGFloat
    let width: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(
                    colors: [Color(white: 0.30), Color(white: 0.09), Color(white: 0.22),
                             Color(white: 0.07), Color(white: 0.28), Color(white: 0.10),
                             Color(white: 0.30)],
                    center: .center))
            // Rounds the ring: darker toward the outer rim.
            Circle()
                .fill(RadialGradient(colors: [Color.clear, Color.black.opacity(0.38)],
                                     center: .center, startRadius: size * 0.3,
                                     endRadius: size / 2))
            // Knurled outer edge: fine radial grooves catch the light unevenly.
            Canvas { context, canvas in
                let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                let outer = size / 2 - 1.5
                let inner = outer - 3
                var grooves = Path()
                for index in 0..<144 {
                    let angle = Double(index) / 144 * 2 * .pi
                    grooves.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                    grooves.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                }
                context.stroke(grooves, with: .color(Color.black.opacity(0.32)), lineWidth: 0.6)
            }
            // Specular highlight on the top outer edge.
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.55), Color.white.opacity(0.06), Color.clear],
                                             startPoint: .top, endPoint: .center),
                              lineWidth: 1)
            // Inner bevel: the step down to the face is shaded at the top and
            // lit at the bottom, where it faces the light.
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.black.opacity(0.75), Color.black.opacity(0.2)],
                                             startPoint: .top, endPoint: .bottom),
                              lineWidth: 2.5)
                .padding(width - 2.5)
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.clear, Color.clear, Color.white.opacity(0.24)],
                                             startPoint: .top, endPoint: .bottom),
                              lineWidth: 0.75)
                .padding(width - 3.25)
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(0.6), radius: 10, x: 0, y: 6)
    }
}

/// Recessed dial face: radial falloff (the vignette), faint static scanlines and
/// a soft rim shadow. No inputs, so it renders once.
private struct GaugeFace: View {
    let radius: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(white: 0.115), Color(white: 0.05), Color(white: 0.012)],
                                     center: .center, startRadius: 0, endRadius: radius))
            Canvas { context, canvas in
                var lines = Path()
                var y: CGFloat = 0.5
                while y < canvas.height {
                    lines.move(to: CGPoint(x: 0, y: y))
                    lines.addLine(to: CGPoint(x: canvas.width, y: y))
                    y += 2
                }
                context.stroke(lines, with: .color(Color.white.opacity(0.022)), lineWidth: 0.5)
            }
            .clipShape(Circle())
            Circle()
                .stroke(Color.black.opacity(0.85), lineWidth: 10)
                .blur(radius: 6)
                .clipShape(Circle())
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

/// Cover glass: one soft reflection across the upper face.
private struct GaugeGlass: View {
    let radius: CGFloat

    var body: some View {
        Ellipse()
            .fill(LinearGradient(colors: [Color.white.opacity(0.075), Color.white.opacity(0)],
                                 startPoint: .top, endPoint: .bottom))
            .frame(width: radius * 1.55, height: radius * 0.95)
            .offset(y: -radius * 0.45)
            .frame(width: radius * 2, height: radius * 2)
            .clipShape(Circle())
            .allowsHitTesting(false)
    }
}

/// Physical tachometer dial: knurled metallic bezel, recessed face with
/// scanlines and cover glass, fine tick ring, and a backlit accent arc whose
/// glow (bloom over the ticks and bezel, lit ticks, needle tip) grows with the
/// value. Off shows the dial unlit. The one place in the panel with shadows.
/// The static parts never redraw; the rest redraws only when `value` changes.
struct HeroGauge: View {
    var value: Double?
    var isOn: Bool
    var readout: String?
    var caption: String?
    /// Numerals at the start and end of the scale, such as "0" and "100".
    var scale: (start: String, end: String)?
    var accessibilityLabel: String
    var action: (() -> Void)?

    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(value: Double?,
         isOn: Bool,
         readout: String?,
         caption: String?,
         scale: (start: String, end: String)? = nil,
         accessibilityLabel: String,
         action: (() -> Void)? = nil) {
        self.value = value
        self.isOn = isOn
        self.readout = readout
        self.caption = caption
        self.scale = scale
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    private static let size: CGFloat = 180
    private static let bezelWidth: CGFloat = 12
    private static let faceRadius: CGFloat = 78
    private static let arcRadius: CGFloat = 54
    private static let arcWidth: CGFloat = 6
    private static let tickOuter: CGFloat = 74
    private static let pointerInner: CGFloat = 41
    private static let pointerOuter: CGFloat = 69
    private static let readoutWidth: CGFloat = 84

    private var progress: Double { min(1, max(0, value ?? 0)) }
    /// Light output, 0...1: none when off, brighter as the value climbs.
    private var glow: Double { isOn ? 0.35 + 0.65 * progress : 0 }

    var body: some View {
        if let action {
            Button {
                PanelHaptics.tap()
                action()
            } label: {
                dial
            }
            .buttonStyle(TactilePressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(readout ?? "")
            .accessibilityAddTraits(.isButton)
        } else {
            dial
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue(readout ?? "")
        }
    }

    private var dial: some View {
        ZStack {
            GaugeBezel(size: Self.size, width: Self.bezelWidth)
            GaugeFace(radius: Self.faceRadius)
            if isOn {
                backlight
            }
            ticks
            arcs
            pointer
            GaugeGlass(radius: Self.faceRadius)
            readoutStack
        }
        .frame(width: Self.size, height: Self.size)
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.15), value: value)
        .contentShape(Circle())
    }

    /// Light behind the dial: a faint wash on the face and a spill along the
    /// bezel beside the lit arc.
    private var backlight: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [accent.opacity(0.04 + 0.08 * glow), Color.clear],
                                     center: .center, startRadius: 0, endRadius: Self.faceRadius))
                .frame(width: Self.faceRadius * 2, height: Self.faceRadius * 2)
            // Reflection on the metal ring, held to the ring itself.
            GaugeArc(progress: progress)
                .stroke(accent.opacity(0.04 + 0.1 * glow),
                        style: StrokeStyle(lineWidth: Self.bezelWidth * 0.6, lineCap: .round))
                .frame(width: Self.size - Self.bezelWidth * 1.4, height: Self.size - Self.bezelWidth * 1.4)
                .blur(radius: 5 + 4 * glow)
                .frame(width: Self.size, height: Self.size)
                .mask { Circle().strokeBorder(Color.black, lineWidth: Self.bezelWidth) }
                .blendMode(.plusLighter)
        }
        .frame(width: Self.size, height: Self.size)
        .allowsHitTesting(false)
    }

    private var ticks: some View {
        let lit = isOn ? progress : -1
        let color = accent
        let light = glow
        let scale = scale
        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let steps = 50
            var dimMinor = Path()
            var dimMajor = Path()
            var litMinor = Path()
            var litMajor = Path()
            for index in 0...steps {
                let major = index % 5 == 0
                let fraction = Double(index) / Double(steps)
                let angle = Angle.degrees(135 + 270 * fraction).radians
                let outer = Self.tickOuter
                let inner = outer - (major ? 8 : 4)
                let start = CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner)
                let end = CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer)
                let isLit = fraction <= lit + 0.0001
                switch (isLit, major) {
                case (true, true): litMajor.move(to: start); litMajor.addLine(to: end)
                case (true, false): litMinor.move(to: start); litMinor.addLine(to: end)
                case (false, true): dimMajor.move(to: start); dimMajor.addLine(to: end)
                case (false, false): dimMinor.move(to: start); dimMinor.addLine(to: end)
                }
            }
            context.stroke(dimMinor, with: .color(Color.white.opacity(0.16)), lineWidth: 0.8)
            context.stroke(dimMajor, with: .color(Color.white.opacity(0.38)), lineWidth: 1.5)
            if lit >= 0 {
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: color.opacity(0.5 + 0.45 * light), radius: 2 + 3 * light))
                    layer.stroke(litMinor, with: .color(color.opacity(0.8)), lineWidth: 1)
                    layer.stroke(litMajor, with: .color(color), lineWidth: 1.75)
                }
            }
            if let scale {
                // Just past each end of the sweep, under the arc's end caps.
                let radius: CGFloat = 60
                for (text, degrees) in [(scale.start, 117.0), (scale.end, 63.0)] {
                    let angle = Angle.degrees(degrees).radians
                    let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                    context.draw(Text(text)
                                    .font(DS.Font.hudLabel.monospacedDigit())
                                    .foregroundStyle(Color.white.opacity(0.4)),
                                 at: point)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private var arcs: some View {
        let frame = Self.arcRadius * 2
        return ZStack {
            // Recessed channel the light sits in.
            GaugeArc(progress: 1)
                .stroke(Color.black.opacity(0.7), style: StrokeStyle(lineWidth: Self.arcWidth + 2, lineCap: .round))
            GaugeArc(progress: 1)
                .stroke(Color.white.opacity(0.06), style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
            if isOn, progress > 0 {
                // Wide, faint bloom that washes over the ticks toward the bezel.
                GaugeArc(progress: progress)
                    .stroke(accent.opacity(0.06 + 0.12 * glow),
                            style: StrokeStyle(lineWidth: 20, lineCap: .round))
                    .blur(radius: 12 + 8 * glow)
                    .blendMode(.plusLighter)
                // Tight halo hugging the tube.
                GaugeArc(progress: progress)
                    .stroke(accent.opacity(0.22 + 0.33 * glow),
                            style: StrokeStyle(lineWidth: Self.arcWidth + 3, lineCap: .round))
                    .blur(radius: 3 + 2 * glow)
            }
            GaugeArc(progress: progress)
                .stroke(isOn ? accent : Color.white.opacity(0.2),
                        style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
            if isOn {
                // Hot filament down the middle of the tube.
                GaugeArc(progress: progress)
                    .stroke(Color.white.opacity(0.35 + 0.3 * glow),
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            }
        }
        .frame(width: frame, height: frame)
        .allowsHitTesting(false)
    }

    private var pointer: some View {
        let inner = Self.pointerInner
        let outer = Self.pointerOuter
        let rotation = Angle.degrees(135 + 270 * progress)
        let needleFill: AnyShapeStyle = isOn
            ? AnyShapeStyle(LinearGradient(colors: [accent.opacity(0.45), accent, Color.white],
                                           startPoint: UnitPoint(x: 0.5 + inner / Self.size, y: 0.5),
                                           endPoint: UnitPoint(x: 0.5 + outer / Self.size, y: 0.5)))
            : AnyShapeStyle(Color.white.opacity(0.32))
        return ZStack {
            GaugePointer(innerRadius: inner, outerRadius: outer)
                .fill(needleFill)
                .rotationEffect(rotation)
                .shadow(color: Color.black.opacity(0.7), radius: 1.5, x: 0, y: 1)
            if isOn {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.4 + 0.35 * glow))
                        .frame(width: 6 + 5 * glow, height: 6 + 5 * glow)
                        .blur(radius: 3 + 2 * glow)
                    Circle()
                        .fill(Color.white.opacity(0.95))
                        .frame(width: 2.5, height: 2.5)
                }
                .offset(x: outer - 1)
                .rotationEffect(rotation)
            }
        }
        .frame(width: Self.size, height: Self.size)
        .allowsHitTesting(false)
    }

    private var readoutStack: some View {
        VStack(spacing: DS.Space.xxSmall) {
            if let readout {
                Text(readout)
                    .font(DS.Font.hudHero)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let caption, !caption.isEmpty {
                    PanelTag(caption, fits: true)
                }
            }
        }
        .frame(width: Self.readoutWidth)
        .offset(y: 4)
    }
}
