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
        let sync = { CommandBarService.shared.syncWithPreferences() }
        let sourceEnabled: (CommandBarSource) -> Bool = { source in
            CommandBarPreferences.isEnabled(
                source,
                disabledRaw: defaults.string(forKey: DefaultsKey.commandBarDisabledSources) ?? "")
        }

        let sourceSettings: [Setting] = CommandBarSource.allCases
            .filter { !$0.isAlwaysOn }
            .map { source in
                let title = commandBarSourceTitle(source, c: c, cb: cb)
                let get = { sourceEnabled(source) }
                let set: (Bool) -> Void = { isOn in
                    var disabled = CommandBarPreferences.disabledSources(
                        from: defaults.string(forKey: DefaultsKey.commandBarDisabledSources) ?? "")
                    if isOn { disabled.remove(source) } else { disabled.insert(source) }
                    defaults.set(CommandBarPreferences.storageValue(for: disabled),
                                 forKey: DefaultsKey.commandBarDisabledSources)
                }
                // Files are looked for only in folders the person names.
                let control: Control = source == .files
                    ? .togglePage(get: get, set: set, canOpen: get, settings: [
                        Setting("commandBar.files", cb.filesTitle, .custom { CommandBarFolderList() },
                                section: cb.filesTitle,
                                keywords: [cb.filesAddFolder, cb.filesCaption]),
                        Setting("commandBar.fileIgnores", cb.hiddenTitle, .custom { CommandBarIgnoreList() },
                                section: cb.hiddenTitle,
                                keywords: [cb.filesIgnorePlaceholder, cb.filesIgnoreCaption]),
                    ])
                    : .toggle(get: get, set: set)
                return Setting("commandBar.source.\(source.rawValue)", title, control, changed: sync)
            }
        let emojiSettings: [Setting] = [
            Setting("commandBar.emojiSkinTone", cb.emojiSkinToneLabel,
                    .choice(DefaultsKey.commandBarEmojiSkinTone,
                            CommandBarEmoji.SkinTone.allCases.map { Choice($0.rawValue, $0.swatch) })),
            Setting("commandBar.emojiTileSize", cb.emojiTileSizeLabel,
                    .choice(DefaultsKey.commandBarEmojiTileSize, [
                        Choice(CommandBarEmojiTileSize.small.rawValue, cb.emojiTileSizeSmall),
                        Choice(CommandBarEmojiTileSize.medium.rawValue, cb.emojiTileSizeMedium),
                        Choice(CommandBarEmojiTileSize.large.rawValue, cb.emojiTileSizeLarge),
                    ])),
            Setting("commandBar.emojiShortcut", s.shelfHotkeyLabel,
                    .custom { CommandBarEmojiShortcutControl() },
                    keywords: [cb.emojiShortcutToggle, cb.emojiShortcutCaption]),
        ]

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
                Setting("commandBar.shortcut", s.shelfHotkeyLabel,
                        .toggle(DefaultsKey.commandBarShortcutEnabled), beside: .shortcut(.commandBar),
                        tier: .core,
                        warning: AppFeature.commandBar.isOn
                            && defaults.bool(forKey: DefaultsKey.commandBarShortcutEnabled)
                            && CommandBarService.shared.shortcutRegistrationFailed ? s.shortcutUnavailable : nil,
                        keywords: [cb.shortcutToggle],
                        changed: sync),
                Setting("commandBar.secureInput", s.secureInputTitle,
                        .custom { CommandBarSecureInputNotice() },
                        visible: SecureInputMonitor.shared.holder != .off),
                Setting("commandBar.openingStyle", cb.openingStyleTitle,
                        .choice(DefaultsKey.commandBarOpeningStyle, [
                            Choice(CommandBarOpeningStyle.island.rawValue, cb.openingStyleIsland),
                            Choice(CommandBarOpeningStyle.popup.rawValue, cb.openingStylePopup),
                        ]),
                        tier: .core, keywords: [cb.openingStyleCaption]),
                Setting("commandBar.compactMode", cb.compactModeToggle,
                        .toggle(DefaultsKey.commandBarCompactMode),
                        tier: .core, help: cb.compactModeCaption),
                Setting("commandBar.oneLineRows", ls.oneLineRows,
                        .toggle(DefaultsKey.commandBarMinimalLook),
                        tier: .core,
                        keywords: [cb.minimalLookToggle, cb.minimalLookCaption]),
                Setting("commandBar.sources", cb.sourcesTitle,
                        .page(sourceSettings), tier: .core,
                        keywords: [cb.sourcesCaption]),

                Setting("commandBar.appShortcuts", cb.appCenterTitle,
                        .editor { CommandBarAppShortcutsView(embedded: true) },
                        section: ls.results,
                        keywords: [cb.appAliasLabel, cb.appShortcutLabel, cb.appShortcutsFilter]),
                Setting("commandBar.savedPlaces", ls.savedPlaces,
                        .editor { CommandBarSavedPlacesEditor() },
                        section: ls.results,
                        keywords: [cb.linksTitle, cb.linkAddButton, cb.linkKindLink,
                                   cb.linkKindPlace, cb.linkKindScript]),
                Setting("commandBar.changedRows", ls.changedRows,
                        .editor { CommandBarChangedRowsEditor() },
                        section: ls.results,
                        keywords: [cb.rowShortcutsTitle, cb.namedTitle, cb.pinnedTitle, cb.hiddenTitle]),
                Setting("commandBar.emoji", cb.sourceEmoji,
                        .page(emojiSettings),
                        section: ls.results,
                        visible: sourceEnabled(.emoji)),

                Setting("commandBar.transition", ls.openingMotion,
                        .editor { CommandBarTransitionEditor(embedded: true) },
                        section: c.t.more,
                        keywords: ["invoke transition", "animation", "spring", "droplet", "copy config"]),
                Setting("commandBar.asciiLayout", cb.asciiLayoutToggle,
                        .toggle(DefaultsKey.commandBarASCIILayoutEnabled),
                        section: c.t.more, help: cb.asciiLayoutCaption),
                Setting("commandBar.forgetRanking", cb.forgetAllButton,
                        .button(s.actionClear) { CommandBarService.shared.forgetLearnedRanking() },
                        section: c.t.more),
                Setting("commandBar.recenter", cb.resetPositionButton,
                        .button(s.shortcutReset) { CommandBarService.shared.resetPanelPosition() },
                        section: c.t.more,
                        visible: AppFeature.commandBar.isOn && CommandBarService.shared.hasCustomPosition),
                Setting("commandBar.open", cb.openButton,
                        .button(c.t.open) { CommandBarService.shared.show() },
                        section: c.t.more),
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
    @Environment(\.isEnabled) private var isEnabled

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
        VStack(alignment: .leading, spacing: 0) {
            ShortcutPreferenceRow(role: .commandBarEmoji, isEnabled: isEnabled, drawsKeyCaps: true, isOn: binding) {
                CommandBarService.shared.acknowledgeEmojiShortcutSwitchOff()
                CommandBarService.shared.syncWithPreferences()
            }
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
            if emojiShortcutEnabled, service.emojiShortcutRegistrationFailed {
                warning(l10n.s.shortcutUnavailable)
            }
            if service.emojiShortcutSwitchedOff {
                warning(String(format: l10n.s.shortcutConflictFormat, "macOS"))
            }
        }
    }

    private func warning(_ line: String) -> some View {
        Text(line).font(DS.Settings.caption).foregroundStyle(DS.Settings.warn).padding(.bottom, 6)
    }
}

/// Lines of one group: a name, a quieter detail, and what can be done to it.
private struct CommandBarLines<Item: Identifiable, Actions: View>: View {
    let items: [Item]
    let empty: String
    let name: (Item) -> String
    var detail: (Item) -> String = { _ in "" }
    var warning: (Item) -> String? = { _ in nil }
    @ViewBuilder let actions: (Item) -> Actions

    var body: some View {
        VStack(spacing: 0) {
            if items.isEmpty {
                Text(empty)
                    .font(DS.Settings.control)
                    .foregroundStyle(DS.Settings.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: DS.Settings.controlHeight, alignment: .leading)
            }
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Rectangle().fill(DS.Settings.rule).frame(height: 1) }
                HStack(spacing: DS.Space.medium) {
                    Text(name(item)).font(DS.Settings.control).foregroundStyle(DS.Settings.ink)
                        .lineLimit(1).truncationMode(.middle).layoutPriority(1)
                    Text(detail(item)).font(DS.Settings.readout).foregroundStyle(DS.Settings.ink2)
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    if let warning = warning(item) {
                        Text(warning).font(DS.Settings.caption).foregroundStyle(DS.Settings.warn)
                    }
                    actions(item)
                }
                .frame(minHeight: DS.Settings.controlHeight)
            }
        }
    }
}

private struct CommandBarRemoveButton: View {
    let name: String
    let action: () -> Void
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let title = FeatureStrings.commandBar(l10n.language).removeButton
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Settings.ink2)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel("\(title) \(name)")
    }
}

private struct CommandBarNamed: Identifiable {
    let id: String
}

/// The folders whose files the Command Bar finds.
private struct CommandBarFolderList: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.commandBarFileScopes) private var fileScopesRaw = ""

    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }
    private var fileScopes: [String] { CommandBarFileSearchSupport.decodeList(fileScopesRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CommandBarLines(items: fileScopes.map(CommandBarNamed.init), empty: text.filesEmpty, name: \.id) { scope in
                CommandBarRemoveButton(name: scope.id) { removeFileScope(scope.id) }
            }
            Rectangle().fill(DS.Settings.rule).frame(height: 1)
            Button(text.filesAddFolder) { addFileScope() }
                .buttonStyle(SettingsQuietStyle())
                .frame(minHeight: DS.Settings.controlHeight)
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
}

/// File names and endings the Command Bar never shows.
private struct CommandBarIgnoreList: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.commandBarFileIgnores) private var fileIgnoresRaw = ""
    @State private var ignoreDraft = ""

    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }
    private var fileIgnores: [String] { CommandBarFileSearchSupport.decodeList(fileIgnoresRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !fileIgnores.isEmpty {
                CommandBarLines(items: fileIgnores.map(CommandBarNamed.init), empty: "", name: \.id) { pattern in
                    CommandBarRemoveButton(name: pattern.id) { removeFileIgnore(pattern.id) }
                }
                Rectangle().fill(DS.Settings.rule).frame(height: 1)
            }
            HStack(spacing: DS.Space.medium) {
                TextField(text.filesIgnorePlaceholder, text: $ignoreDraft, prompt: Text(text.filesIgnorePlaceholder))
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .font(DS.Settings.control)
                    .onSubmit { addFileIgnore() }
                Button(text.filesIgnoreAdd) { addFileIgnore() }
                    .buttonStyle(SettingsQuietStyle())
                    .disabled(ignoreDraft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .frame(minHeight: DS.Settings.controlHeight)
            .help(text.filesIgnoreCaption)
        }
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
        VStack(alignment: .leading, spacing: 14) {
            CommandBarLines(items: links, empty: text.linksEmpty, name: \.name, detail: \.destination) { link in
                Button(editLabel) { editing = link }.buttonStyle(SettingsQuietStyle())
                CommandBarRemoveButton(name: link.name) { remove(link) }
            }
            .padding(.horizontal, DS.Settings.rowInset)
            .modifier(GroupSurface())
            Button(text.linkAddButton) { editing = CommandBarLink() }
                .buttonStyle(SettingsQuietStyle())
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

    private struct RowEntry: Identifiable {
        var id: String { key }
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
        VStack(alignment: .leading, spacing: 14) {
            group(title: text.rowShortcutsTitle, empty: text.rowShortcutsEmpty, rows: boundRows,
                  refusedKeys: service.refusedRowShortcutKeys, remove: removeRowShortcut)
            group(title: text.namedTitle, empty: text.namedEmpty, rows: namedRows, remove: removeAlias)
            group(title: text.pinnedTitle, empty: text.pinnedEmpty, rows: pinnedRows, remove: removePin)
            group(title: text.hiddenTitle, empty: text.hiddenEmpty, rows: hiddenRows, remove: unhide)
        }
    }

    private func group(title: String, empty: String, rows: [RowEntry],
                       refusedKeys: Set<String> = [],
                       remove: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(DS.Settings.captionEmphasis)
                .foregroundStyle(DS.Settings.ink2)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            CommandBarLines(items: rows, empty: empty, name: \.title, detail: \.detail,
                            warning: { refusedKeys.contains($0.key) ? l10n.s.shortcutUnavailable : nil }) { entry in
                CommandBarRemoveButton(name: entry.title) { remove(entry.key) }
            }
            .padding(.horizontal, DS.Settings.rowInset)
            .modifier(GroupSurface())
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
