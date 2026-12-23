// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// A place: its live thing, the tools that are on, and one line to add more.
struct PlacePage: View {
    let place: ToolPlace
    @ObservedObject var model: SettingsModel

    var body: some View {
        let (on, off) = model.split(place)
        let all = model.showsMore || on.isEmpty
        VStack(alignment: .leading, spacing: 18) {
            PlaceHero(id: place.id, model: model)
            PermissionPrompts(model: model)
            if !on.isEmpty { ToolRows(tools: on, model: model) }
            if all, !off.isEmpty {
                ToolRows(tools: off, model: model)
            } else if !off.isEmpty {
                SettingsLink(title: SettingsPlaceStrings.localized(model.catalog.context.language).add,
                             icon: "plus", isSelected: model.selection == .more) { model.showMore() }
                    .id(SettingsModel.Item.more.id)
                    .padding(.leading, 8)
            }
        }
    }
}

/// The live thing on top of a place. A place without one starts at its tools.
struct PlaceHero: View {
    let id: ToolPlace.ID
    @ObservedObject var model: SettingsModel

    var body: some View {
        switch id {
        default: EmptyView()
        }
    }
}

/// Tools as one raised group of big rows.
struct ToolRows: View {
    let tools: [Tool]
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(tools.enumerated()), id: \.element.id) { index, tool in
                let state = ToolState(tool, model: model, recentlyOff: [:])
                ToolRow(tool: tool, state: state.permission == nil ? state : state.withoutPrompt,
                        groupPosition: GroupPosition(isFirst: index == 0, isLast: index == tools.count - 1),
                        isSelected: model.selection == .tool(tool.id), model: model)
                    .equatable()
                    .id(SettingsModel.Item.tool(tool.id).id)
            }
        }
    }
}
