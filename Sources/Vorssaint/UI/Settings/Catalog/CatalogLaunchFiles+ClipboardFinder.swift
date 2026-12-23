// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

extension Catalog {
    // MARK: - Clipboard

    static func clipboard(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let clip = FeatureStrings.clipboard(c.language)
        let retention = FeatureStrings.clipboardRetention(c.language)
        let ignored = FeatureStrings.clipboardIgnoredApps(c.language)
        let ls = FeatureStrings.launchSettings(c.language)
        let words = SettingsOptionStrings(c.language)
        let appearance = FeatureStrings.appearance(c.language).label
        let syncHotkey = { ClipboardHistoryService.shared.syncHotkey() }
        let syncAutoClear = { ClipboardAutoClearService.shared.syncWithPreferences() }
        let clearDelay = {
            Defaults.sanitizedClipboardAutoClearDelay(defaults.integer(forKey: DefaultsKey.clipboardAutoClearDelay))
        }

        return Tool(
            "clipboard", .files, c.title(.clipboardHistory), c.line(.clipboardHistory),
            features: [.clipboardHistory, .pastePlain], main: .clipboardHistory,
            keywords: [clip.title, clip.enable, clip.limit, retention.title,
                       clip.skipSensitive, clip.autoClearEnable, s.pastePlainName],
            readout: {
                guard AppFeature.clipboardHistory.isOn else { return nil }
                let count = ClipboardHistoryService.shared.entries.count
                return count > 0 ? String(format: ls.itemsCountFormat, count) : nil
            },
            settings: [
                Setting("clipboard.shortcut", s.shelfHotkeyLabel,
                        .toggle(DefaultsKey.clipboardHistoryShortcutEnabled), beside: .shortcut(.clipboard),
                        tier: .core,
                        warning: AppFeature.clipboardHistory.isOn
                            && ClipboardHistoryService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        keywords: [clip.shortcut],
                        changed: syncHotkey),
                Setting("clipboard.pastePlain", s.pastePlainName,
                        .feature(.pastePlain), beside: .shortcut(.pastePlain),
                        tier: .core,
                        warning: AppFeature.pastePlain.isOn && PastePlainService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        keywords: [s.pastePlainCaption], worksWhileOff: true,
                        changed: { if AppFeature.pastePlain.isOn { PastePlainService.shared.syncWithPreferences() } }),
                Setting("clipboard.includeImagesFiles", clip.includeImagesFiles,
                        .toggle(DefaultsKey.clipboardHistoryIncludeImagesFiles),
                        tier: .core),
                Setting("clipboard.limit", words.keepUpTo,
                        .custom { ClipboardKeepControl(.limit) },
                        tier: .core,
                        keywords: [clip.limit, clip.limitUnlimited], visible: AppFeature.clipboardHistory.isAvailable),
                Setting("clipboard.retention", retention.title,
                        .custom { ClipboardKeepControl(.retention) },
                        tier: .core,
                        keywords: [retention.forever, retention.caption],
                        visible: AppFeature.clipboardHistory.isAvailable),

                Setting("clipboard.showInPanel", clip.showInPanel,
                        .toggle(DefaultsKey.panelUtilityClipboard),
                        section: appearance, worksWhileOff: true),
                Setting("clipboard.sourceAppIcons", clip.showSourceAppIconsInList,
                        .toggle(DefaultsKey.clipboardHistoryShowSourceAppIcons),
                        section: appearance),
                Setting("clipboard.menuBarPreview", clip.menuBarPreview,
                        .toggle(DefaultsKey.clipboardHistoryMenuBarPreview),
                        section: appearance, keywords: [s.menuBarSection]),
                Setting("clipboard.menuBarPreviewLength", clip.menuBarPreviewLength,
                        .slider(Double(Defaults.allowedClipboardMenuBarPreviewLengthRange.lowerBound)
                                    ... Double(Defaults.allowedClipboardMenuBarPreviewLengthRange.upperBound),
                                step: 1,
                                format: { "\(Int($0.rounded())) \(clip.menuBarPreviewLengthSuffix)" },
                                get: {
                                    Double(Defaults.sanitizedClipboardMenuBarPreviewLength(
                                        defaults.integer(forKey: DefaultsKey.clipboardHistoryMenuBarPreviewLength)))
                                },
                                set: {
                                    defaults.set(
                                        Defaults.sanitizedClipboardMenuBarPreviewLength(Int($0.rounded())),
                                        forKey: DefaultsKey.clipboardHistoryMenuBarPreviewLength)
                                }),
                        section: appearance,
                        visible: defaults.bool(forKey: DefaultsKey.clipboardHistoryMenuBarPreview)),

                Setting("clipboard.privacy", FeatureStrings.notchEditor(c.language).privacy, .page([
                    Setting("clipboard.skipSensitive", clip.skipSensitive,
                            .toggle(DefaultsKey.clipboardHistoryFilterSensitiveText),
                            help: clip.skipSensitiveCaption),
                    Setting("clipboard.ignoredApps", ignored.listTitle,
                            .apps(DefaultsKey.clipboardHistoryIgnoredApps),
                            help: ignored.caption,
                            changed: { ClipboardIgnoredApps.shared.reload() }),
                    // One question out of two keys: whether, and how long after.
                    // A saved wait outside the usual ones is offered as it is.
                    Setting("clipboard.autoClearDelay", ls.afterCopy,
                            .choice(options: {
                                let saved = clearDelay()
                                let waits = Set([5, 10, 20, 30, 60, 120, 300, 600, 1_800, 3_600] + [saved]).sorted()
                                return [Choice("never", s.batteryNever)] + waits.map { wait in
                                    Choice("\(wait)", Duration.seconds(wait).formatted(.units(
                                        allowed: [.hours, .minutes, .seconds], width: .wide
                                    ).locale(Locale(identifier: c.language.rawValue))))
                                }
                            }, get: {
                                AppFeature.clipboardHistory.isOn
                                    && defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnDelay)
                                    ? "\(clearDelay())" : "never"
                            }, set: { picked in
                                // The running poll reads a new wait on its next
                                // tick; only the switch has to be told.
                                if let wait = Int(picked) {
                                    defaults.set(wait, forKey: DefaultsKey.clipboardAutoClearDelay)
                                }
                                let on = picked != "never"
                                guard on != defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnDelay) else { return }
                                defaults.set(on, forKey: DefaultsKey.clipboardAutoClearOnDelay)
                                syncAutoClear()
                            }),
                            section: ls.emptying, help: clip.autoClearCaption,
                            keywords: [clip.autoClearEnable]),
                    Setting("clipboard.steppingAway", ls.steppingAway,
                            .custom { ClipboardSteppingAwayControl() },
                            section: ls.emptying,
                            keywords: [clip.autoClearOnSleep, clip.autoClearOnDisplaySleep,
                                       clip.autoClearOnScreenLock]),
                ])),
                Setting("clipboard.open", ls.savedItems,
                        .custom { ClipboardSavedItemsControl() },
                        keywords: [clip.clearRecent, clip.clearRecentKeywords, clip.pinned, clip.recent],
                        worksWhileOff: true, visible: AppFeature.clipboardHistory.isAvailable),
            ])
    }

    // MARK: - Finder

    static func finder(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let clip = FeatureStrings.clipboard(c.language)
        let rename = FeatureStrings.finderRename(c.language)
        let newFile = FeatureStrings.finderNewFile(c.language)
        let dmg = FeatureStrings.diskImageInstaller(c.language)
        let ls = FeatureStrings.launchSettings(c.language)
        let cutPasteActive = {
            AppFeature.finderCutPaste.isAvailable && defaults.bool(forKey: DefaultsKey.finderCutPasteEnabled)
        }
        let pasteImageActive = {
            AppFeature.finderCutPaste.isAvailable && defaults.bool(forKey: DefaultsKey.finderPasteImageAsFile)
        }

        return Tool(
            "finder", .files, newFile.page, ls.finderLine,
            features: [.finderCutPaste, .finderRename, .finderNewFile, .diskImageInstaller],
            keywords: [rename.pageTitle, s.cutPasteName, rename.hubTitle, newFile.title,
                       clip.pasteImageAsFile, dmg.title, "dmg"],
            pages: [.cutPaste],
            settings: [
                Setting("finder.cutPaste", s.cutPasteEnable,
                        .toggle(get: cutPasteActive, set: { on in
                            defaults.set(on, forKey: DefaultsKey.finderCutPasteEnabled)
                            let needed = on || defaults.bool(forKey: DefaultsKey.finderPasteImageAsFile)
                            FeatureRuntime.shared.setAvailable(
                                [.finderCutPaste], needed, enablingFirstInstalls: false)
                        }),
                        tier: .core,
                        keywords: [s.cutPasteName, s.cutPasteStep1, s.cutPasteStep2],
                        links: [AppFeature.finderCutPaste.settingsDestination],
                        changed: { FinderCutPaste.shared.syncWithPreferences() }),
                Setting("finder.rename", rename.enableLabel, .feature(.finderRename),
                        tier: .core, keywords: [rename.hubTitle, rename.pageTitle]),
                Setting("finder.newFile", newFile.title, .feature(.finderNewFile),
                        tier: .core, keywords: [newFile.enable, newFile.description]),
                Setting("finder.pasteImageAsFile", clip.pasteImageAsFile,
                        .toggle(get: pasteImageActive, set: { on in
                            defaults.set(on, forKey: DefaultsKey.finderPasteImageAsFile)
                            let needed = on || defaults.bool(forKey: DefaultsKey.finderCutPasteEnabled)
                            FeatureRuntime.shared.setAvailable(
                                [.finderCutPaste], needed, enablingFirstInstalls: false)
                        }),
                        tier: .core,
                        keywords: [clip.pasteImageAsFileCaption, clip.title],
                        changed: { FinderCutPaste.shared.syncWithPreferences() }),
                Setting("finder.diskImageInstaller", dmg.title, .feature(.diskImageInstaller),
                        tier: .core, keywords: [dmg.hubDescription, "dmg"]),
                Setting("finder.newFileExtension", newFile.extensionWarning,
                        .custom { FinderNewFileExtensionBanner() },
                        tier: .core,
                        visible: AppFeature.finderNewFile.isOn && FinderNewFileExtensionState.isMissing),

                Setting("finder.cutPasteShowHUD", s.cutPasteShowHUD,
                        .toggle(DefaultsKey.finderCutPasteShowHUD),
                        section: s.cutPasteName,
                        visible: cutPasteActive(),
                        changed: { FinderCutPaste.shared.syncWithPreferences() }),

                Setting("finder.renameShortcut", rename.shortcutLabel, .shortcut(.finderRename),
                        section: rename.hubTitle,
                        feature: .finderRename,
                        changed: { FinderRenameService.shared.syncWithPreferences() }),

                Setting("finder.newFileItems", newFile.customTitle,
                        .editor { FinderNewFileSettings() },
                        section: newFile.title,
                        keywords: [newFile.addItem, newFile.restoreToolbar, newFile.templateLabel],
                        feature: .finderNewFile),

                Setting("finder.dmgUserApplications", dmg.useUserApplications,
                        .toggle(DefaultsKey.diskImageInstallerUseUserApplications),
                        section: dmg.title,
                        feature: .diskImageInstaller),
                Setting("finder.dmgTrashDownload", dmg.trashDownloadOption,
                        .toggle(DefaultsKey.diskImageInstallerTrashesDownload),
                        section: dmg.title,
                        feature: .diskImageInstaller),
                Setting("finder.dmgRevealApp", dmg.revealAppOption,
                        .toggle(DefaultsKey.diskImageInstallerRevealsApp),
                        section: dmg.title,
                        feature: .diskImageInstaller),
            ])
    }
}

// MARK: - Clipboard custom controls

private struct PendingClipboardTrim: Identifiable {
    let id = UUID()
    let value: Int
    let dropped: Int
}

/// How much, or how long, the history keeps. Asks before writing a value that
/// would remove saved copies right away.
private struct ClipboardKeepControl: View {
    enum Kind { case limit, retention }

    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.clipboardHistoryLimit) private var storedLimit = 50
    @AppStorage(DefaultsKey.clipboardHistoryRetentionDays) private var storedRetention = 0
    @State private var pending: PendingClipboardTrim?
    private let kind: Kind

    init(_ kind: Kind) { self.kind = kind }

    private var ls: LaunchSettingsStrings { FeatureStrings.launchSettings(l10n.language) }
    private var limit: Int { Defaults.sanitizedClipboardHistoryLimit(storedLimit) }
    private var days: Int { Defaults.sanitizedClipboardHistoryRetentionDays(storedRetention) }

    private var title: String {
        kind == .limit ? SettingsOptionStrings(l10n.language).keepUpTo
            : FeatureStrings.clipboardRetention(l10n.language).title
    }

    private var options: [Choice] {
        switch kind {
        case .limit:
            let unlimited = FeatureStrings.clipboard(l10n.language).limitUnlimited
            return Defaults.allowedClipboardHistoryLimits.map {
                Choice("\($0)", $0 == 0 ? unlimited : String(format: ls.itemsCountFormat, $0))
            }
        case .retention:
            let text = FeatureStrings.clipboardRetention(l10n.language)
            return Defaults.allowedClipboardHistoryRetentionDays.map { Choice("\($0)", text.label(days: $0)) }
        }
    }

    var body: some View {
        SettingLine(title: title) {
            SettingsChoice(title: title, options: options, chosen: "\(kind == .limit ? limit : days)",
                           custom: "", isMenu: true) { if let value = Int($0) { pick(value) } }
        }
        .alert(String(format: ls.trimTitleFormat, pending?.dropped ?? 0),
               isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { trim in
            Button(l10n.s.uninstallerCancel, role: .cancel) {}
            Button(l10n.s.actionRemove, role: .destructive) { save(trim.value) }
        } message: { _ in
            Text(ls.trimMessage)
        }
    }

    private func pick(_ value: Int) {
        guard value != (kind == .limit ? limit : days) else { return }
        let history = ClipboardHistoryService.shared
        let retained = ClipboardHistoryEditing.retainedEntries(
            history.entries,
            recentLimit: kind == .limit ? value : limit,
            retentionDays: kind == .limit ? days : value,
            ageExemptIDs: Set([history.editingEntryID].compactMap { $0 }))
        let dropped = max(0, history.entries.count - retained.count)
        if dropped > 0 { pending = PendingClipboardTrim(value: value, dropped: dropped) } else { save(value) }
    }

    private func save(_ value: Int) {
        if kind == .limit { storedLimit = value } else { storedRetention = value }
        ClipboardHistoryService.shared.trimToLimit()
    }
}

/// What empties the clipboard while nobody is at the Mac.
private struct ClipboardSteppingAwayControl: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.clipboardAutoClearOnSleep) private var onSleep = false
    @AppStorage(DefaultsKey.clipboardAutoClearOnDisplaySleep) private var onDisplaySleep = false
    @AppStorage(DefaultsKey.clipboardAutoClearOnScreenLock) private var onLock = false

    var body: some View {
        let ls = FeatureStrings.launchSettings(l10n.language)
        let words = SettingsOptionStrings(l10n.language)
        let moments = [("lock", ls.lockOnly, $onLock), ("display", words.displaySleeps, $onDisplaySleep),
                       ("mac", words.macSleeps, $onSleep)]
        SettingLine(title: ls.steppingAway) {
            SettingsChecks(title: ls.steppingAway, options: moments.map { Choice($0.0, $0.1) },
                           chosen: Set(moments.filter { $0.2.wrappedValue }.map(\.0)),
                           none: l10n.s.batteryNever) { id, isOn in
                moments.first { $0.0 == id }?.2.wrappedValue = isOn
                ClipboardAutoClearService.shared.syncWithPreferences()
            }
        }
    }
}

/// How many copies are saved, with the two things to do with them.
private struct ClipboardSavedItemsControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var history = ClipboardHistoryService.shared
    @State private var clearingIDs: [UUID: Date]?

    var body: some View {
        let text = FeatureStrings.clipboard(l10n.language)
        let ls = FeatureStrings.launchSettings(l10n.language)
        SettingLine(title: ls.savedItems) {
            HStack(spacing: DS.Space.small) {
                Text(String(format: ls.itemsCountFormat, history.entries.count))
                    .font(DS.Settings.readout.monospacedDigit())
                    .foregroundStyle(DS.Settings.ink2)
                    .padding(.trailing, DS.Space.xSmall)
                Button(l10n.s.actionClear) { clearingIDs = history.recentEntriesSnapshot }
                    .buttonStyle(SettingsQuietStyle())
                    .disabled(!history.entries.contains { !$0.isPinned })
                    .help(text.clearRecent)
                    .accessibilityLabel(text.clearRecent)
                    .modifier(ClipboardClearRecentConfirmation(entryIDs: $clearingIDs))
                Button(FeatureStrings.settingsCatalog(l10n.language).open) { history.showHistoryWindow() }
                    .buttonStyle(SettingsQuietStyle())
                    .disabled(history.entries.isEmpty)
            }
        }
    }
}

// MARK: - Finder New File extension check

/// Caches the off-main-thread PlugInKit check so the row stays hidden until
/// the Finder extension is actually missing.
enum FinderNewFileExtensionState {
    private(set) static var isMissing = false
    private static var refreshID = UUID()

    static func refresh(completion: @escaping () -> Void) {
        let id = UUID()
        refreshID = id
        DispatchQueue.global(qos: .userInitiated).async {
            let enabled = FinderNewFileService.extensionEnabled
            DispatchQueue.main.async {
                guard refreshID == id else { return }
                let missing = !enabled
                guard missing != isMissing else { return }
                isMissing = missing
                completion()
            }
        }
    }
}

/// Shown only when the Finder New File extension is disabled in System Settings.
private struct FinderNewFileExtensionBanner: View {
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        HStack(spacing: DS.Space.small) {
            Text(FeatureStrings.finderNewFile(l10n.language).extensionWarning)
                .font(DS.Settings.caption)
                .foregroundStyle(DS.Settings.warn)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(FeatureStrings.hub(l10n.language).openSystemSettings) {
                FinderNewFileService.openExtensionSettings()
            }
            .buttonStyle(SettingsQuietStyle())
        }
        .padding(.vertical, DS.Space.xSmall)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            FinderNewFileExtensionState.refresh { SettingsModel.current?.touch() }
        }
    }
}
