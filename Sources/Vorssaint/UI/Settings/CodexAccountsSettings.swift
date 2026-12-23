// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The Codex homes that get limits cards of their own on the AI page.
struct CodexAccountsSettings: View {
    @AppStorage(DefaultsKey.notchAgentsCodexProfiles) private var saved = ""
    /// Hiding the Limits card stops the checks, so Check limits greys out with it.
    @AppStorage(DefaultsKey.notchAgentsHiddenCards) private var hiddenCards = ""
    @ObservedObject private var service = CodexProfileLimitsService.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var invalidFolder = false
    private var profiles: [CodexAccountProfile] { CodexAccountProfile.decode(saved) }
    private var text: CodexAccountStrings { FeatureStrings.codexAccounts(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(profiles) { profile in
                HStack(spacing: DS.Space.medium) {
                        TextField(text.accountName, text: Binding(
                            get: { profiles.first { $0.id == profile.id }?.name ?? profile.name },
                            set: { value in
                                guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                                var updated = profiles
                                if let index = updated.firstIndex(where: { $0.id == profile.id }) {
                                    updated[index].name = String(value.prefix(40))
                                    save(updated)
                                }
                            }))
                        .textFieldStyle(.plain)
                        .foregroundStyle(DS.Settings.ink)
                        .accessibilityLabel("Codex · " + text.accountName + ": " + profile.name)
                        Text(profile.directory).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2).lineLimit(1)
                            .truncationMode(.middle).help(profile.directory)
                    Button { save(profiles.filter { $0.id != profile.id }) } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DS.Settings.ink2).frame(width: 24, height: 24).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help(text.remove).accessibilityLabel(text.remove)
                }
                .frame(minHeight: DS.Settings.controlHeight)
                IslandRule()
            }
            HStack(spacing: DS.Space.small) {
                Button(text.find) {
                    var updated = profiles
                    for profile in CodexAccountProfile.discover(defaultName: text.defaultName) where !updated.contains(where: {
                        $0.canonicalDirectory == profile.canonicalDirectory
                    }) { updated.append(profile) }
                    save(Array(updated.prefix(CodexAccountProfile.maximum)))
                }
                .disabled(profiles.count >= CodexAccountProfile.maximum)
                Button(text.add) { addFolder() }
                    .disabled(profiles.count >= CodexAccountProfile.maximum)
                if !profiles.isEmpty {
                    Button(text.check) { service.refresh(force: true) }
                        .disabled(!service.isEnabled || service.states.allSatisfy(\.checking))
                }
            }
            .buttonStyle(SettingsQuietStyle())
            .frame(minHeight: DS.Settings.controlHeight)
        }
        .onAppear { service.synchronize() }
        .alert(text.chooseFolder, isPresented: $invalidFolder) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(text.invalidFolder)
        }
    }

    private func save(_ value: [CodexAccountProfile]) {
        saved = CodexAccountProfile.encode(value)
        service.synchronize()
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let profile = CodexAccountProfile(id: UUID().uuidString,
                                          name: CodexAccountProfile.name(for: url, defaultName: text.defaultName),
                                          directory: url.path)
        guard let canonical = profile.canonicalDirectory else { invalidFolder = true; return }
        guard !profiles.contains(where: { $0.canonicalDirectory == canonical }) else { return }
        save(profiles + [CodexAccountProfile(id: profile.id, name: profile.name, directory: canonical.path)])
    }
}
