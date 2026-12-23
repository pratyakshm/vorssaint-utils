// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct KeepAwakeAutomationEditor: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var awake = KeepAwakeManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(DefaultsKey.keepAwakeExternalDisplay) private var externalDisplay = false
    @AppStorage(DefaultsKey.keepAwakeConnectedToPower) private var connectedToPower = false
    @AppStorage(DefaultsKey.keepAwakePowerDisconnectDelay) private var powerDisconnectDelay = 0
    @AppStorage(DefaultsKey.keepAwakeRunningApps) private var runningApps = false
    @AppStorage(DefaultsKey.keepAwakeAutomationRequireAll) private var requireAll = false

    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? DS.Space.small : DS.Space.medium) {
            HStack(alignment: .top, spacing: compact ? DS.Space.xSmall : DS.Space.small) {
                conditionTile(
                    title: strings.externalDisplayToggle,
                    icon: "display",
                    selected: externalDisplay
                ) {
                    externalDisplay.toggle()
                    awake.automationPreferencesDidChange()
                }
                conditionTile(
                    title: strings.powerToggle,
                    icon: "powerplug.fill",
                    selected: connectedToPower
                ) {
                    connectedToPower.toggle()
                    awake.automationPreferencesDidChange()
                }
                conditionTile(
                    title: strings.runningAppsToggle,
                    icon: "app.fill",
                    selected: runningApps
                ) {
                    runningApps.toggle()
                    awake.automationPreferencesDidChange()
                }
            }
            // One condition cannot be combined with anything, so the mode
            // would be a control with no effect (issue #1587).
            if selectedConditionCount > 1 {
                Picker(selection: $requireAll) {
                    Text(strings.matchAny).tag(false)
                    Text(strings.matchAll).tag(true)
                } label: { EmptyView() }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(compact ? .small : .regular)
                    .font(compact ? DS.Font.panelFloorEmphasis : DS.Font.panelBody)
                .onChange(of: requireAll) { _, _ in
                    awake.automationPreferencesDidChange()
                }
            }
            if connectedToPower {
                HStack(alignment: .firstTextBaseline) {
                    Text(strings.powerDisconnectDelay)
                        .font(compact ? DS.Font.panelFloorEmphasis : DS.Font.bar)
                    Spacer()
                    Picker(strings.powerDisconnectDelay, selection: powerDisconnectDelaySelection) {
                        ForEach(Defaults.allowedKeepAwakePowerDisconnectDelays, id: \.self) { seconds in
                            Text(Duration.seconds(seconds).formatted(.units(
                                allowed: [.seconds], width: .abbreviated
                            ).locale(Locale(identifier: l10n.language.rawValue))))
                                .tag(seconds)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(compact ? .small : .regular)
                    .fixedSize()
                }
            }
            if runningApps {
                AppBundleList(title: strings.runningAppsListTitle,
                              caption: strings.runningAppsListCaption,
                              addTitle: strings.runningAppsAddButton,
                              removeLabel: strings.runningAppsRemoveButton,
                              bundleIDs: awake.runningAppBundleIDs,
                              reachesEveryApp: true,
                              onAdd: { saveRunningApps(awake.runningAppBundleIDs + [$0]) },
                              onRemove: { id in saveRunningApps(awake.runningAppBundleIDs.filter { $0 != id }) })
            }
        }
    }

    private var selectedConditionCount: Int {
        [externalDisplay, connectedToPower, runningApps].filter { $0 }.count
    }

    private var strings: KeepAwakeAutomationStrings {
        FeatureStrings.keepAwakeAutomation(l10n.language)
    }

    private var powerDisconnectDelaySelection: Binding<Int> {
        Binding(
            get: { Defaults.sanitizedKeepAwakePowerDisconnectDelay(powerDisconnectDelay) },
            set: { powerDisconnectDelay = $0 }
        )
    }

    private func saveRunningApps(_ bundleIDs: [String]) {
        let sanitized = Defaults.sanitizedBundleIdentifierList(bundleIDs)
        UserDefaults.standard.set(sanitized, forKey: DefaultsKey.keepAwakeRunningAppBundleIDs)
        awake.automationPreferencesDidChange()
    }

    private func conditionTile(title: String,
                               icon: String,
                               selected: Bool,
                               action: @escaping () -> Void) -> some View {
        let activeTint = PanelPalette.awakeActive(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: compact ? DS.Radius.pill : DS.Radius.tile, style: .continuous)
        return Button(action: action) {
            VStack(alignment: .leading, spacing: compact ? DS.Space.xSmall : DS.Space.small) {
                HStack {
                    Image(systemName: icon)
                        .font(compact ? DS.Font.rowIcon : DS.Font.cardTitle)
                        .foregroundStyle(selected ? activeTint : Color.secondary)
                    Spacer(minLength: DS.Space.xxSmall)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(compact ? DS.Font.panelFloorEmphasis : DS.Font.rowIcon)
                            .foregroundStyle(activeTint)
                    }
                }
                Text(title)
                    .font(compact ? DS.Font.panelFloorEmphasis : DS.Font.panelBody)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(compact ? DS.Space.small : DS.Space.medium)
            .frame(maxWidth: .infinity, minHeight: compact ? 64 : 78, alignment: .topLeading)
            .background(
                shape.fill(selected
                    ? activeTint.opacity(colorScheme == .light ? 0.12 : 0.18)
                    : PanelSurface.tileFill(for: colorScheme))
            )
            .overlay(alignment: .trailing) {
                if compact {
                    shape.strokeBorder(
                        selected ? activeTint.opacity(0.45) : PanelSurface.tileBorder(for: colorScheme),
                        lineWidth: selected ? 1.0 : 0.7
                    )
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(TactilePressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

}
