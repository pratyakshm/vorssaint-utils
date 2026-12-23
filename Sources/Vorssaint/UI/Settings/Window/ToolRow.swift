// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Where a row sits inside a raised group surface, so its corners and inset
/// hairline join seamlessly with neighbours.
struct GroupPosition: Equatable {
    let isFirst: Bool
    let isLast: Bool

    var corners: RectangleCornerRadii {
        let r = DS.Settings.groupRadius
        return RectangleCornerRadii(
            topLeading: isFirst ? r : 0,
            bottomLeading: isLast ? r : 0,
            bottomTrailing: isLast ? r : 0,
            topTrailing: isFirst ? r : 0
        )
    }
}

/// Raised card chrome shared by grouped sections on pushed pages and editors.
struct GroupSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background {
                let shape = RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous)
                shape
                    .fill(DS.Settings.group)
                    .shadow(color: DS.Settings.groupShadow, radius: 4, y: 1)
                shape
                    .strokeBorder(DS.Settings.groupEdge, lineWidth: 1)
            }
    }
}

/// Draws a single row's slice of a raised group surface, plus its inset bottom
/// hairline when another row follows.
struct GroupRowChrome: ViewModifier {
    let position: GroupPosition
    let hasSeparator: Bool
    var inset: CGFloat = DS.Settings.rowInset + DS.Settings.iconSlot + DS.Settings.gap

    func body(content: Content) -> some View {
        let shape = UnevenRoundedRectangle(cornerRadii: position.corners, style: .continuous)
        content
            .background {
                shape.fill(DS.Settings.group)
            }
            .overlay {
                shape.strokeBorder(DS.Settings.groupEdge, lineWidth: 0.75)
            }
            .overlay(alignment: .bottom) {
                if hasSeparator {
                    Rectangle()
                        .fill(DS.Settings.rule)
                        .frame(height: 1)
                        .padding(.leading, inset)
                        .padding(.trailing, DS.Settings.rowInset)
                }
            }
            .clipShape(shape)
    }
}

/// Everything a tool's row draws, read once per tick.
struct ToolState: Equatable {
    let title: String
    let line: String
    /// Nil for a tool without one switch.
    let isOn: Bool?
    let counts: Bool
    let readout: String?
    private(set) var permission: AppPermission?
    private(set) var needText: String?
    private(set) var needButton: String?

    var withoutPrompt: Self {
        var copy = self
        copy.needText = nil
        copy.needButton = nil
        return copy
    }
    let unavailableText: String?
    let opensWindow: Bool

    init(_ tool: Tool, model: SettingsModel, recentlyOff: [String: Date]) {
        let t = model.catalog.context.t
        title = tool.title
        line = tool.line
        if let unavailable = tool.unavailableNote?() {
            isOn = nil
            counts = false
            needText = nil
            needButton = nil
            unavailableText = unavailable
            readout = unavailable
            opensWindow = false
            return
        }
        unavailableText = nil
        isOn = tool.main.map(\.isOn)
        counts = tool.isOn
        let need = model.need(of: tool, isOn: counts)
        permission = need?.permission
        needText = need?.text
        needButton = need?.button
        if need != nil {
            readout = nil
        } else if let off = recentlyOff[tool.id], !counts, Calendar.current.isDateInToday(off) {
            readout = t.offSinceToday
        } else if tool.main == nil, tool.features.count > 1 {
            readout = tool.readout() ?? String(format: t.onCountFormat, tool.featuresOn)
        } else {
            readout = counts || tool.features.isEmpty ? tool.readout() : nil
        }
        if case .window = tool.opens { opensWindow = tool.main?.isAvailable ?? true } else { opensWindow = false }
    }
}

/// A tool as one line: monochrome icon and name on the left, live fact and
/// controls (switch, button, chevron) aligned on the right.
struct ToolRow: View, Equatable {
    enum Style: Equatable {
        case plain
        case found(match: String)
    }

    let tool: Tool
    let state: ToolState
    var style = Style.plain
    var groupPosition = GroupPosition(isFirst: true, isLast: true)
    var isSelected = false
    /// The first result, which Return opens before any arrow is pressed.
    var isSuggested = false
    let model: SettingsModel

    @State private var isHovered = false

    static func == (lhs: ToolRow, rhs: ToolRow) -> Bool {
        lhs.tool.id == rhs.tool.id && lhs.state == rhs.state && lhs.style == rhs.style
            && lhs.groupPosition == rhs.groupPosition
            && lhs.isSelected == rhs.isSelected && lhs.isSuggested == rhs.isSuggested
    }

    private var match: String { if case .found(let match) = style { return match } else { return "" } }
    private var hasLine: Bool { style != .plain }
    private var isOff: Bool { !state.counts && !tool.features.isEmpty }
    private var canOpenDetail: Bool {
        !(state.opensWindow && tool.settings.isEmpty)
    }

    var body: some View {
        HStack(spacing: DS.Space.medium) {
            Button { model.activate(tool) } label: { leadingLabel }
                .buttonStyle(.plain)
                .accessibilityLabel(state.title)
                .accessibilityValue([hasLine ? state.line : nil, state.needText ?? state.readout]
                    .compactMap { $0 }.joined(separator: ", "))

            if let button = state.needButton {
                Button(button) { model.need(of: tool)?.action() }
                    .buttonStyle(SettingsPillStyle())
                    .accessibilityLabel("\(button), \(state.needText ?? "")")
            } else if state.opensWindow {
                Button(model.catalog.context.t.open) { model.openWindow(of: tool) }
                    .buttonStyle(SettingsQuietStyle())
                    .accessibilityLabel("\(model.catalog.context.t.open) \(state.title)")
            }

            if let isOn = state.isOn {
                Toggle(isOn: Binding(get: { isOn }, set: { model.turn(tool, on: $0) })) { Text(state.title) }
                    .toggleStyle(SettingsToggleStyle(showsLabel: false))
            }

            if canOpenDetail {
                Button { model.activate(tool) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isHovered || isSelected ? DS.Settings.ink : DS.Settings.ink2.opacity(0.65))
                        .frame(width: 16, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DS.Settings.rowInset)
        .frame(minHeight: hasLine ? DS.Settings.foundHeight : DS.Settings.rowHeight)
        .background {
            if isHovered || isSelected || isSuggested {
                Rectangle().fill(DS.Settings.hover)
            }
        }
        .modifier(GroupRowChrome(position: groupPosition, hasSeparator: !groupPosition.isLast))
        .overlay {
            if isSelected {
                UnevenRoundedRectangle(cornerRadii: groupPosition.corners, style: .continuous)
                    .strokeBorder(DS.Settings.accent, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .onHover { inside in isHovered = inside }
    }

    private var leadingLabel: some View {
        HStack(spacing: DS.Settings.gap) {
            SettingsGlyph(name: tool.icon, tint: DS.Settings.tint(for: tool.group))
                .opacity(isOff ? 0.75 : 1)

            VStack(alignment: .leading, spacing: 1) {
                SearchedText(text: state.title, match: match)
                    .font(hasLine ? DS.Settings.found : DS.Settings.row)
                    .foregroundStyle(isOff ? DS.Settings.ink2 : DS.Settings.ink)
                if hasLine {
                    Text(state.line).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            if let need = state.needText {
                Text(need).font(DS.Settings.readout).foregroundStyle(DS.Settings.warn)
                    .multilineTextAlignment(.trailing)
            } else if let readout = state.readout {
                Text(readout).font(DS.Settings.readout.monospacedDigit()).foregroundStyle(DS.Settings.ink2)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, hasLine ? 8 : 6)
        .contentShape(Rectangle())
    }
}
