// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// A place: the tools that are on, and one line to add more.
struct PlacePage: View {
    let place: ToolPlace
    @ObservedObject var model: SettingsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let (on, off) = model.split(place)
        let all = model.showsMore || on.isEmpty
        VStack(alignment: .leading, spacing: 12) {
            PermissionPrompts(model: model)
            ForEach(Array((all ? on + off : on).enumerated()), id: \.element.id) { index, tool in
                ToolCard(tool: tool, model: model)
                    .modifier(Entrance.item(index - on.count, model.arrival))
            }
            if !all, !off.isEmpty {
                SettingsLink(title: SettingsPlaceStrings.localized(model.catalog.context.language).add,
                             icon: "plus", isSelected: model.selection == .more) { model.showMore() }
                    .id(SettingsModel.Item.more.id)
                    .padding(.leading, 8)
                    // The first new card stands where this was.
                    .transition(.identity)
            }
        }
        // Only while this place is shown; see `HomeTiles`.
        .animation(reduceMotion || model.place != .place(place.id) ? nil : DS.Motion.change, value: model.waitingPermissions)
    }
}

/// A tool as a big row, and its few settings under its name while it is on.
private struct ToolCard: View {
    let tool: Tool
    /// Watched, not only held: the tool stays the same value when it is
    /// switched, and without this its card would not be drawn again.
    @ObservedObject var model: SettingsModel

    /// The room beside its settings, which stand under its name.
    private static let reach = EdgeInsets(top: 0, leading: DS.Settings.bigInset + DS.Settings.bigIcon + DS.Settings.bigGap,
                                          bottom: 0, trailing: DS.Settings.bigInset)

    var body: some View {
        let settings = model.inlineSettings(of: tool)
        // The fact would only repeat a setting right under it.
        let state = ToolState(tool, model: model, recentlyOff: [:], hasFact: settings.isEmpty)
        VStack(spacing: 0) {
            ToolRow(tool: tool, state: state.permission == nil ? state : state.withoutPrompt,
                    groupPosition: GroupPosition(isFirst: true, isLast: settings.isEmpty),
                    isSelected: model.selection == .tool(tool.id), model: model)
                .equatable()
                .id(SettingsModel.Item.tool(tool.id).id)
            if !settings.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(settings) { setting in
                        SettingRow(tool: tool, setting: setting, state: SettingState(setting, of: tool),
                                   isSelected: model.selection == .setting(tool: tool.id, id: setting.id),
                                   isHighlighted: model.highlight == setting.id, reach: Self.reach, model: model)
                            .equatable()
                    }
                }
                .padding(Self.reach)
                .padding(.vertical, 10)
                // They come out from under the row as the card opens.
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: -DS.Motion.rise)), removal: .opacity))
            }
        }
        .background(DS.Settings.group)
        .clipShape(RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous))
    }
}

/// App settings: one raised group of big rows.
struct ToolRows: View {
    let tools: [Tool]
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(tools.enumerated()), id: \.element.id) { index, tool in
                ToolRow(tool: tool, state: ToolState(tool, model: model, recentlyOff: [:]),
                        groupPosition: GroupPosition(isFirst: index == 0, isLast: index == tools.count - 1),
                        isSelected: model.selection == .tool(tool.id), model: model)
                    .equatable()
                    .id(SettingsModel.Item.tool(tool.id).id)
            }
        }
    }
}
