// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    static func island(_ c: CatalogContext) -> [Tool] {
        let t = FeatureStrings.notch(c.language)
        let e = FeatureStrings.notchEditor(c.language)
        let words = IslandStrings(c.language)
        let mascot = FeatureStrings.notchMascot(c.language)
        let battery = NotchLowBatteryStrings.localized(c.language)
        let features: [AppFeature] = [
            .notch, .notchCalendar, .notchNotifications, .notchGestures, .notchTimer, .notchAccessories,
            .notchLyrics, .notchQueue, .notchLiveEqualizer, .notchDownloads, .notchAgents, .notchWatch, .notchMascot
        ]
        var rows = [
            Setting("island.parts", e.sections, .page(islandParts(c)), tier: .core),
            Setting("island.rest", e.resting, .editor { NotchSettings(.resting) }, tier: .core,
                    keywords: [t.coverMenus, battery.title, battery.threshold, battery.early, battery.menuBar, battery.earlyThreshold]),
            Setting("island.opening", e.opening, islandOpening(c), tier: .core,
                    links: [.init(notch: .behavior)], changed: syncIsland),
            Setting("island.behavior", e.behavior, .page(islandBehavior(c))),
            Setting("island.changes", words.changes, islandChanges(c), tier: .core,
                    links: [.init(notch: .activity)], changed: syncIsland),
            Setting("island.feedback", e.feedback, .page(islandFeedback(c))),
            Setting("island.mascot", mascot.title, .feature(.notchMascot), links: [.init(.notchMascot)]),
            Setting("island.picker", mascot.appearance, .editor { NotchMascotSettings(hosted: .picker) },
                    keywords: mascot.searchKeywords + [mascot.shape, mascot.side, mascot.frequency],
                    feature: .notchMascot)
        ]
        rows += islandPart(.agents, c)
        rows += [
            Setting("island.look", FeatureStrings.appearance(c.language).label, .page(islandLook(c)),
                    tier: .core, links: [.init(notch: .layout)]),
            Setting("island.open", t.open, .button(c.t.open) { NotchService.shared.open() }),
            Setting("island.tuning", words.tuning, .page(islandTuning(c)))
        ]
        return [Tool("island", .system, t.title, c.line(.notch), features: features, main: .notch,
                     opens: .page, keywords: ["notch", "Dynamic Island"], pages: [.notch, .notchMascot],
                     settings: rows)]
    }

    static func syncIsland() {
        NotchService.shared.syncWithPreferences()
        if !NotchLyricsSupport.isEnabled() { NotchLyricsService.shared.stop() }
        NotchMusicService.shared.syncQueuePreference()
        if AppFeature.brightness.isAvailable { BrightnessService.shared.syncWithPreferences() }
    }

    static func islandToggle(_ key: String, _ title: String) -> Setting {
        Setting("island." + key, title, .toggle(key), changed: syncIsland)
    }

    // An imported combination outside the presets stays Custom until a choice is made.
    static func islandChoice(_ keys: [String], _ choices: [(Choice, [Bool])]) -> Control {
        let d = UserDefaults.standard
        return .choice(options: { choices.map { $0.0 } }, get: {
            let values = keys.map { d.bool(forKey: $0) }
            return choices.first { $0.1 == values }?.0.id
        }, set: { id in
            guard let values = choices.first(where: { $0.0.id == id })?.1 else { return }
            for (key, value) in zip(keys, values) {
                if key == DefaultsKey.notchLiquidGlassEnabled {
                    AppAppearanceController.shared.notchLiquidGlassEnabled = value
                } else {
                    if key == DefaultsKey.brightnessOSDEnabled, value, !d.bool(forKey: key) {
                        Permissions.shared.requestAccessibility()
                    }
                    d.set(value, forKey: key)
                }
            }
        })
    }
}
