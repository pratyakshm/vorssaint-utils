// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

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

/// A tool as one line: its switch, its name, a fact. Home, All tools and
/// search results are made of these.
struct ToolRow: View, Equatable {
    enum Style: Equatable {
        case plain
        /// All tools: with what it does, in a word.
        case described
        case found(match: String)
    }

    let tool: Tool
    let state: ToolState
    var style = Style.plain
    var showsGutter = true
    var isDimmed = false
    var isSelected = false
    /// The first result, which Return opens before any arrow is pressed.
    var isSuggested = false
    let model: SettingsModel

    @State private var isHovered = false
    @Environment(\.colorSchemeContrast) private var contrast

    static func == (lhs: ToolRow, rhs: ToolRow) -> Bool {
        lhs.tool.id == rhs.tool.id && lhs.state == rhs.state && lhs.style == rhs.style
            && lhs.showsGutter == rhs.showsGutter
            && lhs.isDimmed == rhs.isDimmed && lhs.isSelected == rhs.isSelected && lhs.isSuggested == rhs.isSuggested
    }

    private var match: String { if case .found(let match) = style { return match } else { return "" } }
    private var hasLine: Bool { style != .plain }
    private var isOff: Bool { !state.counts && !tool.features.isEmpty }

    var body: some View {
        HStack(spacing: DS.Settings.gap) {
            if let isOn = state.isOn {
                Toggle(isOn: Binding(get: { isOn }, set: { model.turn(tool, on: $0) })) { Text(state.title) }
                    .toggleStyle(SettingsToggleStyle(showsLabel: false))
            } else if showsGutter {
                Color.clear.frame(width: 36, height: 22).accessibilityHidden(true)
            }
            Button { model.activate(tool) } label: { name }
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
        }
        .padding(.horizontal, DS.Settings.rowInset)
        .frame(minHeight: hasLine ? DS.Settings.foundHeight : DS.Settings.rowHeight)
        .contentShape(Rectangle())
        .onTapGesture { model.activate(tool) }
        .modifier(RowPlate(isFilled: isHovered || isSelected || isSuggested, isRinged: isSelected, inset: 0))
        .onHover { inside in withAnimation(.linear(duration: 0.08)) { isHovered = inside } }
        .opacity(isDimmed && contrast != .increased ? 0.72 : 1)
        .animation(.easeOut(duration: 0.12), value: isDimmed)
    }

    private var name: some View {
        HStack(spacing: DS.Space.medium) {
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
            if isHovered || isSelected || isSuggested, state.needButton == nil, !(state.opensWindow && tool.settings.isEmpty) {
                Image(systemName: opensPage ? "chevron.right" : "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
            }
        }
        .padding(.vertical, hasLine ? 8 : 6)
        .contentShape(Rectangle())
    }

    private var opensPage: Bool {
        if case .page = tool.opens { return true }
        return false
    }
}

/// A tool's switch, name and one line, larger: the top of its sheet and of its
/// page.
struct ToolHeader: View {
    let tool: Tool
    let state: ToolState
    let model: SettingsModel

    var body: some View {
        HStack(alignment: .top, spacing: DS.Settings.gap) {
            if let isOn = state.isOn {
                Toggle(isOn: Binding(get: { isOn }, set: { model.turn(tool, on: $0) })) { Text(state.title) }
                    .toggleStyle(SettingsToggleStyle(showsLabel: false))
                    .padding(.top, 3)
            } else {
                Color.clear.frame(width: 36, height: 22).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(state.title).font(DS.Settings.title).tracking(-0.3).foregroundStyle(DS.Settings.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(state.unavailableText ?? state.line).font(DS.Settings.line).foregroundStyle(DS.Settings.ink2)
                if let need = state.needText {
                    Text(need).font(DS.Settings.line).foregroundStyle(DS.Settings.warn)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let button = state.needButton {
                Button(button) { model.need(of: tool)?.action() }.buttonStyle(SettingsPillStyle())
            } else if state.opensWindow {
                Button(model.catalog.context.t.open) { model.openWindow(of: tool) }.buttonStyle(SettingsPillStyle())
            }
        }
    }
}

/// An open tool, in the place of its row.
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
                            .strokeBorder(DS.Settings.ink, lineWidth: 2)
                            .padding(.horizontal, -10).padding(.vertical, -6)
                            .allowsHitTesting(false)
                    }
                }
                .padding(.bottom, 14)
            SettingList(tool: tool, settings: model.core(of: tool), model: model)
            if more.isEmpty {
                Color.clear.frame(height: 14)
            } else {
                moreRow(more)
                if model.showsMore {
                    SettingList(tool: tool, settings: more, model: model).padding(.bottom, 18)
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
                .shadow(color: .black.opacity(0.24), radius: 17, y: 14)
            FoldShape(opened: opened).stroke(DS.Settings.sheetEdge, lineWidth: 0.5)
        }
        .padding(.horizontal, -8)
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
        .modifier(RowPlate(isFilled: model.selection == .more(tool.id), isRinged: model.selection == .more(tool.id), inset: 10))
        .overlay(alignment: .top) { Rectangle().fill(DS.Settings.rule).frame(height: 1) }
        .id(SettingsModel.Item.more(tool.id).id)
        .padding(.leading, DS.Settings.gutter)
        .padding(.top, 6)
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
private struct FoldShape: Shape {
    var opened: CGFloat

    var animatableData: CGFloat {
        get { opened }
        set { opened = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let closed = min(DS.Settings.rowHeight, rect.height)
        let height = closed + (rect.height - closed) * opened
        return Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: height),
                    cornerRadius: DS.Settings.sheetRadius, style: .continuous)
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
        let width = proposal.width ?? DS.Settings.column + DS.Settings.rowInset * 2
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
