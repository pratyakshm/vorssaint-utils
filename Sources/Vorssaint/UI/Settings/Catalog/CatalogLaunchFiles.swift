// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Command Bar, Quick panel, Quick toggles, Radial menu, Scratchpad, then
/// Clipboard, Finder, Shelf, Clean URL.
extension Catalog {
    static func launchFiles(_ c: CatalogContext) -> [Tool] {
        [
            commandBar(c),
            quickLauncher(c),
            quickToggles(c),
            radialMenu(c),
            scratchpad(c),
            clipboard(c),
            finder(c),
            shelf(c),
            urlCleaner(c),
        ]
    }

    // MARK: - Quick panel

    private static func quickLauncher(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let sync = { QuickLauncherService.shared.syncWithPreferences() }

        return Tool(
            "quickLauncher", .launch, c.title(.quickLauncher), c.line(.quickLauncher),
            features: [.quickLauncher],
            keywords: [s.launcherName, s.launcherOpenNow],
            readout: {
                defaults.bool(forKey: DefaultsKey.quickLauncherShortcutEnabled)
                    ? GlobalShortcutRole.quickLauncher.savedShortcut.displayString
                    : nil
            },
            settings: [
                Setting("quickLauncher.open", s.launcherOpenNow,
                        .button(c.t.open) { QuickLauncherService.shared.show() },
                        tier: .core),
                Setting("quickLauncher.shortcutEnabled", s.quickToolShortcutToggle,
                        .toggle(DefaultsKey.quickLauncherShortcutEnabled),
                        tier: .core, changed: sync),
                Setting("quickLauncher.shortcut", s.shelfHotkeyLabel, .shortcut(.quickLauncher),
                        tier: .core,
                        warning: AppFeature.quickLauncher.isOn && QuickLauncherService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        visible: defaults.bool(forKey: DefaultsKey.quickLauncherShortcutEnabled),
                        changed: sync),
            ])
    }

    // MARK: - Quick toggles

    private static func quickToggles(_ c: CatalogContext) -> Tool {
        let qt = FeatureStrings.quickToggles(c.language)
        let disks = FeatureStrings.diskExclusions(c.language)

        return Tool(
            "quickToggles", .launch, c.title(.quickToggles), c.line(.quickToggles),
            features: [.quickToggles],
            keywords: [qt.pageTitle, qt.ejectTitle, qt.darkModeToDark, qt.emptyTrashTitle,
                       qt.hiddenFilesShow, qt.desktopIconsHide, qt.lockScreenTitle,
                       qt.displayOffTitle, qt.screenSaverTitle],
            settings: [
                Setting("quickToggles.diskExclusions", disks.listTitle,
                        .custom { DiskExclusionsList() },
                        tier: .core,
                        keywords: [disks.caption, qt.ejectTitle]),
            ])
    }

    // MARK: - Radial menu

    private static func radialMenu(_ c: CatalogContext) -> Tool {
        let defaults = UserDefaults.standard
        let rm = FeatureStrings.radialMenu(c.language)

        return Tool(
            "radialMenu", .launch, c.title(.radialMenu), c.line(.radialMenu),
            features: [.radialMenu],
            opens: .page,
            keywords: [rm.pageTitle, rm.addButton, rm.kindApp, rm.kindMedia,
                       rm.kindSubmenu, rm.mouseTriggerRequirement, rm.profilesHeader],
            settings: [
                Setting("radialMenu.position", rm.positionLabel,
                        .choice(options: { [
                            Choice("pointer", rm.positionPointer),
                            Choice("center", rm.positionCenter),
                        ] }, get: {
                            defaults.bool(forKey: DefaultsKey.radialMenuAtPointer) ? "pointer" : "center"
                        }, set: {
                            defaults.set($0 == "pointer", forKey: DefaultsKey.radialMenuAtPointer)
                        })),
                Setting("radialMenu.activationMode", rm.activationModeLabel,
                        .choice(DefaultsKey.radialMenuActivationMode, [
                            Choice(RadialMenuActivationMode.pressOrHold.rawValue, rm.activationModePressOrHold),
                            Choice(RadialMenuActivationMode.press.rawValue, rm.activationModePress),
                            Choice(RadialMenuActivationMode.hold.rawValue, rm.activationModeHold),
                        ])),
                Setting("radialMenu.editor", rm.profilesHeader,
                        .custom { RadialMenuSettings(embedded: true) },
                        section: rm.profilesHeader,
                        keywords: [rm.actionsHeader, rm.addButton, rm.profileShortcutLabel,
                                   rm.profileMouseTriggerLabel, rm.trackpadTapLabel, rm.tryButton,
                                   rm.showListButton]),
            ])
    }

    // MARK: - Scratchpad

    private static func scratchpad(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let sp = FeatureStrings.scratchpad(c.language)
        let appearance = FeatureStrings.appearance(c.language).label
        let sync = { ScratchpadService.shared.syncWithPreferences() }

        return Tool(
            "scratchpad", .launch, c.title(.scratchpad), c.line(.scratchpad),
            features: [.scratchpad],
            keywords: [sp.pageTitle, sp.openButton, sp.retentionTitle, sp.closeOnClickOutside],
            readout: {
                defaults.bool(forKey: DefaultsKey.scratchpadShortcutEnabled)
                    ? GlobalShortcutRole.scratchpad.savedShortcut.displayString
                    : nil
            },
            settings: [
                Setting("scratchpad.open", sp.openButton,
                        .button(c.t.open) { ScratchpadService.shared.show() },
                        tier: .core),
                Setting("scratchpad.retention", sp.retentionTitle,
                        .choice(DefaultsKey.scratchpadRetention, [
                            Choice(ScratchpadRetention.never.rawValue, sp.retentionNever),
                            Choice(ScratchpadRetention.day.rawValue, sp.retentionDay),
                            Choice(ScratchpadRetention.week.rawValue, sp.retentionWeek),
                            Choice(ScratchpadRetention.month.rawValue, sp.retentionMonth),
                        ]),
                        tier: .core),
                Setting("scratchpad.closeOnClickOutside", sp.closeOnClickOutside,
                        .toggle(DefaultsKey.scratchpadCloseOnClickOutside),
                        tier: .core,
                        changed: { ScratchpadService.shared.outsideClickPreferenceDidChange() }),
                Setting("scratchpad.shortcutEnabled", s.quickToolShortcutToggle,
                        .toggle(DefaultsKey.scratchpadShortcutEnabled),
                        tier: .core, changed: sync),
                Setting("scratchpad.shortcut", s.shelfHotkeyLabel, .shortcut(.scratchpad),
                        tier: .core,
                        warning: AppFeature.scratchpad.isOn && ScratchpadService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        visible: defaults.bool(forKey: DefaultsKey.scratchpadShortcutEnabled),
                        changed: sync),

                Setting("scratchpad.textSize", sp.textSize,
                        .slider(ScratchpadSupport.textSizeRange, step: 1,
                                format: { "\(Int($0.rounded())) pt" },
                                get: {
                                    ScratchpadSupport.sanitizedTextSize(
                                        defaults.double(forKey: DefaultsKey.scratchpadTextSize))
                                },
                                set: {
                                    defaults.set(ScratchpadSupport.sanitizedTextSize($0),
                                                 forKey: DefaultsKey.scratchpadTextSize)
                                }),
                        section: appearance),
                Setting("scratchpad.backgroundOpacity", sp.backgroundOpacity,
                        .slider(ScratchpadSupport.backgroundOpacityRange, step: 0.05,
                                format: { "\(Int(($0 * 100).rounded()))%" },
                                get: {
                                    ScratchpadSupport.sanitizedBackgroundOpacity(
                                        defaults.double(forKey: DefaultsKey.scratchpadBackgroundOpacity))
                                },
                                set: {
                                    defaults.set(ScratchpadSupport.sanitizedBackgroundOpacity($0),
                                                 forKey: DefaultsKey.scratchpadBackgroundOpacity)
                                }),
                        section: appearance,
                        keywords: [sp.backgroundTranslucent, sp.backgroundOpaque]),
            ])
    }

    // MARK: - Shelf

    private static func shelf(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let notch = FeatureStrings.notch(c.language)
        let notchEditor = FeatureStrings.notchEditor(c.language)
        let syncDrag = { ShelfService.shared.syncDragMonitor() }
        let syncHotkey = { ShelfService.shared.syncHotkey() }
        let islandActive = {
            defaults.bool(forKey: DefaultsKey.notchEnabled) && NotchSupport.isEnabled()
        }

        return Tool(
            "shelf", .files, c.title(.shelf), c.line(.shelf),
            features: [.shelf],
            keywords: [s.shelfName, s.shelfEnable, s.shelfShakeToggle, s.shelfShiftToggle,
                       s.shelfDropZoneToggle, s.shelfEdgeToggle, s.shelfClearOnClose,
                       s.shelfShortcutFinderSelection, s.shelfExclusionsTitle],
            readout: {
                defaults.bool(forKey: DefaultsKey.shelfShortcutEnabled)
                    ? GlobalShortcutRole.shelf.savedShortcut.displayString
                    : nil
            },
            settings: [
                Setting("shelf.destination", notchEditor.destinations,
                        .choice(options: { [
                            Choice("island", notch.title),
                            Choice("window", notchEditor.separate),
                        ] }, get: {
                            defaults.bool(forKey: DefaultsKey.notchShelf) ? "island" : "window"
                        }, set: {
                            defaults.set($0 == "island", forKey: DefaultsKey.notchShelf)
                        }),
                        tier: .core,
                        visible: NotchSupport.showsFiles(),
                        changed: { ShelfService.shared.syncWithPreferences() }),
                Setting("shelf.shake", s.shelfShakeToggle,
                        .toggle(DefaultsKey.shelfShakeToOpen),
                        tier: .core, changed: syncDrag),
                Setting("shelf.dropZone", s.shelfDropZoneToggle,
                        .toggle(DefaultsKey.shelfDropZoneEnabled),
                        tier: .core, changed: syncDrag),
                Setting("shelf.shortcut", s.shelfHotkeyLabel, .shortcut(.shelf),
                        tier: .core,
                        warning: AppFeature.shelf.isOn && ShelfService.shared.hotkeyRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        enabled: defaults.bool(forKey: DefaultsKey.shelfShortcutEnabled),
                        changed: syncHotkey),
                Setting("shelf.open", s.shelfOpenNow,
                        .button(c.t.open) { ShelfService.shared.summon() },
                        tier: .core),

                Setting("shelf.shortcutEnabled", s.shelfShortcutToggle,
                        .toggle(DefaultsKey.shelfShortcutEnabled),
                        section: notchEditor.opening, changed: syncHotkey),
                Setting("shelf.shortcutFinderSelection", s.shelfShortcutFinderSelection,
                        .toggle(DefaultsKey.shelfShortcutAddsFinderSelection),
                        section: notchEditor.opening,
                        note: defaults.bool(forKey: DefaultsKey.shelfShortcutAddsFinderSelection)
                            ? s.cutPasteAutomationNote : nil,
                        visible: defaults.bool(forKey: DefaultsKey.shelfShortcutEnabled)),
                Setting("shelf.shift", s.shelfShiftToggle,
                        .toggle(DefaultsKey.shelfShiftToOpen),
                        section: notchEditor.opening, changed: syncDrag),
                Setting("shelf.dockPlacement", s.shelfDockPlacement,
                        .choice(DefaultsKey.shelfDockPlacement, [
                            Choice(ShelfDockPlacement.menuBar.rawValue, s.shelfDockMenuBar),
                            Choice(ShelfDockPlacement.topCenter.rawValue, s.shelfDockTopCenter),
                        ]),
                        section: notchEditor.opening,
                        note: islandActive() ? s.shelfDockIslandNote : nil,
                        visible: defaults.bool(forKey: DefaultsKey.shelfDropZoneEnabled),
                        enabled: !islandActive(),
                        changed: { ShelfService.shared.syncDockedShelf() }),
                Setting("shelf.edgeDrag", s.shelfEdgeToggle,
                        .toggle(DefaultsKey.shelfEdgeDragEnabled),
                        section: notchEditor.opening, changed: syncDrag),

                Setting("shelf.closeAfterDrop", s.shelfCloseAfterDrop,
                        .toggle(DefaultsKey.shelfCloseAfterDrop),
                        section: s.shelfBehaviorTitle),
                Setting("shelf.removeAfterDrop", s.shelfRemoveAfterDrop,
                        .toggle(DefaultsKey.shelfRemoveAfterDrop),
                        section: s.shelfBehaviorTitle),
                Setting("shelf.clearOnClose", s.shelfClearOnClose,
                        .toggle(DefaultsKey.shelfClearOnClose),
                        section: s.shelfBehaviorTitle),

                Setting("shelf.exclusions", s.shelfExclusionsTitle,
                        .apps(DefaultsKey.shelfAutomaticExclusions),
                        section: s.shelfExclusionsTitle,
                        note: s.shelfExclusionsCaption,
                        changed: { ShelfService.shared.syncWithPreferences() }),
            ])
    }

    // MARK: - Clean URL

    private static func urlCleaner(_ c: CatalogContext) -> Tool {
        let s = c.s

        return Tool(
            "urlCleaner", .files, c.title(.urlCleaner), c.line(.urlCleaner),
            features: [.urlCleaner],
            keywords: [s.urlCleanerName, s.urlCleanerEnable, s.urlCleanerRulesTitle,
                       s.urlCleanerRulesAddSite, "utm", "tracking"],
            settings: [
                Setting("urlCleaner.rules", s.urlCleanerRulesTitle,
                        .editor { URLCleanerSettings(embeddedRulesOnly: true) },
                        tier: .core,
                        keywords: [s.urlCleanerRulesAddSite, s.urlCleanerRulesAllSites, "utm"]),
                Setting("urlCleaner.lastRemoved", s.urlCleanerActiveNow,
                        .value {
                            String(format: s.urlCleanerRemovedFormat,
                                   URLCleanerService.shared.lastRemoved.joined(separator: ", "))
                        },
                        tier: .core,
                        visible: AppFeature.urlCleaner.isOn && !URLCleanerService.shared.lastRemoved.isEmpty),
            ])
    }
}
