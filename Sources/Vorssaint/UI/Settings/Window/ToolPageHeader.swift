// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The page already carries the tool's name, so its description on the left
/// and its trailing switch on the right. The whole card is the switch.
struct ToolPageHeader: View {
    let tool: Tool
    let state: ToolState
    let model: SettingsModel

    var body: some View {
        HStack(spacing: DS.Space.large) {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.unavailableText ?? tool.line).font(DS.Settings.line).foregroundStyle(DS.Settings.ink2)
                if let need = state.needText {
                    Text(need).font(DS.Settings.line).foregroundStyle(DS.Settings.warn)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .allowsHitTesting(false)
            Spacer(minLength: 0)
            if let button = state.needButton {
                Button(button) { model.need(of: tool)?.action() }.buttonStyle(SettingsPillStyle())
            }
            if state.isOn != nil { RowSwitch.room }
        }
        .padding(.horizontal, DS.Settings.rowInset)
        .padding(.vertical, 12)
        // As high without a switch as with one.
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .background {
            if let isOn = state.isOn {
                RowSwitch(title: tool.title, isOn: Binding(get: { isOn }, set: { model.turn(tool, on: $0) }),
                          trailing: DS.Settings.rowInset)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous))
        .modifier(GroupSurface())
        .overlay {
            if model.selection == .tool(tool.id) {
                RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous)
                    .strokeBorder(DS.Settings.accent, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
    }
}
