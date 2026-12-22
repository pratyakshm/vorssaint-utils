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
    @Environment(\.colorScheme) private var colorScheme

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
            .foregroundStyle(color ?? HUDInk.label(accent, for: colorScheme))
            .textCase(.uppercase)
            .lineLimit(lines)
            .minimumScaleFactor(fits ? 0.85 : 1)
    }
}

/// A label's glyph: an SF Symbol, or one drawn here where no symbol says it.
enum PanelIcon: ExpressibleByStringLiteral {
    case symbol(String)
    /// A laptop seen from the side, its lid half shut.
    case closingLid

    init(stringLiteral name: String) { self = .symbol(name) }
}

struct PanelIconView: View {
    let icon: PanelIcon

    var body: some View {
        switch icon {
        case .symbol(let name):
            Image(systemName: name).font(DS.Font.hudGlyph).symbolRenderingMode(.monochrome)
        case .closingLid:
            ClosingLidShape()
                .stroke(style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .frame(width: 14, height: 11)
        }
    }
}

private struct ClosingLidShape: Shape {
    func path(in rect: CGRect) -> Path {
        let hinge = CGPoint(x: rect.maxX - 1.5, y: rect.maxY - 1.5)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 0.5, y: hinge.y))
        path.addLine(to: hinge)
        path.addLine(to: CGPoint(x: rect.minX + 4, y: rect.minY + 0.5))
        return path
    }
}

/// One cell of a `PanelMetaGrid`.
struct PanelMetaItem: Identifiable {
    /// The label is unique within a grid, so a cell keeps its hover and its
    /// tooltip while the readings around it change.
    var id: String { label }
    var icon: PanelIcon?
    var label: String
    var value: String
    /// Non-nil makes the cell a toggle: on tints accent, off dims.
    var isOn: Bool?
    var action: (() -> Void)?
    var valueColor: Color?
    /// The tooltip's heading, when the short label needs spelling out.
    var helpTitle: String?
    var help: String?
    /// An information cell with nothing to report right now (its feature is
    /// off): label and value dim like an off toggle.
    var dimmed: Bool

    init(icon: PanelIcon? = nil,
         label: String,
         value: String,
         isOn: Bool? = nil,
         action: (() -> Void)? = nil,
         valueColor: Color? = nil,
         helpTitle: String? = nil,
         help: String? = nil,
         dimmed: Bool = false) {
        self.icon = icon
        self.label = label
        self.value = value
        self.isOn = isOn
        self.action = action
        self.valueColor = valueColor
        self.helpTitle = helpTitle
        self.help = help
        self.dimmed = dimmed
    }
}

/// Three columns by default, up to two rows of label-over-value cells. No cell chrome;
/// only spacing separates them. Columns match a three-up `HStack` with
/// `DS.Space.small` spacing, so a row of big numbers above lines up with them.
struct PanelMetaGrid: View {
    let items: [PanelMetaItem]
    var columns = 3

    var body: some View {
        let shown = Array(items.prefix(columns * 2))
        VStack(alignment: .leading, spacing: DS.Space.large) {
            ForEach(Array(stride(from: 0, to: shown.count, by: columns)), id: \.self) { start in
                HStack(alignment: .top, spacing: DS.Space.small) {
                    ForEach(shown[start..<min(start + columns, shown.count)]) { item in
                        PanelMetaCell(item: item)
                    }
                    // A short last row keeps the columns of the row above.
                    ForEach(min(shown.count - start, columns)..<columns, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                    }
                }
            }
        }
    }
}

private struct PanelMetaCell: View {
    let item: PanelMetaItem
    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    private static let dimTint = HUDInk.adaptive(dark: 0xFFFFFF, 0.35, light: 0x12161C, 0.5)

    var body: some View {
        Group {
            if let action = item.action {
                Button(action: action) {
                    content.contentShape(Rectangle())
                }
                .buttonStyle(TactilePressStyle())
                .onHover { isHovered = $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
            } else {
                content.contentShape(Rectangle())
            }
        }
        .panelTooltip(item.helpTitle ?? item.label, item.help)
    }

    private var content: some View {
        let dimmed = item.isOn == false || item.dimmed
        // A toggle under the pointer rises out of the panel, on or off.
        let tint: Color = dimmed ? (isHovered ? HUDInk.secondary : Self.dimTint)
            : HUDInk.label(accent, for: colorScheme)
        let off: InstrumentInk = isHovered ? .raised : .engraved
        let ink: InstrumentInk = item.valueColor.map { .lit($0) }
            ?? (dimmed ? off : (item.isOn == true ? .lit(accent) : .raised))
        return VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            HStack(spacing: DS.Space.xxSmall) {
                if let icon = item.icon {
                    PanelIconView(icon: icon)
                        .instrumentInk(dimmed ? off : (item.isOn == true ? .lit(accent) : .mark(accent)))
                        // One slot for every glyph keeps the labels in line.
                        .fixedSize()
                        .frame(minWidth: 16, minHeight: 14, maxHeight: 14, alignment: .leading)
                        .accessibilityHidden(true)
                }
                Text(item.label)
                    .font(DS.Font.hudMetaLabel)
                    .tracking(0.6)
                    .textCase(.uppercase)
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Text(item.value)
                .font(item.value == "∞" ? DS.Font.hudInfinity : DS.Font.hudMetaValue)
                .frame(height: 27)
                .instrumentInk(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
