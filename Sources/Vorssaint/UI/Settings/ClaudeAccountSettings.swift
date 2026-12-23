// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Chooses an existing login. Claude Code remains responsible for signing in.
struct ClaudeAccountSettings: View {
    @AppStorage(DefaultsKey.notchAgentsClaudeProfile) private var selected = ""
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var usage = AgentUsageService.shared
    @State private var entries: [Entry] = []
    @State private var readID = UUID()
    @State private var invalidFolder = false
    private var text: ClaudeAccountStrings { FeatureStrings.claudeAccount(l10n.language) }

    private struct Entry: Identifiable {
        let profile: ClaudeAccountProfile
        var identity: ClaudeAccountProfile.Identity?
        var available = true
        var id: String { profile.id }

        func label(defaultName: String) -> String {
            let name = profile.name(defaultName: defaultName)
            return identity?.email.map { name + " · " + $0 } ?? name
        }
    }

    /// Keep the current option in the menu while the disk read is pending.
    private var options: [Entry] {
        var options = entries
        if !options.contains(where: { $0.id.isEmpty }) { options.insert(Entry(profile: ClaudeAccountProfile()), at: 0) }
        if !options.contains(where: { $0.id == selected }) { options.append(Entry(profile: ClaudeAccountProfile(directory: selected))) }
        return options
    }

    var body: some View {
        let entry = entries.first { $0.id == selected }
        VStack(alignment: .leading, spacing: 0) {
            SettingLine(title: text.title, note: entry.flatMap {
                !$0.available ? text.invalidFolder : $0.identity == nil ? text.unknownAccount : nil
            }) {
                SettingsChoice(title: text.title,
                               options: options.map { Choice($0.id, $0.label(defaultName: text.defaultAccount)) },
                               chosen: selected, custom: selected, isMenu: true) { selected = $0 }
                    .help(selected)
            }
            IslandRule()
            HStack(spacing: DS.Space.medium) {
                Link(text.signInHelp, destination: URL(string: "https://code.claude.com/docs/en/authentication#log-in-with-multiple-accounts")!)
                    .font(DS.Settings.control)
                Spacer(minLength: 0)
                Button(text.chooseFolder) { chooseFolder() }.buttonStyle(SettingsQuietStyle())
            }
            .frame(minHeight: DS.Settings.controlHeight)
        }
        .onAppear { refresh() }
        .onChange(of: selected) { _, _ in
            refresh()
            NotchService.shared.syncWithPreferences()
        }
        .onChange(of: usage.claudeAccountIdentity) { _, _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
        .onDisappear { readID = UUID() }
        .alert(text.title, isPresented: $invalidFolder) {
            Button("OK", role: .cancel) {}
        } message: { Text(text.invalidFolder) }
    }

    private func refresh() {
        let id = UUID()
        readID = id
        let selected = selected
        DispatchQueue.global(qos: .utility).async {
            let home = FileManager.default.homeDirectoryForCurrentUser
            let profiles = [ClaudeAccountProfile(), ClaudeAccountProfile(directory: selected)]
                + ClaudeAccountProfile.discover(home: home)
            var seen = Set<String>()
            let found = profiles.filter { seen.insert($0.id).inserted }.map { profile in
                Entry(profile: profile, identity: profile.read(home: home).identity, available: profile.isAvailable(home: home))
            }
            DispatchQueue.main.async {
                guard readID == id else { return }
                entries = found
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        panel.directoryURL = home
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let profile = ClaudeAccountProfile(directory: folder.path)
        // The ordinary ~/.claude folder uses ~/.claude.json. An explicit
        // profile in that folder instead has its own nested .claude.json.
        if folder.standardizedFileURL == home.appending(path: ".claude", directoryHint: .isDirectory).standardizedFileURL,
           !FileManager.default.fileExists(atPath: profile.profileURL(home: home).path) {
            selected = ""
        } else if profile.isAvailable(home: home) {
            selected = profile.directory
        } else {
            invalidFolder = true
        }
    }
}
