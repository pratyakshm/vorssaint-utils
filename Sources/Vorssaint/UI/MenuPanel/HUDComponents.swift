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
            .minimumScaleFactor(0.8)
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
    @Environment(\.panelAccent) private var accent

    init(items: [PanelMetaItem]) {
        self.items = items
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3),
                  alignment: .leading,
                  spacing: DS.Space.medium) {
            ForEach(items.prefix(6)) { item in
                cell(item)
            }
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

/// Needle from the hub to just inside the arc, pointing along +x; the parent
/// rotates it.
private struct GaugeNeedle: Shape {
    var length: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: center)
        path.addLine(to: CGPoint(x: center.x + length, y: center.y))
        return path
    }
}

/// Centered tachometer dial: tick ring, accent arc, direction needle and an
/// optional readout. Animates only when `value` changes.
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

    private static let size: CGFloat = 140
    private static let arcWidth: CGFloat = 5
    private static let tickInset: CGFloat = 12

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
        let arcInset = Self.arcWidth / 2
        return ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outer = size.width / 2 - Self.tickInset + 4
                let steps = 40
                for i in 0...steps {
                    let major = i % 10 == 0
                    let angle = Angle.degrees(135 + 270 * Double(i) / Double(steps)).radians
                    let inner = outer - (major ? 7 : 3.5)
                    var tick = Path()
                    tick.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                    tick.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                    context.stroke(tick, with: .color(.white.opacity(0.10)),
                                   lineWidth: major ? 1.5 : 1)
                }
            }
            .padding(0)

            GaugeArc(progress: 1)
                .stroke(Color.white.opacity(0.06), style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
                .padding(Self.tickInset + 8 + arcInset)

            GaugeArc(progress: progress)
                .stroke(isOn ? accent : Color.white.opacity(0.2),
                        style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
                .shadow(color: isOn ? accent.opacity(0.15 + 0.55 * progress) : .clear,
                        radius: 3 + 11 * progress)
                .padding(Self.tickInset + 8 + arcInset)

            needle

            VStack(spacing: DS.Space.xxSmall) {
                if let readout {
                    Text(readout)
                        .font(DS.Font.hudHero)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if let caption, !caption.isEmpty {
                        PanelTag(caption)
                    }
                }
            }
            .padding(.horizontal, 34)
            .offset(y: 6)
        }
        .frame(width: Self.size, height: Self.size)
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.15), value: value)
        .contentShape(Circle())
    }

    private var needle: some View {
        let radius = Self.size / 2 - Self.tickInset - 8 - Self.arcWidth - 3
        let color = isOn ? accent : Color.white.opacity(0.3)
        return ZStack {
            GaugeNeedle(length: radius)
                .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
                .offset(x: radius)
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
        }
        .rotationEffect(.degrees(135 + 270 * progress))
    }
}
