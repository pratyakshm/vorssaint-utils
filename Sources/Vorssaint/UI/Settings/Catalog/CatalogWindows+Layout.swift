// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Dock Preview, Dock clicks, Window layout, Maximize windows, Quit on close,
/// Quit protection, Quit apps and their hosted subviews.
extension Catalog {

    // MARK: - Dock Preview

    static func dockPreview(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let sync = { DockPreviewService.shared.syncWithPreferences() }
        let pages = FeatureStrings.settingsPages(c.language)
        let qp = FeatureStrings.quitProtection(c.language)
        let previews = FeatureStrings.windowPreviewExclusions(c.language)
        let isGlass = {
            HUDBackdrop.drawsLiquidGlass(
                enabled: defaults.bool(forKey: DefaultsKey.liquidGlassEnabled),
                reduceTransparency: NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
        }

        return Tool(
            "dockPreview", .windows, c.title(.dockPreview), c.line(.dockPreview),
            features: [.dockPreview],
            keywords: [pages.dockTitle, s.dockPreviewEnable, s.previewSizeLabel, "dock", "hover"],
            settings: [
                Setting("dockPreview.previewSize", s.previewSizeLabel,
                        .choice(DefaultsKey.previewSize, previewSizes(s)), tier: .core,
                        warning: AppFeature.dockPreview.isOn
                            && DockPreviewService.shared.blockedReason == .dockUnavailable
                            ? s.dockPreviewDockUnavailable : nil,
                        links: [FeatureSettingsDestination(.dock, sectionAnchor: .dock)]),
                Setting("dockPreview.currentSpace", s.switcherCurrentSpaceOnly,
                        .toggle(DefaultsKey.dockPreviewCurrentSpaceOnly), tier: .core,
                        help: s.dockPreviewCurrentSpaceOnlyCaption, changed: sync),
                Setting("dockPreview.openDelay", s.dockPreviewOpenDelay,
                        .slider(Double(DockPreviewSupport.openDelayMillisecondsRange.lowerBound)
                                    ... Double(DockPreviewSupport.openDelayMillisecondsRange.upperBound),
                                step: 50,
                                format: { "\(Int($0)) ms" },
                                get: { Double(DockPreviewSupport.sanitizedOpenDelay(
                                    milliseconds: defaults.integer(forKey: DefaultsKey.dockPreviewOpenDelay))) },
                                set: { defaults.set(DockPreviewSupport.sanitizedOpenDelay(milliseconds: Int($0.rounded())),
                                                    forKey: DefaultsKey.dockPreviewOpenDelay) }),
                        tier: .core, keywords: [s.dockPreviewOpenDelayCaption]),
                Setting("dockPreview.quitOnClose", s.dockPreviewQuitAppOnClose,
                        .toggle(DefaultsKey.dockPreviewQuitAppOnClose), tier: .core,
                        note: s.dockPreviewQuitAppOnCloseCaption),

                Setting("dockPreview.backgroundOpacity", s.dockPreviewBackgroundOpacity,
                        .slider(DockPreviewSupport.backgroundOpacityRange,
                                step: 0.05,
                                format: { "\(Int((DockPreviewSupport.sanitizedBackgroundOpacity($0) * 100).rounded()))%" },
                                get: { DockPreviewSupport.sanitizedBackgroundOpacity(
                                    defaults.double(forKey: DefaultsKey.dockPreviewBackgroundOpacity)) },
                                set: { defaults.set(DockPreviewSupport.sanitizedBackgroundOpacity($0),
                                                    forKey: DefaultsKey.dockPreviewBackgroundOpacity) }),
                        section: previews.sectionTitle,
                        note: isGlass() ? s.dockPreviewBackgroundOpacityGlassCaption : nil,
                        enabled: !isGlass()),
                Setting("dockPreview.orderByCreation", s.dockPreviewOrderByCreation,
                        .toggle(DefaultsKey.dockPreviewOrderByCreation),
                        section: previews.sectionTitle, help: s.dockPreviewOrderByCreationCaption),
                Setting("dockPreview.keepDockVisible", s.dockPreviewKeepDockVisible,
                        .toggle(DefaultsKey.dockPreviewKeepDockVisible),
                        section: previews.sectionTitle, note: s.dockPreviewKeepDockVisibleCaption,
                        enabled: DockAutohideHold.isSupported
                            || defaults.bool(forKey: DefaultsKey.dockPreviewKeepDockVisible),
                        changed: sync),

                Setting("dockPreview.appScope", qp.appScope,
                        .choice(DefaultsKey.dockPreviewAppScope, [
                            Choice(DockPreviewAppFilter.Scope.all.rawValue, qp.allApps),
                            Choice(DockPreviewAppFilter.Scope.selectedOnly.rawValue, qp.selectedOnly),
                            Choice(DockPreviewAppFilter.Scope.allExceptSelected.rawValue, qp.allExceptSelected),
                        ]), section: qp.appScope, changed: sync),
                Setting("dockPreview.selectedApps", qp.exceptions,
                        .apps(AppListSpec(
                            get: { Array(DockPreviewAppFilter().bundleIDs).sorted() },
                            set: { defaults.set(DockPreviewAppFilter.sanitizedSelection($0).sorted(),
                                                forKey: DefaultsKey.dockPreviewSelectedApps) },
                            reachesEveryApp: true)),
                        section: qp.appScope, note: previews.dockAppScopeCaption,
                        visible: defaults.string(forKey: DefaultsKey.dockPreviewAppScope)
                            != DockPreviewAppFilter.Scope.all.rawValue,
                        changed: sync),
                Setting("dockPreview.excluded", previews.listTitle,
                        .apps(DefaultsKey.windowPreviewExcludedApps, reachesEveryApp: true, acceptsExecutables: true),
                        section: qp.appScope, help: previews.caption),
            ])
    }

    // MARK: - Dock clicks

    static func dockClick(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let pages = FeatureStrings.settingsPages(c.language)
        let w = FeatureStrings.windowsInput(c.language)
        let nothing = FeatureStrings.superKey(c.language).soloNothing
        let syncClick = { DockClickService.shared.syncWithPreferences() }

        return Tool(
            "dockClick", .windows, c.title(.dockClick), c.line(.dockClick),
            features: [.dockClick, .spacesOrder],
            keywords: [pages.dockTitle, s.dockClickMinimize, s.dockClickHide,
                       s.dockClickCycleWindows, s.spacesOrderName, "spaces", "mission control"],
            settings: [
                Setting("dockClick.action", w.dockClickAction,
                        .choice(options: { [
                            Choice("none", nothing),
                            Choice("minimize", w.dockClickMinimize),
                            Choice("hide", w.dockClickHide),
                        ] }, get: {
                            guard AppFeature.dockClick.isAvailable else { return "none" }
                            switch (defaults.bool(forKey: DefaultsKey.dockClickMinimize),
                                    defaults.bool(forKey: DefaultsKey.dockClickHide)) {
                            case (false, false): return "none"
                            case (true, false): return "minimize"
                            case (false, true): return "hide"
                            default: return nil
                            }
                        }, set: { value in
                            if value != "none", !AppFeature.dockClick.isAvailable {
                                FeatureRuntime.shared.setAvailable([.dockClick], true, enablingFirstInstalls: false)
                            }
                            defaults.set(value == "minimize", forKey: DefaultsKey.dockClickMinimize)
                            defaults.set(value == "hide", forKey: DefaultsKey.dockClickHide)
                        }),
                        tier: .core,
                        keywords: [s.dockClickMinimize, s.dockClickHide],
                        links: [FeatureSettingsDestination(.dock, sectionAnchor: .dockClick)],
                        changed: syncClick),
                Setting("dockClick.cycleWindows", s.dockClickCycleWindows,
                        .toggle(get: {
                            AppFeature.dockClick.isAvailable
                                && defaults.bool(forKey: DefaultsKey.dockClickCycleWindows)
                        }, set: { on in
                            if on, !AppFeature.dockClick.isAvailable {
                                FeatureRuntime.shared.setAvailable([.dockClick], true, enablingFirstInstalls: false)
                            }
                            defaults.set(on, forKey: DefaultsKey.dockClickCycleWindows)
                        }),
                        tier: .core, help: s.dockClickCycleWindowsCaption, changed: syncClick),
                Setting("dockClick.spacesOrder", s.spacesOrderName,
                        .feature(.spacesOrder), tier: .core, help: s.spacesOrderCaption),
            ])
    }

    // MARK: - Window layout

    static func windowLayout(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let wl = FeatureStrings.windowLayout(c.language)
        let w = FeatureStrings.windowsInput(c.language)
        let stageManager = WindowStageManagerStrings.localized(c.language)
        let restore = WindowEdgeSnapRestoreStrings.localized(c.language)
        let directional = WindowDirectionalStrings.localized(c.language)
        let ignoredText = FeatureStrings.windowLayoutIgnoredApps(c.language)
        let sync = { WindowLayoutService.shared.syncWithPreferences() }

        return Tool(
            "windowLayout", .windows, c.title(.windowLayout), c.line(.windowLayout),
            features: [.windowLayout],
            keywords: [wl.shortcuts, wl.edgeSnapEnable, wl.gestureEnable, wl.gapsSection,
                       "snap", "tiling", "halves", "thirds", "quarters", "sixths"],
            need: {
                guard AppFeature.windowLayout.isOn,
                      defaults.bool(forKey: DefaultsKey.windowEdgeSnapEnabled),
                      WindowEdgeSnapSupport.isSystemTilingEnabled else { return nil }
                return ToolNeed(text: wl.edgeSnapSystemConflict,
                                button: wl.edgeSnapOpenSystemSettings) {
                    NSWorkspace.shared.open(WindowEdgeSnapSupport.desktopAndDockSettingsURL)
                }
            },
            settings: [
                Setting("windowLayout.edgeSnap", wl.edgeSnapEnable,
                        .toggle(DefaultsKey.windowEdgeSnapEnabled), tier: .core, changed: sync),
                Setting("windowLayout.gesture", wl.gestureEnable,
                        .toggle(DefaultsKey.windowGestureEnabled), tier: .core, changed: sync),
                Setting("windowLayout.shortcuts", wl.shortcuts,
                        .toggle(DefaultsKey.windowLayoutShortcutsEnabled), tier: .core,
                        warning: AppFeature.windowLayout.isOn
                            && defaults.bool(forKey: DefaultsKey.windowLayoutShortcutsEnabled)
                            && !WindowLayoutService.shared.failedShortcutActions.isEmpty
                            ? s.shortcutUnavailable : nil,
                        changed: sync),
                Setting("windowLayout.layoutShortcuts", w.layoutShortcuts,
                        .editor { LayoutShortcutsPageView() }, tier: .core,
                        keywords: [wl.halves, wl.thirds, wl.corners, wl.quarterRows,
                                   wl.quarterColumns, wl.sixths, wl.other, wl.sideRepeatCycle]
                            + WindowLayoutAction.shortcutActions.map { $0.title(wl) },
                        worksWhileOff: true),
                Setting("windowLayout.windowGap", wl.windowGap,
                        .choice(int: DefaultsKey.windowLayoutWindowGap, gapChoices(wl)), tier: .core),
                // Refreshes macOS tiling state while the sheet is open so turning
                // off native tiling in System Settings wakes edge snapping up.
                Setting("windowLayout.systemTiling", wl.edgeSnapSystemConflict,
                        .custom { WindowLayoutSystemTilingHost() }, tier: .core,
                        visible: WindowEdgeSnapSupport.isSystemTilingEnabled),

                Setting("windowLayout.screenGap", wl.screenGap,
                        .choice(int: DefaultsKey.windowLayoutScreenGap, gapChoices(wl)),
                        section: wl.gapsSection),
                Setting("windowLayout.stageManager", stageManager.title,
                        .toggle(DefaultsKey.windowReserveStageManagerSpace),
                        section: wl.gapsSection, note: stageManager.caption,
                        keywords: [s.windowMaximizeName]),

                Setting("windowLayout.edgeSnapZones", w.snapZones,
                        .custom { WindowEdgeSnapZonesHost() },
                        section: wl.edgeSnapEnable,
                        visible: defaults.bool(forKey: DefaultsKey.windowEdgeSnapEnabled)),
                Setting("windowLayout.edgeSnapRestore", restore.title,
                        .toggle(DefaultsKey.windowEdgeSnapRestoreOnDrag),
                        section: wl.edgeSnapEnable, help: restore.caption,
                        visible: defaults.bool(forKey: DefaultsKey.windowEdgeSnapEnabled)),

                Setting("windowLayout.gestureModifiers", wl.gestureModifiers,
                        .custom { WindowGestureModifiersHost() },
                        section: wl.gestureSection,
                        visible: defaults.bool(forKey: DefaultsKey.windowGestureEnabled)),
                Setting("windowLayout.gestureRaise", wl.gestureRaiseWindow,
                        .toggle(DefaultsKey.windowGestureRaiseWindow),
                        section: wl.gestureSection,
                        visible: defaults.bool(forKey: DefaultsKey.windowGestureEnabled)),

                Setting("windowLayout.directional", directional.title,
                        .toggle(DefaultsKey.windowDirectionalEnabled),
                        section: wl.shortcuts, help: directional.caption, changed: sync),
                Setting("windowLayout.directionalShortcut", s.shelfHotkeyLabel,
                        .custom { WindowDirectionalTriggerHost() },
                        section: wl.shortcuts,
                        visible: defaults.bool(forKey: DefaultsKey.windowDirectionalEnabled)),

                Setting("windowLayout.ignoredApps", ignoredText.listTitle,
                        .apps(DefaultsKey.windowLayoutIgnoredApps, reachesEveryApp: true, acceptsExecutables: true),
                        section: ignoredText.sectionTitle, note: ignoredText.caption,
                        changed: {
                            WindowLayoutIgnoredApps.shared.reload()
                            WindowLayoutService.shared.syncWithPreferences()
                        }),

                Setting("windowLayout.showInPanel", wl.showInPanel,
                        .toggle(DefaultsKey.panelUtilityWindowLayout),
                        section: s.keepAwakeOptions),
            ])
    }

    private static func gapChoices(_ wl: WindowLayoutFeatureStrings) -> [Choice] {
        WindowLayoutGaps.presets.map { value in
            let title: String
            switch value {
            case 0: title = wl.gapNone
            case 8: title = "\(wl.gapTiny) (\(value) px)"
            case 16: title = "\(wl.gapSmall) (\(value) px)"
            case 32: title = "\(wl.gapMedium) (\(value) px)"
            case 64: title = "\(wl.gapLarge) (\(value) px)"
            case 128: title = "\(wl.gapExtraLarge) (\(value) px)"
            default: title = "\(value) px"
            }
            return Choice("\(value)", title)
        }
    }

    /// All 41 window layout actions with their shortcut recorders on a pushed
    /// page, common layouts first so the ones most people use sit on top.
    private static func layoutShortcutSettings(_ c: CatalogContext) -> [Setting] {
        let wl = FeatureStrings.windowLayout(c.language)
        let w = FeatureStrings.windowsInput(c.language)
        let defaults = UserDefaults.standard

        let common: [WindowLayoutAction] = [
            .leftHalf, .rightHalf, .topHalf, .bottomHalf,
            .topLeft, .topRight, .bottomLeft, .bottomRight,
            .maximize, .center, .restore, .nextDisplay, .previousDisplay,
        ]
        let thirds: [WindowLayoutAction] = [
            .leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds, .centerTwoThirds,
            .topThird, .middleThird, .bottomThird, .topTwoThirds, .bottomTwoThirds,
        ]
        let quarterColumns: [WindowLayoutAction] = [
            .leftQuarter, .leftMiddleQuarter, .rightMiddleQuarter, .rightQuarter,
        ]
        let quarterRows: [WindowLayoutAction] = [
            .topQuarter, .upperMiddleQuarter, .lowerMiddleQuarter, .bottomQuarter,
        ]
        let sixths: [WindowLayoutAction] = [
            .topLeftSixth, .topCenterSixth, .topRightSixth,
            .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth,
        ]
        let other: [WindowLayoutAction] = [
            .centerHalf, .marginMaximize, .fullScreen,
        ]

        func rows(_ actions: [WindowLayoutAction], section: String) -> [Setting] {
            actions.map { action in
                let title = action.title(wl)
                return Setting("windowLayout.action.\(action.rawValue)", title,
                               .custom { WindowLayoutShortcutRow(action: action, title: title) },
                               section: section)
            }
        }

        var result = rows(common, section: w.commonLayouts)
        result.append(
            Setting("windowLayout.sideRepeat", wl.sideRepeatCycle,
                    .toggle(DefaultsKey.windowLayoutSideRepeatCyclesThirds),
                    section: w.commonLayouts, help: wl.sideRepeatCycleCaption)
        )
        result += rows(thirds, section: wl.thirds)
        result += rows(quarterColumns, section: wl.quarterColumns)
        result += rows(quarterRows, section: wl.quarterRows)
        result += rows(sixths, section: wl.sixths)
        result += rows(other, section: wl.other)
        result.append(
            Setting("windowLayout.margin", wl.marginPerEdge,
                    .slider(WindowLayoutMargin.percentRange,
                            step: 1,
                            format: { "\(Int(WindowLayoutMargin.sanitizedPercent($0).rounded()))%" },
                            get: { WindowLayoutMargin.sanitizedPercent(
                                defaults.object(forKey: DefaultsKey.windowLayoutMarginPercent) as? Double
                                    ?? WindowLayoutMargin.defaultPercent) },
                            set: { defaults.set(WindowLayoutMargin.sanitizedPercent($0),
                                                forKey: DefaultsKey.windowLayoutMarginPercent) }),
                    section: wl.other)
        )
        return result
    }

    // MARK: - Maximize windows

    static func windowMaximizer(_ c: CatalogContext) -> Tool {
        let s = c.s
        let maxText = FeatureStrings.windowMaximizerExclusions(c.language)

        return Tool(
            "windowMaximizer", .windows, c.title(.windowMaximizer), c.line(.windowMaximizer),
            features: [.windowMaximizer],
            keywords: [s.windowMaximizeCaption, "green button", "zoom", "full screen"],
            settings: [
                Setting("windowMaximizer.excluded", maxText.listTitle,
                        .apps(DefaultsKey.windowMaximizeExcludedApps, reachesEveryApp: true),
                        tier: .core, note: maxText.caption,
                        links: [FeatureSettingsDestination(.windowLayout, sectionAnchor: .windowMaximizer)]),
            ])
    }

    // MARK: - Quit on close

    static func autoQuit(_ c: CatalogContext) -> Tool {
        let s = c.s
        let dockAppsText = FeatureStrings.autoQuitDockApps(c.language)

        return Tool(
            "autoQuit", .windows, c.title(.autoQuit), c.line(.autoQuit),
            features: [.autoQuit],
            keywords: [s.autoQuitEnable, s.autoQuitExceptionsTitle, dockAppsText.listTitle, "close", "last window"],
            settings: [
                Setting("autoQuit.exceptions", s.autoQuitExceptionsTitle,
                        .custom { AutoQuitExceptionsHost() }, tier: .core,
                        note: s.autoQuitOngoingWorkNote),
                Setting("autoQuit.dockApps", dockAppsText.listTitle,
                        .custom { AutoQuitDockAppsHost() },
                        section: dockAppsText.listTitle, note: dockAppsText.caption),
            ])
    }

    // MARK: - Quit protection

    static func quitProtection(_ c: CatalogContext) -> Tool {
        let defaults = UserDefaults.standard
        let qp = FeatureStrings.quitProtection(c.language)
        let w = FeatureStrings.windowsInput(c.language)
        let sync = { QuitProtectionService.shared.syncWithPreferences() }

        let quitOn = { defaults.bool(forKey: DefaultsKey.quitProtectionQuitEnabled) }
        let closeOn = { defaults.bool(forKey: DefaultsKey.quitProtectionCloseEnabled) }
        let bothOn = { quitOn() && closeOn() }
        let quitMode = { QuitProtectionSupport.modeFor(defaults.string(forKey: DefaultsKey.quitProtectionQuitMode)) }
        let closeMode = { QuitProtectionSupport.modeFor(defaults.string(forKey: DefaultsKey.quitProtectionCloseMode)) }
        let quitScope = { QuitProtectionSupport.scopeFor(defaults.string(forKey: DefaultsKey.quitProtectionQuitScope)) }
        let closeScope = { QuitProtectionSupport.scopeFor(defaults.string(forKey: DefaultsKey.quitProtectionCloseScope)) }

        let activeUses: (QuitProtectionMode) -> Bool = { target in
            (quitOn() && quitMode() == target) || (closeOn() && closeMode() == target)
        }
        let bothUse: (QuitProtectionMode) -> Bool = { target in
            bothOn() && quitMode() == target && closeMode() == target
        }

        let modeChoices = [
            Choice(QuitProtectionMode.hold.rawValue, qp.hold),
            Choice(QuitProtectionMode.doublePress.rawValue, qp.doublePress),
            Choice(QuitProtectionMode.extraModifier.rawValue, qp.extraModifier),
        ]
        let modifierChoices = [
            Choice(QuitProtectionExtraModifier.shift.rawValue, "⇧ \(qp.shiftKey)"),
            Choice(QuitProtectionExtraModifier.option.rawValue, "⌥ \(qp.optionKey)"),
            Choice(QuitProtectionExtraModifier.control.rawValue, "⌃ \(qp.controlKey)"),
        ]
        let scopeChoices = [
            Choice(QuitProtectionScope.all.rawValue, qp.allApps),
            Choice(QuitProtectionScope.selectedOnly.rawValue, qp.selectedOnly),
            Choice(QuitProtectionScope.allExceptSelected.rawValue, qp.allExceptSelected),
        ]

        return Tool(
            "quitProtection", .windows, c.title(.quitWindowProtection), c.line(.quitWindowProtection),
            features: [.quitWindowProtection],
            keywords: ["⌘Q", "⌘W", "command q", "command w", qp.hold, qp.doublePress, qp.extraModifier],
            settings: [
                Setting("quitProtection.which", w.quitProtectionProtect,
                        .choice(options: { [
                            Choice("quit", QuitProtectionShortcut.quit.symbol),
                            Choice("close", QuitProtectionShortcut.close.symbol),
                            Choice("both", w.quitProtectionBoth),
                        ] }, get: {
                            switch (quitOn(), closeOn()) {
                            case (true, false): return "quit"
                            case (false, true): return "close"
                            case (true, true): return "both"
                            default: return nil
                            }
                        }, set: { value in
                            defaults.set(value == "quit" || value == "both",
                                         forKey: DefaultsKey.quitProtectionQuitEnabled)
                            defaults.set(value == "close" || value == "both",
                                         forKey: DefaultsKey.quitProtectionCloseEnabled)
                        }),
                        tier: .core, worksWhileOff: true,
                        enabled: AppFeature.quitWindowProtection.isAvailable, changed: sync),
                Setting("quitProtection.mode", qp.mode,
                        .choice(options: { modeChoices }, get: {
                            switch (quitOn(), closeOn()) {
                            case (true, false): return quitMode().rawValue
                            case (false, true): return closeMode().rawValue
                            case (true, true): return quitMode() == closeMode() ? quitMode().rawValue : nil
                            default: return quitMode().rawValue
                            }
                        }, set: { value in
                            if quitOn() || !closeOn() {
                                defaults.set(value, forKey: DefaultsKey.quitProtectionQuitMode)
                            }
                            if closeOn() {
                                defaults.set(value, forKey: DefaultsKey.quitProtectionCloseMode)
                            }
                        }),
                        tier: .core, changed: sync),
                Setting("quitProtection.holdDuration", qp.holdDuration,
                        .slider(QuitProtectionSupport.holdDurationRange,
                                step: 50,
                                format: { "\(Int($0.rounded())) ms" },
                                get: {
                                    let key = quitOn() && quitMode() == .hold
                                        ? DefaultsKey.quitProtectionQuitHoldDurationMs
                                        : DefaultsKey.quitProtectionCloseHoldDurationMs
                                    return QuitProtectionSupport.sanitizedHoldDuration(defaults.double(forKey: key))
                                },
                                set: { value in
                                    let sanitized = QuitProtectionSupport.sanitizedHoldDuration(value)
                                    if quitOn() && quitMode() == .hold {
                                        defaults.set(sanitized, forKey: DefaultsKey.quitProtectionQuitHoldDurationMs)
                                    } else if closeOn() && closeMode() == .hold {
                                        defaults.set(sanitized, forKey: DefaultsKey.quitProtectionCloseHoldDurationMs)
                                    }
                                }),
                        tier: .core, note: bothUse(.hold) ? QuitProtectionShortcut.quit.symbol : nil,
                        visible: activeUses(.hold), changed: sync),
                Setting("quitProtection.doubleInterval", qp.doublePressInterval,
                        .slider(QuitProtectionSupport.doublePressIntervalRange,
                                step: 50,
                                format: { "\(Int($0.rounded())) ms" },
                                get: {
                                    let key = quitOn() && quitMode() == .doublePress
                                        ? DefaultsKey.quitProtectionQuitDoubleIntervalMs
                                        : DefaultsKey.quitProtectionCloseDoubleIntervalMs
                                    return QuitProtectionSupport.sanitizedDoublePressInterval(defaults.double(forKey: key))
                                },
                                set: { value in
                                    let sanitized = QuitProtectionSupport.sanitizedDoublePressInterval(value)
                                    if quitOn() && quitMode() == .doublePress {
                                        defaults.set(sanitized, forKey: DefaultsKey.quitProtectionQuitDoubleIntervalMs)
                                    } else if closeOn() && closeMode() == .doublePress {
                                        defaults.set(sanitized, forKey: DefaultsKey.quitProtectionCloseDoubleIntervalMs)
                                    }
                                }),
                        tier: .core, note: bothUse(.doublePress) ? QuitProtectionShortcut.quit.symbol : nil,
                        visible: activeUses(.doublePress), changed: sync),
                Setting("quitProtection.extraModifier", qp.modifier,
                        .choice(options: { modifierChoices }, get: {
                            let q = QuitProtectionSupport.extraModifierFor(
                                defaults.string(forKey: DefaultsKey.quitProtectionQuitExtraModifier)).rawValue
                            let cl = QuitProtectionSupport.extraModifierFor(
                                defaults.string(forKey: DefaultsKey.quitProtectionCloseExtraModifier)).rawValue
                            switch (quitOn() && quitMode() == .extraModifier,
                                    closeOn() && closeMode() == .extraModifier) {
                            case (true, false): return q
                            case (false, true): return cl
                            case (true, true): return q == cl ? q : nil
                            default: return q
                            }
                        }, set: { value in
                            if quitOn() && quitMode() == .extraModifier {
                                defaults.set(value, forKey: DefaultsKey.quitProtectionQuitExtraModifier)
                            }
                            if closeOn() && closeMode() == .extraModifier {
                                defaults.set(value, forKey: DefaultsKey.quitProtectionCloseExtraModifier)
                            }
                        }),
                        tier: .core, visible: activeUses(.extraModifier), changed: sync),

                Setting("quitProtection.scope", qp.appScope,
                        .choice(options: { scopeChoices }, get: {
                            switch (quitOn(), closeOn()) {
                            case (true, false): return quitScope().rawValue
                            case (false, true): return closeScope().rawValue
                            case (true, true): return quitScope() == closeScope() ? quitScope().rawValue : nil
                            default: return quitScope().rawValue
                            }
                        }, set: { value in
                            if quitOn() || !closeOn() {
                                defaults.set(value, forKey: DefaultsKey.quitProtectionQuitScope)
                            }
                            if closeOn() {
                                defaults.set(value, forKey: DefaultsKey.quitProtectionCloseScope)
                            }
                        }),
                        section: qp.appScope, changed: sync),
                Setting("quitProtection.quitExceptions", "\(QuitProtectionShortcut.quit.symbol): \(qp.exceptions)",
                        .apps(DefaultsKey.quitProtectionQuitExceptions),
                        section: qp.appScope, visible: quitOn() && quitScope() != .all, changed: sync),
                Setting("quitProtection.closeExceptions", "\(QuitProtectionShortcut.close.symbol): \(qp.exceptions)",
                        .apps(DefaultsKey.quitProtectionCloseExceptions),
                        section: qp.appScope, visible: closeOn() && closeScope() != .all, changed: sync),
                Setting("quitProtection.quitFeedback", "\(QuitProtectionShortcut.quit.symbol): \(qp.feedback)",
                        .toggle(DefaultsKey.quitProtectionQuitShowFeedback),
                        section: qp.appScope, visible: quitOn(), changed: sync),
                Setting("quitProtection.closeFeedback", "\(QuitProtectionShortcut.close.symbol): \(qp.feedback)",
                        .toggle(DefaultsKey.quitProtectionCloseShowFeedback),
                        section: qp.appScope, visible: closeOn(), changed: sync),

                // Independent ⌘W overrides stay reachable when both shortcuts are
                // on, so people who configure ⌘Q and ⌘W differently lose nothing.
                Setting("quitProtection.closeMode", "\(QuitProtectionShortcut.close.symbol): \(qp.mode)",
                        .choice(DefaultsKey.quitProtectionCloseMode, modeChoices),
                        section: QuitProtectionShortcut.close.symbol, visible: bothOn(), changed: sync),
                Setting("quitProtection.closeHoldDuration",
                        "\(QuitProtectionShortcut.close.symbol): \(qp.holdDuration)",
                        .slider(QuitProtectionSupport.holdDurationRange,
                                step: 50,
                                format: { "\(Int($0.rounded())) ms" },
                                get: { QuitProtectionSupport.sanitizedHoldDuration(
                                    defaults.double(forKey: DefaultsKey.quitProtectionCloseHoldDurationMs)) },
                                set: { defaults.set(QuitProtectionSupport.sanitizedHoldDuration($0),
                                                    forKey: DefaultsKey.quitProtectionCloseHoldDurationMs) }),
                        section: QuitProtectionShortcut.close.symbol,
                        visible: bothUse(.hold), changed: sync),
                Setting("quitProtection.closeDoubleInterval",
                        "\(QuitProtectionShortcut.close.symbol): \(qp.doublePressInterval)",
                        .slider(QuitProtectionSupport.doublePressIntervalRange,
                                step: 50,
                                format: { "\(Int($0.rounded())) ms" },
                                get: { QuitProtectionSupport.sanitizedDoublePressInterval(
                                    defaults.double(forKey: DefaultsKey.quitProtectionCloseDoubleIntervalMs)) },
                                set: { defaults.set(QuitProtectionSupport.sanitizedDoublePressInterval($0),
                                                    forKey: DefaultsKey.quitProtectionCloseDoubleIntervalMs) }),
                        section: QuitProtectionShortcut.close.symbol,
                        visible: bothUse(.doublePress), changed: sync),
                Setting("quitProtection.closeExtraModifier",
                        "\(QuitProtectionShortcut.close.symbol): \(qp.modifier)",
                        .choice(DefaultsKey.quitProtectionCloseExtraModifier, modifierChoices),
                        section: QuitProtectionShortcut.close.symbol,
                        visible: bothOn() && closeMode() == .extraModifier, changed: sync),
                Setting("quitProtection.closeScope",
                        "\(QuitProtectionShortcut.close.symbol): \(qp.appScope)",
                        .choice(DefaultsKey.quitProtectionCloseScope, scopeChoices),
                        section: QuitProtectionShortcut.close.symbol, visible: bothOn(), changed: sync),
            ])
    }

    // MARK: - Quit apps

    static func quitApps(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let qt = FeatureStrings.quickToggles(c.language)
        let sync = { QuickTogglesService.shared.syncWithPreferences() }

        return Tool(
            "quitApps", .windows, c.title(.quitApps), c.line(.quitApps),
            features: [.quitApps],
            keywords: [qt.quitAllTitle, qt.quitOthersTitle, qt.exceptionsTitle, s.quitAppsName],
            readout: {
                guard AppFeature.quitApps.isOn,
                      defaults.bool(forKey: DefaultsKey.quitAppsShortcutEnabled) else { return nil }
                return GlobalShortcutRole.quitAll.savedShortcut.displayString
            },
            settings: [
                Setting("quitApps.exceptions", qt.exceptionsTitle,
                        .custom { QuitAllExceptionsList() }, tier: .core,
                        note: qt.exceptionsCaption,
                        links: [FeatureSettingsDestination(.quickTools, sectionAnchor: .quitApps)]),
                Setting("quitApps.quitAllShortcutEnabled", qt.quitAllTitle,
                        .toggle(DefaultsKey.quitAppsShortcutEnabled), tier: .core, changed: sync),
                Setting("quitApps.quitAllShortcut", s.shelfHotkeyLabel,
                        .shortcut(.quitAll), tier: .core,
                        warning: AppFeature.quitApps.isOn
                            && defaults.bool(forKey: DefaultsKey.quitAppsShortcutEnabled)
                            && QuickTogglesService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        visible: defaults.bool(forKey: DefaultsKey.quitAppsShortcutEnabled),
                        changed: sync),

                Setting("quitApps.quitOthersShortcutEnabled", qt.quitOthersTitle,
                        .toggle(DefaultsKey.quitAppsExceptFrontShortcutEnabled),
                        section: s.shortcutsPageTitle, changed: sync),
                Setting("quitApps.quitOthersShortcut", s.shelfHotkeyLabel,
                        .shortcut(.quitAllExceptFront), section: s.shortcutsPageTitle,
                        warning: AppFeature.quitApps.isOn
                            && defaults.bool(forKey: DefaultsKey.quitAppsExceptFrontShortcutEnabled)
                            && QuickTogglesService.shared.othersShortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        visible: defaults.bool(forKey: DefaultsKey.quitAppsExceptFrontShortcutEnabled),
                        changed: sync),
            ])
    }
}

// MARK: - Window layout hosted subviews

/// Watches macOS native tiling while the Window layout sheet is open and
/// syncs the service when returning from System Settings.
private struct WindowLayoutSystemTilingHost: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.windowEdgeSnapEnabled) private var edgeSnapEnabled = false
    @State private var systemTilingEnabled = WindowEdgeSnapSupport.isSystemTilingEnabled

    private var text: WindowLayoutFeatureStrings { FeatureStrings.windowLayout(l10n.language) }

    var body: some View {
        Group {
            if systemTilingEnabled {
                VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                    Text(text.edgeSnapSystemConflict)
                        .font(DS.Font.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    if edgeSnapEnabled {
                        Text(text.edgeSnapWaitingForSystem)
                            .font(DS.Font.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Button(text.edgeSnapOpenSystemSettings) {
                        NSWorkspace.shared.open(WindowEdgeSnapSupport.desktopAndDockSettingsURL)
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh()
        }
    }

    private func refresh() {
        systemTilingEnabled = WindowEdgeSnapSupport.isSystemTilingEnabled
        if AppFeature.windowLayout.isAvailable {
            WindowLayoutService.shared.syncWithPreferences()
        }
    }
}

private struct WindowEdgeSnapZonesHost: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.windowEdgeSnapDisabledZones) private var disabledZones = ""
    @AppStorage(DefaultsKey.windowEdgeSnapZoneActions) private var zoneActions = ""

    var body: some View {
        WindowEdgeSnapZonePicker(
            disabledZonesStorage: $disabledZones,
            zoneActionsStorage: $zoneActions,
            text: FeatureStrings.windowLayout(l10n.language),
            resetTitle: l10n.s.shortcutReset
        )
        .onChange(of: disabledZones) { _, _ in WindowLayoutService.shared.syncWithPreferences() }
        .onChange(of: zoneActions) { _, _ in WindowLayoutService.shared.syncWithPreferences() }
    }
}

private struct WindowGestureModifiersHost: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.windowGestureModifiers) private var modifiers =
        WindowGestureSupport.defaultModifierStorageValue

    private var text: WindowLayoutFeatureStrings { FeatureStrings.windowLayout(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            WindowGestureModifierPicker(storageValue: $modifiers, title: text.gestureModifiers)
                .onChange(of: modifiers) { _, _ in
                    WindowLayoutService.shared.syncWithPreferences()
                }
            WindowGestureHints(modifierStorage: modifiers,
                               moveText: text.gestureMove,
                               resizeText: text.gestureResize)
        }
    }
}

private struct WindowDirectionalTriggerHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var service = WindowLayoutService.shared
    @AppStorage(DefaultsKey.windowDirectionalShortcut) private var rawValue =
        GlobalShortcut.windowDirectionalDefault.storageValue
    @State private var errorText: String?

    private var trigger: WindowDirectionalTrigger {
        WindowDirectionalTrigger(storageValue: rawValue) ?? .key(.windowDirectionalDefault)
    }

    private var keyShortcut: GlobalShortcut {
        if case .key(let shortcut) = trigger { return shortcut }
        return .windowDirectionalDefault
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            HStack(spacing: DS.Space.small) {
                Text(l10n.s.shelfHotkeyLabel)
                    .font(DS.Font.rowTitle)
                Spacer()
                ShortcutRecorderButton(
                    shortcut: keyShortcut,
                    isEnabled: permissions.accessibility,
                    waitingTitle: l10n.s.shortcutPressKeys,
                    emptyTitle: trigger.displayString,
                    notCapturedAction: { errorText = l10n.s.shortcutNotCaptured },
                    recordingChanged: { if $0 { errorText = nil } },
                    captureModifiersAction: { save(.modifiers($0)) },
                    invalidAction: { errorText = l10n.s.shortcutInvalid },
                    captureAction: saveShortcut
                )
                .frame(width: 108)
            }
            if let errorText {
                Text(errorText)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
            }
            if service.directionalShortcutRegistrationFailed {
                Text(l10n.s.shortcutUnavailable)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
            }
        }
        .onChange(of: l10n.language) { _, _ in errorText = nil }
    }

    private func saveShortcut(_ shortcut: GlobalShortcut) {
        if let conflict = service.directionalShortcutConflictTitle(shortcut) {
            errorText = String(format: l10n.s.shortcutConflictFormat, conflict)
            return
        }
        save(.key(shortcut))
    }

    private func save(_ next: WindowDirectionalTrigger) {
        errorText = nil
        rawValue = next.storageValue
        service.syncWithPreferences()
    }
}

/// One layout action row on the Layout shortcuts page: name, shortcut recorder,
/// clear and reset, with conflict and macOS take-over handling.
private struct WindowLayoutShortcutRow: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @AppStorage(DefaultsKey.windowLayoutShortcutsEnabled) private var shortcutsEnabled = false
    let action: WindowLayoutAction
    let title: String
    @AppStorage private var rawValue: String
    @State private var errorText: String?
    @State private var isRecording = false
    @State private var pendingTakeOver: GlobalShortcut?

    init(action: WindowLayoutAction, title: String) {
        self.action = action
        self.title = title
        _rawValue = AppStorage(
            wrappedValue: action.defaultShortcut?.storageValue
                ?? WindowLayoutAction.clearedShortcutStorageValue,
            action.shortcutKey
        )
    }

    private var isEnabled: Bool {
        shortcutsEnabled && permissions.accessibility
    }

    private var shortcut: GlobalShortcut? {
        WindowLayoutAction.resolvedShortcut(storedValue: rawValue,
                                            defaultShortcut: action.defaultShortcut)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            HStack(spacing: DS.Space.xSmall) {
                Text(title)
                    .font(DS.Settings.control)
                    .foregroundStyle(DS.Settings.ink)
                    .opacity(isEnabled ? 1 : 0.52)
                Spacer(minLength: 0)
                if shortcut != nil, isEnabled {
                    rowAction("xmark", l10n.s.shortcutClear, action: clear)
                }
                if shortcut != action.defaultShortcut, isEnabled {
                    rowAction("arrow.counterclockwise", l10n.s.shortcutReset) {
                        rawValue = action.defaultShortcut?.storageValue
                            ?? WindowLayoutAction.clearedShortcutStorageValue
                        errorText = nil
                        pendingTakeOver = nil
                        SystemShortcutTakeover.setTakeOver(action.shortcutKey, false)
                        WindowLayoutService.shared.syncWithPreferences()
                    }
                }
                ShortcutRecorderButton(
                    shortcut: pendingTakeOver ?? shortcut ?? action.defaultShortcut ?? .windowLayoutLeftDefault,
                    isEnabled: isEnabled,
                    waitingTitle: l10n.s.shortcutPressKeys,
                    emptyTitle: pendingTakeOver == nil && shortcut == nil ? l10n.s.shortcutNone : nil,
                    clearAction: clear,
                    notCapturedAction: { errorText = l10n.s.shortcutNotCaptured },
                    recordingChanged: { recording in
                        isRecording = recording
                        if recording {
                            errorText = nil
                            pendingTakeOver = nil
                        }
                    },
                    drawsKeyCaps: true,
                    invalidAction: { errorText = l10n.s.shortcutInvalid },
                    captureAction: save
                )
                .fixedSize()
                .disabled(!isEnabled)
            }
            .frame(minHeight: DS.Settings.controlHeight)
            if let errorText {
                Text(errorText)
                    .font(DS.Settings.caption)
                    .foregroundStyle(DS.Settings.warn)
            } else if isRecording {
                Text(ShortcutRecordingCaption.text(l10n.s, canClear: true))
                    .font(DS.Settings.caption)
                    .foregroundStyle(DS.Settings.ink2)
            }
            if let pendingTakeOver {
                SystemShortcutTakeOverOffer(
                    shortcut: pendingTakeOver,
                    onAccept: {
                        rawValue = pendingTakeOver.storageValue
                        SystemShortcutTakeover.setTakeOver(action.shortcutKey, true)
                        self.pendingTakeOver = nil
                        WindowLayoutService.shared.syncWithPreferences()
                    },
                    onDismiss: {
                        self.pendingTakeOver = nil
                        errorText = String(format: l10n.s.shortcutConflictFormat, "macOS")
                    }
                )
            }
        }
        .onChange(of: l10n.language) { _, _ in errorText = nil }
    }

    private func rowAction(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Settings.ink2)
                .frame(width: 22, height: DS.Settings.capHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private func clear() {
        rawValue = WindowLayoutAction.clearedShortcutStorageValue
        errorText = nil
        pendingTakeOver = nil
        SystemShortcutTakeover.setTakeOver(action.shortcutKey, false)
        WindowLayoutService.shared.syncWithPreferences()
    }

    private func save(_ shortcut: GlobalShortcut) {
        if let conflict = GlobalShortcutRole.conflict(for: shortcut, excluding: nil) {
            errorText = String(format: l10n.s.shortcutConflictFormat, conflict.title(l10n.s))
            return
        }
        if let conflict = WindowLayoutService.shared.shortcutConflictTitle(shortcut, excluding: action) {
            errorText = String(format: l10n.s.shortcutConflictFormat, conflict)
            return
        }
        switch SystemShortcutTakeoverSupport.recorderDecision(
            shortcut: shortcut,
            conflictsWithMacOS: SystemShortcutTakeover.conflictsWithMacOS(shortcut),
            takenOver: SystemShortcutTakeover.isTakenOver(action.shortcutKey),
            current: GlobalShortcut(storageValue: rawValue)) {
        case .offer:
            pendingTakeOver = shortcut
            errorText = nil
            return
        case .save(let clearTakeOver):
            rawValue = shortcut.storageValue
            errorText = nil
            if clearTakeOver { SystemShortcutTakeover.setTakeOver(action.shortcutKey, false) }
        }
        WindowLayoutService.shared.syncWithPreferences()
    }
}

// MARK: - Quit on close hosted lists

private struct AutoQuitExceptionsHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = AutoQuitService.shared
    @State private var showingPicker = false

    private var sortedExceptions: [String] {
        AutoQuitSupport.visibleExceptions(service.exceptions) {
            InstalledApps.url(for: $0) != nil
        }
        .sorted {
            InstalledApps.name(for: $0).localizedCaseInsensitiveCompare(InstalledApps.name(for: $1))
                == .orderedAscending
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            Text(l10n.s.autoQuitExceptionsTitle)
                .font(DS.Font.rowTitle)
            Text(l10n.s.autoQuitOngoingWorkNote)
                .font(DS.Font.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if sortedExceptions.isEmpty {
                Text(l10n.s.autoQuitExceptionsEmpty)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sortedExceptions, id: \.self) { bundleID in
                    HStack(spacing: DS.Space.small) {
                        Image(nsImage: InstalledApps.icon(for: bundleID))
                            .resizable().frame(width: 18, height: 18)
                        Text(InstalledApps.name(for: bundleID))
                            .font(DS.Font.rowTitle)
                            .lineLimit(1)
                        Spacer()
                        if service.isMandatoryException(bundleID) {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(.tertiary)
                        } else {
                            Button {
                                service.removeException(bundleID)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(l10n.s.actionRemove)
                        }
                    }
                }
            }
            Button {
                showingPicker = true
            } label: {
                Label(l10n.s.autoQuitAddApp, systemImage: "plus")
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $showingPicker) {
            let excluded = Set(service.exceptions)
            AppPickerView {
                showingPicker = false
            } onSelect: { url in
                showingPicker = false
                guard let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
                service.addException(bundleID)
            } loadApps: {
                InstalledApps.installedBundleApplications(excluding: excluded)
            }
        }
    }
}

private struct AutoQuitDockAppsHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = AutoQuitService.shared
    @State private var showingPicker = false

    private var text: AutoQuitDockAppsStrings {
        FeatureStrings.autoQuitDockApps(l10n.language)
    }

    private var sortedDockApps: [String] {
        service.dockApps.sorted {
            InstalledApps.name(for: $0).localizedCaseInsensitiveCompare(InstalledApps.name(for: $1))
                == .orderedAscending
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            Text(text.caption)
                .font(DS.Font.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(sortedDockApps, id: \.self) { bundleID in
                HStack(spacing: DS.Space.small) {
                    Image(nsImage: InstalledApps.icon(for: bundleID))
                        .resizable().frame(width: 18, height: 18)
                    Text(InstalledApps.name(for: bundleID))
                        .font(DS.Font.rowTitle)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        service.removeDockApp(bundleID)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(text.removeButton)
                }
            }
            Button {
                showingPicker = true
            } label: {
                Label(text.addButton, systemImage: "plus")
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $showingPicker) {
            let excluded = Set(service.dockApps + Defaults.mandatoryAutoQuitExceptionBundleIDs)
            AppPickerView(emptyNote: text.emptyNote) {
                showingPicker = false
            } onSelect: { url in
                showingPicker = false
                guard AutoQuitSupport.canAllowMenuBarQuit(bundleURL: url),
                      let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
                service.addDockApp(bundleID)
            } loadApps: {
                InstalledApps.installedBundleApplications(excluding: excluded).filter {
                    AutoQuitSupport.canAllowMenuBarQuit(bundleURL: $0.url)
                }
            }
        }
    }
}
