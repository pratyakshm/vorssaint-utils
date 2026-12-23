// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine
import SwiftUI

/// The app's own settings: General, Menu bar, Popover, Shortcuts, Permissions,
/// Updates, Backup, About. Group `.app`, no features.
extension Catalog {
    static func app(_ c: CatalogContext) -> [Tool] {
        [general(c), menuBar(c), popover(c), shortcuts(c), permissions(c), updates(c), backup(c), about(c)]
    }

    private static func general(_ c: CatalogContext) -> Tool {
        let s = c.s
        let text = FeatureStrings.generalSettings(c.language)
        let look = FeatureStrings.appearance(c.language)
        var rows = [
            Setting("general.login", s.launchAtLogin, .custom { GeneralSettings(loginOnly: true) }, tier: .core),
            Setting("general.language", s.languageLabel, .choice(options: {
                AppLanguage.allCases.map { Choice($0.rawValue, $0.displayName) }
            }, get: { L10n.shared.language.rawValue }, set: { value in
                if let language = AppLanguage(rawValue: value) { L10n.shared.language = language }
            }), tier: .core),
            Setting("general.look", look.label, .choice(options: {
                AppAppearance.allCases.map { Choice($0.rawValue, $0.title(look)) }
            }, get: { AppAppearanceController.shared.appearance.rawValue }, set: { value in
                if let mode = AppAppearance(rawValue: value) { AppAppearanceController.shared.appearance = mode }
            }), tier: .core),
            Setting("general.accent", look.panelAccent, .choice(DefaultsKey.panelAccent,
                PanelAccent.allCases.map { Choice($0.rawValue, $0.title(look)) }), tier: .core)
        ]
        if #available(macOS 26, *) {
            rows.append(Setting("general.glass", look.liquidGlass, .toggle(
                get: { AppAppearanceController.shared.liquidGlassEnabled },
                set: { AppAppearanceController.shared.liquidGlassEnabled = $0 }), tier: .core, note: text.liquidGlassOtherWindows))
        }
        return Tool("general", .app, s.tabGeneral, text.pageDescription, pages: [.general],
                    readout: { L10n.shared.language.displayName }, settings: rows)
    }

    private static func menuBar(_ c: CatalogContext) -> Tool {
        let s = c.s
        let text = FeatureStrings.generalSettings(c.language)
        let title = CatalogAppStrings.localized(c.language).readings
        return Tool("menuBar", .app, s.menuBarSection, s.monitorMenuBarCaption, settings: [
            Setting("menuBar.readings", title, .page(readings(c)), tier: .core,
                    keywords: [s.tabMonitor, s.monitorMenuBarPreview]),
            Setting("menuBar.icon", text.menuBarIconTitle, .editor { MenuBarIconSymbolRow(plain: true) }, tier: .core,
                    keywords: [text.menuBarIconOther, text.menuBarIconReset]),
            Setting("menuBar.hide", s.menuBarHideIconToggle, .toggle(DefaultsKey.menuBarHideIconWithMetrics),
                    tier: .core),
            Setting("menuBar.restore", text.iconMissingTitle, .button(s.showMenuBarIcon) {
                appDelegate()?.reshowStatusItem()
            }, tier: .core, keywords: [s.showMenuBarIcon])
        ])
    }

    private static func readings(_ c: CatalogContext) -> [Setting] {
        let s = c.s
        let style = FeatureStrings.menuBarAppearance(c.language)
        let d = UserDefaults.standard
        let bars = { d.string(forKey: DefaultsKey.menuBarMetricAppearance) == "bars" }
        return [
            Setting("menuBar.preview", s.monitorMenuBarPreview, .custom { MenuBarMetricsPreview() }),
            Setting("menuBar.metrics", s.monitorMenuBarSection, .custom { MenuBarMetricTiles() },
                    keywords: [s.cpuLabel, s.gpuLabel, s.memorySection, s.monitorNetworkUploadFirst,
                               s.monitorMemoryPressureDot, s.monitorShowPeripheralBattery]),
            Setting("menuBar.style", style.label, .choice(DefaultsKey.menuBarMetricAppearance, [
                Choice("values", style.values), Choice("bars", style.bars)
            ])),
            Setting("menuBar.bars", style.bars, .custom { MenuBarUsageBarSettings(strings: style) }, visible: bars()),
            Setting("menuBar.combine", s.monitorCombineTemperatures, .toggle(DefaultsKey.menuBarCombineTemperatures),
                    visible: !bars()),
            Setting("menuBar.spacing", s.menuBarSpacingLabel, .choice(DefaultsKey.menuBarMetricSpacing, [
                Choice("standard", s.menuBarSpacingStandard), Choice("compact", s.menuBarSpacingCompact)
            ])),
            Setting("menuBar.separate", s.monitorSeparateMenuBarMetrics, .toggle(DefaultsKey.menuBarSeparateMetrics)),
            Setting("menuBar.click", s.monitorMenuBarReadingClicks, .toggle(DefaultsKey.menuBarReadingClicks),
                    visible: !d.bool(forKey: DefaultsKey.menuBarSeparateMetrics))
        ]
    }

    private static func popover(_ c: CatalogContext) -> Tool {
        let s = c.s
        let text = FeatureStrings.generalSettings(c.language)
        let title = CatalogAppStrings.localized(c.language).popover
        let graphs = [(DefaultsKey.monitorGraphCPU, s.cpuLabel), (DefaultsKey.monitorGraphGPU, s.gpuLabel),
                      (DefaultsKey.monitorGraphMemory, s.memorySection), (DefaultsKey.monitorGraphNetwork, text.sectionNetwork),
                      (DefaultsKey.monitorGraphDisk, text.sectionDisks), (DefaultsKey.monitorGraphPower, text.sectionPower),
                      (DefaultsKey.monitorGraphBattery, s.batteryCharge)]
        return Tool("popover", .app, title, text.panelReorderHint, settings: [
            Setting("popover.edit", s.obStepPanelTitle, .button(s.menuEdit) { editPopover() }, tier: .core,
                    keywords: [text.sectionControls, text.sectionUtilities, s.monitorShowInPanel],
                    enabled: editableSection != nil),
            Setting("popover.layout", s.panelFooterSections, .editor { PanelLayoutEditor() }, tier: .core,
                    links: [FeatureSettingsDestination(.general, sectionAnchor: .panelConfiguration)]),
            Setting("popover.scale", GraphScaleStrings.localized(c.language).title,
                    .toggle(DefaultsKey.monitorGraphScale), section: s.monitorGraphsSection),
            Setting("popover.cores", FeatureStrings.cpuCores(c.language).perCore,
                    .toggle(DefaultsKey.monitorSysCPUCores), section: s.monitorGraphsSection,
                    visible: AppFeature.monitorCPU.isAvailable)
        ] + graphs.map { key, name in
            Setting("popover.\(key)", name, .toggle(key), section: s.monitorGraphsSection)
        })
    }

    private static var editableSection: PanelSectionID? {
        let sections: [PanelSectionID] = [.system, .network, .disk, .power, .utilities, .controls]
        return sections.first { PanelLayout.isVisibleInPanel($0) }
    }

    private static var panelRegistration: AnyCancellable?

    private static func editPopover() {
        guard let section = editableSection else { return }
        let focus = MenuPanelFocus.shared
        if !focus.popoverIsVisible { appDelegate()?.toggleMainPopover() }
        focus.focus(section)
        // Registration happens after the tab switch. Wait for that tab, and
        // abandon the request if the panel could not open.
        let bridge = PanelToolbarBridge.shared
        panelRegistration = bridge.$sectionID
            .combineLatest(bridge.$supportsEditing, bridge.$editButtonVisible)
            .receive(on: DispatchQueue.main)
            .filter { _ in bridge.sectionID == section && bridge.supportsEditing && bridge.editButtonVisible }
            .first()
            .timeout(.seconds(2), scheduler: DispatchQueue.main)
            .sink { _ in bridge.isEditing = true }
    }

    private static func shortcuts(_ c: CatalogContext) -> Tool {
        Tool("shortcuts", .app, c.s.shortcutsPageTitle, c.s.shortcutsPageCaption,
             opens: .page, pages: [.shortcuts],
             readout: {
                 let count = GlobalShortcutRole.allCases.filter { role in
                     role.assignedShortcut() != nil && role.feature.isAvailable
                 }.count
                 return count > 0 ? "\(count)" : nil
             }, settings: [
                Setting("shortcuts.list", c.s.shortcutsPageTitle, .custom { ShortcutsSettings() },
                        links: [FeatureSettingsDestination(.shortcuts, sectionAnchor: .keyboardBrightnessShortcuts)])
             ])
    }

    private static func permissions(_ c: CatalogContext) -> Tool {
        let portal = Setting("permissions.all", c.hub.tabPermissions, .custom {
            PermissionsPortalSections(hub: c.hub, visiblePermissions: AppPermission.allCases, plain: true)
        }, tier: .core, keywords: AppPermission.allCases.map { $0.name(c.hub) })
        return Tool("permissions", .app, c.hub.tabPermissions, c.hub.permissionsIntro,
                    opens: .page,
                    readout: {
                        let missing = [AppPermission.accessibility, .screenRecording].filter {
                            $0.access == .missing && !AppFeature.activeFeatures(using: $0).isEmpty
                        }.count
                        return missing > 0 ? "\(missing) \(c.hub.statusMissing.lowercased())" : nil
                    },
                    settings: [portal])
    }

    private static func updates(_ c: CatalogContext) -> Tool {
        let s = c.s
        return Tool("updates", .app, s.updatesSection, "\(AppInfo.name) \(AppInfo.version)", pages: [.releaseNotes],
                    readout: { AppInfo.version }, settings: [
            Setting("updates.check", s.checkNowButton, .custom { UpdatesView(actionsOnly: true) }, tier: .core,
                    keywords: [s.updateInstallButton]),
            Setting("updates.automatic", s.autoCheckToggle, .toggle(get: { UpdateService.shared.autoCheckEnabled },
                    set: { UpdateService.shared.autoCheckEnabled = $0 }), tier: .core),
            Setting("updates.notes", s.tabReleaseNotes, .editor { ReleaseNotesSettings(embedded: true) }, tier: .core,
                    links: [FeatureSettingsDestination(.releaseNotes)]),
            Setting("updates.beta", s.includeBetaUpdatesToggle, .toggle(get: { UpdateService.shared.includeBetaUpdates },
                    set: { UpdateService.shared.includeBetaUpdates = $0 }), note: s.includeBetaUpdatesCaption),
            Setting("updates.preview", FeatureStrings.whatsNew(c.language).showPreviewToggle,
                    .toggle(DefaultsKey.showReleaseNotesBeforeUpdate), section: s.tabReleaseNotes),
            Setting("updates.after", s.releaseNotesOnUpdateToggle, .toggle(DefaultsKey.releaseNotesOnUpdate),
                    section: s.tabReleaseNotes)
        ])
    }

    private static func backup(_ c: CatalogContext) -> Tool {
        let t = FeatureStrings.backup(c.language)
        return Tool("backup", .app, t.title, t.description, pages: [.advanced], settings: [
            Setting("backup.transfer", t.title, .custom { AdvancedSettings(part: .transfer) }, tier: .core,
                    keywords: [t.exportButton, t.importButton, t.configFileButton]),
            Setting("backup.usage", CatalogAppStrings.localized(c.language).forget,
                    .button(c.s.actionClear) {
                        // The renderer records this button after its action.
                        DispatchQueue.main.async { ToolUsage.clear() }
                    }, tier: .core, keywords: [c.t.mostUsedFirst]),
            Setting("backup.reset", c.s.advancedClearButton, .custom { AdvancedSettings(part: .maintenance) },
                    keywords: [c.s.advancedResetSection, c.s.advancedUninstallButton])
        ])
    }

    private static func about(_ c: CatalogContext) -> Tool {
        let s = c.s
        let feedback = FeatureStrings.feedback(c.language)
        return Tool("about", .app, s.tabAbout, AppInfo.copyright, pages: [.about, .support], settings: [
            Setting("about.version", s.versionPrefix, .value { AppInfo.version }, tier: .core),
            Setting("about.feedback", feedback.sectionTitle, .button(feedback.openButton) {
                appDelegate()?.openFeedbackWindow()
            }, tier: .core),
            Setting("about.support", s.tabSupport, .button(s.donateButton) {
                NSWorkspace.shared.open(AppInfo.coffeeURL)
            }, tier: .core, links: [FeatureSettingsDestination(.support)]),
            Setting("about.github", s.viewOnGitHub, .button(s.supportIntroStarButton) {
                NSWorkspace.shared.open(AppInfo.repositoryURL)
            }, tier: .core),
            Setting("about.intro", s.reviewIntro, .button(c.t.open) { appDelegate()?.showOnboarding() }),
            Setting("about.highlights", s.reviewHighlights, .button(c.t.open) {
                appDelegate()?.showUpdateHighlights(isReview: true)
            })
        ])
    }
}
