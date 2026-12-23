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
        let lookSection = FeatureStrings.appearance(c.language).label
        var rows = [
            Setting("island.parts", e.sections, .page(islandParts(c)), tier: .core,
                    section: e.content, icon: "square.grid.2x2"),
            Setting("island.rest", e.resting, .editor { NotchSettings(.resting) }, tier: .core,
                    section: e.content, icon: "capsule",
                    keywords: [t.coverMenus, battery.title, battery.threshold, battery.early, battery.menuBar, battery.earlyThreshold]),
            Setting("island.mascot", mascot.title, .feature(.notchMascot),
                    section: e.content, icon: "sparkles", links: [.init(.notchMascot)]),
            Setting("island.picker", mascot.appearance, .editor { NotchMascotSettings(hosted: .picker) },
                    section: e.content, icon: "face.smiling",
                    keywords: mascot.searchKeywords + [mascot.shape, mascot.side, mascot.frequency],
                    feature: .notchMascot)
        ]
        rows += islandPart(.agents, c, section: e.content, icon: "cpu")
        rows += [
            Setting("island.opening", e.opening, islandOpening(c), tier: .core,
                    section: e.behavior, icon: "cursorarrow.click",
                    links: [.init(notch: .behavior)], changed: syncIsland),
            Setting("island.behavior", e.behavior, .page(islandBehavior(c)),
                    section: e.behavior, icon: "slider.horizontal.3"),
            Setting("island.changes", words.changes, islandChanges(c), tier: .core,
                    section: e.behavior, icon: "speaker.wave.2",
                    links: [.init(notch: .activity)], changed: syncIsland),
            Setting("island.feedback", e.feedback, .page(islandFeedback(c)),
                    section: e.behavior, icon: "dot.radiowaves.left.and.right"),
            Setting("island.look", lookSection, .page(islandLook(c)),
                    tier: .core, section: lookSection, icon: "paintbrush", links: [.init(notch: .layout)]),
            Setting("island.tuning", words.tuning, .page(islandTuning(c)),
                    section: lookSection, icon: "dial.low"),
            Setting("island.open", t.open, .button(c.t.open) { NotchService.shared.open() },
                    section: lookSection, icon: "macwindow")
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
