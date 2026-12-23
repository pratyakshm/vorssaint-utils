// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct KeepAwakeIconPicker: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme
    @Binding var iconValue: String
    @Binding var tintValue: String

    private var selectedIcon: KeepAwakeActiveIcon {
        Defaults.sanitizedKeepAwakeActiveIcon(iconValue)
    }

    private var selectedTint: KeepAwakeIconTint {
        Defaults.sanitizedKeepAwakeIconTint(tintValue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            choiceHeader(l10n.s.keepAwakeActiveIconLabel)

            HStack(spacing: DS.Space.xSmall) {
                ForEach(KeepAwakeActiveIcon.allCases) { icon in
                    iconButton(icon)
                }
            }

            choiceHeader(l10n.s.keepAwakeIconTintLabel)

            HStack(spacing: DS.Space.xSmall) {
                ForEach(KeepAwakeIconTint.allCases) { tint in
                    tintButton(tint)
                }
            }
        }
        .padding(DS.Space.small)
        .background(RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
            .fill(PanelSurface.tileFill(for: colorScheme)))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
            .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7))
    }

    private func choiceHeader(_ title: String) -> some View {
        Text(title).font(DS.Font.panelFloorEmphasis).foregroundStyle(.secondary)
    }

    private func iconButton(_ icon: KeepAwakeActiveIcon) -> some View {
        let selected = icon == selectedIcon
        let activeTint = PanelPalette.awakeActive(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
        return Button {
            iconValue = icon.rawValue
        } label: {
            Group {
                if let image = BlackHoleGlyph.activeImage(style: icon, tint: selectedTint) {
                    Image(nsImage: image)
                        .renderingMode(selectedTint == .none ? .template : .original)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(selected ? activeTint : .primary)
                } else {
                    Image(systemName: "circle.fill")
                        .foregroundStyle(selected ? activeTint : .primary)
                }
            }
            .frame(maxWidth: 21, maxHeight: 15)
            .frame(maxWidth: .infinity)
            .frame(height: 32)
            .background(
                shape.fill(selected
                    ? activeTint.opacity(colorScheme == .light ? 0.14 : 0.20)
                    : PanelSurface.tileFill(for: colorScheme))
            )
            .overlay(shape.strokeBorder(
                selected ? activeTint.opacity(0.75) : PanelSurface.tileBorder(for: colorScheme),
                lineWidth: selected ? 1.2 : 0.7))
            .contentShape(shape)
        }
        .buttonStyle(TactilePressStyle())
        .help(Self.title(icon, l10n))
        .accessibilityLabel(Self.title(icon, l10n))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The Vorssaint choice draws whatever the menu bar shows, which can be a
    /// symbol chosen in the menu bar settings.
    static func title(_ icon: KeepAwakeActiveIcon, _ l10n: L10n) -> String {
        guard icon == .vorssaint,
              BlackHoleGlyph.customMark(named: Defaults.sanitizedMenuBarIconSymbol(
                UserDefaults.standard.string(forKey: DefaultsKey.menuBarIconSymbol) ?? "")) != nil
        else { return icon.title(l10n.s) }
        return FeatureStrings.generalSettings(l10n.language).menuBarIconTitle
    }

    private func tintButton(_ tint: KeepAwakeIconTint) -> some View {
        let selected = tint == selectedTint
        let activeTint = Self.color(tint) ?? PanelPalette.awakeActive(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
        return Button {
            tintValue = tint.rawValue
        } label: {
            ZStack {
                if let color = Self.color(tint) {
                    Circle()
                        .fill(color)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                        )
                        .frame(width: 14, height: 14)
                } else {
                    Circle()
                        .strokeBorder(Color.secondary, lineWidth: 1.2)
                        .frame(width: 14, height: 14)
                    // "slash" is not a symbol the system has, so the bar
                    // across the circle was never drawn: the choice for no
                    // icon showed an empty ring.
                    Image(systemName: "line.diagonal")
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 26)
            .background(
                shape.fill(selected
                    ? activeTint.opacity(colorScheme == .light ? 0.14 : 0.20)
                    : PanelSurface.tileFill(for: colorScheme))
            )
            .overlay(shape.strokeBorder(
                selected ? activeTint.opacity(0.75) : PanelSurface.tileBorder(for: colorScheme),
                lineWidth: selected ? 1.2 : 0.7))
            .contentShape(shape)
        }
        .buttonStyle(TactilePressStyle())
        .help(tint.title(l10n.s))
        .accessibilityLabel(tint.title(l10n.s))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    static func color(_ tint: KeepAwakeIconTint) -> Color? {
        switch tint {
        case .orange: return .orange
        case .green: return .green
        case .blue: return .blue
        case .purple: return .purple
        case .pink: return .pink
        case .none: return nil
        }
    }
}
