// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Monitor, Fan control, and the tools with a window of their own.
extension Catalog {
    static func system(_ c: CatalogContext) -> [Tool] {
        [monitor(c), fans(c), uninstaller(c), processes(c),
         Tool("portManager", .work, c.title(.portManager), c.line(.portManager),
              features: [.portManager], opens: .window(.portManager)),
         cleaner(c),
         Tool("homebrew", .work, c.title(.homebrew), c.line(.homebrew),
              features: [.homebrew], opens: .window(.homebrew), settings: [
                Setting("homebrew.dependencies", c.s.homebrewGroupDependencies,
                        .toggle(DefaultsKey.homebrewGroupDependencies), tier: .core)
              ]),
         appUpdates(c),
         Tool("media", .work, c.title(.mediaTools), c.line(.mediaTools),
              features: [.mediaTools], opens: .window(.media))]
    }

    private static func monitor(_ c: CatalogContext) -> Tool {
        let s = c.s
        let parts: [AppFeature] = [.monitorCPU, .monitorGPU, .monitorMemory, .monitorNetwork,
                                   .monitorDisk, .monitorPower, .connectedDevices]
        let alerts = FeatureStrings.monitorAlerts(c.language)
        let layout = FeatureStrings.monitorLayout(c.language)
        let d = UserDefaults.standard
        // Leave unavailable sensors' preferences alone.
        let keys = { () -> [String] in
            AppFeature.monitorAlertPairs.filter { pair in
                pair.feature.isAvailable && (pair.feature != .monitorPower || PowerSampler.hasInternalBattery)
            }.map(\.key)
        }
        let sensors = parts.map { part in
            Setting("monitor.\(part.rawValue)", c.title(part), .feature(part))
        }
        return Tool("monitor", .system, s.tabMonitor, s.obStepMonitorBody, features: parts, pages: [.monitor], settings: [
            Setting("monitor.parts", c.hub.tabFeatures, .page(sensors), tier: .core, worksWhileOff: true),
            Setting("monitor.alerts", alerts.section, .toggle(get: {
                keys().contains { d.bool(forKey: $0) }
            }, set: { on in
                let available = keys()
                if on {
                    let saved = (d.stringArray(forKey: DefaultsKey.monitorAlertSavedKeys) ?? [])
                        .filter { available.contains($0) }
                    let targets = saved.isEmpty ? available : saved
                    for key in targets { d.set(true, forKey: key) }
                } else {
                    let active = available.filter { d.bool(forKey: $0) }
                    if !active.isEmpty { d.set(active, forKey: DefaultsKey.monitorAlertSavedKeys) }
                    for key in available { d.set(false, forKey: key) }
                }
            }), tier: .core, note: keys().contains { d.bool(forKey: $0) } && keys().contains { !d.bool(forKey: $0) }
                        ? c.t.custom : nil,
                    links: [FeatureSettingsDestination(.monitor, sectionAnchor: .monitorAlerts)],
                    enabled: !keys().isEmpty, changed: { MonitorAlertService.shared.syncWithPreferences() }),
            Setting("monitor.interval", s.monitorIntervalLabel, .choice(int: DefaultsKey.monitorInterval, [
                Choice("1", s.monitorInterval1), Choice("2", s.monitorInterval2), Choice("5", s.monitorInterval5)
            ]), tier: .core),
            Setting("monitor.temperature", s.temperatures, .choice(DefaultsKey.temperatureUnit, [
                Choice(TemperatureUnit.celsius.rawValue, "°C"), Choice(TemperatureUnit.fahrenheit.rawValue, "°F")
            ]), tier: .core),
            Setting("monitor.speed", layout.networkSpeedUnit, .choice(DefaultsKey.networkSpeedUnit, [
                Choice(NetworkSpeedUnit.bytes.rawValue, "MB/s"), Choice(NetworkSpeedUnit.bits.rawValue, "Mbps")
            ]), tier: .core, feature: .monitorNetwork),
            Setting("monitor.limits", alerts.section, .custom { MonitorAlertsControls(compact: false) },
                    section: alerts.section, keywords: [alerts.cpuThreshold, alerts.diskThreshold, alerts.batteryThreshold]),
            Setting("monitor.memoryMetric", s.monitorMemoryMetricLabel, .choice(DefaultsKey.monitorMemoryMetric, [
                Choice("used", s.memoryMetricUsed), Choice("app", s.memoryMetricApp)
            ]), section: layout.shared, feature: .monitorMemory)
        ])
    }

    private static func fans(_ c: CatalogContext) -> Tool {
        let fan = FeatureStrings.fanControl(c.language)
        return Tool("fanControl", .system, fan.title, fan.settingsCaption, features: [.fanControl], settings: [
            Setting("fanControl.panel", fan.showInPanel, .toggle(DefaultsKey.panelShowFanControl),
                    tier: .core, note: c.s.betaFeatureWarning,
                    links: [FeatureSettingsDestination(.monitor, sectionAnchor: .fanControl)])
        ])
    }

    private static func uninstaller(_ c: CatalogContext) -> Tool {
        Tool("uninstaller", .work, c.title(.uninstaller), c.line(.uninstaller),
             features: [.uninstaller], opens: .window(.uninstaller), settings: [
                Setting("uninstaller.trash", c.s.uninstallerWatchTrashToggle,
                        .toggle(DefaultsKey.uninstallerWatchesTrash), tier: .core,
                        changed: { TrashAppWatcher.shared.syncWithPreferences() }),
                Setting("uninstaller.commandBar", c.s.uninstallerCommandBarToggle,
                        .toggle(DefaultsKey.uninstallerCommandBarEnabled), tier: .core)
             ])
    }

    private static func processes(_ c: CatalogContext) -> Tool {
        let text = FeatureStrings.killProcess(c.language)
        return Tool("killProcess", .work, c.title(.killProcess), c.line(.killProcess),
                    features: [.killProcess], opens: .window(.killProcess), settings: [
            Setting("killProcess.group", text.groupToggle, .toggle(
                get: { UserDefaults.standard.bool(forKey: DefaultsKey.killProcessGroupRelated) },
                set: { KillProcessService.shared.setGroupRelated($0) }), tier: .core),
            Setting("killProcess.commandBar", text.commandBarToggle,
                    .toggle(DefaultsKey.killProcessCommandBarEnabled), tier: .core)
        ])
    }

    private static func cleaner(_ c: CatalogContext) -> Tool {
        let s = c.s
        let wa = FeatureStrings.whatsAppDownloads(c.language)
        return Tool("cleaner", .work, c.title(.cleaner), c.line(.cleaner),
                    features: [.cleaner], opens: .window(.cleaner), settings: [
            Setting("cleaner.schedule", s.cleanerScheduleTitle, .custom { CleanerView(scheduleOnly: true) },
                    tier: .core),
            Setting("cleaner.screenshots", s.cleanerCatScreenshots, .choice(int: DefaultsKey.cleanerScreenshotAgeDays,
                ([0] + CleanerPolicy.screenshotAgeChoices).map { days in
                    Choice(String(days), days == 0 ? s.cleanerScheduleOff :
                        String(format: s.cleanerScreenshotsAfterFormat, days))
                }), tier: .core, note: s.cleanerScreenshotsSettingCaption),
            Setting("cleaner.whatsApp", wa.title, .editor { WhatsAppDownloadsSettings(embedded: true) }, tier: .core)
        ])
    }

    private static func appUpdates(_ c: CatalogContext) -> Tool {
        let t = FeatureStrings.appUpdates(c.language)
        let d = UserDefaults.standard
        let frequency = DefaultsKey.appUpdatesCheckFrequency
        let scheduled = { AppUpdatesSupport.CheckFrequency.sanitized(d.string(forKey: frequency)) != .off }
        let notify = {
            if scheduled() && d.bool(forKey: DefaultsKey.appUpdatesNotify) { Notifier.requestPermission() }
        }
        let sources = [(DefaultsKey.appUpdatesIncludeHomebrewApps, t.includeHomebrewToggle),
                       (DefaultsKey.appUpdatesIncludeAppStore, t.includeStoreToggle),
                       (DefaultsKey.appUpdatesIncludeOnlineCatalog, t.includeOnlineToggle)]
        let sourceRows = sources.map { key, title in
            Setting("appUpdates.\(key)", title, .toggle(key), section: t.sourcesTitle,
                    enabled: sources.contains { $0.0 != key && d.bool(forKey: $0.0) } || !d.bool(forKey: key),
                    changed: { AppUpdatesService.shared.sourceSelectionDidChange() })
        }
        return Tool("appUpdates", .work, t.pageTitle, c.line(.appUpdates),
                    features: [.appUpdates], opens: .window(.appUpdates), settings: [
            Setting("appUpdates.frequency", t.frequencyLabel, .choice(frequency, [
                Choice("off", t.frequencyOff), Choice("daily", t.frequencyDaily), Choice("weekly", t.frequencyWeekly)
            ]), tier: .core, changed: {
                AppUpdatesService.shared.syncWithPreferences()
                notify()
            }),
            Setting("appUpdates.notify", t.notifyToggle, .toggle(DefaultsKey.appUpdatesNotify),
                    tier: .core, enabled: scheduled(), changed: notify),
            Setting("appUpdates.rules", t.rulesTitle, .custom { AppUpdatesListView(rulesOnly: true) }, tier: .core)
        ] + sourceRows + [
            Setting("appUpdates.showInPanel", t.showInPanel, .toggle(DefaultsKey.panelUtilityAppUpdates),
                    section: CatalogAppStrings.localized(c.language).popover)
        ])
    }
}
