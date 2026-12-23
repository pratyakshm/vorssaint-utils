// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// One rounded group of related controls on a redesigned Settings page, with
/// an optional heading. The same card the Dynamic Island page draws, so the
/// pages read as one design.
struct SettingsCard<Content: View>: View {
    let title: String?
    let content: Content

    init(title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.cardStack) {
            if let title {
                Text(title).font(DS.Font.cardTitle)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Space.card)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: DS.Space.large, style: .continuous))
    }
}

/// Where a row's text column starts, so follow-up controls can line up with it.
let settingsRowTextInset: CGFloat = 26 + 12

/// Icon, title, one line of explanation and the control on the right. A nil
/// symbol shows the app's own menu bar glyph, for rows about that icon.
struct SettingsRow<Accessory: View>: View {
    let symbol: String?
    let title: String
    let badge: String?
    let caption: String?
    let isWarning: Bool
    let accessory: Accessory

    init(symbol: String?, title: String, badge: String? = nil, caption: String? = nil,
         isWarning: Bool = false, @ViewBuilder accessory: () -> Accessory) {
        self.symbol = symbol
        self.title = title
        self.badge = badge
        self.caption = caption
        self.isWarning = isWarning
        self.accessory = accessory()
    }

    var body: some View {
        HStack(spacing: DS.Space.rowGap) {
            iconTile
            VStack(alignment: .leading, spacing: DS.Space.rowTextStack) {
                HStack(spacing: DS.Space.rowTitleGap) {
                    Text(title).font(DS.Font.rowTitle)
                    if let badge {
                        Text(badge)
                            .font(DS.Font.badge)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.accentColor))
                            .accessibilityHidden(true)
                    }
                }
                if isWarning, let caption {
                    Text(caption)
                        .font(DS.Font.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: DS.Space.medium)
            accessory
        }
    }

    @ViewBuilder
    private var iconTile: some View {
        if let symbol {
            Image(systemName: symbol)
                .font(DS.Font.rowIcon)
                .foregroundStyle(Color.accentColor)
                .frame(width: 26, height: 26)
                .background(Color.accentColor.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        } else {
            // The menu bar draws the glyph white on a dark bar; the badge keeps
            // that pairing so it reads as the same icon in both appearances.
            MenuBarGlyph()
                .frame(width: 17, height: 13)
                .frame(width: 26, height: 26)
                .background(Color.black.opacity(0.82),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }
}

/// A switch pushed to the trailing edge with its label at the leading one,
/// so a shared control that carries its own label lines up with the rows
/// around it on a redesigned page.
struct TrailingSwitchToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: DS.Space.rowGap) {
            configuration.label
            Spacer(minLength: DS.Space.medium)
            Toggle(isOn: configuration.$isOn) { EmptyView() }
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}
