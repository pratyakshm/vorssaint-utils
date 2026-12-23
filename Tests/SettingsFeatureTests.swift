// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import Combine
import CoreAudio
import CoreGraphics
import Darwin
import Foundation
import ImageIO
import VMStatisticsCompat

enum SettingsFeatureTests {
    enum CommandDispatchHost {
        enum CommandLine { static var arguments: [String] = [] }
        enum SettingsBackup {
            static var commands: [SettingsBackupSupport.Command] = []
            static func runCommandAndExit(_ command: SettingsBackupSupport.Command) {
                commands.append(command)
            }
        }
    }

    /// Boundaries of the production Command Bar settings projection and router.
    enum SearchCommands {
        static let router = SettingsRouter()

        static func openSettings(at destination: FeatureSettingsDestination) {
            router.request(destination)
        }

        static func openSettings(at page: SettingsPage) {
            router.request(FeatureSettingsDestination(page))
        }
    }

    /// Runs the extracted production SettingsModel.search(_:) over a test Catalog.
    final class SearchModel {
        let catalog: Catalog
        var tools: [Tool] { catalog.tools }

        init(catalog: Catalog) { self.catalog = catalog }

        func core(of tool: Tool) -> [Setting] {
            tool.settings.filter { $0.tier == .core && tool.shows($0) }
        }
    }

    /// Builds a localized Catalog fixture mirroring production tool/setting
    /// identities, links, work-tool routes, and Island destinations.
    static func sampleCatalog(language: AppLanguage, showDiskAlertThreshold: Bool = true,
                              showScrolling: Bool = true) -> Catalog {
        let s = Strings.localized(language)
        let hub = FeatureStrings.hub(language)
        let ss = FeatureStrings.screenshot(language)
        let alerts = FeatureStrings.monitorAlerts(language)
        let brightness = FeatureStrings.brightness(language)
        let notch = FeatureStrings.notch(language)
        let editor = FeatureStrings.notchEditor(language)
        let music = FeatureStrings.notchMusicExtras(language)
        let clip = FeatureStrings.clipboard(language)
        let calendar = FeatureStrings.notchCalendar(language)
        let mascot = FeatureStrings.notchMascot(language)

        let moduleSettings: [Setting] = NotchModule.allCases.map { module in
            var nested: [Setting] = []
            if module == .music {
                nested = [
                    Setting("island.lyrics", music.enableLyrics, .feature(.notchLyrics)),
                    Setting("island.online", music.online, .toggle(DefaultsKey.notchLyricsOnline), feature: .notchLyrics),
                    Setting("island.queue", music.enableQueue, .feature(.notchQueue)),
                ]
            } else if module == .calendar {
                nested = [
                    Setting("island.calendarLead", calendar.countdownLead,
                            .toggle(DefaultsKey.notchCalendarEnabled), feature: .notchCalendar),
                ]
            }
            return Setting("island.part.\(module.rawValue)", module.title(language),
                           nested.isEmpty ? .toggle(DefaultsKey.notchEnabled) : .page(nested),
                           links: [FeatureSettingsDestination(notch: .module(module))])
        }

        let tools: [Tool] = [
            Tool("dockPreview", .windows, AppFeature.dockPreview.hubTitle(s, hub: hub, language: language),
                 AppFeature.dockPreview.hubDescription(hub), features: [.dockPreview],
                 settings: [
                    Setting("dockPreview.scope", FeatureStrings.quitProtection(language).appScope,
                            .choice(DefaultsKey.dockPreviewEnabled, [
                                Choice("all", FeatureStrings.quitProtection(language).allApps),
                                Choice("selected", FeatureStrings.quitProtection(language).selectedOnly),
                            ]), tier: .core),
                 ]),
            Tool("dockClick", .windows, AppFeature.dockClick.hubTitle(s, hub: hub, language: language),
                 AppFeature.dockClick.hubDescription(hub), features: [.dockClick, .spacesOrder],
                 settings: [
                    Setting("dockClick.spacesOrder", s.spacesOrderName, .feature(.spacesOrder), tier: .core),
                 ]),
            Tool("scrolling", .input, FeatureStrings.windowsInput(language).scrollingTitle,
                 AppFeature.scrollInverter.hubDescription(hub),
                 features: [.scrollInverter, .scrollHorizontal, .smoothScroll, .linearScroll, .scrollSpeed],
                 settings: [
                    Setting("scrolling.invert", AppFeature.scrollInverter.hubTitle(s, hub: hub, language: language),
                            .feature(.scrollInverter), tier: .core,
                            links: [FeatureSettingsDestination(.mouse, sectionAnchor: .scrollDirection)]),
                    Setting("scrolling.horizontal", s.scrollHorizontalName, .feature(.scrollHorizontal), tier: .core),
                 ]),
            Tool("zoom", .input, s.zoomSection, AppFeature.scrollZoom.hubDescription(hub),
                 features: [.scrollZoom], keywords: [s.pinchZoom],
                 settings: [
                    Setting("zoom.pinch", s.pinchZoom, .toggle(DefaultsKey.pinchZoomEnabled), tier: .core),
                 ]),
            Tool("clipboard", .files, clip.title, AppFeature.clipboardHistory.hubDescription(hub),
                 features: [.clipboardHistory],
                 settings: [
                    Setting("clipboard.open", clip.title, .button(FeatureStrings.settingsCatalog(language).open) {}, tier: .core),
                    Setting("clipboard.shortcut", s.shelfHotkeyLabel, .shortcut(.clipboard), tier: .core),
                 ]),
            Tool("screenshot", .capture, ss.pageTitle, AppFeature.screenshot.hubDescription(hub),
                 features: [.screenshot],
                 settings: [
                    Setting("screenshot.copyImageOnly", ss.copyImageOnlyToggle,
                            .toggle(DefaultsKey.screenshotCopyImageOnly), tier: .core),
                    Setting("screenshot.scrollingAutoScroll", ss.scrollingCaptureTitle,
                            .toggle(DefaultsKey.screenshotScrollingAutoScroll),
                            keywords: [ss.scrollingAutoScrollToggle],
                            links: [FeatureSettingsDestination(.screenshot, sectionAnchor: .screenshotScrolling)],
                            visible: showScrolling),
                 ]),
            Tool("screenOCR", .capture, AppFeature.screenOCR.hubTitle(s, hub: hub, language: language),
                 AppFeature.screenOCR.hubDescription(hub), features: [.screenOCR],
                 keywords: ["OCR", "recognize text", "copy text"],
                 settings: [
                    Setting("screenOCR.confirm", s.ocrShowCopyConfirmationToggle,
                            .toggle(get: { true }, set: { _ in }), tier: .core),
                    Setting("screenOCR.qrShortcutEnabled", ScreenCaptureTool.qr.settingsTitle(s, language: language),
                            .toggle(DefaultsKey.screenQRShortcutEnabled),
                            links: [FeatureSettingsDestination(.screenshot, sectionAnchor: .screenQR)]),
                 ]),
            Tool("keepAwake", .display, AppFeature.keepAwake.hubTitle(s, hub: hub, language: language),
                 AppFeature.keepAwake.hubDescription(hub), features: [.keepAwake],
                 settings: [
                    Setting("keepAwake.jiggle", s.keepAwakeMouseJiggle, .toggle(DefaultsKey.keepAwakeMouseJiggleEnabled),
                            tier: .core, keywords: ["jiggle"]),
                 ]),
            Tool("displays", .display, AppFeature.brightness.hubTitle(s, hub: hub, language: language),
                 AppFeature.brightness.hubDescription(hub), features: [.brightness],
                 settings: [
                    Setting("displays.volume", brightness.volumeToggle, .toggle(DefaultsKey.displayVolumeEnabled), tier: .core),
                 ]),
            Tool("monitor", .system, s.tabMonitor, AppFeature.monitorCPU.hubDescription(hub),
                 features: [.monitorCPU, .monitorGPU, .monitorMemory, .monitorNetwork, .monitorDisk, .monitorPower, .connectedDevices, .fanControl],
                 settings: [
                    Setting("monitor.interval", s.monitorIntervalLabel, .toggle(DefaultsKey.monitorAlertDisk),
                            tier: .core, keywords: ["interval"]),
                    Setting("monitor.alerts", alerts.section, .page([
                        Setting("monitor.alertDisk", alerts.disk, .toggle(DefaultsKey.monitorAlertDisk),
                                keywords: ["storage", "low storage", "free space", "ssd"], feature: .monitorDisk),
                        Setting("monitor.alertDiskThreshold", alerts.diskThreshold,
                                .toggle(DefaultsKey.monitorAlertDisk), feature: .monitorDisk,
                                visible: showDiskAlertThreshold),
                    ]), links: [FeatureSettingsDestination(.monitor, sectionAnchor: .monitorAlerts)]),
                    Setting("monitor.fanControl", AppFeature.fanControl.hubTitle(s, hub: hub, language: language),
                            .feature(.fanControl), links: [FeatureSettingsDestination(.monitor, sectionAnchor: .fanControl)]),
                 ]),
            Tool("cleaner", .work, AppFeature.cleaner.hubTitle(s, hub: hub, language: language),
                 AppFeature.cleaner.hubDescription(hub), features: [.cleaner], opens: .window(.cleaner)),
            Tool("uninstaller", .work, AppFeature.uninstaller.hubTitle(s, hub: hub, language: language),
                 AppFeature.uninstaller.hubDescription(hub), features: [.uninstaller], opens: .window(.uninstaller)),
            Tool("appUpdates", .work, AppFeature.appUpdates.hubTitle(s, hub: hub, language: language),
                 AppFeature.appUpdates.hubDescription(hub), features: [.appUpdates], opens: .window(.appUpdates)),
            Tool("island", .system, notch.title, AppFeature.notch.hubDescription(hub),
                 features: [.notch, .notchCalendar, .notchNotifications, .notchGestures, .notchTimer,
                            .notchAccessories, .notchLyrics, .notchQueue, .notchLiveEqualizer,
                            .notchDownloads, .notchAgents, .notchWatch, .notchMascot],
                 main: .notch, opens: .page,
                 settings: [
                    Setting("island.look", editor.layout, .page([]),
                            links: [FeatureSettingsDestination(notch: .layout)]),
                    Setting("island.changes", editor.activity, .page([
                        Setting("island.levelBelow", notch.levelBelow, .toggle(DefaultsKey.notchVolume)),
                    ]), links: [FeatureSettingsDestination(notch: .activity)]),
                    Setting("island.behavior", editor.behavior, .page([]),
                            links: [FeatureSettingsDestination(notch: .behavior)]),
                    Setting("island.parts", editor.sections, .page(moduleSettings)),
                    Setting("island.mascot", mascot.title, .feature(.notchMascot),
                            links: [FeatureSettingsDestination(.notchMascot)]),
                 ]),
            Tool("menuBar", .app, s.menuBarSection, s.monitorMenuBarCaption,
                 settings: [
                    Setting("menuBar.readings", CatalogAppStrings.localized(language).readings, .page([]),
                            links: [FeatureSettingsDestination(.general, sectionAnchor: .panelConfiguration)]),
                 ]),
            Tool("shortcuts", .app, s.shortcutsPageTitle, s.shortcutsPageTitle, pages: [.shortcuts],
                 settings: [
                    Setting("shortcuts.keyboardBrightness", brightness.keyboardBrightnessShortcuts,
                            .toggle(DefaultsKey.brightnessControlEnabled), feature: .brightness,
                            links: [FeatureSettingsDestination(.shortcuts, sectionAnchor: .keyboardBrightnessShortcuts)]),
                 ]),
            Tool("about", .app, s.tabAbout, AppInfo.copyright, pages: [.about, .support]),
        ]
        return Catalog(language: language, tools: tools) { feature in
            feature.hubTitle(s, hub: hub, language: language)
        }
    }

    private static func search(_ suite: TestSuite) {
        CatalogTestState.reset()
        defer { CatalogTestState.reset() }

        // 1. Production Catalog.target covers Island tabs, every NotchModule,
        // direct catalog routes, feature disambiguation, standalone anchors,
        // and work tools.
        let englishCatalog = sampleCatalog(language: .enUS)
        for location: NotchSettingsLocation in [.layout, .activity, .behavior]
            + NotchModule.allCases.map(NotchSettingsLocation.module) {
            let resolved = englishCatalog.target(of: FeatureSettingsDestination(notch: location))
            suite.expect(resolved?.tool.id == "island" && resolved?.setting != nil,
                         "Catalog.target resolves NotchSettingsLocation.\(location.id) inside island")
        }
        suite.expect(englishCatalog.target(of: FeatureSettingsDestination(.mouse, sectionAnchor: .scrollDirection),
                                           feature: .scrollInverter)?.setting?.setting.id == "scrolling.invert"
                     && englishCatalog.target(of: FeatureSettingsDestination(.mouse, sectionAnchor: .scrollDirection),
                                              feature: .scrollHorizontal)?.setting?.setting.id == "scrolling.horizontal",
                     "explicit feature hints disambiguate shared scrollDirection anchor")
        suite.expect(englishCatalog.target(of: FeatureSettingsDestination(.screenshot, sectionAnchor: .screenshotScrolling))?.setting?.setting.id == "screenshot.scrollingAutoScroll"
                     && englishCatalog.target(of: FeatureSettingsDestination(.screenshot, sectionAnchor: .screenQR))?.setting?.setting.id == "screenOCR.qrShortcutEnabled"
                     && englishCatalog.target(of: FeatureSettingsDestination(.monitor, sectionAnchor: .monitorAlerts))?.setting?.setting.id == "monitor.alerts"
                     && englishCatalog.target(of: FeatureSettingsDestination(.shortcuts, sectionAnchor: .keyboardBrightnessShortcuts))?.setting?.setting.id == "shortcuts.keyboardBrightness"
                     && englishCatalog.target(of: FeatureSettingsDestination(.general, sectionAnchor: .panelConfiguration))?.setting?.setting.id == "menuBar.readings",
                     "Catalog.target resolves every standalone settings anchor")
        suite.expect(englishCatalog.target(of: FeatureSettingsDestination(toolID: "clipboard", settingID: "clipboard.open"))?.setting?.setting.id == "clipboard.open",
                     "Catalog.target resolves direct Catalog toolID/settingID routes")
        suite.expect(englishCatalog.target(of: FeatureSettingsDestination(.features)) == nil,
                     "Catalog.target leaves bare .features for All tools")
        suite.expect(englishCatalog.target(of: FeatureSettingsDestination(.cleaner))?.tool.id == "cleaner"
                     && englishCatalog.target(of: FeatureSettingsDestination(.uninstaller))?.tool.id == "uninstaller"
                     && englishCatalog.target(of: FeatureSettingsDestination(.appUpdates))?.tool.id == "appUpdates",
                     "Catalog.target resolves Work Tool pages")

        // 2. Production SettingsModel.search across all 18 locales, including
        // off-state discovery, hardware gating, and setting visibility.
        for (language, strings) in LocalizationTests.languages {
            let catalog = sampleCatalog(language: language)
            let model = SearchModel(catalog: catalog)
            CatalogTestState.reset()
            let zoomResults = model.search(strings.pinchZoom)
            suite.expect(zoomResults.contains(.tool("zoom")) || zoomResults.contains(.setting(tool: "zoom", id: "zoom.pinch")),
                         "SettingsModel.search finds localized Zoom in \(language.rawValue)")
            let scrollingTitle = FeatureStrings.screenshot(language).scrollingCaptureTitle
            suite.expect(model.search(scrollingTitle).contains(.setting(tool: "screenshot", id: "screenshot.scrollingAutoScroll")),
                         "SettingsModel.search finds localized Scrolling screenshot in \(language.rawValue)")
            let qrTitle = ScreenCaptureTool.qr.settingsTitle(strings, language: language)
            suite.expect(model.search(qrTitle).contains(.setting(tool: "screenOCR", id: "screenOCR.qrShortcutEnabled")),
                         "SettingsModel.search finds localized QR scan in \(language.rawValue)")
            for query in ["OCR", "recognize text", "copy text", strings.ocrShowCopyConfirmationToggle] {
                let hits = model.search(query)
                suite.expect(hits.contains(.tool("screenOCR")) || hits.contains(.setting(tool: "screenOCR", id: "screenOCR.confirm")),
                             "searching \"\(query)\" finds Copy text from screen in \(language.rawValue)")
            }
            // Off-state discovery: switched off but hardware-supported stays discoverable.
            CatalogTestState.isAvailable = { _ in false }
            CatalogTestState.isHardwareSupported = { _ in true }
            suite.expect(model.search(strings.pinchZoom).contains(.tool("zoom")),
                         "off-state tools stay discoverable in \(language.rawValue)")
            // Hardware-unsupported tools are hidden from search.
            CatalogTestState.isHardwareSupported = { $0 != .scrollZoom }
            suite.expect(!model.search(strings.pinchZoom).contains(.tool("zoom")),
                         "hardware-unsupported tools are hidden from search in \(language.rawValue)")
            CatalogTestState.reset()
        }

        // Visibility gating on individual settings (e.g. disk alert threshold,
        // nested feature off, choice option title matching).
        let visibleModel = SearchModel(catalog: sampleCatalog(language: .enUS, showDiskAlertThreshold: true))
        let hiddenModel = SearchModel(catalog: sampleCatalog(language: .enUS, showDiskAlertThreshold: false))
        let alerts = FeatureStrings.monitorAlerts(.enUS)
        suite.expect(visibleModel.search("ssd").contains(.setting(tool: "monitor", id: "monitor.alertDisk"))
                     && visibleModel.search(alerts.diskThreshold).contains(.setting(tool: "monitor", id: "monitor.alertDiskThreshold"))
                     && !hiddenModel.search(alerts.diskThreshold).contains(.setting(tool: "monitor", id: "monitor.alertDiskThreshold")),
                     "setting visibility gates search results without hiding visible siblings")
        suite.expect(visibleModel.search(FeatureStrings.quitProtection(.enUS).selectedOnly)
            .contains(.setting(tool: "dockPreview", id: "dockPreview.scope")),
                     "SettingsModel.search matches choice option titles")
        suite.expect(visibleModel.search("jiggle").contains(.setting(tool: "keepAwake", id: "keepAwake.jiggle"))
                     && visibleModel.search("interval").contains(.setting(tool: "monitor", id: "monitor.interval")),
                     "SettingsModel.search matches setting keywords for Keep Awake and Monitor")

        // 3. Production CommandBarCatalog.catalogSettingsEntries preserves
        // historical IDs, deduplicates via alternateKeys, coalesces Work Tools,
        // and routes clicks through SettingsRouter.
        CatalogTestState.reset()
        var actions = [
            CommandBarEntry(id: "action.cleaner", title: "Cleaner", subtitle: "", icon: .symbol("sparkles"),
                            run: { _ in SearchCommands.openSettings(at: .cleaner) }),
            CommandBarEntry(id: "action.uninstaller", title: "Uninstaller", subtitle: "", icon: .symbol("trash"),
                            run: { _ in SearchCommands.openSettings(at: .uninstaller) }),
            CommandBarEntry(id: "action.checkUpdates", title: "Check for Updates", subtitle: "", icon: .symbol("arrow.clockwise"),
                            run: { _ in }),
        ]
        let entries = SearchCommands.catalogSettingsEntries(
            englishCatalog, settingsTitle: Strings.enUS.settingsTitle, actions: &actions)
        let combined = entries + actions
        suite.expect(Set(combined.map(\.id)).count == combined.count,
                     "catalogSettingsEntries emits unique primary IDs across settings and actions")

        func entry(forLegacyID legacyID: String) -> CommandBarEntry? {
            combined.first { $0.id == legacyID || $0.alternateKeys.contains(legacyID) }
        }
        for historicalID in [
            "settings.monitor", "settings.feature.brightness", "settings.notch.activity",
            "settings.setting.monitorAlerts", "settings.setting.keyboardBrightnessShortcuts",
            "settings.setting.screenshotScrolling", "settings.setting.screenQR",
            "settings.feature.notchLyrics", "settings.notch.content.music",
            "settings.feature.notchCalendar", "settings.features",
        ] {
            let match = entry(forLegacyID: historicalID)
            suite.expect(match != nil, "Command Bar preserves historical settings ID \(historicalID)")
            suite.expect(combined.filter { $0.preferenceKeys.contains(historicalID) }.count == 1,
                         "historical ID \(historicalID) addresses exactly one Command Bar row")
        }
        suite.expect(entry(forLegacyID: "settings.cleaner")?.id == "action.cleaner"
                     && entry(forLegacyID: "settings.uninstaller")?.id == "action.uninstaller"
                     && actions.contains { $0.id == "action.checkUpdates" },
                     "Cleaner and Uninstaller coalesce onto action rows while Check for Updates stays separate")

        // Running a Command Bar settings entry routes SettingsRouter to its destination.
        if let alertsCommand = entry(forLegacyID: "settings.setting.monitorAlerts") {
            SearchCommands.router.request(FeatureSettingsDestination(.about))
            alertsCommand.run(nil)
            suite.expect(SearchCommands.router.destination == FeatureSettingsDestination(toolID: "monitor", settingID: "monitor.alerts"),
                         "running settings.setting.monitorAlerts opens monitor.alerts")
        }
        // Hidden setting's historical ID attaches to its parent tool row so saved
        // shortcuts keep working until the setting becomes visible again.
        let hiddenScrollingCatalog = sampleCatalog(language: .enUS, showScrolling: false)
        var hiddenActions: [CommandBarEntry] = []
        let hiddenEntries = SearchCommands.catalogSettingsEntries(
            hiddenScrollingCatalog, settingsTitle: Strings.enUS.settingsTitle, actions: &hiddenActions)
        let screenshotRow = hiddenEntries.first { $0.preferenceKeys.contains("settings.setting.screenshotScrolling") }
        suite.expect(screenshotRow?.preferenceKeys.contains("settings.feature.screenshot") == true,
                     "a hidden setting keeps its legacy ID attached to its parent tool row")

        // 4. Router Back/Forward history across capture destinations stays intact.
        let captureRouter = SettingsRouter()
        captureRouter.request(ScreenCaptureTool.screenshot.settingsDestination)
        captureRouter.request(ScreenCaptureTool.scrolling.settingsDestination)
        captureRouter.goBack()
        suite.expect(captureRouter.destination == ScreenCaptureTool.screenshot.settingsDestination,
                     "Back returns from scrolling screenshot to Screenshot")
        captureRouter.goForward()
        suite.expect(captureRouter.destination == ScreenCaptureTool.scrolling.settingsDestination,
                     "Forward restores scrolling screenshot destination")
    }

    static func run(_ suite: TestSuite) {
        search(suite)
        let isCodeLine: (String) -> Bool = {
            !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//")
        }
        let profileOptions = MediaImageOptions(
            quality: 0.8,
            maxDimension: 1400,
            format: .png,
            stripMetadata: false,
            resizeMode: .exact(width: 900, height: 600, mode: .fit),
            watermark: MediaImageWatermark(kind: .text, text: "Sample", opacity: 0.5),
            renamePattern: MediaImageRenamePattern("{name}-{index}"))
        // MARK: Settings backup

        suite.expect(SettingsBackupSupport.command(in: ["Vorssaint", "--export-settings", "out.plist"])
                == .export(path: "out.plist")
                && SettingsBackupSupport.command(in: ["Vorssaint", "--import-settings", "./-in.plist"])
                == .import(path: "./-in.plist"),
               "the backup flags take the file that follows them")
        suite.expect(SettingsBackupSupport.command(in: ["Vorssaint", "--import-settings"])
                == .missingFile(flag: "--import-settings")
                && SettingsBackupSupport.command(in: ["Vorssaint", "--export-settings", "--selftest"])
                == .missingFile(flag: "--export-settings"),
               "a backup flag without a file is reported rather than treated as one")
        suite.expect(SettingsBackupSupport.command(in: ["Vorssaint"]) == nil
                && SettingsBackupSupport.command(in: ["Vorssaint", "--selftest"]) == nil,
               "a normal launch is not a backup command")

        for flags in [
            ["--import-settings", "--export-settings", "backup.plist"],
            ["--export-settings", "--import-settings", "backup.plist"],
            ["--export-settings", "one.plist", "--export-settings", "two.plist"],
        ] {
            suite.expect(SettingsBackupSupport.command(in: ["Vorssaint"] + flags) == .conflictingFlags,
                         "conflicting or repeated backup flags cannot choose an operation")
        }
        for arguments in [
            ["Vorssaint", "--export-settings", "--uninstall"],
            ["Vorssaint", "--export-settings", "--mouse-acceleration-cleanup"],
            ["Vorssaint", "--export-settings", "--super-key-mapping-cleanup", "capsLock"],
            ["Vorssaint", "--selftest", "--import-settings"],
            ["Vorssaint", "--import-settings", "--export-settings", "backup.plist"],
            ["Vorssaint", "--export-settings", "backup.plist"],
        ] {
            CommandDispatchHost.CommandLine.arguments = arguments
            CommandDispatchHost.SettingsBackup.commands = []
            CommandDispatchHost.run()
            suite.expect(CommandDispatchHost.SettingsBackup.commands
                         == [SettingsBackupSupport.command(in: arguments)!],
                         "the production entry point dispatches backup mode before other modes")
        }
        CommandDispatchHost.CommandLine.arguments = ["Vorssaint", "--super-key-mapping-cleanup", "capsLock"]
        CommandDispatchHost.SettingsBackup.commands = []
        CommandDispatchHost.run()
        suite.expect(CommandDispatchHost.SettingsBackup.commands.isEmpty,
                     "a real cleanup invocation remains on its normal startup path")
        let startup = (try? String(contentsOfFile: "Sources/Vorssaint/main.swift", encoding: .utf8)) ?? ""
        let backupDispatch = startup.range(of: "if let command = SettingsBackupSupport.command(")
        if let migrate = startup.range(of: "Defaults.register()"),
           let overlay = startup.range(of: "SettingsBackup.applyConfigFileAtLaunch()") {
            suite.expect(migrate.lowerBound < overlay.lowerBound,
                         "local preferences migrate before applying a partial startup declaration")
        } else { suite.expect(false, "startup runs local migrations and declarative settings") }
        suite.expect(backupDispatch != nil && ["SuperKeyMappingGuard.", "Defaults.register()",
                     "MouseAccelerationGuard.", "MouseAccelerationService.", "SelfTest.", "Uninstaller."]
            .allSatisfy { name in
                guard let handler = startup.range(of: name), let backupDispatch else { return false }
                return backupDispatch.lowerBound < handler.lowerBound
            }, "backup dispatch precedes every startup handler with side effects")

        let backupKeys = SettingsBackupSupport.exportKeys()
        for reserved in [false, true] {
            let backup = SettingsBackupSupport.payload(appVersion: "test") { key in
                key == DefaultsKey.windowReserveStageManagerSpace ? reserved : nil
            }
            suite.expect(SettingsBackupSupport.sanitizedSettings(from: backup)?[
                DefaultsKey.windowReserveStageManagerSpace] as? Bool == reserved,
                "Stage Manager reservation survives a settings backup round trip")
        }
        let marginBackup = SettingsBackupSupport.payload(appVersion: "test") { key in
            key == DefaultsKey.windowLayoutMarginPercent ? 12.0 : nil
        }
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: marginBackup)?[
            DefaultsKey.windowLayoutMarginPercent] as? Double == 12,
            "custom maximize margin survives a settings backup round trip")
        suite.expect(backupKeys.contains(DefaultsKey.switcherEnabled)
                && backupKeys.contains(DefaultsKey.menuBarCPU)
                && backupKeys.contains(DefaultsKey.language)
                && backupKeys.contains(DefaultsKey.appVolumes)
                && !backupKeys.contains(DefaultsKey.mixerUniversalOutputDevice)
                && backupKeys.contains(DefaultsKey.mixerShowFinder)
                && backupKeys.contains(DefaultsKey.mixerHideInactiveApps)
                && backupKeys.contains(DefaultsKey.keepAwakeActiveIcon)
                && backupKeys.contains(AppFeature.dockPreview.availabilityKey),
               "backup carries preferences, menu bar pins, Keep Awake appearance, language and hub availability, never a session's all-apps output")
        suite.expect(backupKeys.contains(DefaultsKey.launchAtLoginWanted),
               "the launch at login choice travels with the settings backup")
        let islandKeys: Set<String> = [
            DefaultsKey.notchEnabled,
            DefaultsKey.notchShowPlayingMusic,
            DefaultsKey.notchQuickAccessSide,
            DefaultsKey.panelControlNotch,
            AppFeature.notch.availabilityKey,
            AppFeature.notchCalendar.availabilityKey,
        ]
        suite.expect(islandKeys.isSubset(of: backupKeys),
               "island preferences and availability are eligible for export")
        let islandBackup = SettingsBackupSupport.payload(appVersion: "3.4.0-beta.5") { key in
            switch key {
            case DefaultsKey.notchEnabled: return true
            case DefaultsKey.notchShowPlayingMusic: return false
            case DefaultsKey.notchQuickAccessSide: return "controls"
            case DefaultsKey.panelControlNotch: return false
            case AppFeature.notch.availabilityKey: return true
            case AppFeature.notchCalendar.availabilityKey: return false
            default: return nil
            }
        }
        var islandSettings: [String: Any]?
        if let data = try? PropertyListSerialization.data(fromPropertyList: islandBackup,
                                                          format: .xml, options: 0),
           let parsed = try? PropertyListSerialization.propertyList(from: data,
                                                                     options: [], format: nil) as? [String: Any] {
            islandSettings = SettingsBackupSupport.sanitizedSettings(from: parsed)
        }
        suite.expect(islandSettings?[DefaultsKey.notchEnabled] as? Bool == true
                && islandSettings?[DefaultsKey.notchShowPlayingMusic] as? Bool == false
                && islandSettings?[DefaultsKey.notchQuickAccessSide] as? String == "controls"
                && islandSettings?[DefaultsKey.panelControlNotch] as? Bool == false
                && islandSettings?[AppFeature.notch.availabilityKey] as? Bool == true
                && islandSettings?[AppFeature.notchCalendar.availabilityKey] as? Bool == false,
               "a current backup round-trips island settings")
        suite.expect(!SettingsBackupSupport.omitsDynamicIslandSettings(islandSettings ?? [:])
                && islandKeys.isSubset(of: SettingsBackupSupport.keysToClear(
                    whenImporting: islandSettings ?? [:])),
            "a current backup replaces existing island settings")
        let preIslandBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: 1,
            SettingsBackupSupport.appVersionKey: "3.3.5",
            SettingsBackupSupport.settingsKey: [DefaultsKey.switcherEnabled: true],
        ]
        let preIslandSettings = SettingsBackupSupport.sanitizedSettings(from: preIslandBackup) ?? [:]
        let oldKeysToClear = SettingsBackupSupport.keysToClear(whenImporting: preIslandSettings)
        suite.expect(SettingsBackupSupport.omitsDynamicIslandSettings(preIslandSettings)
                && islandKeys.isDisjoint(with: oldKeysToClear)
                && oldKeysToClear.contains(DefaultsKey.switcherEnabled),
               "a pre-island backup leaves local island settings intact while importing other preferences")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.musicBlockPlayReplacement] as? Bool == true
                && backupKeys.contains(DefaultsKey.musicBlockPlayReplacement),
               "replacement playback keeps the current default and its opt-out travels with settings backup")
        let replacementOptOut = SettingsBackupSupport.payload(appVersion: "test") { key in
            key == DefaultsKey.musicBlockPlayReplacement ? false : nil
        }
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: replacementOptOut)?[
                    DefaultsKey.musicBlockPlayReplacement] as? Bool == false,
               "restoring a backup preserves the choice to open the replacement without playing")
        let retiredDisplayBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: SettingsBackupSupport.formatVersion,
            SettingsBackupSupport.settingsKey: [DefaultsKey.notchDisplay: "chosen"],
        ]
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: retiredDisplayBackup)?[DefaultsKey.notchDisplay] as? String
                    == NotchDisplay.automatic.rawValue,
               "a backup with a display mode this version does not offer restores the automatic choice")
        let mainDisplayBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: SettingsBackupSupport.formatVersion,
            SettingsBackupSupport.settingsKey: [DefaultsKey.notchDisplay: NotchDisplay.main.rawValue],
        ]
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: mainDisplayBackup)?[DefaultsKey.notchDisplay] as? String
                    == NotchDisplay.main.rawValue,
               "a backup keeps the main display choice")
        let pointerDisplayBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: SettingsBackupSupport.formatVersion,
            SettingsBackupSupport.settingsKey: [DefaultsKey.notchDisplay: NotchDisplay.pointer.rawValue],
        ]
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: pointerDisplayBackup)?[DefaultsKey.notchDisplay] as? String
                    == NotchDisplay.pointer.rawValue,
               "a backup keeps the choice to follow the pointer, which belongs to no single Mac")
        let allDisplaysBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: SettingsBackupSupport.formatVersion,
            SettingsBackupSupport.settingsKey: [DefaultsKey.notchDisplay: NotchDisplay.all.rawValue],
        ]
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: allDisplaysBackup)?[DefaultsKey.notchDisplay] as? String
                    == NotchDisplay.all.rawValue,
               "a backup keeps the choice of every display")
        suite.expect(backupKeys.contains(DefaultsKey.cleaningModeKeepScreenVisible),
               "the cleaning mode keep screen visible choice travels with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.appearance),
               "the light or dark choice travels with the settings backup")
        suite.expect(Set([
            DefaultsKey.mediaImageResizeKind,
            DefaultsKey.mediaImageResizeWidth,
            DefaultsKey.mediaImageResizeHeight,
            DefaultsKey.mediaImageExactResizeMode,
            DefaultsKey.mediaImageWatermarkKind,
            DefaultsKey.mediaImageWatermarkText,
            DefaultsKey.mediaImageWatermarkPosition,
            DefaultsKey.mediaImageWatermarkOpacity,
            DefaultsKey.mediaImageWatermarkMargin,
            DefaultsKey.mediaImageWatermarkScale,
            DefaultsKey.mediaImageRenamePattern,
            DefaultsKey.mediaImageBackground,
            DefaultsKey.mediaImagePreserveModificationDate,
            DefaultsKey.mediaImageSaveInSubfolder,
            DefaultsKey.mediaImageProfiles,
            DefaultsKey.mediaImageSelectedProfileID,
        ]).isSubset(of: backupKeys),
               "image converter choices and profiles travel with the settings backup")
        suite.expect(!backupKeys.contains(DefaultsKey.mediaImageWatermarkLogoPath),
               "a local watermark file path never travels in a settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.dockClickHide)
                && backupKeys.contains(DefaultsKey.panelControlDockClickHide),
               "Dock hiding and its panel visibility travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.finderRenameEnabled)
                && backupKeys.contains(DefaultsKey.finderRenameShortcut),
               "the Finder rename choice and shortcut travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.finderNewFileEnabled)
                     && backupKeys.contains(DefaultsKey.finderNewFileKinds)
                     && backupKeys.contains(DefaultsKey.finderNewFileCustomItems)
                     && backupKeys.contains(DefaultsKey.finderNewFileItems)
                     && backupKeys.contains(AppFeature.finderNewFile.availabilityKey),
                     "new file choices and availability travel with settings backup")
        let newFileItem = FinderNewFileItem(title: "Report", filename: "Monthly", suffix: "docx",
            template: .init(id: UUID(), name: "source.docx"), enabled: false)
        let newFileItems = FinderNewFileItem.encode([newFileItem] + FinderNewFileItem.defaults(nil))
        let newFileBackup = SettingsBackupSupport.payload(appVersion: "test") { key in
            switch key {
            case DefaultsKey.finderNewFileItems: return newFileItems
            case DefaultsKey.finderNewFileEnabled, AppFeature.finderNewFile.availabilityKey: return true
            default: return nil
            }
        }
        let newFileRestored = SettingsBackupSupport.sanitizedSettings(from: newFileBackup) ?? [:]
        suite.expect(newFileRestored[DefaultsKey.finderNewFileEnabled] as? Bool == true
                     && newFileRestored[AppFeature.finderNewFile.availabilityKey] as? Bool == true
                     && FinderNewFileItem.items(newFileRestored[DefaultsKey.finderNewFileItems] as? String ?? "").first == newFileItem,
                     "new file backup round trips ordered metadata, visibility, and template references")
        suite.expect(backupKeys.contains(DefaultsKey.textSnippets)
                && backupKeys.contains(DefaultsKey.textSnippetsEnabled),
               "snippets travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.windowGestureEnabled)
                && backupKeys.contains(DefaultsKey.windowEdgeSnapEnabled)
                && backupKeys.contains(DefaultsKey.windowEdgeSnapDisabledZones)
                && backupKeys.contains(DefaultsKey.windowEdgeSnapZoneActions)
                && backupKeys.contains(DefaultsKey.windowGestureModifiers)
                && backupKeys.contains(DefaultsKey.windowGestureRaiseWindow)
                && backupKeys.contains(DefaultsKey.windowLayoutShortcutPreviousDisplay)
                && backupKeys.contains(DefaultsKey.windowLayoutShortcutMarginMaximize),
               "window layout choices travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.screenshotScrollingAutoScroll)
                && Defaults.registeredDefaults[DefaultsKey.screenshotScrollingAutoScroll] as? Bool == false,
               "automatic scrolling is optional and travels with the screenshot settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.screenshotFreeze)
                && backupKeys.contains(DefaultsKey.screenshotFullScreenShortcutEnabled)
                && backupKeys.contains(DefaultsKey.screenshotFullScreenShortcut)
                && backupKeys.contains(DefaultsKey.screenshotShowLastRegion)
                && backupKeys.contains(DefaultsKey.screenshotHighlightWindows)
                && backupKeys.contains(DefaultsKey.screenshotToolOrder)
                && backupKeys.contains(DefaultsKey.screenshotToolShortcutsEnabled)
                && backupKeys.contains(DefaultsKey.screenshotLastCaptureShortcutEnabled)
                && backupKeys.contains(DefaultsKey.screenshotLastCaptureShortcut)
                && backupKeys.contains(DefaultsKey.recentCapturesShortcutEnabled)
                && backupKeys.contains(DefaultsKey.recentCapturesShortcut)
                && backupKeys.contains(DefaultsKey.screenshotClipboardShortcutEnabled)
                && backupKeys.contains(DefaultsKey.screenshotClipboardShortcut)
                && backupKeys.contains(DefaultsKey.screenshotPreviewPosition)
                && backupKeys.contains(DefaultsKey.screenshotPreviewTakesFocus)
                && backupKeys.contains(DefaultsKey.screenshotLoupeRememberZoom)
                && backupKeys.contains(DefaultsKey.screenshotLoupeDefaultZoom)
                && backupKeys.contains(DefaultsKey.screenshotLoupeSteppedZoomByDefault)
                && backupKeys.contains(DefaultsKey.panelUtilityScreenshot),
               "screenshot preferences travel with the settings backup")
        suite.expect(!backupKeys.contains(DefaultsKey.screenshotSaveFolder),
               "the chosen screenshot save folder does not travel with the settings backup, being authority on one Mac")
        suite.expect(!backupKeys.contains(DefaultsKey.screenshotLoupeLastZoom),
               "the magnifier's last session zoom stays on its own Mac")
        suite.expect(backupKeys.contains(DefaultsKey.whatsAppDownloadsEnabled)
                && backupKeys.contains(DefaultsKey.whatsAppDownloadsAutomaticEnabled)
                && backupKeys.contains(DefaultsKey.whatsAppDownloadsCategories)
                && backupKeys.contains(DefaultsKey.whatsAppDownloadsRetentionDays)
                && backupKeys.contains(DefaultsKey.whatsAppDownloadsNotify),
               "portable WhatsApp cleanup choices travel with settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.whatsAppOrganizerEnabled)
                && backupKeys.contains(DefaultsKey.whatsAppOrganizerDelayMinutes)
                && backupKeys.contains(DefaultsKey.whatsAppOrganizerCategories)
                && backupKeys.contains(DefaultsKey.whatsAppOrganizerLayout)
                && backupKeys.contains(DefaultsKey.whatsAppOrganizerDuplicateAction),
               "portable WhatsApp organizer choices travel with settings backup")
        suite.expect(!backupKeys.contains(DefaultsKey.whatsAppDownloadsAutomaticStartDate)
                && !backupKeys.contains(DefaultsKey.whatsAppDownloadsLastCleanup)
                && !backupKeys.contains(DefaultsKey.whatsAppDownloadsExclusions)
                && !backupKeys.contains(DefaultsKey.whatsAppDownloadsAccessConfirmed),
               "machine-specific WhatsApp cleanup state never travels")
        suite.expect(!backupKeys.contains(DefaultsKey.whatsAppOrganizerDestinationPath)
                && !backupKeys.contains(DefaultsKey.whatsAppOrganizerRecords)
                && !backupKeys.contains(DefaultsKey.whatsAppOrganizerUndoTransaction)
                && !backupKeys.contains(DefaultsKey.whatsAppOrganizerLastRun),
               "organizer paths, digests and activity never travel to another Mac")
        suite.expect(backupKeys.contains(DefaultsKey.cameraPreviewShortcut)
                && backupKeys.contains(DefaultsKey.cameraPreviewShortcutEnabled)
                && backupKeys.contains(DefaultsKey.panelUtilityCameraPreview),
               "camera preview preferences travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.scratchpadShortcut)
                && backupKeys.contains(DefaultsKey.scratchpadShortcutEnabled)
                && backupKeys.contains(DefaultsKey.scratchpadRetention)
                && backupKeys.contains(DefaultsKey.scratchpadCloseOnClickOutside)
                && backupKeys.contains(DefaultsKey.scratchpadBackgroundOpacity)
                && backupKeys.contains(DefaultsKey.panelUtilityScratchpad)
                // The pad's own text is the user's material, kept in the app's
                // private container instead (issue #1197).
                && !backupKeys.contains(DefaultsKey.scratchpadDocument),
               "scratchpad preferences travel with the settings backup, its text does not")
        suite.expect(backupKeys.contains(DefaultsKey.radialMenuEnabled)
                && backupKeys.contains(DefaultsKey.radialMenuShortcut)
                && backupKeys.contains(DefaultsKey.radialMenuAtPointer)
                && backupKeys.contains(DefaultsKey.radialMenuMouseButton)
                && backupKeys.contains(DefaultsKey.radialMenuActivationMode)
                && backupKeys.contains(DefaultsKey.radialMenuItems)
                && backupKeys.contains(DefaultsKey.panelControlRadialMenu),
               "the radial menu wheel and choices travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.mouseButtonShortcutsEnabled)
                && backupKeys.contains(DefaultsKey.mouseButtonShortcuts)
                && backupKeys.contains(DefaultsKey.mouseSpacesGestureEnabled)
                && backupKeys.contains(DefaultsKey.mouseSpacesGestureButton)
                && backupKeys.contains(DefaultsKey.mouseSpacesGestureFollowsDrag)
                && backupKeys.contains(DefaultsKey.panelControlMouseButtonShortcuts),
               "mouse button shortcuts and the Spaces drag binding travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.mouseClickDebounceEnabled)
                && backupKeys.contains(DefaultsKey.mouseClickDebounceWindowMs)
                && backupKeys.contains(DefaultsKey.panelControlMouseClickDebounce),
               "mouse click debounce preferences travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.mouseAccelerationDisabled)
                && backupKeys.contains(DefaultsKey.panelControlMouseAcceleration),
               "mouse acceleration preferences travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.spacesOrderEnabled)
                && backupKeys.contains(DefaultsKey.panelControlSpacesOrder)
                && !backupKeys.contains(DefaultsKey.spacesOrderRestore)
                && !backupKeys.contains(DefaultsKey.spacesOrderRestartPending),
               "fixed Space order preferences travel with the settings backup, but never the restore state")
        suite.expect(backupKeys.contains(DefaultsKey.linearScrollEnabled)
                && backupKeys.contains(DefaultsKey.linearScrollLines)
                && backupKeys.contains(DefaultsKey.panelControlLinearScroll),
               "linear scrolling preferences travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.scrollSpeedEnabled)
                && backupKeys.contains(DefaultsKey.scrollSpeedModifier)
                && backupKeys.contains(DefaultsKey.scrollSpeedMultiplier),
               "modifier-held scroll speed preferences travel with the settings backup")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.panelControlSmoothScroll] as? Bool == true
                && backupKeys.contains(DefaultsKey.smoothScrollEnabled)
                && backupKeys.contains(DefaultsKey.panelControlSmoothScroll),
               "smooth scrolling is visible when installed and its panel visibility travels with settings backups")
        suite.expect(MouseExceptionScope.allCases.allSatisfy { backupKeys.contains($0.defaultsKey) },
               "the apps each mouse feature leaves alone travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.clipboardHistoryIgnoredApps),
               "the apps the clipboard history skips travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.clipboardHistoryShowSourceAppIcons),
               "the clipboard list source app icons preference travels with the settings backup")
        for value in [false, true] {
            let backup = SettingsBackupSupport.payload(appVersion: "test") { key in
                key == DefaultsKey.clipboardHistoryShowSourceAppIcons ? value : nil
            }
            suite.expect(SettingsBackupSupport.sanitizedSettings(from: backup)?[
                DefaultsKey.clipboardHistoryShowSourceAppIcons] as? Bool == value,
                "the list source app icons choice survives a settings backup round trip: \(value)")
        }
        suite.expect(backupKeys.contains(DefaultsKey.clipboardHistoryLayout),
               "the clipboard history layout travels with the settings backup")
        suite.expect(!backupKeys.contains(DefaultsKey.clipboardHistoryWindowWidth)
                && !backupKeys.contains(DefaultsKey.clipboardHistoryWindowHeight)
                && !backupKeys.contains(DefaultsKey.clipboardHistoryWindowX)
                && !backupKeys.contains(DefaultsKey.clipboardHistoryWindowY),
               "the clipboard window geometry stays on the display where it was chosen")
        suite.expect(backupKeys.contains(DefaultsKey.windowLayoutIgnoredApps),
               "the apps that pause window layout travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.switcherAppRules),
               "per-app switcher rules travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.autoQuitDockApps)
                && Defaults.registeredDefaults[DefaultsKey.autoQuitDockApps] as? [String] == [],
               "menu bar quit opt-ins are portable and start empty")
        let englishAutoQuitDockApps = FeatureStrings.autoQuitDockApps(.enUS)
        for language in AppLanguage.allCases {
            let text = FeatureStrings.autoQuitDockApps(language)
            suite.expect([text.listTitle, text.caption, text.addButton, text.removeButton, text.emptyNote]
                .allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty },
                   "every menu bar quit choice has complete labels in \(language.rawValue)")
            if language != .enUS {
                suite.expect(text.listTitle != englishAutoQuitDockApps.listTitle
                        && text.caption != englishAutoQuitDockApps.caption
                        && text.emptyNote != englishAutoQuitDockApps.emptyNote,
                       "menu bar quit instructions do not fall back to English in \(language.rawValue)")
            }
        }
        suite.expect(Defaults.registeredDefaults[DefaultsKey.finderPasteImageAsFile] as? Bool == false
                && backupKeys.contains(DefaultsKey.finderPasteImageAsFile),
               "pasting copied images as files is opt-in and travels with settings backup")
        suite.expect(Defaults.registeredDefaults[
            DefaultsKey.diskImageInstallerUseUserApplications] as? Bool == false
                && backupKeys.contains(DefaultsKey.diskImageInstallerUseUserApplications),
               "installing disk-image apps for the current user is opt-in and travels with settings backup")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.finderCutPasteShowHUD] as? Bool == true
                && backupKeys.contains(DefaultsKey.finderCutPasteShowHUD),
               "the Finder cut and paste floating panel default is on and travels with settings backup")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.diskImageInstallerTrashesDownload] as? Bool == true
                && Defaults.registeredDefaults[DefaultsKey.diskImageInstallerRevealsApp] as? Bool == false
                && backupKeys.contains(DefaultsKey.diskImageInstallerTrashesDownload)
                && backupKeys.contains(DefaultsKey.diskImageInstallerRevealsApp),
               "the disk image installer keeps trashing downloads by default, reveals apps only on request and both choices travel with settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.windowPreviewExcludedApps)
                && (Defaults.registeredDefaults[DefaultsKey.windowPreviewExcludedApps] as? [String]) == [],
               "the window preview exclusion list starts empty and travels with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.windowMaximizeExcludedApps)
                && (Defaults.registeredDefaults[DefaultsKey.windowMaximizeExcludedApps] as? [String]) == [],
               "the green button exception list starts empty and travels with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.switcherPreviewExcludedApps)
                && (Defaults.registeredDefaults[DefaultsKey.switcherPreviewExcludedApps] as? [String]) == [],
               "the switcher's own paused apps start empty and travel with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.panelShowToggles)
                && backupKeys.contains(DefaultsKey.panelToggleOrder)
                && backupKeys.contains(DefaultsKey.panelToggleDarkMode)
                && backupKeys.contains(DefaultsKey.panelToggleKeyboardLight)
                && backupKeys.contains(DefaultsKey.panelToggleMicMute),
               "the quick toggles layout travels with the settings backup")
        suite.expect(backupKeys.contains(DefaultsKey.panelShowFanControl)
                && backupKeys.contains(DefaultsKey.fanControlMode)
                && backupKeys.contains(DefaultsKey.fanControlCoolingLevel)
                && backupKeys.contains(DefaultsKey.fanControlCurves)
                && backupKeys.contains(DefaultsKey.menuBarFanSpeed)
                && backupKeys.contains(DefaultsKey.fanControlResume)
                && !backupKeys.contains(DefaultsKey.fanControlRecoveryNeeded)
                && !backupKeys.contains(DefaultsKey.fanControlUnregisterPending)
                && !backupKeys.contains(DefaultsKey.fanControlHelperVersion)
                && !backupKeys.contains(DefaultsKey.fanControlResumeConfiguration),
               "fan display and cooling preferences travel while helper recovery state stays on one Mac")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.fanControlResume] as? Bool == false,
               "resuming fan control after a restart or sleep is opt-in")
        suite.expect(backupKeys.contains(DefaultsKey.screenshotSharingEnabled),
               "the temporary screenshot links preference travels with settings backup")
        suite.expect(!backupKeys.contains(DefaultsKey.clipboardHistoryEntries)
                && !backupKeys.contains(DefaultsKey.shelfItems)
                && !backupKeys.contains(DefaultsKey.sleepDisabledFlag)
                && !backupKeys.contains(DefaultsKey.keepAwakeSessionEnd)
                && !backupKeys.contains(DefaultsKey.micMuteActive)
                && !backupKeys.contains(DefaultsKey.micMuteReleasePending)
                && SettingsBackupSupport.machineStateKeys.contains(DefaultsKey.micMuteReleasedUIDs)
                && !backupKeys.contains(DefaultsKey.micMuteReleasedUIDs)
                && !backupKeys.contains(DefaultsKey.micMuteSavedVolumes)
                && !backupKeys.contains(DefaultsKey.micMuteSavedChannelVolumes)
                && !backupKeys.contains(DefaultsKey.micMutePendingLegacyControls)
                && SettingsBackupSupport.machineStateKeys.contains(DefaultsKey.micMuteMixerHandoffUID)
                && !backupKeys.contains(DefaultsKey.micMuteMixerHandoffUID)
                && !backupKeys.contains(DefaultsKey.micMuteManualCheckNeeded)
                && !backupKeys.contains(DefaultsKey.micMuteSavedControls)
                && !backupKeys.contains(DefaultsKey.micMuteProtectedChannels)
                && !backupKeys.contains(DefaultsKey.micMuteMutedDevices)
                && !backupKeys.contains(DefaultsKey.cleanerLastAutoRun)
                && !backupKeys.contains(DefaultsKey.statusItemPlacementGeneration)
                && !backupKeys.contains(DefaultsKey.displaysSwitchedOff)
                && !backupKeys.contains(DefaultsKey.displaysSwitchedOffFingerprints)
                && !backupKeys.contains(DefaultsKey.screenshotSharingDeveloperEndpoint),
               "backup never carries private content, live state or machine markers")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.displaysSwitchedOff] == nil,
               "a display switched off is a repair note for this machine, not a setting")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.displaysSwitchedOffFingerprints] == nil,
               "saved display identities stay in machine recovery state, not registered preferences")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.startupDidNotFinish] == nil,
               "a start that did not finish is a note for this machine, not a setting")

        // A stored shortcut is text on disk and can arrive edited or through
        // an imported settings file, so the number is checked before it ever
        // reaches an API that takes a narrower type.
        suite.expect(GlobalShortcut(storageValue: "command:-1") == nil,
               "a negative key code never becomes a shortcut")
        suite.expect(GlobalShortcut(storageValue: "command:99999999") == nil,
               "a key code past the end of the range never becomes a shortcut")
        suite.expect(GlobalShortcut(storageValue: "command:\(Int64.min)") == nil,
               "the smallest possible number never becomes a shortcut")
        suite.expect(!GlobalShortcut(keyCode: -1, modifiers: [.command]).isValid
                && !GlobalShortcut(keyCode: 70000, modifiers: [.command]).isValid,
               "a shortcut built with a number out of range is not valid")
        suite.expect(GlobalShortcut(keyCode: -1, modifiers: [.command]).carbonKeyCode == 0,
               "a number out of range converts to nothing instead of trapping")
        suite.expect(GlobalShortcut(storageValue: "control+option+command:40") != nil,
               "an ordinary stored shortcut still reads back")
        suite.expect(!backupKeys.contains(DefaultsKey.startupDidNotFinish),
               "the backup never carries a note about a start that did not finish")
        suite.expect(backupKeys.contains(DefaultsKey.hasOnboarded)
                && backupKeys.contains(DefaultsKey.featuresOnboardingVersion)
                && backupKeys.contains(DefaultsKey.lastUpdateIntroVersion)
                && backupKeys.contains(DefaultsKey.brightnessUpdatePromptState),
               "a restored Mac does not replay onboarding or the intros already seen")
        let backupPayload = SettingsBackupSupport.payload(appVersion: "test") { key in
            key == DefaultsKey.switcherEnabled ? true : nil
        }
        suite.expect(backupPayload[SettingsBackupSupport.formatVersionKey] as? Int
                == SettingsBackupSupport.formatVersion,
               "backup envelope carries the format version")
        let roundTrip = SettingsBackupSupport.sanitizedSettings(from: backupPayload)
        suite.expect(roundTrip?[DefaultsKey.switcherEnabled] as? Bool == true,
               "a backup round-trips its settings")
        let autoQuitBackup = SettingsBackupSupport.payload(appVersion: "test") { key in
            switch key {
            case DefaultsKey.autoQuitEnabled: return true
            case DefaultsKey.autoQuitExceptions: return ["com.example.keep-running"]
            case DefaultsKey.autoQuitDockApps: return ["com.example.menu-bar"]
            default: return nil
            }
        }
        var restoredAutoQuitSettings: [String: Any]?
        if let data = try? PropertyListSerialization.data(fromPropertyList: autoQuitBackup,
                                                          format: .xml, options: 0),
           let parsed = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
           let payload = parsed as? [String: Any] {
            restoredAutoQuitSettings = SettingsBackupSupport.sanitizedSettings(from: payload)
        }
        suite.expect(restoredAutoQuitSettings?[DefaultsKey.autoQuitEnabled] as? Bool == true
                && restoredAutoQuitSettings?[DefaultsKey.autoQuitExceptions] as? [String]
                    == ["com.example.keep-running"]
                && restoredAutoQuitSettings?[DefaultsKey.autoQuitDockApps] as? [String]
                    == ["com.example.menu-bar"],
               "the exported plist preserves explicit menu bar opt-ins independently of keep-running exceptions")
        let oldAutoQuitBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: 1,
            SettingsBackupSupport.appVersionKey: "3.4.2",
            SettingsBackupSupport.settingsKey: [
                DefaultsKey.autoQuitEnabled: true,
                DefaultsKey.autoQuitExceptions: ["com.example.keep-running"],
            ] as [String: Any],
        ]
        let oldAutoQuitSettings = SettingsBackupSupport.sanitizedSettings(from: oldAutoQuitBackup)
        suite.expect(oldAutoQuitSettings != nil
                && oldAutoQuitSettings?[DefaultsKey.autoQuitDockApps] == nil
                && SettingsBackupSupport.keysToClear(whenImporting: oldAutoQuitSettings ?? [:])
                    .contains(DefaultsKey.autoQuitDockApps)
                && Defaults.registeredDefaults[DefaultsKey.autoQuitDockApps] as? [String] == [],
               "restoring an older backup clears prior menu bar opt-ins and falls back to an empty list")
        suite.expect(oldAutoQuitSettings?[DefaultsKey.autoQuitExceptions] as? [String]
                == ["com.example.keep-running"],
               "restoring an older backup does not reinterpret keep-running exceptions as quit opt-ins")
        let malformedDockAppLists: [Any] = ["com.example.menu-bar", [1], ["com.example.menu-bar": true]]
        for malformedDockApps in malformedDockAppLists {
            let malformed = SettingsBackupSupport.sanitizedSettings(from: [
                SettingsBackupSupport.formatVersionKey: 1,
                SettingsBackupSupport.settingsKey: [DefaultsKey.autoQuitDockApps: malformedDockApps],
            ])
            suite.expect(malformed?[DefaultsKey.autoQuitDockApps] == nil,
                   "a menu bar opt-in list with the wrong shape is dropped on import")
        }
        var logoProfileOptions = profileOptions
        logoProfileOptions.watermark = MediaImageWatermark(kind: .textAndLogo,
                                                           text: "Portable",
                                                           logoPath: "/Users/private/Brand.png")
        let logoProfilesRaw = String(data: try! JSONEncoder().encode([
            MediaImageProfile(id: "logo", name: "Logo", options: logoProfileOptions),
        ]), encoding: .utf8)!
        let portableMediaBackup = SettingsBackupSupport.payload(appVersion: "test") { key in
            switch key {
            case DefaultsKey.mediaImageWatermarkLogoPath: return "/Users/private/Brand.png"
            case DefaultsKey.mediaImageWatermarkKind: return MediaImageWatermarkKind.textAndLogo.rawValue
            case DefaultsKey.mediaImageWatermarkText: return "Portable"
            case DefaultsKey.mediaImageProfiles: return logoProfilesRaw
            default: return nil
            }
        }
        let portableMediaSettings = SettingsBackupSupport.sanitizedSettings(from: portableMediaBackup)
        let portableProfiles = (portableMediaSettings?[DefaultsKey.mediaImageProfiles] as? String)
            .flatMap { $0.data(using: .utf8) }
            .flatMap { try? JSONDecoder().decode([MediaImageProfile].self, from: $0) }
        suite.expect(portableMediaSettings?[DefaultsKey.mediaImageWatermarkLogoPath] == nil
               && portableMediaSettings?[DefaultsKey.mediaImageWatermarkKind] as? String
                    == MediaImageWatermarkKind.text.rawValue
               && portableProfiles?.first?.options.watermark.logoPath.isEmpty == true
               && portableProfiles?.first?.options.watermark.kind == .text,
               "media backups remove local logo paths while preserving portable watermark text")
        // A mouse exception list holds bundle ids and, since issue #1009, the
        // resolved path of a program that has none. The path carries the short
        // username and names nothing on another Mac, and `valueLooksRight`
        // cannot see it: ["com.apple.Safari", "/Users/.../java"] is a perfectly
        // good [String]. Driven from allCases, so a scope that renames its key
        // or two scopes that come to share one stay covered.
        let localJavaPath = "/Users/tester/Library/Application Support/RuntimeLauncher"
            + "/java/jre-legacy/zulu-8.jre/Contents/Home/bin/java"
        let exceptionKeys = Set(MouseExceptionScope.allCases.map(\.defaultsKey))
        let windowLayoutKey = DefaultsKey.windowLayoutIgnoredApps
        for apps in [["com.apple.Safari", localJavaPath], [localJavaPath],
                     ["com.apple.Safari", "com.apple.Terminal"], []] {
            let expected = apps.filter { $0 != localJavaPath }
            let backup = SettingsBackupSupport.payload(appVersion: "test") { key in
                key == windowLayoutKey ? apps : nil
            }
            suite.expect((backup[SettingsBackupSupport.settingsKey] as? [String: Any])?[
                        windowLayoutKey] as? [String] == expected,
                   "window layout exports bundle IDs only, keeping an emptied list")
            let imported = SettingsBackupSupport.sanitizedSettings(from: [
                SettingsBackupSupport.formatVersionKey: SettingsBackupSupport.formatVersion,
                SettingsBackupSupport.settingsKey: [windowLayoutKey: apps],
            ])
            suite.expect(imported?[windowLayoutKey] as? [String] == expected,
                   "window layout rejects executable paths from incoming backups")
        }
        for restoredApps: [String]? in [["com.apple.Safari"], [], nil] {
            let restored = SettingsBackupSupport.restoredExceptionList(
                restored: restoredApps ?? [], carried: [localJavaPath])
            suite.expect(restored == (restoredApps ?? []) + [localJavaPath],
                   "window layout preserves local paths for populated, empty and missing backup lists")
            suite.expect(SettingsBackupSupport.restoredExceptionList(
                restored: restored, carried: [localJavaPath]) == restored,
                   "repeated window layout restores do not duplicate local paths")
        }
        suite.expect(Set(SettingsBackupSupport.thumbnailPauseListKeys)
                == [DefaultsKey.windowPreviewExcludedApps, DefaultsKey.switcherPreviewExcludedApps],
               "both thumbnail pause lists are treated as holding machine-local paths")
        for key in SettingsBackupSupport.thumbnailPauseListKeys {
            let backup = SettingsBackupSupport.payload(appVersion: "test") { requested in
                requested == key ? ["com.apple.Safari", localJavaPath] : nil
            }
            let imported = SettingsBackupSupport.sanitizedSettings(from: [
                SettingsBackupSupport.formatVersionKey: SettingsBackupSupport.formatVersion,
                SettingsBackupSupport.settingsKey: [key: ["com.apple.Safari", localJavaPath]],
            ])
            suite.expect((backup[SettingsBackupSupport.settingsKey] as? [String: Any])?[key] as? [String]
                    == ["com.apple.Safari"] && imported?[key] as? [String] == ["com.apple.Safari"],
                   "\(key) exports and imports bundle IDs only, never this Mac's paths")
        }
        let mixedExceptionBackup = SettingsBackupSupport.payload(appVersion: "test") { key in
            exceptionKeys.contains(key) ? ["com.apple.Safari", localJavaPath] : nil
        }
        let exportedExceptions = mixedExceptionBackup[SettingsBackupSupport.settingsKey] as? [String: Any]
        suite.expect(!exceptionKeys.isEmpty
                && exceptionKeys.allSatisfy { exportedExceptions?[$0] as? [String] == ["com.apple.Safari"] },
               "every mouse exception list exports its bundle ids and drops the machine-local paths")
        let handEditedExceptions = SettingsBackupSupport.sanitizedSettings(from: [
            SettingsBackupSupport.formatVersionKey: SettingsBackupSupport.formatVersion,
            SettingsBackupSupport.settingsKey: Dictionary(uniqueKeysWithValues:
                exceptionKeys.map { ($0, ["com.apple.Safari", localJavaPath] as Any) }),
        ])
        suite.expect(exceptionKeys.allSatisfy {
                    handEditedExceptions?[$0] as? [String] == ["com.apple.Safari"]
               },
               "a hand-edited backup cannot restore a machine-local path into an exception list")
        // The complement, so the filter cannot be mutated into dropping the
        // whole list and stay green.
        let bundleOnlyBackup = SettingsBackupSupport.payload(appVersion: "test") { key in
            key == MouseExceptionScope.smoothScroll.defaultsKey
                ? ["com.apple.Safari", "com.apple.Terminal"] : nil
        }
        suite.expect((bundleOnlyBackup[SettingsBackupSupport.settingsKey] as? [String: Any])?[
                    MouseExceptionScope.smoothScroll.defaultsKey] as? [String]
                    == ["com.apple.Safari", "com.apple.Terminal"],
               "an exception list of only bundle ids survives a backup unchanged")
        // Filtering the export is only half the job: applying a backup clears
        // every exported key before writing the file's values, and the file no
        // longer carries the path half -- so a restore would delete those
        // entries, including on the Mac the backup came from. The two halves
        // of carrying them across are pure, so they are asserted directly.
        suite.expect(SettingsBackupSupport.pathIdentities(
                    in: ["com.apple.Safari", localJavaPath, "com.apple.Terminal"]) == [localJavaPath],
               "only the machine-local paths are carried across a settings restore")
        suite.expect(SettingsBackupSupport.restoredExceptionList(
                    restored: ["com.apple.Safari"], carried: [localJavaPath])
                    == ["com.apple.Safari", localJavaPath],
               "a restore puts the machine-local entries back beside the restored bundle ids")
        suite.expect(SettingsBackupSupport.restoredExceptionList(
                    restored: ["com.apple.Safari", localJavaPath], carried: [localJavaPath])
                    == ["com.apple.Safari", localJavaPath],
               "applying the same backup twice does not double a carried path")
        // SettingsBackup.swift is not in the test binary, and the fix is an
        // ORDER: capture before the clear, put back after the write. Either
        // one moved leaves the code present and the entries still deleted.
        // Strip comments before asserting: "X appears before Y" would otherwise
        // be satisfied by a doc comment mentioning either.
        let backupServiceLines = ((try? String(
            contentsOfFile: "Sources/Vorssaint/Services/SettingsBackup.swift",
            encoding: .utf8)) ?? "").components(separatedBy: "\n")
        let captureAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("SettingsBackupSupport.pathIdentities(")
        }
        let clearAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("defaults.removeObject(forKey: key)")
        }
        let windowLayoutCaptureAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("let windowLayoutPaths = SettingsBackupSupport.pathIdentities(")
        }
        let windowLayoutPutBackAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("carried: windowLayoutPaths), forKey: DefaultsKey.windowLayoutIgnoredApps)")
        }
        let putBackAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("SettingsBackupSupport.restoredExceptionList(")
        }
        let writeAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("defaults.set(value, forKey: key)")
        }
        suite.expect(windowLayoutCaptureAt != nil && windowLayoutPutBackAt != nil
                && clearAt != nil && writeAt != nil
                && windowLayoutCaptureAt! < clearAt! && writeAt! < windowLayoutPutBackAt!,
               "window layout paths are captured before clearing and restored after backup values")
        suite.expect([captureAt, clearAt, putBackAt, writeAt].allSatisfy { $0 != nil }
                && captureAt! < clearAt! && writeAt! < putBackAt!,
               "a settings restore reads the machine-local entries before clearing "
                   + "and writes them back after the file's values")
        let thumbnailCaptureAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("SettingsBackupSupport.thumbnailPauseListKeys")
        }
        suite.expect(thumbnailCaptureAt != nil && clearAt != nil && thumbnailCaptureAt! < clearAt!,
               "the thumbnail pause lists' machine-local entries are read before a restore clears them")
        suite.expect(SettingsBackupSupport.sharedSwitcherPauseList(in: [
                    DefaultsKey.windowPreviewExcludedApps: ["com.apple.Safari"]]) == ["com.apple.Safari"]
                && SettingsBackupSupport.sharedSwitcherPauseList(in: [
                    DefaultsKey.windowPreviewExcludedApps: ["com.apple.Safari"],
                    DefaultsKey.switcherPreviewExcludedApps: [String]()]) == nil,
               "a backup from before the switcher kept its own paused apps gives it Dock Preview's list")
        let sharedPauseAt = backupServiceLines.firstIndex {
            isCodeLine($0) && $0.contains("SettingsBackupSupport.sharedSwitcherPauseList(")
        }
        suite.expect([sharedPauseAt, writeAt, putBackAt].allSatisfy { $0 != nil }
                && writeAt! < sharedPauseAt! && sharedPauseAt! < putBackAt!,
               "a restore copies an old backup's shared paused apps before this Mac's paths go back")
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: [SettingsBackupSupport.settingsKey: [String: Any]()]) == nil,
               "a file without the version envelope is rejected")
        let tampered: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: 1,
            SettingsBackupSupport.settingsKey: ["evilKey": "x", DefaultsKey.autoQuitEnabled: true,
                                                DefaultsKey.micMuteMixerHandoffUID: "another-microphone",
                                                DefaultsKey.micMuteReleasedUIDs: ["another-microphone"],
                                                DefaultsKey.keepAwakeSessionEnd: ["end": 0.0, "minutes": 0]] as [String: Any],
        ]
        let filteredImport = SettingsBackupSupport.sanitizedSettings(from: tampered)
        suite.expect(filteredImport?["evilKey"] == nil
                && filteredImport?[DefaultsKey.micMuteMixerHandoffUID] == nil
                && filteredImport?[DefaultsKey.micMuteReleasedUIDs] == nil
                && filteredImport?[DefaultsKey.keepAwakeSessionEnd] == nil
                && filteredImport?[DefaultsKey.autoQuitEnabled] as? Bool == true,
               "unknown keys, microphone recovery state and live Keep Awake sessions are dropped on import")
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: [
            SettingsBackupSupport.formatVersionKey: 99,
            SettingsBackupSupport.settingsKey: [String: Any](),
        ]) == nil, "a future format version is rejected")
        suite.expect(SettingsBackupSupport.formatVersion(from: [SettingsBackupSupport.formatVersionKey: 1]) == 1
                && SettingsBackupSupport.formatVersion(from: [SettingsBackupSupport.formatVersionKey: NSNumber(value: 1)]) == 1
                && SettingsBackupSupport.formatVersion(from: [SettingsBackupSupport.formatVersionKey: "1"]) == 1
                && SettingsBackupSupport.formatVersion(from: [SettingsBackupSupport.formatVersionKey: " 1 \n"]) == 1
                && SettingsBackupSupport.formatVersion(from: [SettingsBackupSupport.formatVersionKey: "invalid"]) == nil,
               "backup format version accepts integer, NSNumber and string representations")
        let stringVersionBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: "1",
            SettingsBackupSupport.settingsKey: [
                DefaultsKey.smoothScrollStep: 60,
            ] as [String: Any],
        ]
        suite.expect(SettingsBackupSupport.sanitizedSettings(from: stringVersionBackup)?[DefaultsKey.smoothScrollStep] as? Int == 60,
               "a backup with a string-encoded format version restores correctly")

        // MARK: Settings file (issue #497)
        SettingsFileTests.run(suite)
        let configHome = URL(fileURLWithPath: "/Users/someone", isDirectory: true)
        let configPath: ([String: String], Bool) -> String = {
            SettingsBackupSupport.configFileURL(environment: $0, home: configHome, isDeveloperBuild: $1).path
        }
        suite.expect(configPath([:], false) == "/Users/someone/.config/vorssaint/settings.plist",
               "without XDG_CONFIG_HOME the settings file lives in ~/.config")
        suite.expect(configPath(["XDG_CONFIG_HOME": "/Users/someone/dotfiles"], false)
                == "/Users/someone/dotfiles/vorssaint/settings.plist",
               "an absolute XDG_CONFIG_HOME holds the settings file")
        suite.expect(configPath(["XDG_CONFIG_HOME": ""], false) == configPath([:], false)
                && configPath(["XDG_CONFIG_HOME": "dotfiles"], false) == configPath([:], false),
               "an empty or relative XDG_CONFIG_HOME is ignored, as the XDG spec asks")
        suite.expect(configPath([:], true) == "/Users/someone/.config/vorssaint-dev/settings.plist",
               "the Developer build never reads the official app's settings file")
        let binary = "/Applications/Vorssaint.app/Contents/MacOS/Vorssaint"
        suite.expect(SettingsBackupSupport.appliesConfigFile(arguments: [binary])
                && SettingsBackupSupport.appliesConfigFile(arguments: [binary, "-NSDocumentRevisionsDebugMode", "YES"]),
               "a plain launch applies the settings file")
        suite.expect(["--uninstall", "--selftest", "--mouse-acceleration-cleanup",
                      SuperKeyMappingGuard.cleanupArgument, SettingsBackupSupport.importFlag].allSatisfy {
                    !SettingsBackupSupport.appliesConfigFile(arguments: [binary, $0])
                }, "cleanup, diagnostic and backup modes never apply the settings file")
        let localLogo: [String: Any] = [
            DefaultsKey.mediaImageWatermarkKind: MediaImageWatermarkKind.logo.rawValue,
        ]
        suite.expect(SettingsBackupSupport.keepingLocalMediaLogos(
                    [DefaultsKey.mediaImageWatermarkKind: MediaImageWatermarkKind.off.rawValue],
                    local: localLogo)[DefaultsKey.mediaImageWatermarkKind] as? String
                == MediaImageWatermarkKind.logo.rawValue,
               "a file exported on this Mac keeps its local logo watermark")
        suite.expect(SettingsBackupSupport.keepingLocalMediaLogos(
                    [DefaultsKey.mediaImageWatermarkKind: MediaImageWatermarkKind.text.rawValue],
                    local: localLogo)[DefaultsKey.mediaImageWatermarkKind] as? String
                == MediaImageWatermarkKind.text.rawValue,
               "a watermark the file chose itself still wins over the local logo")
        // A backup file can be edited by hand, and a value of the wrong shape
        // would reach code that trusts its own settings.
        let wrongShapes: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: 1,
            SettingsBackupSupport.settingsKey: [
                DefaultsKey.smoothScrollEnabled: "yes please",
                DefaultsKey.monitorInterval: "soon",
                DefaultsKey.smoothScrollStep: 60,
                DefaultsKey.switcherAppRules: "not a rule dictionary",
            ] as [String: Any],
        ]
        let shapeChecked = SettingsBackupSupport.sanitizedSettings(from: wrongShapes)
        suite.expect(shapeChecked?[DefaultsKey.smoothScrollEnabled] == nil,
               "text where a switch belongs is dropped on import")
        suite.expect(shapeChecked?[DefaultsKey.monitorInterval] == nil,
               "text where a number belongs is dropped on import")
        suite.expect(shapeChecked?[DefaultsKey.switcherAppRules] == nil,
               "text where a per-app rule dictionary belongs is dropped on import")
        suite.expect(shapeChecked?[DefaultsKey.smoothScrollStep] as? Int == 60,
               "a value of the right shape still restores")
        let bridgedInput: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: 1,
            SettingsBackupSupport.settingsKey: [
                DefaultsKey.switcherEnabled: 1,
                DefaultsKey.monitorInterval: true,
                DefaultsKey.dockPreviewBackgroundOpacity: true,
                DefaultsKey.smoothScrollStep: 60,
                DefaultsKey.scratchpadBackgroundOpacity: 0.5,
                DefaultsKey.smoothScrollExceptions: [1],
                DefaultsKey.autoQuitExceptions: ["com.example.editor"],
                DefaultsKey.switcherAppRules: ["com.example.editor": 1],
                DefaultsKey.mouseButtonShortcuts: ["4": "command:0"],
            ] as [String: Any],
        ]
        var bridgedSettings: [String: Any]?
        if let data = try? PropertyListSerialization.data(fromPropertyList: bridgedInput,
                                                          format: .binary,
                                                          options: 0),
           let parsed = try? PropertyListSerialization.propertyList(from: data,
                                                                     options: [],
                                                                     format: nil),
           let payload = parsed as? [String: Any] {
            bridgedSettings = SettingsBackupSupport.sanitizedSettings(from: payload)
        }
        suite.expect(bridgedSettings?[DefaultsKey.switcherEnabled] == nil
                && bridgedSettings?[DefaultsKey.monitorInterval] == nil
                && bridgedSettings?[DefaultsKey.dockPreviewBackgroundOpacity] == nil,
               "property-list numbers and booleans do not cross scalar setting types")
        suite.expect(bridgedSettings?[DefaultsKey.smoothScrollExceptions] == nil
                && bridgedSettings?[DefaultsKey.switcherAppRules] == nil,
               "wrong collection element types are dropped on import")
        suite.expect(bridgedSettings?[DefaultsKey.smoothScrollStep] as? Int == 60
                && bridgedSettings?[DefaultsKey.scratchpadBackgroundOpacity] as? Double == 0.5
                && bridgedSettings?[DefaultsKey.autoQuitExceptions] as? [String]
                    == ["com.example.editor"]
                && bridgedSettings?[DefaultsKey.mouseButtonShortcuts] as? [String: String]
                    == ["4": "command:0"],
               "property-list values of the declared scalar and collection types still restore")
        let switcherRulesBackup: [String: Any] = [
            SettingsBackupSupport.formatVersionKey: 1,
            SettingsBackupSupport.settingsKey: [
                DefaultsKey.switcherAppRules: [
                    "com.example.editor": SwitcherAppRule.windowsOnly.rawValue,
                ] as [String: Any],
            ] as [String: Any],
        ]
        let restoredSwitcherRules = SettingsBackupSupport.sanitizedSettings(from: switcherRulesBackup)?[
            DefaultsKey.switcherAppRules
        ] as? [String: Any]
        suite.expect(restoredSwitcherRules?["com.example.editor"] as? String
                == SwitcherAppRule.windowsOnly.rawValue,
               "per-app Switcher rules keep their bundle identity and behavior through backup import")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.preciseVolumeRollerEnabled] as? Bool == false,
               "precise volume roller is opt-in")

    }
}
