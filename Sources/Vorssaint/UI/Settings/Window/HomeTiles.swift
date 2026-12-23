// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Home: a few big tiles, one per place. A tile only opens its place; every
/// switch is inside.
struct HomeTiles: View {
    static let columns = 2
    /// Tiles before More.
    static let most = 6
    private static let gap: CGFloat = 14
    @ObservedObject var model: SettingsModel

    var body: some View {
        let (first, more) = model.homePlaces
        let shown = model.showsMore || first.isEmpty ? first + more : first
        let rows = (shown.count + Self.columns - 1) / Self.columns
        let asks = model.waitingPermissions.count
        // Every tile fits a new window (600 points) without scrolling.
        let room = 436 - CGFloat(asks) * 58 - CGFloat(rows - 1) * Self.gap
        let height = min(112, max(64, (room / CGFloat(max(1, rows))).rounded(.down)))
        VStack(spacing: Self.gap) {
            PermissionPrompts(model: model)
            Grid(horizontalSpacing: Self.gap, verticalSpacing: Self.gap) {
                ForEach(0..<rows, id: \.self) { row in
                    GridRow {
                        ForEach(0..<Self.columns, id: \.self) { column in
                            let index = row * Self.columns + column
                            if shown.indices.contains(index) {
                                tile(shown[index], height: height)
                            } else {
                                Color.clear.frame(height: 0)
                            }
                        }
                    }
                }
            }
        }
    }

    private func tile(_ place: ToolPlace, height: CGFloat) -> some View {
        let item = SettingsModel.Item.place(place.id)
        let tools = model.tools(in: place)
        let isOn = tools.contains(where: \.isOn)
        let need = tools.lazy.compactMap { model.need(of: $0) }.first { $0.permission == nil }
        return PlaceTile(place: place, title: place.title(model.catalog.context),
                         fact: need?.text ?? (isOn ? place.fact(tools) : nil),
                         warns: need != nil, isOn: isOn, isSelected: model.selection == item, height: height) {
            model.activate(place)
        }
        .equatable()
        .opensInTab(model.page(of: item), model)
        .id(item.id)
    }
}

private struct PlaceTile: View, Equatable {
    let place: ToolPlace
    let title: String
    let fact: String?
    let warns: Bool
    let isOn: Bool
    let isSelected: Bool
    let height: CGFloat
    let open: () -> Void
    @State private var isHovered = false

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.place.id == rhs.place.id && lhs.title == rhs.title && lhs.fact == rhs.fact && lhs.warns == rhs.warns
            && lhs.isOn == rhs.isOn && lhs.isSelected == rhs.isSelected && lhs.height == rhs.height
    }

    var body: some View {
        Button(action: open) {
            HStack(spacing: 20) {
                PlaceGlyph(id: place.id, tint: place.tint, side: height < 90 ? 44 : 52)
                    .opacity(isOn ? 1 : 0.7)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(DS.Settings.tile)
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
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: .infinity)
        }
        .buttonStyle(TileStyle(tint: isOn ? place.tint : nil, isHovered: isHovered, isSelected: isSelected))
        .onHover { isHovered = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(fact ?? "")
    }
}

/// A raised surface lit from above, washed with the place's color. Plain
/// gradients: no blur, no shadow filter.
private struct TileStyle: ButtonStyle {
    let tint: Color?
    let isHovered: Bool
    let isSelected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: DS.Settings.tileRadius, style: .continuous)
        configuration.label
            .background {
                ZStack {
                    shape.fill(DS.Settings.tileEdge).offset(y: 1.5)
                    shape.fill(LinearGradient(colors: [DS.Settings.tileTop, DS.Settings.group],
                                              startPoint: .top, endPoint: .bottom))
                    if let tint, contrast != .increased {
                        shape.fill(RadialGradient(colors: [tint.opacity(isHovered ? 0.26 : 0.16), tint.opacity(0)],
                                                  center: UnitPoint(x: 0.13, y: 0.45), startRadius: 0, endRadius: 190))
                    }
                    if isHovered { shape.fill(DS.Settings.hover) }
                }
            }
            .overlay {
                if isSelected {
                    shape.strokeBorder(DS.Settings.accent, lineWidth: 2.5)
                } else if contrast == .increased {
                    shape.strokeBorder(DS.Settings.ink2, lineWidth: 1)
                }
            }
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
            .animation(reduceMotion ? nil : .timingCurve(0.23, 1, 0.32, 1, duration: 0.14), value: configuration.isPressed)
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
            .background {
                if isHovered || isSelected { Capsule().fill(DS.Settings.hover) }
            }
            .overlay {
                if isSelected { Capsule().strokeBorder(DS.Settings.accent, lineWidth: 2) }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
