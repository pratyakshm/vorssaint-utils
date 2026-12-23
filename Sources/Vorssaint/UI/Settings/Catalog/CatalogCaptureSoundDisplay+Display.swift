// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import CoreGraphics
import Darwin
import SwiftUI

extension Catalog {
    // MARK: - Keep awake

    static func keepAwake(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let auto = FeatureStrings.keepAwakeAutomation(c.language)
        let disp = FeatureStrings.keepAwakeDisplaySleep(c.language)
        let cap = FeatureStrings.captureCatalog(c.language)
        let hotkeyOn = { defaults.bool(forKey: DefaultsKey.hotkeyEnabled) }
        let words = SettingsOptionStrings(c.language)
        let triggers = [DefaultsKey.keepAwakeExternalDisplay, DefaultsKey.keepAwakeConnectedToPower,
                        DefaultsKey.keepAwakeRunningApps]
        let triggersOn = { triggers.filter { defaults.bool(forKey: $0) }.count }
        let automationChanged = { KeepAwakeManager.shared.automationPreferencesDidChange() }

        return Tool(
            "keepAwake", .display, c.title(.keepAwake), c.line(.keepAwake),
            features: [.keepAwake],
            keywords: [
                s.clamshellTitle, s.dimScreenOnLidCloseTitle, disp.sleepDisplaysOnLidClose,
                s.keepAwakeOptions, s.keepAwakeAutoStart, s.keepAwakeRightClickToggle,
                s.keepAwakeMouseJiggle, s.keepAwakeActiveIconLabel, s.keepAwakeActiveIconCoffee,
                s.keepAwakeActiveIconEye, s.batteryDisableBelow, s.globalHotkeySection,
                auto.automationSection, auto.externalDisplayToggle, auto.powerToggle,
                auto.runningAppsToggle, disp.allowDisplaySleep,
                "caffeine", "lid", "sleep",
            ],
            readout: {
                hotkeyOn() ? GlobalShortcutRole.keepAwake.assignedShortcut()?.displayString : nil
            },
            settings: [
                Setting("keepAwake.session", words.keepAwakeNow,
                        .custom { KeepAwakeSessionRow() },
                        tier: .core, visible: AppFeature.keepAwake.isOn),
                Setting("keepAwake.defaultDuration", s.defaultDurationLabel,
                        .choice(options: {
                            DurationPicker.choices.map { minutes in
                                Choice("\(minutes)", DurationPicker.title(for: minutes, s))
                            }
                        }, get: {
                            String(Defaults.sanitizedDefaultDuration(
                                defaults.integer(forKey: DefaultsKey.defaultDuration)))
                        }, set: { raw in
                            guard let minutes = Int(raw) else { return }
                            defaults.set(minutes, forKey: DefaultsKey.defaultDuration)
                            // A chosen default is the newest pick, so the switch starts it.
                            defaults.set(false, forKey: DefaultsKey.keepAwakeSwitchUsesUntil)
                        }),
                        tier: .core),
                Setting("keepAwake.allowDisplaySleep", disp.allowDisplaySleep,
                        .toggle(DefaultsKey.keepAwakeAllowDisplaySleep),
                        tier: .core),
                Setting("keepAwake.clamshell", cap.lidClosed,
                        .choice(options: { [
                            Choice("sleep", cap.lidSleep),
                            Choice("awake", cap.lidKeepRunning),
                            Choice("dim", cap.lidDimDisplay),
                            Choice("sleepDisplays", cap.lidSleepDisplays),
                        ] }, get: {
                            let preferred = defaults.bool(forKey: DefaultsKey.clamshellPreferred)
                            guard preferred else { return "sleep" }
                            let dim = defaults.bool(forKey: DefaultsKey.dimScreenOnLidClose)
                            let sleepDisplays = defaults.bool(forKey: DefaultsKey.sleepDisplaysOnLidClose)
                            switch (dim, sleepDisplays) {
                            case (false, false): return "awake"
                            case (true, false): return "dim"
                            case (false, true): return "sleepDisplays"
                            case (true, true): return nil
                            }
                        }, set: { choice in
                            let awake = KeepAwakeManager.shared
                            switch choice {
                            case "sleep":
                                awake.clamshellPreferred = false
                            case "awake":
                                awake.dimScreenOnLidClose = false
                                awake.sleepDisplaysOnLidClose = false
                                awake.clamshellPreferred = true
                            case "dim":
                                awake.sleepDisplaysOnLidClose = false
                                awake.dimScreenOnLidClose = true
                                awake.clamshellPreferred = true
                            case "sleepDisplays":
                                awake.dimScreenOnLidClose = false
                                awake.sleepDisplaysOnLidClose = true
                                awake.clamshellPreferred = true
                            default:
                                break
                            }
                        }),
                        tier: .core,
                        note: (AppFeature.keepAwake.isOn && KeepAwakeManager.shared.clamshellSetupInProgress)
                            ? s.configuring : nil,
                        warning: (AppFeature.keepAwake.isOn && KeepAwakeManager.shared.clamshellSetupFailed)
                            ? s.sudoersFailed : nil,
                        keywords: [s.clamshellTitle, s.dimScreenOnLidCloseTitle, disp.sleepDisplaysOnLidClose],
                        enabled: !(AppFeature.keepAwake.isOn && KeepAwakeManager.shared.clamshellSetupInProgress)),
                Setting("keepAwake.shortcut", s.shelfHotkeyLabel,
                        .toggle(DefaultsKey.hotkeyEnabled), beside: .shortcut(.keepAwake),
                        tier: .core,
                        warning: (AppFeature.keepAwake.isOn && hotkeyOn()
                                  && HotkeyManager.shared.registrationFailed)
                            ? s.shortcutUnavailable : nil,
                        keywords: [s.globalHotkeySection, s.hotkeyToggle],
                        changed: { HotkeyManager.shared.syncWithPreferences() }),

                Setting("keepAwake.externalDisplay", auto.externalDisplayToggle,
                        .toggle(DefaultsKey.keepAwakeExternalDisplay),
                        section: words.turnsOnByItself, keywords: [auto.automationSection],
                        changed: automationChanged),
                Setting("keepAwake.power", auto.powerToggle,
                        .toggle(DefaultsKey.keepAwakeConnectedToPower),
                        section: words.turnsOnByItself, keywords: [auto.automationSection],
                        changed: automationChanged),
                Setting("keepAwake.powerDelay", auto.powerDisconnectDelay,
                        .choice(options: {
                            Defaults.allowedKeepAwakePowerDisconnectDelays.map { seconds in
                                Choice("\(seconds)", Duration.seconds(seconds).formatted(.units(
                                    allowed: [.seconds], width: .abbreviated
                                ).locale(Locale(identifier: c.language.rawValue))))
                            }
                        }, get: {
                            "\(Defaults.sanitizedKeepAwakePowerDisconnectDelay(defaults.integer(forKey: DefaultsKey.keepAwakePowerDisconnectDelay)))"
                        }, set: { raw in
                            if let seconds = Int(raw) {
                                defaults.set(seconds, forKey: DefaultsKey.keepAwakePowerDisconnectDelay)
                            }
                        }),
                        section: words.turnsOnByItself,
                        visible: defaults.bool(forKey: DefaultsKey.keepAwakeConnectedToPower)),
                Setting("keepAwake.runningApps", auto.runningAppsToggle,
                        .toggle(DefaultsKey.keepAwakeRunningApps),
                        section: words.turnsOnByItself, keywords: [auto.automationSection],
                        changed: automationChanged),
                Setting("keepAwake.runningAppList", auto.runningAppsListTitle,
                        .apps(DefaultsKey.keepAwakeRunningAppBundleIDs, reachesEveryApp: true),
                        section: words.turnsOnByItself, help: auto.runningAppsListCaption,
                        visible: defaults.bool(forKey: DefaultsKey.keepAwakeRunningApps),
                        changed: automationChanged),
                // One condition cannot be combined with anything, so the mode
                // would be a control with no effect (issue #1587).
                Setting("keepAwake.requireAll", words.conditionsNeeded,
                        .choice(options: { [Choice("any", auto.matchAny), Choice("all", auto.matchAll)] },
                                get: { defaults.bool(forKey: DefaultsKey.keepAwakeAutomationRequireAll) ? "all" : "any" },
                                set: { defaults.set($0 == "all", forKey: DefaultsKey.keepAwakeAutomationRequireAll) }),
                        section: words.turnsOnByItself,
                        visible: triggersOn() > 1,
                        changed: automationChanged),
                Setting("keepAwake.autoStart", s.keepAwakeAutoStart,
                        .toggle(DefaultsKey.keepAwakeAutoStart),
                        section: words.turnsOnByItself,
                        help: s.keepAwakeAutoStartCaption),

                Setting("keepAwake.pauseWhenLocked", auto.pauseWhenLockedToggle,
                        .toggle(DefaultsKey.keepAwakePauseWhenLocked),
                        section: c.t.more,
                        help: auto.pauseWhenLockedCaption),
                Setting("keepAwake.batteryLimit", s.batteryDisableBelow,
                        .choice(options: { [
                            Choice("0", s.batteryNever),
                            Choice("5", "5%"),
                            Choice("10", "10%"),
                            Choice("15", "15%"),
                            Choice("20", "20%"),
                        ] }, get: {
                            String(Defaults.sanitizedBatteryLimit(
                                defaults.integer(forKey: DefaultsKey.batteryLimit)))
                        }, set: { raw in
                            if let percent = Int(raw) {
                                defaults.set(Defaults.sanitizedBatteryLimit(percent),
                                             forKey: DefaultsKey.batteryLimit)
                            }
                        }),
                        section: c.t.more,
                        help: s.batteryProtectionCaption,
                        visible: PowerSampler.hasInternalBattery),
                Setting("keepAwake.mouseJiggle", s.keepAwakeMouseJiggle,
                        .toggle(DefaultsKey.keepAwakeMouseJiggleEnabled),
                        beside: .choice(options: {
                            Defaults.allowedKeepAwakeMouseJiggleIntervals.map { minutes in
                                Choice("\(minutes)", KeepAwakeMouseJiggleIntervalPicker.label(for: minutes))
                            }
                        }, get: {
                            String(Defaults.sanitizedKeepAwakeMouseJiggleInterval(
                                defaults.integer(forKey: DefaultsKey.keepAwakeMouseJiggleInterval)))
                        }, set: { raw in
                            if let minutes = Int(raw) {
                                defaults.set(Defaults.sanitizedKeepAwakeMouseJiggleInterval(minutes),
                                             forKey: DefaultsKey.keepAwakeMouseJiggleInterval)
                            }
                        }),
                        section: c.t.more,
                        help: s.keepAwakeMouseJiggleCaption, keywords: [s.keepAwakeMouseJiggleInterval]),
                Setting("keepAwake.menuBar", s.menuBarSection, .page([
                    Setting("keepAwake.showCountdown", s.showCountdown, .toggle(DefaultsKey.showCountdown)),
                    Setting("keepAwake.rightClickToggle", s.keepAwakeRightClickToggle,
                            .toggle(DefaultsKey.keepAwakeRightClickToggle),
                            help: s.keepAwakeRightClickToggleCaption),
                    Setting("keepAwake.iconPicker", s.keepAwakeActiveIconLabel,
                            .custom { KeepAwakeIconRow() },
                            keywords: [s.keepAwakeActiveIconCoffee, s.keepAwakeActiveIconEye]),
                    Setting("keepAwake.iconTint", s.keepAwakeIconTintLabel, .custom { KeepAwakeTintRow() }),
                ]), section: c.t.more),
            ])
    }

    // MARK: - Displays

    static func displays(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let bright = FeatureStrings.brightness(c.language)
        let syncBrightness = { BrightnessService.shared.syncWithPreferences() }
        let shortcutsOn = { defaults.bool(forKey: DefaultsKey.displayBrightnessShortcutsEnabled) }
        let speakersOn = { defaults.bool(forKey: DefaultsKey.displayVolumeEnabled) }
        let speakerKeysOn = { speakersOn() && defaults.bool(forKey: DefaultsKey.displayVolumeKeysEnabled) }

        return Tool(
            "displays", .display, c.title(.brightness), c.line(.brightness),
            features: [.brightness, .extraBrightness],
            main: .brightness,
            keywords: [
                bright.enable, bright.keysToggle, bright.keyStep, bright.osdToggle,
                bright.displayBrightnessShortcuts, bright.volumeToggle, bright.volumeKeysToggle,
                bright.speakersStep, bright.speakersMinimum, bright.speakersMaximum,
                s.extraBrightnessName, s.extraBrightnessLevelLabel,
                "brightness", "ddc", "monitor", "speakers", "xdr", "hdr",
            ],
            settings: [
                // Core (5 + live display sliders custom view)
                Setting("displays.controls", bright.pageTitle,
                        .custom { DisplaysLiveListView() },
                        tier: .core,
                        visible: AppFeature.brightness.isOn),
                Setting("displays.keysFollowPointer", bright.keysToggle,
                        .toggle(DefaultsKey.brightnessKeysEnabled),
                        tier: .core,
                        note: bright.keysCaption,
                        changed: {
                            if defaults.bool(forKey: DefaultsKey.brightnessKeysEnabled) {
                                Permissions.shared.requestAccessibility()
                            }
                            syncBrightness()
                        }),
                Setting("displays.osd", bright.osdToggle,
                        .toggle(DefaultsKey.brightnessOSDEnabled),
                        tier: .core,
                        visible: AppFeature.brightness.isOn && BrightnessService.shared.brightnessOSDSupported,
                        changed: {
                            if defaults.bool(forKey: DefaultsKey.brightnessOSDEnabled) {
                                Permissions.shared.requestAccessibility()
                            }
                            syncBrightness()
                        }),
                Setting("displays.monitorSpeakers", bright.volumeToggle,
                        .toggle(DefaultsKey.displayVolumeEnabled),
                        tier: .core,
                        note: bright.volumeCaption,
                        changed: syncBrightness),
                Setting("displays.extraBrightness", s.extraBrightnessName,
                        .feature(.extraBrightness),
                        tier: .core,
                        note: s.extraBrightnessCaption,
                        worksWhileOff: true,
                        visible: hasBuiltInXDRPanel() || AppFeature.extraBrightness.isOn),
                Setting("displays.extraBrightnessLevel", s.extraBrightnessLevelLabel,
                        .slider(int: DefaultsKey.extraBrightnessLevel, 10...100, step: 5,
                                format: { "\(Int($0))%" }),
                        tier: .core,
                        feature: .extraBrightness,
                        worksWhileOff: true,
                        changed: { ExtraBrightnessService.shared.levelDidChange() }),

                // More — Brightness keys & shortcuts
                Setting("displays.keyStep", bright.keyStep,
                        .choice(options: { [
                            Choice(BrightnessSupport.KeyStep.standard.rawValue, bright.keyStepStandard),
                            Choice(BrightnessSupport.KeyStep.half.rawValue, bright.keyStepHalf),
                            Choice(BrightnessSupport.KeyStep.quarter.rawValue, bright.keyStepQuarter),
                        ] }, get: {
                            BrightnessSupport.KeyStep.sanitized(
                                defaults.string(forKey: DefaultsKey.brightnessKeyStep)).rawValue
                        }, set: { raw in
                            let step = BrightnessSupport.KeyStep.sanitized(raw)
                            defaults.set(step.rawValue, forKey: DefaultsKey.brightnessKeyStep)
                            if step != .standard { Permissions.shared.requestAccessibility() }
                            syncBrightness()
                        }),
                        section: s.shortcutsPageTitle,
                        help: bright.keyStepCaption),
                Setting("displays.shortcutsEnabled", bright.displayBrightnessShortcuts,
                        .toggle(DefaultsKey.displayBrightnessShortcutsEnabled),
                        section: s.shortcutsPageTitle,
                        note: bright.displayBrightnessShortcutCaption,
                        warning: (AppFeature.brightness.isOn && shortcutsOn()
                                  && BrightnessService.shared.displayBrightnessShortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        changed: syncBrightness),
                Setting("displays.shortcutDecrease", bright.displayBrightnessDecrease,
                        .shortcut(.displayBrightnessDecrease),
                        section: s.shortcutsPageTitle,
                        visible: shortcutsOn(),
                        changed: syncBrightness),
                Setting("displays.shortcutIncrease", bright.displayBrightnessIncrease,
                        .shortcut(.displayBrightnessIncrease),
                        section: s.shortcutsPageTitle,
                        visible: shortcutsOn(),
                        changed: syncBrightness),

                // More — Monitor speakers
                Setting("displays.volumeKeys", bright.volumeKeysToggle,
                        .toggle(DefaultsKey.displayVolumeKeysEnabled),
                        section: bright.volumeToggle,
                        note: bright.volumeKeysCaption,
                        visible: speakersOn(),
                        changed: {
                            if defaults.bool(forKey: DefaultsKey.displayVolumeKeysEnabled) {
                                Permissions.shared.requestAccessibility()
                            }
                            syncBrightness()
                        }),
                Setting("displays.volumeStep", bright.speakersStep,
                        .choice(options: {
                            MonitorVolumeKeySettings.stepChoices.map { choice in
                                let title = choice == MonitorVolumeKeySettings.defaultStepPercent
                                    ? bright.speakersStepStandard
                                    : (choice / 100).formatted(.percent)
                                return Choice("\(choice)", title)
                            }
                        }, get: {
                            String(MonitorVolumeKeySettings(in: defaults).stepPercent)
                        }, set: { raw in
                            if let value = Double(raw) {
                                defaults.set(value, forKey: DefaultsKey.ddcVolumeStep)
                            }
                        }),
                        section: bright.volumeToggle,
                        visible: speakerKeysOn()),
                Setting("displays.volumeMin", bright.speakersMinimum,
                        .slider(0...99, step: 1, format: { "\(Int($0))%" },
                                get: { Double(MonitorVolumeKeySettings(in: defaults).minimumPercent) },
                                set: { value in
                                    let current = MonitorVolumeKeySettings(in: defaults)
                                    let clamped = min(max(Int(value.rounded()), 0), current.maximumPercent - 1)
                                    defaults.set(clamped, forKey: DefaultsKey.ddcVolumeMinimum)
                                }),
                        section: bright.volumeToggle,
                        note: bright.speakersMinimumCaption,
                        visible: speakerKeysOn()),
                Setting("displays.volumeMax", bright.speakersMaximum,
                        .slider(1...100, step: 1, format: { "\(Int($0))%" },
                                get: { Double(MonitorVolumeKeySettings(in: defaults).maximumPercent) },
                                set: { value in
                                    let current = MonitorVolumeKeySettings(in: defaults)
                                    let clamped = max(min(Int(value.rounded()), 100), current.minimumPercent + 1)
                                    defaults.set(clamped, forKey: DefaultsKey.ddcVolumeMaximum)
                                }),
                        section: bright.volumeToggle,
                        note: bright.speakersMaximumCaption,
                        visible: speakerKeysOn()),
            ])
    }

    // MARK: - Bluetooth on sleep

    static func bluetoothSleep(_ c: CatalogContext) -> Tool {
        let bt = FeatureStrings.bluetoothSleep(c.language)

        return Tool(
            "bluetoothSleep", .display, c.title(.bluetoothSleep), c.line(.bluetoothSleep),
            features: [.bluetoothSleep],
            keywords: [bt.enable, bt.restoreToggle, "bluetooth", "sleep", "wake", "headphones"],
            unavailableNote: { BluetoothSleepService.isSupported ? nil : bt.unsupported },
            settings: [
                Setting("bluetoothSleep.restoreOnWake", bt.restoreToggle,
                        .toggle(DefaultsKey.bluetoothSleepRestoreOnWake),
                        tier: .core,
                        help: bt.restoreCaption,
                        visible: BluetoothSleepService.isSupported),
            ])
    }

    // MARK: - Wallpaper

    static func wallpaper(_ c: CatalogContext) -> Tool {
        let wall = FeatureStrings.wallpaper(c.language)

        return Tool(
            "wallpaper", .display, c.title(.wallpaper), c.line(.wallpaper),
            features: [.wallpaper],
            keywords: [wall.applyAllDisplays, "desktop", "background", "spaces"],
            settings: [
                Setting("wallpaper.applyAllDisplays", wall.applyAllDisplays,
                        .toggle(DefaultsKey.wallpaperApplyAllDisplays),
                        tier: .core,
                        changed: {
                            if AppFeature.wallpaper.isAvailable {
                                WallpaperService.shared.objectWillChange.send()
                            }
                        }),
            ])
    }

    // MARK: - Cleaning Mode

    static func cleaningMode(_ c: CatalogContext) -> Tool {
        let s = c.s

        return Tool(
            "cleaningMode", .display, c.title(.cleaningMode), c.line(.cleaningMode),
            features: [.cleaningMode],
            keywords: [s.cleaningKeepScreenVisibleToggle, s.cleaningStartNow, "keyboard", "lock", "wipe", "clean"],
            settings: [
                Setting("cleaningMode.keepScreenVisible", s.cleaningKeepScreenVisibleToggle,
                        .toggle(DefaultsKey.cleaningModeKeepScreenVisible),
                        tier: .core),
                Setting("cleaningMode.startNow", c.title(.cleaningMode),
                        .button(s.cleaningStartNow) { CleaningModeManager.shared.activate() },
                        tier: .core),
            ])
    }

    // MARK: - XDR detection

    private static let hardwareModelIdentifier: String? = {
        var size = 0
        guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }()

    /// Pure NSScreen check matching `ExtraBrightnessService`, without starting
    /// the service singleton while the feature is off.
    private static func hasBuiltInXDRPanel() -> Bool {
        NSScreen.screens.contains { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else { return false }
            return CGDisplayIsBuiltin(number.uint32Value) != 0
                && ExtraBrightnessSupport.isSupportedPanel(
                    model: hardwareModelIdentifier,
                    localizedName: screen.localizedName,
                    potentialEDR: Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue))
        }
    }
}

// MARK: - Hosted display views

private struct KeepAwakeSessionRow: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var awake = KeepAwakeManager.shared

    private var automationStrings: KeepAwakeAutomationStrings {
        FeatureStrings.keepAwakeAutomation(l10n.language)
    }

    /// Nothing at rest: the switch says it.
    private var statusText: String? {
        guard awake.isActive, awake.sessionTrigger == .automation || awake.waitingForPower else { return nil }
        return automationStrings.activeStatus(for: awake.activeAutomationConditions,
                                              waitingForPower: awake.waitingForPower)
    }

    private var sessionBinding: Binding<Bool> {
        Binding(
            get: { awake.isActive },
            set: { on in
                if on {
                    awake.startLastPick()
                } else if awake.isActive {
                    awake.toggle()
                }
            }
        )
    }

    var body: some View {
        Group {
            if awake.isActive, awake.sessionTrigger != .automation, let end = awake.endDate {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    row(status: "\(l10n.s.keepAwakeEndsIn) \(KeepAwakeCard.remainingText(until: end))")
                }
            } else {
                row(status: statusText)
            }
        }
        .onAppear { awake.refreshPasswordlessStatus() }
    }

    private func row(status: String?) -> some View {
        Toggle(isOn: sessionBinding) {
            SettingLabel(title: SettingsOptionStrings(l10n.language).keepAwakeNow, note: status, warning: nil)
        }
        .padding(.vertical, status == nil ? 2 : 6)
        .frame(maxWidth: .infinity, minHeight: DS.Settings.controlHeight, alignment: .leading)
    }
}

private struct KeepAwakeIconRow: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.keepAwakeActiveIcon) private var iconValue = KeepAwakeActiveIcon.vorssaint.rawValue

    var body: some View {
        let title = l10n.s.keepAwakeActiveIconLabel
        SettingLine(title: title) {
            SettingsSwatches(title: title, options: KeepAwakeActiveIcon.allCases.map { icon in
                Choice(icon.rawValue, KeepAwakeIconPicker.title(icon, l10n)) {
                    if let image = BlackHoleGlyph.activeImage(style: icon, tint: .none) {
                        Image(nsImage: image).renderingMode(.template).resizable().scaledToFit()
                            .frame(width: 19, height: 16)
                    }
                }
            }, chosen: Defaults.sanitizedKeepAwakeActiveIcon(iconValue).rawValue) { iconValue = $0 }
        }
    }
}

private struct KeepAwakeTintRow: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.keepAwakeIconTint) private var tintValue = KeepAwakeIconTint.orange.rawValue

    var body: some View {
        let title = l10n.s.keepAwakeIconTintLabel
        SettingLine(title: title) {
            SettingsSwatches(title: title, options: KeepAwakeIconTint.allCases.map { tint in
                Choice(tint.rawValue, tint.title(l10n.s)) {
                    if let color = KeepAwakeIconPicker.color(tint) {
                        Circle().fill(color).frame(width: 16, height: 16)
                    } else {
                        Image(systemName: "circle.slash").font(.system(size: 15))
                    }
                }
            }, chosen: Defaults.sanitizedKeepAwakeIconTint(tintValue).rawValue) { tintValue = $0 }
        }
    }
}

private struct DisplaysLiveListView: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var brightness = BrightnessService.shared
    @AppStorage(DefaultsKey.brightnessOSDEnabled) private var brightnessOSDEnabled = false

    private var strings: BrightnessFeatureStrings {
        FeatureStrings.brightness(l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            if brightness.displays.isEmpty {
                Text(strings.noDisplays)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(brightness.displays) { display in
                    VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                        displayRow(display)
                        if display.isActive, let audio = display.audio {
                            MonitorSpeakerVolumeRow(displayName: display.label, audio: audio,
                                                    strings: strings, compact: false)
                        }
                    }
                }
            }
            if let failure = brightness.displayControlFailure {
                Text(displayControlFailureText(failure, strings: strings))
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            brightness.refresh()
            if AppFeature.extraBrightness.isAvailable {
                ExtraBrightnessService.shared.syncWithPreferences()
            }
        }
    }

    private func displayRow(_ display: BrightnessDisplay) -> some View {
        HStack(spacing: DS.Space.medium) {
            Text(display.label)
                .font(DS.Font.body)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(minWidth: 80, alignment: .leading)
            if display.nameKey != nil {
                CatalogDisplayRenameButton(display: display, language: l10n.language)
            }
            if display.isActive, display.method != nil {
                Slider(value: Binding(
                    get: { display.brightness },
                    set: {
                        BrightnessService.shared.setBrightness(
                            $0, for: display.id, target: display.brightnessTarget,
                            showOSD: brightnessOSDEnabled)
                    }
                ), in: 0...1)
                    .disabled(brightness.isDisplayPending(display.id))
                    .accessibilityLabel(display.label)
                Text("\(Int((display.brightness * 100).rounded()))%")
                    .font(DS.Font.body.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 44, alignment: .trailing)
            } else {
                Spacer()
                if !display.isActive {
                    Text(strings.displayOff)
                        .font(DS.Font.caption)
                        .foregroundStyle(.secondary)
                }
            }
            SoftwareDimmingButton(display: display)
            DisplayPowerButton(display: display)
        }
    }
}

private struct CatalogDisplayRenameButton: View {
    let display: BrightnessDisplay
    let language: AppLanguage
    @State private var editing = false
    @State private var draft = ""

    var body: some View {
        let rename = MediaImageConverterStrings.localized(language).rename
        let actions = FeatureStrings.clipboard(language)
        Button {
            draft = display.customName ?? ""
            editing = true
        } label: {
            Image(systemName: "pencil")
        }
        .buttonStyle(.borderless)
        .help(rename)
        .accessibilityLabel("\(rename): \(display.label)")
        .alert(rename, isPresented: $editing) {
            TextField(display.name, text: $draft)
            Button(actions.cancel, role: .cancel) {}
            Button(actions.save) { BrightnessService.shared.renameDisplay(display, to: draft) }
        } message: {
            Text(display.name)
        }
    }
}
