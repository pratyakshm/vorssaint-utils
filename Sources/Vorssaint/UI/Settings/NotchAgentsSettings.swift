// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The agents the AI section reads, one switch each.
struct IslandAgentRows: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchAgentsClaude) private var claude = true
    @AppStorage(DefaultsKey.notchAgentsClaudeProfile) private var claudeProfile = ""
    @AppStorage(DefaultsKey.notchAgentsCodex) private var codex = true
    @AppStorage(DefaultsKey.notchAgentsOpenCode) private var opencode = true
    @AppStorage(DefaultsKey.notchAgentsCopilot) private var copilot = true
    @AppStorage(DefaultsKey.notchAgentsCursor) private var cursor = true
    @State private var roots: [AgentProvider: Bool] = [:]
    @State private var rootsReadID = UUID()

    var body: some View {
        VStack(spacing: 0) {
            row(.claude, $claude)
            IslandRule()
            row(.codex, $codex)
            IslandRule()
            row(.opencode, $opencode)
            IslandRule()
            row(.copilot, $copilot)
            IslandRule()
            row(.cursor, $cursor)
        }
        .onAppear { findRoots() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if claude && !claudeProfile.isEmpty { findRoots() }
        }
        .onChange(of: claudeProfile) { _, _ in findRoots() }
        // Agents set the page's height, which the island follows.
        .onChange(of: [claude, codex, opencode, copilot, cursor]) { _, _ in Catalog.syncIsland() }
    }

    private func row(_ provider: AgentProvider, _ isOn: Binding<Bool>) -> some View {
        let text = FeatureStrings.notchAgents(l10n.language)
        return HStack(spacing: DS.Settings.gap) {
            NotchAgentMark(provider: provider, size: 15)
                .frame(width: DS.Settings.iconSlot)
                .accessibilityHidden(true)
            SettingLine(title: provider.displayName) {
                HStack(spacing: DS.Space.medium) {
                    if roots[provider] == false {
                        Text(text.notFound).font(DS.Settings.readout).foregroundStyle(DS.Settings.ink2)
                    }
                    // One agent stays on; turning the section off stops all.
                    Toggle(provider.displayName, isOn: isOn)
                        .toggleStyle(SettingsToggleStyle(showsLabel: false))
                        .disabled(isOn.wrappedValue && [claude, codex, opencode, copilot, cursor].filter { $0 }.count <= 1)
                }
            }
        }
    }

    /// A saved profile can require several directory and permission checks.
    private func findRoots() {
        let id = UUID()
        rootsReadID = id
        let profile = ClaudeAccountProfile(directory: claudeProfile)
        DispatchQueue.global(qos: .utility).async {
            let found = AgentLogRoot.all(claudeProfile: profile).filter(\.exists).map(\.provider)
            DispatchQueue.main.async {
                guard rootsReadID == id, claudeProfile == profile.directory else { return }
                roots = Dictionary(uniqueKeysWithValues: AgentProvider.allCases.map { ($0, found.contains($0)) })
            }
        }
    }
}

/// Which cards the AI page shows, and in what order.
struct IslandAgentCards: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchAgentsCardOrder) private var order = ""
    @AppStorage(DefaultsKey.notchAgentsHiddenCards) private var hidden = ""

    var body: some View {
        let text = FeatureStrings.notchAgents(l10n.language)
        IslandOrderRows(symbol: \.symbol, title: { text.card($0) },
                        order: Binding(get: { ordered(order, of: NotchAgentCard.allCases) },
                                       set: { order = joined($0); Catalog.syncIsland() }),
                        control: { card in
                            AnyView(Toggle(text.card(card), isOn: shown(card.rawValue, in: $hidden))
                                .toggleStyle(SettingsToggleStyle(showsLabel: false)))
                        })
    }
}

extension NotchAgentCard: PanelOrderItem {}

/// Where Claude's plan limits come from, and what brings them when missing.
struct IslandClaudeLimits: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var usage = AgentUsageService.shared
    @AppStorage(DefaultsKey.notchAgentsClaude) private var claude = true
    @AppStorage(DefaultsKey.notchAgentsClaudeProfile) private var claudeProfile = ""
    @State private var claudeApp: URL?
    /// Read from the file while the section is off and the service is idle.
    @State private var claudeAppFileCheck: Date?
    @State private var claudeAppReadID = UUID()
    private var text: NotchAgentStrings { FeatureStrings.notchAgents(l10n.language) }
    private var locale: Locale { l10n.language.formattingLocale() }

    var body: some View {
        HStack(spacing: DS.Space.medium) {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                claudeLimitsStatus(now: context.date)
            }
            if usage.claudeAccountChecking { ProgressView().controlSize(.small) }
        }
        .padding(.vertical, 10)
        .frame(minHeight: DS.Settings.controlHeight)
        .onChange(of: [claude, claudeProfile.isEmpty, usage.snapshot.loaded], initial: true) { _, _ in
            findClaudeApp()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if !usage.snapshot.loaded { findClaudeApp() }
        }
    }

    /// Where Claude's plan limits stand, and the one step that brings them
    /// here when they are missing or old. Without a recent reading from
    /// Claude Code, why its last check failed shows beneath.
    @ViewBuilder private func claudeLimitsStatus(now: Date) -> some View {
        let account = usage.snapshot.limits[.claude].flatMap { $0.source == .account ? $0.observedAt : nil }
        let checked = account ?? (usage.snapshot.loaded ? usage.claudeAppChecked : claudeAppFileCheck)
        let failure = account.map { now.timeIntervalSince($0) < AgentClaudeAppUsage.freshness } == true ? nil
            : usage.claudeAccountFailure.map { text.claudeCode($0) }
        HStack(alignment: .top, spacing: 10) {
            if let account {
                Image(systemName: now.timeIntervalSince(account) < AgentClaudeAppUsage.freshness
                      ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(now.timeIntervalSince(account) < AgentClaudeAppUsage.freshness ? DS.Settings.ok : DS.Settings.warn)
                explained(failure) { Text("Claude Code · " + text.updated(relative(account, now: now))) }
                Spacer(minLength: 0)
            } else if !claudeProfile.isEmpty {
                Image(systemName: "info.circle.fill").foregroundStyle(DS.Settings.ink2)
                Text(failure ?? FeatureStrings.claudeAccount(l10n.language).noLimits)
                Spacer(minLength: 0)
            } else if let checked, now.timeIntervalSince(checked) < AgentClaudeAppUsage.freshness {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(DS.Settings.ok)
                explained(failure) { Text(text.claudeLimitsCurrent(relative(checked, now: now))) }
                Spacer(minLength: 0)
            } else if claudeApp == nil, checked == nil {
                Image(systemName: "info.circle.fill").foregroundStyle(DS.Settings.ink2)
                explained(failure) { Text(text.claudeLimitsNoApp) }
                Spacer(minLength: 8)
                Button(text.getClaude) { NSWorkspace.shared.open(AgentClaudeAppUsage.downloadURL) }
            } else {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(DS.Settings.warn)
                explained(failure) {
                    if let checked { Text(text.claudeLimitsStale(relative(checked, now: now))) }
                    Text(text.claudeLimitsMenuBar)
                }
                Spacer(minLength: 8)
                if let claudeApp {
                    Button(text.openClaude) {
                        NSWorkspace.shared.openApplication(at: claudeApp, configuration: NSWorkspace.OpenConfiguration())
                    }
                }
            }
        }
        .foregroundStyle(DS.Settings.ink)
        .buttonStyle(SettingsQuietStyle())
        .fixedSize(horizontal: false, vertical: true)
    }

    /// A status's words, and why Claude Code could not check when it failed.
    private func explained<Content: View>(_ failure: String?, @ViewBuilder _ status: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            status()
            if let failure { Text(failure).foregroundStyle(DS.Settings.ink2) }
        }
    }

    private func relative(_ date: Date, now: Date) -> String {
        min(date, now).formatted(.relative(presentation: .named).locale(locale))
    }

    /// Invalidate an idle lookup when the provider, profile or service changes.
    private func findClaudeApp() {
        let id = UUID()
        claudeAppReadID = id
        claudeAppFileCheck = nil
        guard claude, claudeProfile.isEmpty else { claudeApp = nil; return }
        let idle = !usage.snapshot.loaded
        DispatchQueue.global(qos: .utility).async {
            let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: AgentClaudeAppUsage.bundleIdentifier)
            let checked = idle ? AgentClaudeAppUsage.lastCheck() : nil
            DispatchQueue.main.async {
                guard claudeAppReadID == id, claude, claudeProfile.isEmpty else { return }
                claudeApp = app
                claudeAppFileCheck = usage.snapshot.loaded ? nil : checked
            }
        }
    }
}
