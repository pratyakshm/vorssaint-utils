// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    static func islandOpening(_ c: CatalogContext) -> Control {
        let e = FeatureStrings.notchEditor(c.language)
        return islandChoice([DefaultsKey.notchOpenOnHover, DefaultsKey.notchHoverExpands, DefaultsKey.notchHideUntilHover], [
            (Choice("click", e.clickOpen), [false, true, false]),
            (Choice("preview", e.hoverPreview), [true, false, false]),
            (Choice("expand", e.hoverExpand), [true, true, false]),
            (Choice("hidden", e.hiddenUntilHover), [true, true, true])
        ])
    }

    static func islandBehavior(_ c: CatalogContext) -> [Setting] {
        let e = FeatureStrings.notchEditor(c.language)
        let t = FeatureStrings.notch(c.language)
        let d = UserDefaults.standard
        let ms: (Double) -> String = { "\(Int(($0 * 1000).rounded())) ms" }
        return [
            Setting("island.shortcut", c.s.shelfHotkeyLabel, .toggle(DefaultsKey.notchShortcutEnabled),
                    beside: .shortcut(.notch),
                    warning: d.bool(forKey: DefaultsKey.notchShortcutEnabled)
                        && NotchService.shared.shortcutRegistrationFailed ? c.s.shortcutUnavailable : nil,
                    changed: syncIsland),
            Setting("island.gestures", c.title(.notchGestures), .feature(.notchGestures)),
            islandToggle(DefaultsKey.notchHapticFeedback, t.hapticFeedback),
            Setting("island.reopen", e.reopening, islandReopening(c), changed: syncIsland),
            islandToggle(DefaultsKey.notchOpensActivity, e.openActivity),
            Setting("island.hoverDelay", e.activationTime,
                    .slider(DefaultsKey.notchHoverDelay, NotchSupport.hoverDelayRange, step: 0.05, format: ms),
                    changed: syncIsland),
            Setting("island.closeDelay", e.closeTime,
                    .slider(DefaultsKey.notchCloseDelay, NotchSupport.closeDelayRange, step: 0.05, format: ms),
                    changed: syncIsland),
            Setting("island.spring", e.openingAnimation, .page(islandSpring(c)),
                    keywords: ["spring", "mass", "stiffness", "damping"]),
            Setting("island.open", t.open, .button(c.t.open) { NotchService.shared.open() }),

            Setting("island.hiddenActivity", e.hiddenShowsActivity, .toggle(DefaultsKey.notchHiddenShowsActivity),
                    section: c.t.more,
                    visible: d.bool(forKey: DefaultsKey.notchHideUntilHover), changed: syncIsland),
            Setting("island.hideFullscreen", t.hideInFullscreen, .toggle(DefaultsKey.notchHideInFullscreen),
                    section: c.t.more, changed: syncIsland),
            Setting("island.fullscreen", t.hoverInFullscreen, .toggle(DefaultsKey.notchHoverInFullscreen),
                    section: c.t.more,
                    visible: d.bool(forKey: DefaultsKey.notchHideInFullscreen), changed: syncIsland),
            Setting("island.showInCaptures", t.showInCaptures, .toggle(DefaultsKey.notchShowInCaptures),
                    section: c.t.more, changed: syncIsland),
            Setting("island.hideMenuBarIcon", e.hideMenuBarIcon, .toggle(DefaultsKey.notchHidesMenuBarIcon),
                    section: c.t.more, help: e.hideMenuBarIconHint, changed: syncIsland)
        ]
    }

    /// How the island moves as it opens and closes.
    private static func islandSpring(_ c: CatalogContext) -> [Setting] {
        let words = SettingsOptionStrings(c.language)
        let d = UserDefaults.standard
        let locale = c.language.formattingLocale()
        func number(_ id: String, _ title: String, _ key: String, _ range: ClosedRange<Double>, _ step: Double,
                    _ fallback: Double, _ clamp: @escaping (Double) -> Double) -> Setting {
            Setting(id, title, .slider(range, step: step, format: {
                $0.formatted(.number.precision(.fractionLength(step < 1 ? 1 : 0)).locale(locale))
            }, get: { clamp(d.object(forKey: key) as? Double ?? fallback) }, set: { d.set($0, forKey: key) }))
        }
        return [
            number("island.springWeight", words.weight, DefaultsKey.notchSpringMass, NotchMotion.springMassRange, 0.1,
                   NotchMotion.defaultSpringMass, NotchMotion.sanitizedSpringMass),
            number("island.springStiffness", words.stiffness, DefaultsKey.notchSpringStiffness,
                   NotchMotion.springStiffnessRange, 1, NotchMotion.defaultSpringStiffness, NotchMotion.sanitizedSpringStiffness),
            number("island.springDamping", words.damping, DefaultsKey.notchSpringDamping, NotchMotion.springDampingRange, 0.5,
                   NotchMotion.defaultSpringDamping, NotchMotion.sanitizedSpringDamping),
            Setting("island.springTry", FeatureStrings.notch(c.language).open, .button(c.t.open) { NotchService.shared.open() }),
            Setting("island.springReset", FeatureStrings.notchEditor(c.language).openingAnimation, .button(c.s.shortcutReset) {
                d.set(NotchMotion.defaultSpringMass, forKey: DefaultsKey.notchSpringMass)
                d.set(NotchMotion.defaultSpringStiffness, forKey: DefaultsKey.notchSpringStiffness)
                d.set(NotchMotion.defaultSpringDamping, forKey: DefaultsKey.notchSpringDamping)
            })
        ]
    }

    /// The page the island opens on: the last one, or a chosen one.
    private static func islandReopening(_ c: CatalogContext) -> Control {
        let e = FeatureStrings.notchEditor(c.language)
        let t = FeatureStrings.notch(c.language)
        let d = UserDefaults.standard
        let saved = { () -> String in
            guard d.bool(forKey: DefaultsKey.notchReturnHome) else { return "" }
            let id = d.string(forKey: DefaultsKey.notchHomeModule) ?? ""
            return NotchModule(rawValue: id) != nil || NotchReopeningDestination(rawValue: id) != nil
                ? id : NotchModule.controls.rawValue
        }
        return .choice(options: {
            var modules = NotchSupport.modules()
            // A chosen section that is hidden now still says its name.
            if let chosen = NotchModule(rawValue: saved()), !modules.contains(chosen) { modules.append(chosen) }
            return [Choice("", e.lastPage), Choice(NotchReopeningDestination.appPanel.rawValue, t.panel),
                    Choice(NotchReopeningDestination.explore.rawValue, t.sectionsTitle)]
                + modules.map { Choice($0.rawValue, $0.title(c.language)) }
        }, get: saved, set: { id in
            d.set(!id.isEmpty, forKey: DefaultsKey.notchReturnHome)
            if !id.isEmpty { d.set(id, forKey: DefaultsKey.notchHomeModule) }
        })
    }

    static func islandFeedback(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let brightness = FeatureStrings.brightness(c.language)
        let lock = FeatureStrings.notchLockScreen(c.language)
        let activity = FeatureStrings.notchEditor(c.language).activity
        return [
            islandToggle(DefaultsKey.notchVolume, t.volume),
            islandToggle(DefaultsKey.notchBrightness, t.brightness),
            islandToggle(DefaultsKey.notchKeyboardLight, brightness.keyboardLight),
            islandToggle(DefaultsKey.notchMicrophone, c.s.mixerInputTitle),
            islandToggle(DefaultsKey.notchInputSource, t.inputSource),
            islandToggle(DefaultsKey.notchLevelBelow, t.levelBelow),
            Setting("island.osd", brightness.osdToggle, .toggle(DefaultsKey.brightnessOSDEnabled),
                    changed: {
                        if UserDefaults.standard.bool(forKey: DefaultsKey.brightnessOSDEnabled) {
                            Permissions.shared.requestAccessibility()
                        }
                        BrightnessService.shared.syncWithPreferences()
                    }),
            Setting("island.access", t.menuBarAccessHint, .permission(.accessibility),
                    visible: !Permissions.shared.accessibility),
            Setting("island.battery", t.battery, .toggle(DefaultsKey.notchBattery), section: activity,
                    visible: PowerSampler.hasInternalBattery, changed: syncIsland),
            Setting("island.accessories", c.title(.notchAccessories), .feature(.notchAccessories), section: activity),
            Setting("island.trackChange", t.newTrack, .toggle(DefaultsKey.notchTrackChange),
                    section: activity, changed: syncIsland),
            Setting("island.lockScreen", lock.show, .toggle(DefaultsKey.notchLockScreen),
                    section: activity, changed: syncIsland),
            Setting("island.lockSounds", lock.sounds, .toggle(DefaultsKey.notchLockSounds),
                    section: activity, changed: syncIsland)
        ]
    }
}
