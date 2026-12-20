// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Small uppercase accent label. Replaces pills and capsules: no background,
/// no border, just saturated text.
struct PanelTag: View {
    let text: String
    var color: Color? = nil
    var lines: Int = 1
    @Environment(\.panelAccent) private var accent

    init(_ text: String, color: Color? = nil, lines: Int = 1) {
        self.text = text
        self.color = color
        self.lines = lines
    }

    var body: some View {
        Text(text)
            .font(DS.Font.hudLabel)
            .tracking(0.8)
            .foregroundStyle(color ?? accent)
            .textCase(.uppercase)
            .lineLimit(lines)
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

    init(icon: String? = nil,
         label: String,
         value: String,
         isOn: Bool? = nil,
         action: (() -> Void)? = nil,
         valueColor: Color? = nil,
         help: String? = nil) {
        self.icon = icon
        self.label = label
        self.value = value
        self.isOn = isOn
        self.action = action
        self.valueColor = valueColor
        self.help = help
    }
}

/// Three columns, up to two rows of label-over-value cells. No cell chrome;
/// only spacing separates them.
struct PanelMetaGrid: View {
    let items: [PanelMetaItem]
    /// Adds extra space after this many rows (1-based), to set an info row
    /// apart from a toggle row without lines or borders.
    var breakAfterRow: Int?
    @Environment(\.panelAccent) private var accent

    init(items: [PanelMetaItem], breakAfterRow: Int? = nil) {
        self.items = items
        self.breakAfterRow = breakAfterRow
    }

    private func grid(_ slice: ArraySlice<PanelMetaItem>) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3),
                  alignment: .leading,
                  spacing: DS.Space.medium) {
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
        let dimmed = item.isOn == false
        let tint: Color = dimmed ? Color.white.opacity(0.35) : accent
        let valueTint: Color = item.valueColor ?? (item.isOn == nil ? Color.white : tint)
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
                            .font(DS.Font.hudLabel)
                            .foregroundStyle(tint)
                            .accessibilityHidden(true)
                    }
                    PanelTag(item.label, color: tint)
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

/// Short pointer along +x between two radii; the parent rotates it. It never
/// reaches the center, so it cannot cross the readout.
private struct GaugePointer: Shape {
    var innerRadius: CGFloat
    var outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: CGPoint(x: center.x + innerRadius, y: center.y))
        path.addLine(to: CGPoint(x: center.x + outerRadius, y: center.y))
        return path
    }
}

/// Physical tachometer dial: metallic bezel, recessed face, fine tick ring,
/// glowing accent arc and a short pointer. The one place in the panel that
/// uses shadows. Animates only when `value` changes.
struct HeroGauge: View {
    var value: Double?
    var isOn: Bool
    var readout: String?
    var caption: String?
    var accessibilityLabel: String
    var action: (() -> Void)?

    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(value: Double?,
         isOn: Bool,
         readout: String?,
         caption: String?,
         accessibilityLabel: String,
         action: (() -> Void)? = nil) {
        self.value = value
        self.isOn = isOn
        self.readout = readout
        self.caption = caption
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    private static let size: CGFloat = 180
    private static let bezelWidth: CGFloat = 12
    private static let arcRadius: CGFloat = 56
    private static let arcWidth: CGFloat = 6
    private static let tickOuter: CGFloat = 75
    private static let pointerRadius: CGFloat = 64
    private static let readoutWidth: CGFloat = 84

    private var progress: Double { min(1, max(0, value ?? 0)) }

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
            bezel
            face
            ticks
            arcs
            pointer
            readoutStack
        }
        .frame(width: Self.size, height: Self.size)
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.15), value: value)
        .contentShape(Circle())
    }

    private var bezel: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(
                    colors: [Color(white: 0.30), Color(white: 0.09), Color(white: 0.22),
                             Color(white: 0.07), Color(white: 0.28), Color(white: 0.10),
                             Color(white: 0.30)],
                    center: .center))
            Circle()
                .fill(RadialGradient(colors: [Color.clear, Color.black.opacity(0.35)],
                                     center: .center, startRadius: Self.size * 0.3,
                                     endRadius: Self.size / 2))
            // Specular highlight on the top edge.
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.55), Color.white.opacity(0.06), Color.clear],
                                             startPoint: .top, endPoint: .center),
                              lineWidth: 1)
            // Dark lip where the bezel meets the face.
            Circle()
                .strokeBorder(Color.black.opacity(0.6), lineWidth: 1)
                .padding(Self.bezelWidth - 1)
        }
        .shadow(color: Color.black.opacity(0.6), radius: 10, x: 0, y: 6)
    }

    private var face: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(white: 0.115), Color(white: 0.05), Color(white: 0.015)],
                                 center: .center, startRadius: 0, endRadius: Self.size / 2 - Self.bezelWidth))
            .overlay(
                Circle()
                    .stroke(Color.black.opacity(0.85), lineWidth: 10)
                    .blur(radius: 6)
                    .clipShape(Circle())
            )
            .padding(Self.bezelWidth)
    }

    private var ticks: some View {
        let lit = isOn ? progress : -1
        let color = accent
        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let steps = 50
            for i in 0...steps {
                let major = i % 5 == 0
                let fraction = Double(i) / Double(steps)
                let angle = Angle.degrees(135 + 270 * fraction).radians
                let outer = Self.tickOuter
                let inner = outer - (major ? 8 : 4)
                var tick = Path()
                tick.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                tick.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                let isLit = fraction <= lit
                let shading: GraphicsContext.Shading = isLit
                    ? .color(color.opacity(major ? 1 : 0.7))
                    : .color(.white.opacity(major ? 0.38 : 0.16))
                context.stroke(tick, with: shading, lineWidth: major ? 1.5 : 0.8)
            }
        }
    }

    private var arcs: some View {
        let frame = Self.arcRadius * 2
        let track = GaugeArc(progress: 1)
            .stroke(Color.black.opacity(0.7), style: StrokeStyle(lineWidth: Self.arcWidth + 2, lineCap: .round))
            .frame(width: frame, height: frame)
        let trackInner = GaugeArc(progress: 1)
            .stroke(Color.white.opacity(0.07), style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
            .frame(width: frame, height: frame)
        return ZStack {
            track
            trackInner
            if isOn {
                GaugeArc(progress: progress)
                    .stroke(accent.opacity(0.3 + 0.55 * progress),
                            style: StrokeStyle(lineWidth: Self.arcWidth + 8, lineCap: .round))
                    .frame(width: frame, height: frame)
                    .blur(radius: 5 + 7 * progress)
            }
            GaugeArc(progress: progress)
                .stroke(isOn ? accent : Color.white.opacity(0.2),
                        style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
                .frame(width: frame, height: frame)
            if isOn {
                GaugeArc(progress: progress)
                    .stroke(Color.white.opacity(0.45),
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .frame(width: frame, height: frame)
            }
        }
    }

    private var pointer: some View {
        let inner = Self.pointerRadius * 0.72
        let outer = Self.pointerRadius * 0.96
        let color = isOn ? accent : Color.white.opacity(0.3)
        return ZStack {
            GaugePointer(innerRadius: inner, outerRadius: outer)
                .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            if isOn {
                Circle()
                    .fill(accent)
                    .frame(width: 9, height: 9)
                    .blur(radius: 3)
                    .offset(x: outer)
            }
            Circle()
                .fill(isOn ? Color.white : color)
                .frame(width: 3.5, height: 3.5)
                .offset(x: outer)
        }
        .rotationEffect(.degrees(135 + 270 * progress))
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
                    PanelTag(caption)
                }
            }
        }
        .frame(width: Self.readoutWidth)
        .offset(y: 4)
    }
}
