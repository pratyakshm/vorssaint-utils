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
        let syncHotkey = { ClipboardHistoryService.shared.syncHotkey() }
        let syncAutoClear = { ClipboardAutoClearService.shared.syncWithPreferences() }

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
                Setting("clipboard.shortcut", s.shelfHotkeyLabel, .shortcut(.clipboard),
                        tier: .core,
                        warning: AppFeature.clipboardHistory.isOn
                            && ClipboardHistoryService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        keywords: [clip.shortcut],
                        enabled: defaults.bool(forKey: DefaultsKey.clipboardHistoryShortcutEnabled),
                        changed: syncHotkey),
                Setting("clipboard.includeImagesFiles", clip.includeImagesFiles,
                        .toggle(DefaultsKey.clipboardHistoryIncludeImagesFiles),
                        tier: .core),
                Setting("clipboard.skipSensitive", clip.skipSensitive,
                        .toggle(DefaultsKey.clipboardHistoryFilterSensitiveText),
                        tier: .core),
                Setting("clipboard.pastePlain", s.pastePlainName, .feature(.pastePlain),
                        tier: .core, keywords: [s.pastePlainCaption], worksWhileOff: true),
                Setting("clipboard.pastePlainShortcut", s.shelfHotkeyLabel, .shortcut(.pastePlain),
                        tier: .core,
                        warning: AppFeature.pastePlain.isOn && PastePlainService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        keywords: [s.pastePlainName],
                        feature: .pastePlain, worksWhileOff: true,
                        changed: { PastePlainService.shared.syncWithPreferences() }),

                Setting("clipboard.ignoredApps", ignored.listTitle,
                        .apps(DefaultsKey.clipboardHistoryIgnoredApps),
                        section: ls.whatIsSaved, note: ignored.caption,
                        changed: { ClipboardIgnoredApps.shared.reload() }),
                Setting("clipboard.limit", clip.limit,
                        .custom { ClipboardLimitControl() },
                        section: ls.whatIsSaved,
                        keywords: [clip.limitUnlimited], visible: AppFeature.clipboardHistory.isAvailable),
                Setting("clipboard.retention", retention.title,
                        .custom { ClipboardRetentionControl() },
                        section: ls.whatIsSaved,
                        keywords: [retention.forever, retention.caption],
                        visible: AppFeature.clipboardHistory.isAvailable),

                Setting("clipboard.open", ls.savedItems,
                        .button(c.t.open, value: {
                            guard AppFeature.clipboardHistory.isAvailable else { return nil }
                            let count = ClipboardHistoryService.shared.entries.count
                            return count > 0 ? String(format: ls.itemsCountFormat, count) : nil
                        }) { ClipboardHistoryService.shared.showHistoryWindow() },
                        section: ls.savedItems,
                        worksWhileOff: true, visible: AppFeature.clipboardHistory.isAvailable,
                        enabled: AppFeature.clipboardHistory.isAvailable
                            && !ClipboardHistoryService.shared.entries.isEmpty),
                Setting("clipboard.clearRecent", clip.clearRecent,
                        .custom { ClipboardClearRecentControl() },
                        section: ls.savedItems,
                        keywords: [clip.clearRecentKeywords, clip.pinned, clip.recent],
                        worksWhileOff: true, visible: AppFeature.clipboardHistory.isAvailable),
                Setting("clipboard.sourceAppIcons", clip.showSourceAppIconsInList,
                        .toggle(DefaultsKey.clipboardHistoryShowSourceAppIcons),
                        section: ls.savedItems),
                Setting("clipboard.showInPanel", clip.showInPanel,
                        .toggle(DefaultsKey.panelUtilityClipboard),
                        section: ls.savedItems, worksWhileOff: true),
                Setting("clipboard.shortcutEnabled", s.quickToolShortcutToggle,
                        .toggle(DefaultsKey.clipboardHistoryShortcutEnabled),
                        section: ls.savedItems,
                        keywords: [clip.shortcut],
                        changed: syncHotkey),

                Setting("clipboard.menuBarPreview", clip.menuBarPreview,
                        .toggle(DefaultsKey.clipboardHistoryMenuBarPreview),
                        section: s.menuBarSection),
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
                        section: s.menuBarSection,
                        visible: defaults.bool(forKey: DefaultsKey.clipboardHistoryMenuBarPreview)),

                Setting("clipboard.autoClearDelayEnabled", ls.afterCopy,
                        .toggle(get: {
                            AppFeature.clipboardHistory.isOn
                                && defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnDelay)
                        }, set: { defaults.set($0, forKey: DefaultsKey.clipboardAutoClearOnDelay) }),
                        section: ls.emptying,
                        keywords: [clip.autoClearEnable],
                        changed: syncAutoClear),
                // Delay does not call syncWithPreferences: the running poll
                // reads the new value on its next tick without resetting wait.
                Setting("clipboard.autoClearDelay", "\(ls.afterCopy) (\(clip.autoClearSecondsSuffix))",
                        .text(prompt: "\(Defaults.defaultClipboardAutoClearDelay)",
                              get: {
                                  "\(Defaults.sanitizedClipboardAutoClearDelay(defaults.integer(forKey: DefaultsKey.clipboardAutoClearDelay)))"
                              },
                              set: { raw in
                                  let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                                  guard let value = Int(trimmed) else { return }
                                  defaults.set(Defaults.sanitizedClipboardAutoClearDelay(value),
                                               forKey: DefaultsKey.clipboardAutoClearDelay)
                              }),
                        section: ls.emptying,
                        visible: AppFeature.clipboardHistory.isOn
                            && defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnDelay)),
                Setting("clipboard.steppingAway", ls.steppingAway,
                        .choice(options: { [
                            Choice("off", s.switcherWindowlessAppsOff),
                            Choice("lock", ls.lockOnly),
                            Choice("all", ls.lockOrSleep),
                        ] }, get: {
                            guard AppFeature.clipboardHistory.isOn else { return "off" }
                            let sleep = defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnSleep)
                            let displaySleep = defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnDisplaySleep)
                            let lock = defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnScreenLock)
                            switch (sleep, displaySleep, lock) {
                            case (false, false, false): return "off"
                            case (false, false, true): return "lock"
                            case (true, true, true): return "all"
                            default: return nil
                            }
                        }, set: { choice in
                            defaults.set(choice == "all", forKey: DefaultsKey.clipboardAutoClearOnSleep)
                            defaults.set(choice == "all", forKey: DefaultsKey.clipboardAutoClearOnDisplaySleep)
                            defaults.set(choice == "lock" || choice == "all",
                                         forKey: DefaultsKey.clipboardAutoClearOnScreenLock)
                        }),
                        section: ls.emptying,
                        keywords: [clip.autoClearOnSleep, clip.autoClearOnDisplaySleep,
                                   clip.autoClearOnScreenLock],
                        changed: syncAutoClear),
                Setting("clipboard.clearOnSleep", clip.autoClearOnSleep,
                        .toggle(get: {
                            AppFeature.clipboardHistory.isOn
                                && defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnSleep)
                        }, set: { defaults.set($0, forKey: DefaultsKey.clipboardAutoClearOnSleep) }),
                        section: ls.emptying, changed: syncAutoClear),
                Setting("clipboard.clearOnDisplaySleep", clip.autoClearOnDisplaySleep,
                        .toggle(get: {
                            AppFeature.clipboardHistory.isOn
                                && defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnDisplaySleep)
                        }, set: { defaults.set($0, forKey: DefaultsKey.clipboardAutoClearOnDisplaySleep) }),
                        section: ls.emptying, changed: syncAutoClear),
                Setting("clipboard.clearOnLock", clip.autoClearOnScreenLock,
                        .toggle(get: {
                            AppFeature.clipboardHistory.isOn
                                && defaults.bool(forKey: DefaultsKey.clipboardAutoClearOnScreenLock)
                        }, set: { defaults.set($0, forKey: DefaultsKey.clipboardAutoClearOnScreenLock) }),
                        section: ls.emptying, changed: syncAutoClear),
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
                        .editor { FinderNewFileSettings(embeddedListOnly: true) },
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

/// Limit picker that confirms before writing when a smaller limit would trim
/// saved history entries right away.
private struct ClipboardLimitControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var history = ClipboardHistoryService.shared
    @AppStorage(DefaultsKey.clipboardHistoryLimit) private var storedLimit = 50
    @AppStorage(DefaultsKey.clipboardHistoryRetentionDays) private var storedRetention = 0
    @State private var pending: PendingClipboardTrim?

    private var text: ClipboardFeatureStrings { FeatureStrings.clipboard(l10n.language) }
    private var ls: LaunchSettingsStrings { FeatureStrings.launchSettings(l10n.language) }

    private var selection: Binding<Int> {
        Binding(
            get: { Defaults.sanitizedClipboardHistoryLimit(storedLimit) },
            set: { next in
                let sanitized = Defaults.sanitizedClipboardHistoryLimit(next)
                guard sanitized != Defaults.sanitizedClipboardHistoryLimit(storedLimit) else { return }
                let retention = Defaults.sanitizedClipboardHistoryRetentionDays(storedRetention)
                let retained = ClipboardHistoryEditing.retainedEntries(
                    history.entries,
                    recentLimit: sanitized,
                    retentionDays: retention,
                    ageExemptIDs: Set([history.editingEntryID].compactMap { $0 }))
                let dropped = max(0, history.entries.count - retained.count)
                if dropped > 0 {
                    pending = PendingClipboardTrim(value: sanitized, dropped: dropped)
                } else {
                    storedLimit = sanitized
                    ClipboardHistoryService.shared.trimToLimit()
                }
            })
    }

    var body: some View {
        HStack {
            Text(text.limit)
            Spacer()
            Picker(text.limit, selection: selection) {
                ForEach(Defaults.allowedClipboardHistoryLimits, id: \.self) { value in
                    Text(value == 0 ? text.limitUnlimited : "\(value)").tag(value)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
        .alert(String(format: ls.trimTitleFormat, pending?.dropped ?? 0),
               isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { trim in
            Button(l10n.s.uninstallerCancel, role: .cancel) {}
            Button(l10n.s.actionRemove, role: .destructive) {
                storedLimit = trim.value
                ClipboardHistoryService.shared.trimToLimit()
            }
        } message: { _ in
            Text(ls.trimMessage)
        }
    }
}

/// Retention picker that confirms before writing when a shorter retention
/// window would trim saved history entries right away.
private struct ClipboardRetentionControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var history = ClipboardHistoryService.shared
    @AppStorage(DefaultsKey.clipboardHistoryLimit) private var storedLimit = 50
    @AppStorage(DefaultsKey.clipboardHistoryRetentionDays) private var storedRetention = 0
    @State private var pending: PendingClipboardTrim?

    private var retentionText: ClipboardRetentionStrings { FeatureStrings.clipboardRetention(l10n.language) }
    private var ls: LaunchSettingsStrings { FeatureStrings.launchSettings(l10n.language) }

    private var selection: Binding<Int> {
        Binding(
            get: { Defaults.sanitizedClipboardHistoryRetentionDays(storedRetention) },
            set: { next in
                let sanitized = Defaults.sanitizedClipboardHistoryRetentionDays(next)
                guard sanitized != Defaults.sanitizedClipboardHistoryRetentionDays(storedRetention) else { return }
                let limit = Defaults.sanitizedClipboardHistoryLimit(storedLimit)
                let retained = ClipboardHistoryEditing.retainedEntries(
                    history.entries,
                    recentLimit: limit,
                    retentionDays: sanitized,
                    ageExemptIDs: Set([history.editingEntryID].compactMap { $0 }))
                let dropped = max(0, history.entries.count - retained.count)
                if dropped > 0 {
                    pending = PendingClipboardTrim(value: sanitized, dropped: dropped)
                } else {
                    storedRetention = sanitized
                    ClipboardHistoryService.shared.trimToLimit()
                }
            })
    }

    var body: some View {
        HStack {
            Text(retentionText.title)
            Spacer()
            Picker(retentionText.title, selection: selection) {
                ForEach(Defaults.allowedClipboardHistoryRetentionDays, id: \.self) { value in
                    Text(retentionText.label(days: value)).tag(value)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
        .alert(String(format: ls.trimTitleFormat, pending?.dropped ?? 0),
               isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { trim in
            Button(l10n.s.uninstallerCancel, role: .cancel) {}
            Button(l10n.s.actionRemove, role: .destructive) {
                storedRetention = trim.value
                ClipboardHistoryService.shared.trimToLimit()
            }
        } message: { _ in
            Text(ls.trimMessage)
        }
    }
}

/// Shows pinned/recent counts and confirms before clearing unpinned history.
private struct ClipboardClearRecentControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var history = ClipboardHistoryService.shared
    @State private var clearingIDs: [UUID: Date]?

    private var text: ClipboardFeatureStrings { FeatureStrings.clipboard(l10n.language) }

    var body: some View {
        HStack {
            Text("\(history.pinnedEntries.count)")
                .monospacedDigit()
            Text(text.pinned)
                .foregroundStyle(.secondary)
            Text("·")
                .foregroundStyle(.tertiary)
            Text("\(history.recentEntries.count)")
                .monospacedDigit()
            Text(text.recent)
                .foregroundStyle(.secondary)
            Spacer()
            Button(text.clearRecent) {
                clearingIDs = history.recentEntriesSnapshot
            }
            .disabled(history.recentEntries.isEmpty)
            .modifier(ClipboardClearRecentConfirmation(entryIDs: $clearingIDs))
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
            FinderNewFileExtensionState.refresh { SettingsModel.shared.touch() }
        }
    }
}
