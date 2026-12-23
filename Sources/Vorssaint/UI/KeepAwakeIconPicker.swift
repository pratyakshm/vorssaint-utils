// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct KeepAwakeIconPicker: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(DefaultsKey.menuBarIconSymbol) private var menuBarSymbol = ""
    @Binding var iconValue: String
    @Binding var tintValue: String
    var compact = false

    private var selectedIcon: KeepAwakeActiveIcon {
        Defaults.sanitizedKeepAwakeActiveIcon(iconValue)
    }

    private var selectedTint: KeepAwakeIconTint {
        Defaults.sanitizedKeepAwakeIconTint(tintValue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? DS.Space.small : DS.Space.medium) {
            choiceHeader(l10n.s.keepAwakeActiveIconLabel,
                         value: title(selectedIcon))

            HStack(spacing: compact ? DS.Space.xSmall : DS.Space.small) {
                ForEach(KeepAwakeActiveIcon.allCases) { icon in
                    iconButton(icon)
                }
            }

            choiceHeader(l10n.s.keepAwakeIconTintLabel,
                         value: selectedTint.title(l10n.s))

            HStack(spacing: compact ? DS.Space.xSmall : DS.Space.small) {
                ForEach(KeepAwakeIconTint.allCases) { tint in
                    tintButton(tint)
                }
            }
        }
        .padding(compact ? DS.Space.small : 0)
        .background {
            if compact {
                RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                    .fill(PanelSurface.tileFill(for: colorScheme))
            }
        }
        .overlay {
            if compact {
                RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                    .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7)
            }
        }
    }

    private func choiceHeader(_ title: String, value: String) -> some View {
        HStack(spacing: DS.Space.small) {
            Text(title)
                .font(compact ? DS.Font.panelFloorEmphasis : DS.Font.panelBody)
                .foregroundStyle(.secondary)
            if !compact {
                Spacer(minLength: DS.Space.small)
                Text(value)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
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
            .frame(maxWidth: 21, maxHeight: compact ? 15 : 16)
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 32 : 36)
            .background(
                shape.fill(selected
                    ? activeTint.opacity(colorScheme == .light ? 0.14 : 0.20)
                    : PanelSurface.tileFill(for: colorScheme))
            )
            .overlay(alignment: .trailing) {
                if compact {
                    shape.strokeBorder(
                        selected ? activeTint.opacity(0.75) : PanelSurface.tileBorder(for: colorScheme),
                        lineWidth: selected ? 1.2 : 0.7
                    )
                } else if selected {
                    Image(systemName: "checkmark")
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(DS.Settings.ink)
                        .padding(.trailing, DS.Space.small)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(TactilePressStyle())
        .help(title(icon))
        .accessibilityLabel(title(icon))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The Vorssaint choice draws whatever the menu bar shows, which can be a
    /// symbol chosen in the menu bar settings.
    private func title(_ icon: KeepAwakeActiveIcon) -> String {
        guard icon == .vorssaint,
              BlackHoleGlyph.customMark(named: Defaults.sanitizedMenuBarIconSymbol(menuBarSymbol)) != nil
        else { return icon.title(l10n.s) }
        return FeatureStrings.generalSettings(l10n.language).menuBarIconTitle
    }

    private func tintButton(_ tint: KeepAwakeIconTint) -> some View {
        let selected = tint == selectedTint
        let activeTint = tintColor(tint) ?? PanelPalette.awakeActive(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
        return Button {
            tintValue = tint.rawValue
        } label: {
            ZStack {
                if let color = tintColor(tint) {
                    Circle()
                        .fill(color)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                        )
                        .frame(width: compact ? 14 : 16, height: compact ? 14 : 16)
                } else {
                    Circle()
                        .strokeBorder(Color.secondary, lineWidth: 1.2)
                        .frame(width: compact ? 14 : 16, height: compact ? 14 : 16)
                    // "slash" is not a symbol the system has, so the bar
                    // across the circle was never drawn: the choice for no
                    // icon showed an empty ring.
                    Image(systemName: "line.diagonal")
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 26 : 30)
            .background(
                shape.fill(selected
                    ? activeTint.opacity(colorScheme == .light ? 0.14 : 0.20)
                    : PanelSurface.tileFill(for: colorScheme))
            )
            .overlay(alignment: .trailing) {
                if compact {
                    shape.strokeBorder(
                        selected ? activeTint.opacity(0.75) : PanelSurface.tileBorder(for: colorScheme),
                        lineWidth: selected ? 1.2 : 0.7
                    )
                } else if selected {
                    Image(systemName: "checkmark")
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(DS.Settings.ink)
                        .padding(.trailing, DS.Space.small)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(TactilePressStyle())
        .help(tint.title(l10n.s))
        .accessibilityLabel(tint.title(l10n.s))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func tintColor(_ tint: KeepAwakeIconTint) -> Color? {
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
