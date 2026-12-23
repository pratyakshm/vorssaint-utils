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

    static func islandPart(_ module: NotchModule, _ c: CatalogContext,
                           section: String? = nil, icon: String? = nil) -> [Setting] {
        let id = "island.part." + module.rawValue
        let title = module.title(c.language)
        let defaults = UserDefaults.standard
        let own: [NotchModule: AppFeature] = [
            .calendar: .notchCalendar, .notifications: .notchNotifications, .timer: .notchTimer,
            .downloads: .notchDownloads, .agents: .notchAgents, .watch: .notchWatch
        ]
        let feature = own[module]
        let getOn = {
            NotchSupport.modules().contains(module) && (feature?.isOn ?? true)
        }
        let setOn: (Bool) -> Void = { shown in
            feature?.turn(on: shown)
            if module == .camera { defaults.set(shown, forKey: DefaultsKey.notchCameraEnabled) }
            let key = DefaultsKey.notchHiddenModules
            var hidden = Set((defaults.string(forKey: key) ?? "").split(separator: ",").map(String.init))
            if shown { hidden.remove(module.rawValue) } else { hidden.insert(module.rawValue) }
            defaults.set(hidden.sorted().joined(separator: ","), forKey: key)
        }
        let hasOptions = ![.mixer, .system, .tools, .scratchpad].contains(module)
        guard hasOptions else {
            return [Setting(id, title, .toggle(get: getOn, set: setOn), section: section, icon: icon,
                            links: [.init(notch: .module(module))],
                            enabled: feature?.isOffered ?? module.isAvailable(), changed: syncIsland)]
        }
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
        let canOpen = {
            module.isAvailable() && (module != .files || defaults.bool(forKey: DefaultsKey.notchShelf))
        }
        return [Setting(id, title, .togglePage(get: getOn, set: setOn, canOpen: canOpen, settings: options),
                        section: section, icon: icon, keywords: islandTerms(module, c),
                        links: [.init(notch: .module(module))],
                        enabled: feature?.isOffered ?? module.isAvailable(), changed: syncIsland)]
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
