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
        let destinations = [
            (DefaultsKey.notchAppPanel, t.panel), (DefaultsKey.notchQuickPanel, t.tools),
            (DefaultsKey.notchClipboardWindow, NotchModule.clipboard.title(c.language)),
            (DefaultsKey.notchShelf, t.files), (DefaultsKey.notchCaptureControls, t.captures),
            (DefaultsKey.notchScratchpad, NotchModule.scratchpad.title(c.language))
        ]
        let merged = islandChoice(destinations.map { $0.0 }, [
            (Choice("here", t.title), Array(repeating: true, count: destinations.count)),
            (Choice("separate", e.separate), Array(repeating: false, count: destinations.count))
        ])
        let individual = destinations.map { islandToggle($0.0, $0.1) }
        return [
            Setting("island.hiddenActivity", e.hiddenShowsActivity, .toggle(DefaultsKey.notchHiddenShowsActivity),
                    visible: d.bool(forKey: DefaultsKey.notchHideUntilHover), changed: syncIsland),
            islandToggle(DefaultsKey.notchShortcutEnabled, c.s.quickToolShortcutToggle),
            Setting("island.shortcut", c.s.shelfHotkeyLabel, .shortcut(.notch),
                    warning: NotchService.shared.shortcutRegistrationFailed ? c.s.shortcutUnavailable : nil,
                    visible: d.bool(forKey: DefaultsKey.notchShortcutEnabled), changed: syncIsland),
            Setting("island.gestures", c.title(.notchGestures), .feature(.notchGestures)),
            islandToggle(DefaultsKey.notchHapticFeedback, t.hapticFeedback),
            Setting("island.reopen", e.reopening, .custom { NotchSettings(.reopening) }),
            islandToggle(DefaultsKey.notchOpensActivity, e.openActivity),
            Setting("island.destinations", e.destinations, merged, changed: syncIsland),
            Setting("island.individual", c.t.custom, .page(individual)),
            Setting("island.commandBar", FeatureStrings.commandBar(c.language).pageTitle,
                    .editor { NotchMascotSettings(hosted: .commandBar) },
                    keywords: [FeatureStrings.notchMascot(c.language).opensAs]),
            islandToggle(DefaultsKey.notchHidesMenuBarIcon, e.hideMenuBarIcon),
            islandToggle(DefaultsKey.notchHideInFullscreen, t.hideInFullscreen),
            Setting("island.fullscreen", t.hoverInFullscreen, .toggle(DefaultsKey.notchHoverInFullscreen),
                    visible: d.bool(forKey: DefaultsKey.notchHideInFullscreen), changed: syncIsland),
            islandToggle(DefaultsKey.notchShowInCaptures, t.showInCaptures)
        ]
    }

    static func islandChanges(_ c: CatalogContext) -> Control {
        let labels = FeatureStrings.keepAwakeHUD(c.language)
        let keys = [DefaultsKey.notchVolume, DefaultsKey.notchBrightness, DefaultsKey.notchKeyboardLight,
                    DefaultsKey.notchMicrophone, DefaultsKey.notchInputSource, DefaultsKey.notchLevelBelow,
                    DefaultsKey.brightnessOSDEnabled]
        return islandChoice(keys, [
            (Choice("on", labels.on), [true, true, true, true, true, false, true]),
            (Choice("off", labels.off), Array(repeating: false, count: keys.count))
        ])
    }

    static func islandFeedback(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let brightness = FeatureStrings.brightness(c.language)
        let lock = FeatureStrings.notchLockScreen(c.language)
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
            Setting("island.battery", t.battery, .toggle(DefaultsKey.notchBattery),
                    visible: PowerSampler.hasInternalBattery, changed: syncIsland),
            Setting("island.accessories", c.title(.notchAccessories), .feature(.notchAccessories)),
            islandToggle(DefaultsKey.notchTrackChange, t.newTrack),
            islandToggle(DefaultsKey.notchLockScreen, lock.show),
            islandToggle(DefaultsKey.notchLockSounds, lock.sounds)
        ]
    }
}
