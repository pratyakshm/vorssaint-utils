// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Where a row sits inside a raised group surface, so its corners and inset
/// hairline join seamlessly with neighbours while remaining a direct child of
/// `FoldLayout`.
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
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(DS.Settings.topHighlight)
                    .frame(height: 1)
                    .padding(.horizontal, DS.Settings.groupRadius)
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
            .overlay(alignment: .top) {
                if position.isFirst {
                    Rectangle()
                        .fill(DS.Settings.topHighlight)
                        .frame(height: 1)
                        .padding(.horizontal, DS.Settings.groupRadius)
                }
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
    let needText: String?
    let needButton: String?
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
        let need = model.need(of: tool)
        needText = need?.text
        needButton = need?.button
        if need != nil {
            readout = nil
        } else if let off = recentlyOff[tool.id], !tool.isOn, Calendar.current.isDateInToday(off) {
            readout = t.offSinceToday
        } else if tool.main == nil, tool.features.count > 1 {
            readout = tool.readout() ?? String(format: t.onCountFormat, tool.featuresOn)
        } else {
            readout = tool.isOn || tool.features.isEmpty ? tool.readout() : nil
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
    var isDimmed = false
    var isSelected = false
    /// The first result, which Return opens before any arrow is pressed.
    var isSuggested = false
    let model: SettingsModel

    @State private var isHovered = false
    @Environment(\.colorSchemeContrast) private var contrast

    static func == (lhs: ToolRow, rhs: ToolRow) -> Bool {
        lhs.tool.id == rhs.tool.id && lhs.state == rhs.state && lhs.style == rhs.style
            && lhs.groupPosition == rhs.groupPosition
            && lhs.isDimmed == rhs.isDimmed && lhs.isSelected == rhs.isSelected && lhs.isSuggested == rhs.isSuggested
    }

    private var match: String { if case .found(let match) = style { return match } else { return "" } }
    private var hasLine: Bool { style != .plain }
    private var isOff: Bool { !state.counts && !tool.features.isEmpty }
    private var opensPage: Bool {
        if case .page = tool.opens { return true }
        return false
    }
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
                    Image(systemName: opensPage ? "chevron.right" : "chevron.down")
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
        .onHover { inside in withAnimation(.linear(duration: 0.08)) { isHovered = inside } }
        .opacity(isDimmed && contrast != .increased ? 0.68 : 1)
        .animation(.easeOut(duration: 0.12), value: isDimmed)
    }

    private var leadingLabel: some View {
        HStack(spacing: DS.Settings.gap) {
            Image(systemName: tool.icon)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(isOff ? DS.Settings.ink2.opacity(0.65) : DS.Settings.tint(for: tool.group))
                .frame(width: DS.Settings.iconSlot, alignment: .center)
                .accessibilityHidden(true)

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

/// A tool's icon, name and one line on the left, with its action button and
/// trailing switch on the right: the top of its open sheet.
struct ToolHeader: View {
    let tool: Tool
    let state: ToolState
    let model: SettingsModel

    var body: some View {
        HStack(alignment: .top, spacing: DS.Space.medium) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 10) {
                    Image(systemName: tool.icon)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(DS.Settings.tint(for: tool.group))
                        .accessibilityHidden(true)
                    Text(state.title).font(DS.Settings.title).tracking(-0.3).foregroundStyle(DS.Settings.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(state.unavailableText ?? state.line).font(DS.Settings.line).foregroundStyle(DS.Settings.ink2)
                if let need = state.needText {
                    Text(need).font(DS.Settings.line).foregroundStyle(DS.Settings.warn)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: DS.Space.small) {
                if let button = state.needButton {
                    Button(button) { model.need(of: tool)?.action() }.buttonStyle(SettingsPillStyle())
                } else if state.opensWindow {
                    Button(model.catalog.context.t.open) { model.openWindow(of: tool) }.buttonStyle(SettingsPillStyle())
                }
                if let isOn = state.isOn {
                    Toggle(isOn: Binding(get: { isOn }, set: { model.turn(tool, on: $0) })) { Text(state.title) }
                        .toggleStyle(SettingsToggleStyle(showsLabel: false))
                }
            }
            .padding(.top, 2)
        }
    }
}

/// An open tool, in the place of its row, floating cleanly above the list.
struct ToolSheet: View {
    let tool: Tool
    let state: ToolState
    /// 0 as low as the row it came from, 1 all of it. Only the clip follows it:
    /// the sheet itself is laid out once.
    let opened: CGFloat
    let model: SettingsModel

    var body: some View {
        let more = model.more(of: tool)
        VStack(alignment: .leading, spacing: 0) {
            ToolHeader(tool: tool, state: state, model: model)
                .contentShape(Rectangle())
                .onTapGesture { model.close(animated: true) }
                .overlay {
                    if model.selection == .tool(tool.id) {
                        RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous)
                            .strokeBorder(DS.Settings.accent, lineWidth: 2)
                            .padding(.horizontal, -8).padding(.vertical, -6)
                            .allowsHitTesting(false)
                    }
                }
                .padding(.bottom, 14)
            Rectangle().fill(DS.Settings.rule).frame(height: 1)
            SettingList(tool: tool, settings: model.core(of: tool), grouped: false, model: model)
            if more.isEmpty {
                Color.clear.frame(height: 12)
            } else {
                moreRow(more)
                if model.showsMore {
                    SettingList(tool: tool, settings: more, grouped: false, model: model).padding(.bottom, 16)
                }
            }
        }
        .padding(.top, 18)
        .padding(.horizontal, DS.Settings.sheetInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipShape(FoldShape(opened: opened))
        .background {
            FoldShape(opened: opened)
                .fill(DS.Settings.sheet)
                // A layer's shadow, not a ShapeStyle one: those stall a redraw.
                .shadow(color: .black.opacity(0.28), radius: 20, y: 12)
            FoldShape(opened: opened).strokeBorder(DS.Settings.sheetEdge, lineWidth: 1)
        }
        .overlay(alignment: .top) {
            Rectangle()
                .fill(DS.Settings.topHighlight)
                .frame(height: 1)
                .padding(.horizontal, DS.Settings.sheetRadius)
        }
        .padding(.horizontal, -10)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tool.title)
    }

    private func moreRow(_ more: [Setting]) -> some View {
        Button(action: model.toggleMore) {
            HStack(spacing: 10) {
                Text(model.catalog.context.t.more).font(DS.Settings.controlEmphasis).foregroundStyle(DS.Settings.ink)
                Text(summary(of: more)).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: model.showsMore ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
            }
            .frame(height: 42)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(RowPlate(isFilled: model.selection == .more(tool.id), isRinged: model.selection == .more(tool.id), inset: 8))
        .overlay(alignment: .top) { Rectangle().fill(DS.Settings.rule).frame(height: 1) }
        .id(SettingsModel.Item.more(tool.id).id)
        .accessibilityLabel(model.catalog.context.t.more)
        .accessibilityValue(summary(of: more))
    }

    /// The headings under More, or without any the names of its settings.
    private func summary(of more: [Setting]) -> String {
        var seen = Set<String>()
        let sections = more.compactMap(\.section).filter { seen.insert($0).inserted }
        return (sections.isEmpty ? more.map(\.title) : sections).joined(separator: ", ")
    }
}

/// The sheet's outline on its way from the height of a row to all of it.
private struct FoldShape: InsettableShape {
    var opened: CGFloat
    var insetAmount: CGFloat = 0

    var animatableData: CGFloat {
        get { opened }
        set { opened = newValue }
    }

    func inset(by amount: CGFloat) -> FoldShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let closed = min(DS.Settings.rowHeight, rect.height)
        let height = closed + (rect.height - closed) * opened
        let r = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: height).insetBy(dx: insetAmount, dy: insetAmount)
        return Path(roundedRect: r, cornerRadius: max(0, DS.Settings.sheetRadius - insetAmount), style: .continuous)
    }
}

/// Stacks rows and moves those under a sheet with it. The list has its final
/// height from the first frame, so an opening sheet costs one layout and the
/// rows only change place.
struct FoldLayout: Layout {
    enum Role { case still, opening, closing }

    struct Key: LayoutValueKey {
        static let defaultValue = Role.still
    }

    var opened: CGFloat
    var remaining: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(opened, remaining) }
        set { opened = newValue.first; remaining = newValue.second }
    }

    func makeCache(subviews: Subviews) -> [CGSize] { [] }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize]) -> CGSize {
        let width = proposal.width ?? DS.Settings.column
        cache = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
        return CGSize(width: width, height: cache.map(\.height).reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize]) {
        if cache.count != subviews.count {
            cache = subviews.map { $0.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)) }
        }
        var y = bounds.minY
        for (subview, size) in zip(subviews, cache) {
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: size.height))
            let share: CGFloat
            switch subview[Key.self] {
            case .still: share = 1
            case .opening: share = opened
            case .closing: share = remaining
            }
            let closed = min(DS.Settings.rowHeight, size.height)
            y += closed + (size.height - closed) * share
        }
    }
}
