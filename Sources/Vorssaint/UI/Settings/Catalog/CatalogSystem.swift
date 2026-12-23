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
        let sync = {
            MonitorAlertService.shared.syncWithPreferences()
            // The first alert asks for notifications; look again after an answer.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { Permissions.shared.refresh() }
        }
        let anyAlert = { keys().contains { d.bool(forKey: $0) } }
        let muted = { anyAlert() && Permissions.shared.notifications == .denied }
        return Tool("monitor", .system, s.tabMonitor, parts.map(c.title).joined(separator: ", "),
                    features: parts, keywords: [s.obStepMonitorBody], pages: [.monitor], settings: [
            Setting("monitor.parts", SettingsOptionStrings(c.language).whatToWatch, .page(sensors),
                    tier: .core, keywords: [c.hub.tabFeatures], worksWhileOff: true),
            Setting("monitor.alerts", alerts.section, .togglePage(get: {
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
            }, canOpen: { true }, settings: monitorAlerts(c, muted: muted, changed: sync)), tier: .core,
                    warning: muted() ? alerts.notificationsDenied : nil,
                    links: [FeatureSettingsDestination(.monitor, sectionAnchor: .monitorAlerts)],
                    enabled: !keys().isEmpty, changed: sync),
            Setting("monitor.interval", s.monitorIntervalLabel, .choice(int: DefaultsKey.monitorInterval, [
                Choice("1", s.monitorInterval1), Choice("2", s.monitorInterval2), Choice("5", s.monitorInterval5)
            ]), tier: .core),
            Setting("monitor.temperature", s.temperatures, .choice(DefaultsKey.temperatureUnit, [
                Choice(TemperatureUnit.celsius.rawValue, "°C"), Choice(TemperatureUnit.fahrenheit.rawValue, "°F")
            ]), tier: .core),
            Setting("monitor.speed", layout.networkSpeedUnit, .choice(DefaultsKey.networkSpeedUnit, [
                Choice(NetworkSpeedUnit.bytes.rawValue, "MB/s"), Choice(NetworkSpeedUnit.bits.rawValue, "Mbps")
            ]), tier: .core, feature: .monitorNetwork),
            Setting("monitor.memoryMetric", s.monitorMemoryMetricLabel, .choice(DefaultsKey.monitorMemoryMetric, [
                Choice("used", s.memoryMetricUsed), Choice("app", s.memoryMetricApp)
            ]), feature: .monitorMemory)
        ])
    }

    /// One row per alert: its name, the limit it waits for, its switch.
    private static func monitorAlerts(_ c: CatalogContext, muted: @escaping () -> Bool,
                                      changed: @escaping () -> Void) -> [Setting] {
        let t = FeatureStrings.monitorAlerts(c.language)
        let d = UserDefaults.standard
        let percent: (Int) -> String = { "\($0)%" }
        let degrees: (Int) -> String = {
            MetricFormat.temperature(Double($0), unit: TemperatureUnit(
                rawValue: d.string(forKey: DefaultsKey.temperatureUnit) ?? "") ?? .celsius)
        }
        func alert(_ key: String, _ title: String, _ feature: AppFeature,
                   limit: (key: String, name: String, range: ClosedRange<Int>, fallback: Int,
                           format: (Int) -> String)? = nil) -> Setting {
            var beside: Control?
            if let limit {
                let saved = {
                    Defaults.sanitizedPercent(d.integer(forKey: limit.key), fallback: limit.fallback, range: limit.range)
                }
                beside = .choice(options: {
                    // A saved limit between two steps is shown as it is.
                    Set(Array(stride(from: limit.range.lowerBound, through: limit.range.upperBound, by: 5)) + [saved()])
                        .sorted().map { Choice("\($0)", limit.format($0)) }
                }, get: { "\(saved())" }, set: { if let value = Int($0) { d.set(value, forKey: limit.key) } })
            }
            return Setting("monitor.alert." + key, title, .toggle(key), beside: beside,
                           help: limit?.name, keywords: [limit?.name].compactMap { $0 },
                           visible: feature.isAvailable && (feature != .monitorPower || PowerSampler.hasInternalBattery),
                           changed: changed)
        }
        return [
            Setting("monitor.notifications", AppPermission.notifications.name(c.hub), .permission(.notifications),
                    warning: t.notificationsDenied, visible: muted()),
            alert(DefaultsKey.monitorAlertCPU, t.cpu, .monitorCPU,
                  limit: (DefaultsKey.monitorAlertCPUThreshold, t.cpuThreshold, 50...100, 90, percent)),
            alert(DefaultsKey.monitorAlertCPUTemperature, t.cpuTemperature, .monitorCPU,
                  limit: (DefaultsKey.monitorAlertCPUTemperatureThreshold, t.cpuTemperatureThreshold, 70...105, 90, degrees)),
            alert(DefaultsKey.monitorAlertMemory, t.memory, .monitorMemory),
            alert(DefaultsKey.monitorAlertDisk, t.disk, .monitorDisk,
                  limit: (DefaultsKey.monitorAlertDiskFreePercent, t.diskThreshold, 5...30, 10, percent)),
            alert(DefaultsKey.monitorAlertBatteryTemperature, t.batteryTemperature, .monitorPower,
                  limit: (DefaultsKey.monitorAlertBatteryTemperatureThreshold, t.batteryTemperatureThreshold,
                          30...50, 40, degrees)),
            alert(DefaultsKey.monitorAlertBattery, t.battery, .monitorPower,
                  limit: (DefaultsKey.monitorAlertBatteryPercent, t.batteryThreshold, 5...50, 15, percent)),
            Setting("monitor.cooldown", t.cooldown, .choice(options: { [
                Choice("2", t.cooldown2), Choice("5", t.cooldown5), Choice("15", t.cooldown15),
                Choice("30", t.cooldown30), Choice("60", t.cooldown60)
            ] }, get: {
                "\(Defaults.sanitizedMonitorAlertCooldown(d.integer(forKey: DefaultsKey.monitorAlertCooldownMinutes)))"
            }, set: { if let minutes = Int($0) { d.set(minutes, forKey: DefaultsKey.monitorAlertCooldownMinutes) } }),
                    enabled: MonitorAlertService.anyEnabled(in: .standard, includingDisk: false))
        ]
    }

    private static func fans(_ c: CatalogContext) -> Tool {
        let fan = FeatureStrings.fanControl(c.language)
        return Tool("fanControl", .system, fan.title, fan.settingsCaption, features: [.fanControl], settings: [
            Setting("fanControl.panel", fan.showInPanel, .toggle(DefaultsKey.panelShowFanControl),
                    tier: .core, help: c.s.betaFeatureWarning,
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
                }), tier: .core, help: s.cleanerScreenshotsSettingCaption),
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
