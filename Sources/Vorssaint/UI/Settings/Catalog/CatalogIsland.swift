// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    static func island(_ c: CatalogContext) -> [Tool] {
        let t = FeatureStrings.notch(c.language)
        let e = FeatureStrings.notchEditor(c.language)
        let words = SettingsOptionStrings(c.language)
        let mascot = FeatureStrings.notchMascot(c.language)
        let battery = NotchLowBatteryStrings.localized(c.language)
        let features: [AppFeature] = [
            .notch, .notchCalendar, .notchNotifications, .notchGestures, .notchTimer, .notchAccessories,
            .notchLyrics, .notchQueue, .notchLiveEqualizer, .notchDownloads, .notchAgents, .notchWatch, .notchMascot
        ]
        var rows = [
            Setting("island.opening", e.opening, islandOpening(c), tier: .core,
                    icon: "cursorarrow.click", changed: syncIsland),
            Setting("island.parts", e.sections, .page(islandParts(c)), tier: .core, icon: "square.grid.2x2"),
            Setting("island.rest", e.resting, .editor { NotchSettings(.resting) }, tier: .core, icon: "capsule",
                    keywords: [t.coverMenus, battery.title, battery.threshold, battery.early, battery.menuBar, battery.earlyThreshold])
        ]
        rows += islandPart(.agents, c, icon: "cpu")
        rows += [
            Setting("island.mascot", mascot.title, .togglePage(
                get: { AppFeature.notchMascot.isOn }, set: { AppFeature.notchMascot.turn(on: $0) },
                canOpen: { AppFeature.notchMascot.isOn }, settings: [
                    Setting("island.picker", mascot.appearance, .custom { NotchMascotSettings(hosted: .picker) },
                            keywords: mascot.searchKeywords + [mascot.shape, mascot.side, mascot.frequency],
                            feature: .notchMascot)
                ]), icon: "sparkles", links: [.init(.notchMascot)]),

            Setting("island.look", words.look, .page(islandLook(c)), tier: .core,
                    section: c.t.more, icon: "paintbrush", links: [.init(notch: .layout)]),
            Setting("island.feedback", words.popUps, .page(islandFeedback(c)), tier: .core,
                    section: c.t.more, icon: "speaker.wave.2", keywords: [e.feedback], links: [.init(notch: .activity)]),
            Setting("island.behavior", words.openClose, .page(islandBehavior(c)),
                    section: c.t.more, icon: "arrow.up.left.and.arrow.down.right", keywords: [e.behavior],
                    links: [.init(notch: .behavior)]),
            Setting("island.destinations", words.opensInIsland, .custom { IslandDestinationsRow() },
                    section: c.t.more, icon: "macwindow", keywords: [e.destinations, e.separate, t.panel, t.tools, t.files, t.captures])
        ]
        return [Tool("island", .system, t.title, words.islandLine, features: features, main: .notch,
                     opens: .page, keywords: ["notch", "Dynamic Island", c.line(.notch)], pages: [.notch, .notchMascot],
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

/// Which tools open in the island rather than in a window of their own.
private struct IslandDestinationsRow: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchAppPanel) private var panel = false
    @AppStorage(DefaultsKey.notchQuickPanel) private var tools = true
    @AppStorage(DefaultsKey.notchClipboardWindow) private var clipboard = true
    @AppStorage(DefaultsKey.notchShelf) private var files = true
    @AppStorage(DefaultsKey.notchCaptureControls) private var captures = true
    @AppStorage(DefaultsKey.notchScratchpad) private var scratchpad = true

    var body: some View {
        let t = FeatureStrings.notch(l10n.language)
        let title = SettingsOptionStrings(l10n.language).opensInIsland
        let keys = [("panel", t.panel, $panel), ("tools", t.tools, $tools),
                    ("clipboard", NotchModule.clipboard.title(l10n.language), $clipboard),
                    ("files", t.files, $files), ("captures", t.captures, $captures),
                    ("scratchpad", NotchModule.scratchpad.title(l10n.language), $scratchpad)]
        HStack(spacing: DS.Settings.gap) {
            SettingsGlyph(name: "macwindow", tint: DS.Settings.tint(for: .system))
            SettingLine(title: title) {
                SettingsChecks(title: title, options: keys.map { Choice($0.0, $0.1) },
                               chosen: Set(keys.filter { $0.2.wrappedValue }.map(\.0)),
                               none: l10n.s.shortcutNone, all: l10n.s.mixerAllShown) { id, isOn in
                    keys.first { $0.0 == id }?.2.wrappedValue = isOn
                    Catalog.syncIsland()
                }
            }
        }
    }
}
