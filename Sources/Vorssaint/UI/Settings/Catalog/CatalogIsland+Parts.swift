// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    static func islandParts(_ c: CatalogContext) -> [Setting] {
        let editor = FeatureStrings.notchEditor(c.language)
        var rows = [Setting("island.order", editor.layout, .editor { NotchSettings(.sections) },
                            keywords: [editor.reorderHint])]
        for module in NotchModule.allCases where module != .agents {
            rows += islandPart(module, c)
        }
        return rows
    }

    static func islandPart(_ module: NotchModule, _ c: CatalogContext) -> [Setting] {
        let id = "island.part." + module.rawValue
        let title = module.title(c.language)
        let defaults = UserDefaults.standard
        let own: [NotchModule: AppFeature] = [
            .calendar: .notchCalendar, .notifications: .notchNotifications, .timer: .notchTimer,
            .downloads: .notchDownloads, .agents: .notchAgents, .watch: .notchWatch
        ]
        let feature = own[module]
        let control = Control.toggle(get: {
            NotchSupport.modules().contains(module) && (feature?.isOn ?? true)
        }, set: { shown in
            feature?.turn(on: shown)
            if module == .camera { defaults.set(shown, forKey: DefaultsKey.notchCameraEnabled) }
            let key = DefaultsKey.notchHiddenModules
            var hidden = Set((defaults.string(forKey: key) ?? "").split(separator: ",").map(String.init))
            if shown { hidden.remove(module.rawValue) } else { hidden.insert(module.rawValue) }
            defaults.set(hidden.sorted().joined(separator: ","), forKey: key)
        })
        var rows = [Setting(id, title, control, links: [.init(notch: .module(module))],
                            enabled: feature?.isOffered ?? module.isAvailable(), changed: syncIsland)]
        guard ![.mixer, .system, .tools, .scratchpad].contains(module) else { return rows }
        var options = [Setting(id + ".editor", title, .custom { NotchSettings(.options(module)) })]
        if module == .music {
            let music = FeatureStrings.notchMusicExtras(c.language)
            options += [
                Setting("island.lyrics", music.enableLyrics, .feature(.notchLyrics), changed: syncIsland),
                Setting("island.online", music.online, .toggle(DefaultsKey.notchLyricsOnline),
                        note: music.onlineHint, feature: .notchLyrics, changed: syncIsland),
                Setting("island.covers", music.browserCovers, .toggle(DefaultsKey.notchBrowserCovers),
                        note: music.browserCoversHint, changed: { NotchMusicService.shared.syncBrowserCovers() }),
                Setting("island.queue", music.enableQueue, .feature(.notchQueue), changed: syncIsland),
                Setting("island.equalizer", music.liveEqualizer, .feature(.notchLiveEqualizer),
                        enabled: NotchAudioLevelSupport.isSupported, changed: syncIsland)
            ]
        }
        rows.append(Setting(id + ".options", title + " · " + FeatureStrings.notchEditor(c.language).content,
                            .page(options), keywords: islandTerms(module, c),
                            enabled: module.isAvailable() && (module != .files || defaults.bool(forKey: DefaultsKey.notchShelf))))
        return rows
    }

    private static func islandTerms(_ module: NotchModule, _ c: CatalogContext) -> [String] {
        let t = FeatureStrings.notch(c.language)
        let activities = FeatureStrings.notchActivities(c.language)
        switch module {
        case .agents:
            let a = FeatureStrings.notchAgents(c.language)
            return ["Claude", "Codex", "OpenCode", "GitHub Copilot", "Cursor", "AI", "tokens", a.resetsCard,
                    a.limitsAs, a.limitFocus, a.liveActivity, a.finishAlert, a.limitAlert, a.budget, a.priceUpdates,
                    a.readout, a.finishAfter, a.limitAt, FeatureStrings.claudeAccount(c.language).title]
        case .calendar:
            let cal = FeatureStrings.notchCalendar(c.language)
            return [cal.countdown, cal.countdownLead, cal.timeLeft, cal.joinButton, cal.joinMeeting, cal.weekNumbers]
        case .music:
            let music = FeatureStrings.notchMusicExtras(c.language)
            return [t.playingMusic, music.includeOtherPlayers, music.showVolume, music.preferredPlayer,
                    FeatureStrings.notchEditor(c.language).hiddenApps, "music"]
        case .controls: return [activities.keepAwakeActivity, t.controlShortcuts]
        case .notifications: return [FeatureStrings.notchNotifications(c.language).hideSystemBanner]
        case .timer: return [activities.soundEnabled, activities.hideTimerCountdown]
        case .files: return [t.dragReveal]
        case .clipboard: return [t.clipboardActivity, FeatureStrings.notchClipboardSize(c.language).entrySize]
        case .captures: return [t.captureActivity]
        case .camera: return ["camera"]
        default: return []
        }
    }
}
