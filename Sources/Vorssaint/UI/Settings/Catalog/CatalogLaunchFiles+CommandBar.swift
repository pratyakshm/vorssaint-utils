// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

extension Catalog {
    static func commandBar(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let cb = FeatureStrings.commandBar(c.language)
        let ls = FeatureStrings.launchSettings(c.language)
        let appearance = FeatureStrings.appearance(c.language).label
        let sync = { CommandBarService.shared.syncWithPreferences() }
        let sourceEnabled: (CommandBarSource) -> Bool = { source in
            CommandBarPreferences.isEnabled(
                source,
                disabledRaw: defaults.string(forKey: DefaultsKey.commandBarDisabledSources) ?? "")
        }

        let sourceSettings: [Setting] = CommandBarSource.allCases
            .filter { !$0.isAlwaysOn }
            .map { source in
                Setting("commandBar.source.\(source.rawValue)",
                        commandBarSourceTitle(source, c: c, cb: cb),
                        .toggle(get: {
                            sourceEnabled(source)
                        }, set: { isOn in
                            var disabled = CommandBarPreferences.disabledSources(
                                from: defaults.string(forKey: DefaultsKey.commandBarDisabledSources) ?? "")
                            if isOn { disabled.remove(source) } else { disabled.insert(source) }
                            defaults.set(CommandBarPreferences.storageValue(for: disabled),
                                         forKey: DefaultsKey.commandBarDisabledSources)
                        }),
                        changed: sync)
            }

        return Tool(
            "commandBar", .launch, c.title(.commandBar), c.line(.commandBar),
            features: [.commandBar],
            opens: .page,
            keywords: [cb.openButton, cb.searchPlaceholder, cb.appCenterTitle, cb.appAliasLabel],
            readout: {
                defaults.bool(forKey: DefaultsKey.commandBarShortcutEnabled)
                    ? GlobalShortcutRole.commandBar.savedShortcut.displayString
                    : nil
            },
            settings: [
                Setting("commandBar.open", cb.openButton,
                        .button(c.t.open) { CommandBarService.shared.show() }),
                Setting("commandBar.recenter", cb.resetPositionButton,
                        .button(cb.resetPositionButton) { CommandBarService.shared.resetPanelPosition() },
                        enabled: AppFeature.commandBar.isOn && CommandBarService.shared.hasCustomPosition),
                Setting("commandBar.shortcutEnabled", cb.shortcutToggle,
                        .toggle(DefaultsKey.commandBarShortcutEnabled),
                        changed: sync),
                Setting("commandBar.shortcut", s.shelfHotkeyLabel, .shortcut(.commandBar),
                        warning: AppFeature.commandBar.isOn && CommandBarService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        visible: defaults.bool(forKey: DefaultsKey.commandBarShortcutEnabled),
                        changed: sync),
                Setting("commandBar.secureInput", s.secureInputTitle,
                        .custom { CommandBarSecureInputNotice() },
                        visible: SecureInputMonitor.shared.holder != .off),

                Setting("commandBar.openingStyle", cb.openingStyleTitle,
                        .tiles(DefaultsKey.commandBarOpeningStyle, [
                            Choice(CommandBarOpeningStyle.island.rawValue, cb.openingStyleIsland) {
                                CommandBarOpeningArt(style: .island)
                            },
                            Choice(CommandBarOpeningStyle.popup.rawValue, cb.openingStylePopup) {
                                CommandBarOpeningArt(style: .popup)
                            },
                        ]),
                        section: appearance),
                Setting("commandBar.compactMode", cb.compactModeToggle,
                        .toggle(DefaultsKey.commandBarCompactMode),
                        section: appearance),
                Setting("commandBar.oneLineRows", ls.oneLineRows,
                        .toggle(DefaultsKey.commandBarMinimalLook),
                        section: appearance,
                        keywords: [cb.minimalLookToggle, cb.minimalLookCaption]),
                Setting("commandBar.asciiLayout", cb.asciiLayoutToggle,
                        .toggle(DefaultsKey.commandBarASCIILayoutEnabled),
                        section: appearance,
                        keywords: [cb.asciiLayoutCaption]),

                Setting("commandBar.appShortcuts", cb.appCenterTitle,
                        .editor { CommandBarAppShortcutsView(embedded: true) },
                        section: ls.results,
                        keywords: [cb.appAliasLabel, cb.appShortcutLabel, cb.appShortcutsFilter]),
                Setting("commandBar.sources", cb.sourcesTitle,
                        .page(sourceSettings),
                        section: ls.results,
                        keywords: [cb.sourcesCaption]),
                Setting("commandBar.files", cb.filesTitle,
                        .editor { CommandBarFileSearchEditor() },
                        section: ls.results,
                        keywords: [cb.filesAddFolder, cb.filesIgnorePlaceholder, cb.filesIgnoreAdd, cb.filesCaption],
                        visible: sourceEnabled(.files)),
                Setting("commandBar.savedPlaces", ls.savedPlaces,
                        .editor { CommandBarSavedPlacesEditor() },
                        section: ls.results,
                        keywords: [cb.linksTitle, cb.linkAddButton, cb.linkKindLink,
                                   cb.linkKindPlace, cb.linkKindScript]),
                Setting("commandBar.changedRows", ls.changedRows,
                        .editor { CommandBarChangedRowsEditor() },
                        section: ls.results,
                        keywords: [cb.rowShortcutsTitle, cb.namedTitle, cb.pinnedTitle, cb.hiddenTitle]),
                Setting("commandBar.forgetRanking", cb.forgetAllButton,
                        .button(cb.forgetAllButton) { CommandBarService.shared.forgetLearnedRanking() },
                        section: ls.results),

                Setting("commandBar.emojiSkinTone", cb.emojiSkinToneLabel,
                        .choice(DefaultsKey.commandBarEmojiSkinTone,
                                CommandBarEmoji.SkinTone.allCases.map { Choice($0.rawValue, $0.swatch) }),
                        section: cb.sourceEmoji,
                        visible: sourceEnabled(.emoji)),
                Setting("commandBar.emojiTileSize", cb.emojiTileSizeLabel,
                        .choice(DefaultsKey.commandBarEmojiTileSize, [
                            Choice(CommandBarEmojiTileSize.small.rawValue, cb.emojiTileSizeSmall),
                            Choice(CommandBarEmojiTileSize.medium.rawValue, cb.emojiTileSizeMedium),
                            Choice(CommandBarEmojiTileSize.large.rawValue, cb.emojiTileSizeLarge),
                        ]),
                        section: cb.sourceEmoji,
                        visible: sourceEnabled(.emoji)),
                Setting("commandBar.emojiShortcut", cb.emojiShortcutToggle,
                        .custom { CommandBarEmojiShortcutControl() },
                        section: cb.sourceEmoji,
                        keywords: [cb.sourceEmoji, cb.emojiShortcutCaption],
                        visible: sourceEnabled(.emoji)),

                Setting("commandBar.transition", ls.openingMotion,
                        .editor { CommandBarTransitionEditor(embedded: true) },
                        section: ls.openingMotion,
                        note: ls.openingMotionNote,
                        keywords: ["invoke transition", "animation", "spring", "droplet", "copy config"]),
            ])
    }

    private static func commandBarSourceTitle(_ source: CommandBarSource,
                                              c: CatalogContext,
                                              cb: CommandBarFeatureStrings) -> String {
        switch source {
        case .actions: return cb.sourceActions
        case .apps: return cb.sourceApps
        case .menus: return cb.sourceMenus
        case .windows: return cb.sourceWindows
        case .quitApps: return cb.sourceQuitApps
        case .uninstallApps: return c.s.uninstallerName
        case .settingsPages: return cb.sourceSettingsPages
        case .macSettings: return cb.sourceMacSettings
        case .snippets: return cb.sourceSnippets
        case .clipboard: return cb.sourceClipboard
        case .emoji: return cb.sourceEmoji
        case .folders: return cb.sourceFolders
        case .answers: return cb.sourceAnswers
        case .calculator: return cb.sourceCalculator
        case .selection: return cb.sourceSelection
        case .links: return cb.linksTitle
        case .files: return cb.sourceFiles
        case .killProcess: return FeatureStrings.killProcess(c.language).pageTitle
        }
    }
}

/// Drawn in the tile's own foreground ink so selected tiles invert cleanly.
private struct CommandBarOpeningArt: View {
    let style: CommandBarOpeningStyle

    var body: some View {
        Group {
            switch style {
            case .island:
                ZStack(alignment: .bottom) {
                    NotchShape(attached: true, radius: NotchLayout.surfaceRadius(height: 32))
                        .opacity(0.28)
                        .frame(width: 92, height: 34)
                    Capsule()
                        .frame(width: 38, height: 3)
                        .padding(.bottom, 6)
                }
            case .popup:
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .opacity(0.28)
                        .frame(width: 84, height: 18)
                    Capsule()
                        .frame(width: 38, height: 3)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
        .frame(height: 38, alignment: .top)
        .accessibilityHidden(true)
    }
}

/// Shows only while secure input blocks the Command Bar's typing actions.
private struct CommandBarSecureInputNotice: View {
    @ObservedObject private var secureInput = SecureInputMonitor.shared

    var body: some View {
        Group {
            if secureInput.holder != .off { SecureInputRow() }
        }
        .observesSecureInput()
    }
}

/// Preserves the emoji shortcut's macOS take-over offer and switch-off notice.
private struct CommandBarEmojiShortcutControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = CommandBarService.shared
    @AppStorage(DefaultsKey.commandBarEmojiShortcutEnabled) private var emojiShortcutEnabled = false
    @State private var pendingTakeOver: GlobalShortcut?

    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }

    private var binding: Binding<Bool> {
        Binding(get: { emojiShortcutEnabled },
                set: { wanted in
                    CommandBarService.shared.acknowledgeEmojiShortcutSwitchOff()
                    guard wanted else {
                        emojiShortcutEnabled = false
                        return
                    }
                    let shortcut = GlobalShortcut.saved(for: DefaultsKey.commandBarEmojiShortcut,
                                                        fallback: .commandBarEmojiDefault)
                    if SystemShortcutTakeoverSupport.emojiShortcutMayArm(
                        conflictsWithMacOS: SystemShortcutTakeover.conflictsWithMacOS(
                            shortcut, for: .commandBarEmoji),
                        takenOver: SystemShortcutTakeover.isTakenOver(
                            DefaultsKey.commandBarEmojiShortcut, for: shortcut)) {
                        emojiShortcutEnabled = true
                    } else {
                        pendingTakeOver = shortcut
                    }
                })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            Toggle(text.emojiShortcutToggle, isOn: binding)
                .onChange(of: emojiShortcutEnabled) { _, _ in
                    CommandBarService.shared.syncWithPreferences()
                }
            if let takeOver = pendingTakeOver {
                SystemShortcutTakeOverOffer(
                    shortcut: takeOver,
                    onAccept: {
                        pendingTakeOver = nil
                        guard takeOver == GlobalShortcut.saved(
                            for: DefaultsKey.commandBarEmojiShortcut,
                            fallback: .commandBarEmojiDefault) else { return }
                        SystemShortcutTakeover.setTakeOver(
                            DefaultsKey.commandBarEmojiShortcut, true, shortcut: takeOver)
                        emojiShortcutEnabled = true
                    },
                    onDismiss: {
                        CommandBarService.shared.acknowledgeEmojiShortcutSwitchOff()
                        pendingTakeOver = nil
                    })
            }
            if emojiShortcutEnabled {
                ShortcutPreferenceRow(role: .commandBarEmoji, isEnabled: emojiShortcutEnabled) {
                    CommandBarService.shared.acknowledgeEmojiShortcutSwitchOff()
                    CommandBarService.shared.syncWithPreferences()
                }
            }
            if emojiShortcutEnabled, service.emojiShortcutRegistrationFailed {
                Text(l10n.s.shortcutUnavailable)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
            }
            if service.emojiShortcutSwitchedOff {
                Text(String(format: l10n.s.shortcutConflictFormat, "macOS"))
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
            }
        }
    }
}

/// Pushed editor for Command Bar file search folders and ignored patterns.
private struct CommandBarFileSearchEditor: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.commandBarFileScopes) private var fileScopesRaw = ""
    @AppStorage(DefaultsKey.commandBarFileIgnores) private var fileIgnoresRaw = ""
    @State private var ignoreDraft = ""

    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }
    private var fileScopes: [String] { CommandBarFileSearchSupport.decodeList(fileScopesRaw) }
    private var fileIgnores: [String] { CommandBarFileSearchSupport.decodeList(fileIgnoresRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.large) {
            VStack(alignment: .leading, spacing: DS.Space.small) {
                Text(text.filesTitle)
                    .font(DS.Font.cardTitle)
                if fileScopes.isEmpty {
                    Text(text.filesEmpty)
                        .font(DS.Font.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(fileScopes, id: \.self) { scope in
                    HStack(spacing: DS.Space.rowTitleGap) {
                        Text(scope)
                            .font(DS.Font.body)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button(text.removeButton) { removeFileScope(scope) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
                Button(text.filesAddFolder) { addFileScope() }
            }

            Divider()

            VStack(alignment: .leading, spacing: DS.Space.small) {
                Text(text.filesIgnoreCaption)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
                ForEach(fileIgnores, id: \.self) { pattern in
                    HStack(spacing: DS.Space.rowTitleGap) {
                        Text(pattern)
                            .font(DS.Font.body)
                            .lineLimit(1)
                        Spacer()
                        Button(text.removeButton) { removeFileIgnore(pattern) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
                HStack(spacing: DS.Space.rowTitleGap) {
                    TextField(text.filesIgnorePlaceholder, text: $ignoreDraft)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { addFileIgnore() }
                    Button(text.filesIgnoreAdd) { addFileIgnore() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(ignoreDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func addFileScope() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        let added = panel.urls.map { ($0.path as NSString).abbreviatingWithTildeInPath }
        fileScopesRaw = CommandBarFileSearchSupport.encodeList(fileScopes + added)
        CommandBarService.shared.syncWithPreferences()
    }

    private func removeFileScope(_ scope: String) {
        fileScopesRaw = CommandBarFileSearchSupport.encodeList(fileScopes.filter { $0 != scope })
        CommandBarService.shared.syncWithPreferences()
    }

    private func addFileIgnore() {
        let pattern = ignoreDraft.trimmingCharacters(in: .whitespaces)
        guard !pattern.isEmpty else { return }
        ignoreDraft = ""
        fileIgnoresRaw = CommandBarFileSearchSupport.encodeList(fileIgnores + [pattern])
        CommandBarService.shared.syncWithPreferences()
    }

    private func removeFileIgnore(_ pattern: String) {
        fileIgnoresRaw = CommandBarFileSearchSupport.encodeList(fileIgnores.filter { $0 != pattern })
        CommandBarService.shared.syncWithPreferences()
    }
}

/// Pushed editor for user-saved sites, folders and scripts in the Command Bar.
private struct CommandBarSavedPlacesEditor: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.commandBarLinks) private var linksData = Data()
    @State private var editing: CommandBarLink?

    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }
    private var common: SnippetFeatureStrings { FeatureStrings.snippets(l10n.language) }
    private var editLabel: String { FeatureStrings.screenshot(l10n.language).editButton }
    private var links: [CommandBarLink] { CommandBarLinks.decode(linksData) }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            if links.isEmpty {
                Text(text.linksEmpty)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(links) { link in
                HStack(spacing: DS.Space.rowTitleGap) {
                    Text(link.name)
                        .font(DS.Font.body)
                    Text(link.destination)
                        .font(DS.Font.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button(editLabel) { editing = link }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    Button(text.removeButton) { remove(link) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
            Button(text.linkAddButton) {
                editing = CommandBarLink()
            }
        }
        .sheet(item: $editing) { link in
            CommandBarLinkEditor(draft: link, text: text, common: common) { saved in
                save(saved)
                editing = nil
            } cancel: {
                editing = nil
            }
        }
    }

    private func save(_ link: CommandBarLink) {
        var next = links
        if let index = next.firstIndex(where: { $0.id == link.id }) {
            next[index] = link
        } else {
            next.append(link)
        }
        linksData = CommandBarLinks.encode(next) ?? Data()
    }

    private func remove(_ link: CommandBarLink) {
        linksData = CommandBarLinks.encode(links.filter { $0.id != link.id }) ?? Data()
    }
}

/// Combines the four Remove-only Command Bar customization lists into one
/// pushed editor: row shortcuts, renamed rows, pinned rows and hidden rows.
private struct CommandBarChangedRowsEditor: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = CommandBarService.shared
    @AppStorage(DefaultsKey.commandBarRowShortcuts) private var rowShortcutsRaw = ""
    @AppStorage(DefaultsKey.commandBarAliases) private var aliasesRaw = ""
    @AppStorage(DefaultsKey.commandBarPins) private var pinsRaw = ""
    @AppStorage(DefaultsKey.commandBarHidden) private var hiddenRaw = ""

    private struct RowEntry {
        let key: String
        let title: String
        let detail: String
    }

    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }

    private func title(forKey key: String) -> String {
        service.entryTitle(forStableKey: key) ?? key
    }

    private var boundRows: [RowEntry] {
        CommandBarRowShortcuts.decode(rowShortcutsRaw)
            .map { RowEntry(key: $0.key, title: title(forKey: $0.key), detail: $0.value.displayString) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private var namedRows: [RowEntry] {
        CommandBarPreferences.decodeAliases(aliasesRaw)
            .map { RowEntry(key: $0.key, title: title(forKey: $0.key), detail: $0.value) }
            .sorted { $0.detail.localizedStandardCompare($1.detail) == .orderedAscending }
    }

    private var pinnedRows: [RowEntry] {
        CommandBarPreferences.listedPins(
            CommandBarPreferences.decodePins(pinsRaw),
            present: service.presentStableKeys)
            .map { RowEntry(key: $0, title: title(forKey: $0), detail: "") }
    }

    private var hiddenRows: [RowEntry] {
        CommandBarPreferences.decodeHidden(hiddenRaw)
            .sorted()
            .map { RowEntry(key: $0, title: title(forKey: $0), detail: "") }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.large) {
            group(title: text.rowShortcutsTitle, empty: text.rowShortcutsEmpty, rows: boundRows,
                  refusedKeys: service.refusedRowShortcutKeys, remove: removeRowShortcut)
            Divider()
            group(title: text.namedTitle, empty: text.namedEmpty, rows: namedRows, remove: removeAlias)
            Divider()
            group(title: text.pinnedTitle, empty: text.pinnedEmpty, rows: pinnedRows, remove: removePin)
            Divider()
            group(title: text.hiddenTitle, empty: text.hiddenEmpty, rows: hiddenRows, remove: unhide)
        }
    }

    private func group(title: String, empty: String, rows: [RowEntry],
                       refusedKeys: Set<String> = [],
                       remove: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            Text(title)
                .font(DS.Font.cardTitle)
            if rows.isEmpty {
                Text(empty)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(rows, id: \.key) { entry in
                HStack(spacing: DS.Space.rowTitleGap) {
                    if !entry.detail.isEmpty {
                        Text(entry.detail)
                            .font(DS.Font.body.weight(.medium))
                    }
                    Text(entry.title)
                        .font(DS.Font.body)
                        .foregroundStyle(entry.detail.isEmpty ? Color.primary : Color.secondary)
                        .lineLimit(1)
                    Spacer()
                    if refusedKeys.contains(entry.key) {
                        Text(l10n.s.shortcutUnavailable)
                            .font(DS.Font.caption)
                            .foregroundStyle(.orange)
                    }
                    Button(text.removeButton) { remove(entry.key) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
    }

    private func removeRowShortcut(_ key: String) {
        var next = CommandBarRowShortcuts.decode(rowShortcutsRaw)
        next.removeValue(forKey: key)
        rowShortcutsRaw = CommandBarRowShortcuts.encode(next) ?? ""
        CommandBarService.shared.syncWithPreferences()
    }

    private func removeAlias(_ key: String) {
        var aliases = CommandBarPreferences.decodeAliases(aliasesRaw)
        aliases.removeValue(forKey: key)
        aliasesRaw = CommandBarPreferences.encodeAliases(aliases) ?? ""
    }

    private func removePin(_ key: String) {
        pinsRaw = CommandBarPreferences.encodePins(
            CommandBarPreferences.decodePins(pinsRaw).filter { $0 != key })
    }

    private func unhide(_ key: String) {
        var keys = CommandBarPreferences.decodeHidden(hiddenRaw)
        keys.remove(key)
        hiddenRaw = CommandBarPreferences.encodeHidden(keys)
        CommandBarService.shared.syncWithPreferences()
    }
}
