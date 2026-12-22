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

    private static let dimTint = HUDInk.adaptive(dark: 0xFFFFFF, 0.35, light: 0x12161C, 0.5)
    private static let columns = Array(
        repeating: GridItem(.flexible(), spacing: DS.Space.small, alignment: .topLeading),
        count: 3
    )

    init(items: [PanelMetaItem], breakAfterRow: Int? = nil) {
        self.items = items
        self.breakAfterRow = breakAfterRow
    }

    private func grid(_ slice: ArraySlice<PanelMetaItem>) -> some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: DS.Space.large) {
            ForEach(Array(slice)) { item in
                cell(item)
            }
        }
    }

    var body: some View {
        let capped = items.prefix(6)
        if let breakAfterRow, breakAfterRow > 0, capped.count > breakAfterRow * 3 {
            let cut = capped.startIndex + breakAfterRow * 3
            VStack(alignment: .leading, spacing: DS.Space.xLarge) {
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
            ?? (dimmed ? Self.dimTint : (item.isOn == true ? accent : HUDInk.primary))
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
                    Text(item.label)
                        .font(DS.Font.hudMetaLabel)
                        .tracking(0.6)
                        .textCase(.uppercase)
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            Text(item.value)
                .font(DS.Font.hudMetaValue)
                .foregroundStyle(valueTint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A page opened on top of a section card: options, a per-app breakdown, the
/// curve editor. It is an overlay, so opening it covers the card instead of
/// growing the popover, and nothing on the page behind it moves. The content
/// scrolls inside the card's own height.
struct PanelDetailCover<Content: View>: View {
    let title: String
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.panelAccent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            Button(action: onClose) {
                HStack(spacing: DS.Space.xSmall) {
                    Image(systemName: "chevron.left")
                        .font(DS.Font.hudIcon)
                        .foregroundStyle(accent)
                    PanelTag(title)
                    Spacer(minLength: DS.Space.small)
                    Image(systemName: "xmark")
                        .font(DS.Font.hudIcon)
                        .foregroundStyle(HUDInk.adaptive(dark: 0xFFFFFF, 0.45, light: 0x12161C, 0.55))
                }
                .frame(height: 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)

            ScrollView(.vertical, showsIndicators: false) {
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(DS.Space.medium)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { plate }
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                .strokeBorder(HUDInk.hairline, lineWidth: 0.7)
        )
        .shadow(color: Color.black.opacity(colorScheme == .light ? 0.2 : 0.55), radius: 16, x: 0, y: 8)
        .transition(.opacity)
    }

    /// Light covers sit on the popover's native material, so they take its
    /// tone: the system window grey over a blur, dense enough that the card
    /// underneath never shows through.
    @ViewBuilder
    private var plate: some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
        if colorScheme == .light {
            shape.fill(.thickMaterial)
                .overlay(shape.fill(Color(nsColor: .windowBackgroundColor).opacity(0.94)))
        } else {
            shape.fill(PanelSurface.baseFill(for: colorScheme))
        }
    }
}
