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
            }
    }
}

/// Draws a single row's slice of a raised group surface, plus its inset bottom
/// hairline when another row follows.
struct GroupRowChrome: ViewModifier {
    let position: GroupPosition
    let hasSeparator: Bool
    let inset: CGFloat

    func body(content: Content) -> some View {
        let shape = UnevenRoundedRectangle(cornerRadii: position.corners, style: .continuous)
        content
            .background {
                shape.fill(DS.Settings.group)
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

    init(_ tool: Tool, model: SettingsModel, recentlyOff: [String: Date], hasFact: Bool = true) {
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
        if need != nil || !hasFact {
            readout = nil
        } else if let off = recentlyOff[tool.id], !counts, Calendar.current.isDateInToday(off) {
            readout = t.offSinceToday
        } else if tool.main == nil, tool.features.count > 1 {
            readout = counts ? tool.readout() ?? String(format: t.onCountFormat, tool.featuresOn) : nil
        } else {
            readout = counts || tool.features.isEmpty ? tool.readout() : nil
        }
        if case .window = tool.opens { opensWindow = counts } else { opensWindow = false }
    }
}

/// A tool as one big line: icon and name on the left, one fact and the switch
/// on the right. An arrow after the name says the line opens a page; the
/// right side stays free for what is used there.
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
    private var opens: Bool { hasLine || model.opens(tool) }
    /// A row that leads nowhere is its switch, all of it.
    private var flips: Bool { !opens && state.isOn != nil }
    private var icon: CGFloat { hasLine ? 28 : DS.Settings.bigIcon }
    private var hasControls: Bool { state.needButton != nil || state.opensWindow || state.isOn != nil }

    var body: some View {
        HStack(spacing: 0) {
            if flips {
                label.allowsHitTesting(false).accessibilityHidden(true)
            } else {
                Button { model.activate(tool) } label: { label }
                    .buttonStyle(SettingsPressStyle.row)
                    .allowsHitTesting(opens)
                    .accessibilityRemoveTraits(opens ? [] : .isButton)
                    .accessibilityLabel(state.title)
                    .accessibilityValue([hasLine ? state.line : nil, state.needText ?? state.readout]
                        .compactMap { $0 }.joined(separator: ", "))
            }

            if hasControls {
                HStack(spacing: 14) {
                    if let button = state.needButton {
                        Button(button) { model.need(of: tool)?.action() }
                            .buttonStyle(SettingsPillStyle())
                            .accessibilityLabel("\(button), \(state.needText ?? "")")
                    } else if state.opensWindow {
                        Button(model.catalog.context.t.open) { model.openWindow(of: tool) }
                            .buttonStyle(SettingsQuietStyle())
                            .accessibilityLabel("\(model.catalog.context.t.open) \(state.title)")
                    }

                    if flips {
                        RowSwitch.room
                    } else if let isOn = state.isOn {
                        Toggle(isOn: switched(isOn)) { Text(state.title) }
                            .toggleStyle(SettingsToggleStyle(showsLabel: false))
                    }
                }
                .padding(.trailing, DS.Settings.bigInset)
            }
        }
        .background {
            if flips, let isOn = state.isOn {
                RowSwitch(title: state.title, isOn: switched(isOn), trailing: DS.Settings.bigInset)
                    .accessibilityHint(state.needText ?? state.readout ?? "")
            }
        }
        .background {
            Rectangle().fill(DS.Settings.hover)
                .opacity(isHovered || isSelected || isSuggested ? 1 : 0)
                .animation(DS.Motion.hover, value: isHovered)
        }
        .modifier(GroupRowChrome(position: groupPosition, hasSeparator: !groupPosition.isLast,
                                 inset: DS.Settings.bigInset + icon + DS.Settings.bigGap))
        .overlay {
            if isSelected {
                UnevenRoundedRectangle(cornerRadii: groupPosition.corners, style: .continuous)
                    .strokeBorder(DS.Settings.accent, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .onHover { inside in isHovered = inside && (opens || flips) }
        .opensInTab(model.page(of: .tool(tool.id)), model)
    }

    private func switched(_ isOn: Bool) -> Binding<Bool> {
        Binding(get: { isOn }, set: { model.turn(tool, on: $0) })
    }

    private var label: some View {
        HStack(spacing: DS.Settings.bigGap) {
            SettingsGlyph(name: tool.icon, tint: DS.Settings.tint(for: tool.group), side: icon)
                .opacity(isOff ? 0.75 : 1)

            VStack(alignment: .leading, spacing: 1) {
                SearchedText(text: state.title, match: match)
                    .font(hasLine ? DS.Settings.found : DS.Settings.bigRow)
                    .foregroundStyle(isOff ? DS.Settings.ink2 : DS.Settings.ink)
                if hasLine {
                    Text(state.line).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)

            if !hasLine, model.opensPage(tool) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DS.Settings.ink2.opacity(isHovered || isSelected ? 1 : 0.6))
                    .animation(DS.Motion.hover, value: isHovered)
                    .padding(.leading, -6)
                    .accessibilityHidden(true)
            }

            Spacer(minLength: 0)

            if let need = state.needText {
                Text(need).font(DS.Settings.readout).foregroundStyle(DS.Settings.warn)
                    .multilineTextAlignment(.trailing)
            } else if let readout = state.readout {
                Text(readout).font(DS.Settings.control.monospacedDigit()).foregroundStyle(DS.Settings.ink2)
                    .multilineTextAlignment(.trailing)
            }

        }
        .padding(.vertical, 8)
        .padding(.leading, DS.Settings.bigInset)
        .padding(.trailing, hasControls ? 14 : DS.Settings.bigInset)
        .frame(minHeight: hasLine ? DS.Settings.foundHeight : DS.Settings.bigRowHeight)
        .contentShape(Rectangle())
    }
}

/// A place among search results.
struct PlaceRow: View {
    let place: ToolPlace
    let match: String
    let groupPosition: GroupPosition
    let isSelected: Bool
    let model: SettingsModel
    @State private var isHovered = false

    var body: some View {
        Button { model.activate(place) } label: {
            HStack(spacing: DS.Settings.bigGap) {
                PlaceGlyph(id: place.id, tint: place.tint, side: 28)
                SearchedText(text: place.title(model.catalog.context), match: match)
                    .font(DS.Settings.found)
                    .foregroundStyle(DS.Settings.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DS.Settings.bigInset)
            .frame(minHeight: DS.Settings.foundHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPressStyle.row)
        .background {
            Rectangle().fill(DS.Settings.hover)
                .opacity(isHovered || isSelected ? 1 : 0)
                .animation(DS.Motion.hover, value: isHovered)
        }
        .modifier(GroupRowChrome(position: groupPosition, hasSeparator: !groupPosition.isLast,
                                 inset: DS.Settings.bigInset + 28 + DS.Settings.bigGap))
        .onHover { isHovered = $0 }
        .opensInTab(model.page(of: .place(place.id)), model)
    }
}
