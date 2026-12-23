// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// App switcher, Dock Preview, Dock clicks, Window layout, Maximize windows, Quit
/// on close, Quit protection, Quit apps.
extension Catalog {
    static func windows(_ c: CatalogContext) -> [Tool] {
        [switcher(c), dockPreview(c), dockClick(c), windowLayout(c),
         windowMaximizer(c), autoQuit(c), quitProtection(c), quitApps(c)]
    }

    // MARK: - App switcher

    private static func switcher(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let sync = { AppSwitcher.shared.syncWithPreferences() }
        let pages = FeatureStrings.settingsPages(c.language)
        let allWindows = FeatureStrings.switcherShortcuts(c.language)
        let rules = FeatureStrings.switcherAppRules(c.language)
        let previews = FeatureStrings.windowPreviewExclusions(c.language)
        let takesOver = { defaults.bool(forKey: DefaultsKey.switcherTakeOverSystemShortcuts) }
        let minimized = { defaults.string(forKey: DefaultsKey.switcherMinimizedPlacement) }

        return Tool(
            "switcher", .windows, s.switcherSection, c.line(.switcher),
            features: [.switcher],
            keywords: [s.tabSwitcher, "alt tab", "command tab"],
            readout: { GlobalShortcutRole.switcher.savedShortcut.displayString },
            settings: [
                Setting("switcher.layout", FeatureStrings.notchEditor(c.language).layout,
                        .tiles(options: { [
                            Choice("windows", pages.switcherLayoutWindows) { SwitcherArt(kind: .windows) },
                            Choice("icons", pages.switcherLayoutIcons) { SwitcherArt(kind: .icons) },
                            Choice("simple", pages.switcherLayoutSimple) { SwitcherArt(kind: .list) },
                        ] }, get: {
                            // Simple wins when both keys are set, as in the switcher.
                            if defaults.bool(forKey: DefaultsKey.switcherSimpleMode) { return "simple" }
                            return defaults.bool(forKey: DefaultsKey.switcherIconRowMode) ? "icons" : "windows"
                        }, set: { layout in
                            defaults.set(layout == "simple", forKey: DefaultsKey.switcherSimpleMode)
                            if layout != "simple" {
                                defaults.set(layout == "icons", forKey: DefaultsKey.switcherIconRowMode)
                            }
                        }),
                        tier: .core, links: [FeatureSettingsDestination(.switcher, sectionAnchor: .switcher)],
                        changed: sync),
                Setting("switcher.shortcut", s.shelfHotkeyLabel, .shortcut(.switcher), tier: .core,
                        keywords: [s.switcherShortcutHintApps], changed: sync),
                Setting("switcher.delay", s.switcherAppearanceDelay,
                        .slider(Double(SwitcherSupport.appearanceDelayMillisecondsRange.lowerBound)
                                    ... Double(SwitcherSupport.appearanceDelayMillisecondsRange.upperBound),
                                step: 25,
                                format: { "\(Int($0)) ms" },
                                get: { Double(SwitcherSupport.sanitizedAppearanceDelay(
                                    milliseconds: defaults.integer(forKey: DefaultsKey.switcherAppearanceDelay))) },
                                set: { defaults.set(SwitcherSupport.sanitizedAppearanceDelay(milliseconds: Int($0.rounded())),
                                                    forKey: DefaultsKey.switcherAppearanceDelay) }),
                        tier: .core, keywords: [s.switcherAppearanceDelayCaption]),
                Setting("switcher.takeOver", s.switcherTakeOverSystemShortcuts,
                        .toggle(DefaultsKey.switcherTakeOverSystemShortcuts), tier: .core, changed: sync),
                Setting("switcher.currentSpace", s.switcherCurrentSpaceOnly,
                        .toggle(DefaultsKey.switcherCurrentSpaceOnly), tier: .core),
                // Secure input hides every key from the switcher's tap; without
                // a word here macOS's own switcher looks like ours stopped.
                Setting("switcher.secureInput", s.secureInputTitle, .custom { SwitcherSecureInputNotice() },
                        tier: .core, visible: takesOver() && Permissions.shared.accessibility
                            && SecureInputMonitor.shared.holder != .off && !AppSwitcher.shared.coversSecureInput),

                Setting("switcher.windowShortcut", s.switcherShortcutHintWindows, .shortcut(.switcherWindow),
                        section: s.shortcutsPageTitle, changed: sync),
                Setting("switcher.allWindows", allWindows.allWindows,
                        .toggle(DefaultsKey.switcherAllWindowsShortcutEnabled),
                        section: s.shortcutsPageTitle, help: allWindows.allWindowsCaption, changed: sync),
                Setting("switcher.allWindowsShortcut", allWindows.allWindows, .shortcut(.switcherAllWindows),
                        section: s.shortcutsPageTitle,
                        visible: defaults.bool(forKey: DefaultsKey.switcherAllWindowsShortcutEnabled),
                        changed: sync),
                Setting("switcher.hints", s.switcherShowShortcutHints,
                        .toggle(DefaultsKey.switcherShowShortcutHints), section: s.shortcutsPageTitle,
                        visible: defaults.bool(forKey: DefaultsKey.switcherSimpleMode)
                            || defaults.bool(forKey: DefaultsKey.switcherIconRowMode)),

                Setting("switcher.mergeTabs", s.switcherMergeTabs, .toggle(DefaultsKey.switcherMergeTabs),
                        section: s.switcherShortcutHintWindows, help: s.switcherMergeTabsCaption),
                Setting("switcher.fullscreen", s.switcherShowFullscreenWindows,
                        .toggle(DefaultsKey.switcherShowFullscreenWindows),
                        section: s.switcherShortcutHintWindows, changed: sync),
                Setting("switcher.minimized", s.switcherMinimizedPlacementLabel,
                        .choice(DefaultsKey.switcherMinimizedPlacement, [
                            Choice(WindowSwitchMinimizedPlacement.normal.rawValue, s.switcherMinimizedPlacementNormal),
                            Choice(WindowSwitchMinimizedPlacement.end.rawValue, s.switcherMinimizedPlacementEnd),
                            Choice(WindowSwitchMinimizedPlacement.hidden.rawValue, s.switcherMinimizedPlacementHidden),
                        ]), section: s.switcherShortcutHintWindows, changed: sync),
                Setting("switcher.hiddenApps", s.switcherTreatHiddenAppsLikeMinimized,
                        .toggle(DefaultsKey.switcherTreatHiddenAppsLikeMinimized),
                        section: s.switcherShortcutHintWindows,
                        visible: minimized() != WindowSwitchMinimizedPlacement.normal.rawValue, changed: sync),
                // Taking over ⌘Tab keeps every running app reachable, so the
                // saved choice waits and the row shows what happens instead.
                Setting("switcher.windowless", s.switcherWindowlessApps,
                        .choice(options: { [
                            Choice(SwitcherWindowlessApps.off.rawValue, s.switcherWindowlessAppsOff),
                            Choice(SwitcherWindowlessApps.finder.rawValue, s.switcherWindowlessAppsFinder),
                            Choice(SwitcherWindowlessApps.all.rawValue, s.switcherWindowlessAppsAll),
                        ] }, get: {
                            SwitcherWindowlessApps.mode(
                                storedValue: defaults.string(forKey: DefaultsKey.switcherWindowlessApps)
                                    ?? SwitcherWindowlessApps.fallback.rawValue,
                                takeOverSystemShortcuts: takesOver()).rawValue
                        }, set: { defaults.set($0, forKey: DefaultsKey.switcherWindowlessApps) }),
                        section: s.switcherShortcutHintWindows, enabled: !takesOver()),

                Setting("switcher.screen", s.switcherScreenPlacementLabel,
                        .choice(DefaultsKey.switcherScreenPlacement, [
                            Choice(SwitcherScreenPlacement.pointer.rawValue, s.switcherScreenPlacementPointer),
                            Choice(SwitcherScreenPlacement.menuBar.rawValue, s.switcherScreenPlacementMenuBar),
                            Choice(SwitcherScreenPlacement.activeWindow.rawValue, s.switcherScreenPlacementActiveWindow),
                        ]), section: FeatureStrings.brightness(c.language).pageTitle),
                Setting("switcher.currentDisplay", s.switcherCurrentDisplayOnly,
                        .toggle(DefaultsKey.switcherCurrentDisplayOnly),
                        section: FeatureStrings.brightness(c.language).pageTitle,
                        help: s.switcherCurrentDisplayOnlyCaption),
                // One step below the range stands for Auto, saved as 0.
                Setting("switcher.columns", s.switcherMaxColumns,
                        .slider(Double(SwitcherSupport.maxColumnsRange.lowerBound - 1)
                                    ... Double(SwitcherSupport.maxColumnsRange.upperBound),
                                step: 1,
                                format: { Int($0) < SwitcherSupport.maxColumnsRange.lowerBound
                                    ? s.switcherMaxColumnsAuto : "\(Int($0))" },
                                get: { Double(SwitcherSupport.sanitizedMaxColumns(
                                    defaults.integer(forKey: DefaultsKey.switcherMaxColumns))
                                    ?? SwitcherSupport.maxColumnsRange.lowerBound - 1) },
                                set: { defaults.set(SwitcherSupport.sanitizedMaxColumns(Int($0.rounded())) ?? 0,
                                                    forKey: DefaultsKey.switcherMaxColumns) }),
                        section: FeatureStrings.brightness(c.language).pageTitle),

                Setting("switcher.instant", s.switcherInstantSelection,
                        .toggle(DefaultsKey.switcherInstantSelection), section: s.keepAwakeOptions,
                        help: s.switcherInstantSelectionCaption),
                Setting("switcher.ignoreHover", s.switcherIgnoreHoverSelection,
                        .toggle(DefaultsKey.switcherIgnoreHoverSelection), section: s.keepAwakeOptions),
                Setting("switcher.pinSearch", s.switcherSearchPin,
                        .toggle(DefaultsKey.switcherSearchPinEnabled), section: s.keepAwakeOptions,
                        help: s.switcherSearchPinCaption),
                // Rules can be prepared while the switcher is off, as before.
                Setting("switcher.rules", rules.listTitle,
                        .apps(AppListSpec(
                            get: { Array(savedRules.keys) },
                            set: { apps in
                                saveRules(savedRules.filter { apps.contains($0.key) }.merging(
                                    apps.filter { savedRules[$0] == nil }.map { ($0, .showWithoutWindows) },
                                    uniquingKeysWith: { kept, _ in kept }))
                            },
                            reachesEveryApp: true,
                            options: [
                                Choice(SwitcherAppRule.showWithoutWindows.rawValue, rules.showWithoutWindows),
                                Choice(SwitcherAppRule.windowsOnly.rawValue, rules.windowsOnly),
                                Choice(SwitcherAppRule.hidden.rawValue, rules.hidden),
                            ],
                            option: { savedRules[$0]?.rawValue },
                            setOption: { app, rule in
                                var updated = savedRules
                                updated[app] = SwitcherAppRule(rawValue: rule)
                                saveRules(updated)
                            })),
                        section: s.keepAwakeOptions, note: rules.caption, worksWhileOff: true),

                Setting("switcher.previewSize", s.previewSizeLabel,
                        .choice(DefaultsKey.switcherPreviewSize, previewSizes(s)),
                        section: previews.sectionTitle, changed: sync),
                Setting("switcher.minimalPreviews", s.minimalWindowPreviews,
                        .toggle(DefaultsKey.minimalWindowPreviews), section: previews.sectionTitle,
                        help: s.minimalWindowPreviewsCaption),
                Setting("switcher.excluded", previews.listTitle,
                        .apps(DefaultsKey.switcherPreviewExcludedApps, reachesEveryApp: true, acceptsExecutables: true),
                        section: previews.sectionTitle, help: previews.caption),
            ])
    }

    /// Shared with Dock Preview, which has its own key.
    static func previewSizes(_ s: Strings) -> [Choice] {
        [Choice("small", s.previewSizeSmall), Choice("normal", s.previewSizeNormal),
         Choice("large", s.previewSizeLarge), Choice("xlarge", s.previewSizeXLarge)]
    }

    private static var savedRules: [String: SwitcherAppRule] {
        SwitcherAppRule.rules(storedValue: UserDefaults.standard.dictionary(forKey: DefaultsKey.switcherAppRules))
    }

    private static func saveRules(_ rules: [String: SwitcherAppRule]) {
        UserDefaults.standard.set(SwitcherAppRule.storedValue(rules), forKey: DefaultsKey.switcherAppRules)
    }
}

/// The three switcher layouts, in the tile's own ink.
private struct SwitcherArt: View {
    enum Kind { case windows, icons, list }
    let kind: Kind

    var body: some View {
        switch kind {
        case .windows:
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { index in
                    VStack(spacing: 5.5) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous).frame(width: 32, height: 24)
                        Circle().frame(width: 7, height: 7)
                    }
                    .opacity(index == 1 ? 1 : 0.45)
                }
            }
        case .icons:
            HStack(spacing: 7) {
                ForEach(0..<4, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .frame(width: 24, height: 24)
                        .opacity(index == 1 ? 1 : 0.45)
                }
            }
        case .list:
            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous).frame(width: 9, height: 9)
                        Capsule().frame(width: [52, 66, 42][index], height: 5)
                    }
                    .opacity(index == 1 ? 1 : 0.45)
                }
            }
        }
    }
}

/// Shows only while secure input blocks the switcher and its stand-in
/// shortcuts could not register either.
private struct SwitcherSecureInputNotice: View {
    @ObservedObject private var secureInput = SecureInputMonitor.shared
    @State private var covered = AppSwitcher.shared.coversSecureInput

    var body: some View {
        Group {
            if secureInput.holder != .off, !covered { SecureInputRow(blocking: .switcher) }
        }
        .observesSecureInput()
        .onReceive(AppSwitcher.shared.$coversSecureInput) { covered = $0 }
    }
}
