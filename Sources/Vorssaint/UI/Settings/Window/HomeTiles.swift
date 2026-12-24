// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Home: a big tile for each of the tools used most. A tile only opens its
/// tool; every switch is inside. The places are in the sidebar, not here.
struct HomeTiles: View {
    static let columns = 2
    static let most = 6
    private static let gap: CGFloat = 14
    @ObservedObject var model: SettingsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shown = model.homeTools
        let rows = (shown.count + Self.columns - 1) / Self.columns
        let asks = model.waitingPermissions.count
        // Every tile fits a new window (640 points) without scrolling.
        let room = 456 - CGFloat(asks) * 58 - CGFloat(rows - 1) * Self.gap
        let height = min(88, max(60, (room / CGFloat(max(1, rows))).rounded(.down)))
        VStack(spacing: Self.gap) {
            PermissionPrompts(model: model)
            Grid(horizontalSpacing: Self.gap, verticalSpacing: Self.gap) {
                ForEach(0..<rows, id: \.self) { row in
                    GridRow {
                        ForEach(0..<Self.columns, id: \.self) { column in
                            let index = row * Self.columns + column
                            if shown.indices.contains(index) {
                                tile(shown[index], height: height)
                                    .modifier(Entrance.item(index, model.arrival))
                            } else {
                                Color.clear.frame(height: 0)
                            }
                        }
                    }
                }
            }
        }
        // Only while Home is shown: leaving it empties the list as well, and an
        // animation then would keep the old page and its scroll view around.
        .animation(reduceMotion || model.place != .home ? nil : DS.Motion.change, value: asks)
    }

    @ViewBuilder
    private func tile(_ tool: Tool, height: CGFloat) -> some View {
        if let place = ToolPlace.of(tool) {
            let item = SettingsModel.Item.tool(tool.id)
            let need = model.need(of: tool).flatMap { $0.permission == nil ? $0 : nil }
            ToolTile(id: tool.id, icon: tool.icon, place: place.id, title: tool.title,
                     fact: need?.text ?? (tool.isOn ? ToolPlace.fact(of: tool) : nil),
                     warns: need != nil, isOn: tool.isOn, isSelected: model.selection == item, height: height) {
                model.activate(tool)
            }
            .equatable()
            .opensInTab(model.page(of: item), model)
            .id(item.id)
        }
    }
}

private struct ToolTile: View, Equatable {
    let id: String
    let icon: String
    let place: ToolPlace.ID
    let title: String
    let fact: String?
    let warns: Bool
    let isOn: Bool
    let isSelected: Bool
    let height: CGFloat
    let open: () -> Void
    @State private var isHovered = false

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.title == rhs.title && lhs.fact == rhs.fact && lhs.warns == rhs.warns
            && lhs.isOn == rhs.isOn && lhs.isSelected == rhs.isSelected && lhs.height == rhs.height
    }

    var body: some View {
        Button(action: open) {
            HStack(spacing: DS.Settings.bigGap) {
                SettingsGlyph(name: icon, tint: DS.Settings.placeTint(place), side: 36)
                    .opacity(isOn ? 1 : 0.7)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(DS.Settings.bigRow)
                        .foregroundStyle(isOn ? DS.Settings.ink : DS.Settings.ink2)
                    if let fact {
                        Text(fact)
                            .font(DS.Settings.control.monospacedDigit())
                            .foregroundStyle(warns ? DS.Settings.warn : DS.Settings.ink2)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DS.Settings.bigInset)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: .infinity)
        }
        .buttonStyle(TileStyle(isHovered: isHovered, isSelected: isSelected))
        .onHover { isHovered = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(fact ?? "")
    }
}

/// White, raised by two lines. Solid colors only: no blur, shadow
/// filter or gradient.
private struct TileStyle: ButtonStyle {
    let isHovered: Bool
    let isSelected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: DS.Settings.tileRadius, style: .continuous)
        configuration.label
            .background {
                ZStack {
                    shape.fill(DS.Settings.tile)
                    shape.fill(DS.Settings.hover).opacity(isHovered ? 1 : 0)
                }
                .animation(DS.Motion.hover, value: isHovered)
            }
            .overlay {
                if isSelected {
                    shape.strokeBorder(DS.Settings.accent, lineWidth: 2.5)
                } else {
                    // White on the light page needs a little more to be seen.
                    let outer: CGFloat = colorScheme == .dark ? 1 : 1.5
                    shape.inset(by: outer).strokeBorder(DS.Settings.tileInner, lineWidth: 1)
                    shape.strokeBorder(contrast == .increased ? DS.Settings.ink2 : DS.Settings.tileOuter, lineWidth: outer)
                }
            }
            .contentShape(shape)
            .modifier(PressMotion(isPressed: configuration.isPressed, scale: 0.98, dim: reduceMotion ? 0.8 : 1))
    }
}

/// One line per missing permission, however many tools wait for it.
struct PermissionPrompts: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let c = model.catalog.context
        ForEach(model.waitingPermissions, id: \.self) { permission in
            HStack(spacing: DS.Space.medium) {
                Text(String(format: c.t.waitingFormat, permission.name(c.hub)))
                    .font(DS.Settings.controlEmphasis)
                    .foregroundStyle(DS.Settings.warn)
                Spacer(minLength: 0)
                Button(c.t.allow) { permission.ask() }
                    .buttonStyle(SettingsPillStyle())
            }
            .padding(.horizontal, 22)
            .frame(minHeight: DS.Settings.rowHeight)
            .background(DS.Settings.group, in: RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous))
        }
    }
}

/// A quiet word that shows or opens something.
struct SettingsLink: View {
    let title: String
    var icon: String?
    var isSelected = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .semibold)) }
                Text(title).font(DS.Settings.footer)
            }
            .foregroundStyle(isHovered || isSelected ? DS.Settings.ink : DS.Settings.ink2)
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .background { Capsule().fill(DS.Settings.hover).opacity(isHovered || isSelected ? 1 : 0) }
            .animation(DS.Motion.hover, value: isHovered)
            .overlay {
                if isSelected { Capsule().strokeBorder(DS.Settings.accent, lineWidth: 2) }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(SettingsPressStyle())
        .onHover { isHovered = $0 }
    }
}
