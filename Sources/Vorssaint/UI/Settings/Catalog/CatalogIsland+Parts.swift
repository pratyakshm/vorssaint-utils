// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    static func islandParts(_ c: CatalogContext) -> [Setting] {
        let editor = FeatureStrings.notchEditor(c.language)
        var rows = [Setting("island.order", SettingsOptionStrings(c.language).order, .editor { IslandSectionOrder() },
                            keywords: [editor.reorderHint, editor.layout])]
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
        let options = islandOptions(module, c)
        guard !options.isEmpty else {
            return [Setting(id, title, .toggle(get: getOn, set: setOn), section: section, icon: icon,
                            links: [.init(notch: .module(module))],
                            enabled: feature?.isOffered ?? module.isAvailable(), changed: syncIsland)]
        }
        let canOpen = {
            module.isAvailable() && (module != .files || defaults.bool(forKey: DefaultsKey.notchShelf))
        }
        return [Setting(id, title, .togglePage(get: getOn, set: setOn, canOpen: canOpen, settings: options),
                        section: section, icon: icon, keywords: islandTerms(module, c),
                        links: [.init(notch: .module(module))],
                        enabled: feature?.isOffered ?? module.isAvailable(), changed: syncIsland)]
    }

    // MARK: - What each section can do

    private static func islandOptions(_ module: NotchModule, _ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let activities = FeatureStrings.notchActivities(c.language)
        let d = UserDefaults.standard
        switch module {
        case .controls:
            return [
                Setting("island.controls", title(module, c), .custom { IslandControlRows() }),
                Setting("island.keepAwake", activities.keepAwakeActivity, .toggle(DefaultsKey.notchKeepAwakeActivity),
                        help: activities.keepAwakeActivityHint, feature: .keepAwake, changed: syncIsland),
                Setting("island.shortcuts", t.controlShortcuts, .custom { IslandShortcutRows() }, section: t.controlShortcuts)
            ]
        case .music: return islandMusic(c)
        case .notifications:
            let text = FeatureStrings.notchNotifications(c.language)
            return [
                Setting("island.hideBanner", text.hideSystemBanner, .toggle(DefaultsKey.notchDismissNativeNotifications),
                        help: text.hideSystemBannerHint, changed: syncIsland),
                Setting("island.notificationAccess", c.hub.permAccessibility, .permission(.accessibility),
                        visible: !Permissions.shared.accessibility)
            ]
        case .downloads:
            return [Setting("island.downloadsFolder", FeatureStrings.notchFiles(c.language).downloadsTitle,
                            .custom { IslandDownloadsFolder() })]
        case .calendar: return islandCalendar(c)
        case .timer:
            return [
                Setting("island.timerSound", activities.soundEnabled, .toggle(DefaultsKey.notchTimerSoundEnabled),
                        changed: syncIsland),
                Setting("island.hideCountdown", activities.hideTimerCountdown, .toggle(DefaultsKey.notchHideTimerCountdown),
                        changed: syncIsland)
            ]
        case .camera:
            return [Setting("island.cameraAccess", AppPermission.camera.name(c.hub), .permission(.camera))]
        case .files:
            return [islandToggle(DefaultsKey.notchDragReveal, t.dragReveal)]
        case .clipboard:
            let size = FeatureStrings.notchClipboardSize(c.language)
            return [
                Setting("island.clipboardActivity", t.clipboardActivity, .toggle(DefaultsKey.notchClipboard),
                        help: t.privacy, changed: syncIsland),
                Setting("island.clipboardSize", size.entrySize, .choice(options: {
                    [Choice(NotchClipboardCardSize.compact.rawValue, size.compact),
                     Choice(NotchClipboardCardSize.comfortable.rawValue, size.comfortable)]
                }, get: {
                    // Read as the page reads it, so a value it does not know shows comfortable here too.
                    NotchClipboardCardSize(stored: d.string(forKey: DefaultsKey.notchClipboardCardSize) ?? "").rawValue
                }, set: { d.set($0, forKey: DefaultsKey.notchClipboardCardSize) }),
                        visible: d.bool(forKey: DefaultsKey.notchClipboardWindow) && AppFeature.clipboardHistory.isAvailable,
                        changed: syncIsland)
            ]
        case .captures:
            let shot = FeatureStrings.screenshot(c.language)
            return [
                Setting("island.captureActivity", t.captureActivity, .toggle(DefaultsKey.notchCapture),
                        feature: .screenshot, changed: syncIsland),
                Setting("island.captureAction", shot.defaultActionLabel, .choice(DefaultsKey.screenshotDefaultAction, [
                    Choice(ScreenshotDefaultAction.none.rawValue, shot.defaultActionNone),
                    Choice(ScreenshotDefaultAction.save.rawValue, shot.saveButton),
                    Choice(ScreenshotDefaultAction.saveAndCopy.rawValue, shot.defaultActionSaveAndCopy),
                    Choice(ScreenshotDefaultAction.copy.rawValue, shot.copyButton),
                    Choice(ScreenshotDefaultAction.edit.rawValue, shot.editButton)
                ]), feature: .screenshot, visible: d.bool(forKey: DefaultsKey.notchCapture), changed: syncIsland)
            ]
        case .watch:
            return [
                Setting("island.watchSound", FeatureStrings.notchWatch(c.language).sound, .toggle(DefaultsKey.notchWatchSound)),
                Setting("island.watchAccess", c.hub.permScreenRecording, .permission(.screenRecording))
            ]
        case .agents: return islandAgents(c)
        case .mixer, .system, .tools, .scratchpad: return []
        }
    }

    private static func title(_ module: NotchModule, _ c: CatalogContext) -> String { module.title(c.language) }

    private static func islandMusic(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let music = FeatureStrings.notchMusicExtras(c.language)
        let hidden = FeatureStrings.notchEditor(c.language).hiddenApps
        return [
            islandToggle(DefaultsKey.notchShowPlayingMusic, t.playingMusic),
            islandToggle(DefaultsKey.notchIncludeOtherPlayers, music.includeOtherPlayers),
            Setting("island.musicVolume", music.showVolume, .toggle(DefaultsKey.notchMusicShowVolume),
                    feature: .mixer, changed: syncIsland),
            Setting("island.preferredPlayer", music.preferredPlayer, .custom { IslandPlayerRow() },
                    help: music.preferredPlayerHint),
            Setting("island.lyrics", music.enableLyrics, .feature(.notchLyrics), changed: syncIsland),
            Setting("island.online", music.online, .toggle(DefaultsKey.notchLyricsOnline),
                    help: music.onlineHint, feature: .notchLyrics, changed: syncIsland),
            Setting("island.covers", music.browserCovers, .toggle(DefaultsKey.notchBrowserCovers),
                    help: music.browserCoversHint, changed: { NotchMusicService.shared.syncBrowserCovers() }),
            Setting("island.queue", music.enableQueue, .feature(.notchQueue), changed: syncIsland),
            Setting("island.equalizer", music.liveEqualizer, .feature(.notchLiveEqualizer),
                    enabled: NotchAudioLevelSupport.isSupported, changed: syncIsland),
            Setting("island.hiddenAppsPage", hidden, .page([
                Setting("island.hiddenApps", hidden, .apps(DefaultsKey.notchMediaHiddenApps),
                        changed: { NotchMusicService.shared.refreshMediaExposure() })
            ]))
        ]
    }

    private static func islandCalendar(_ c: CatalogContext) -> [Setting] {
        let calendar = FeatureStrings.notchCalendar(c.language)
        let d = UserDefaults.standard
        let hasAccess = { Permissions.shared.calendarAccess == .fullAccess }
        let lead = { NotchCalendarSupport.countdownLeadMinutes(d.integer(forKey: DefaultsKey.notchCalendarCountdownLead)) }
        return [
            Setting("island.calendarAccess", calendar.permission, .permission(.calendar), visible: !hasAccess()),
            Setting("island.countdown", calendar.countdown, .toggle(DefaultsKey.notchCalendarCountdown),
                    help: calendar.countdownHint, changed: syncIsland),
            // Shown with the countdown off too: events chosen from their menu use the same lead.
            // A value outside the presets, from a backup or an older build, stays selectable.
            Setting("island.countdownLead", calendar.countdownLead, .choice(options: {
                Set(NotchCalendarSupport.countdownLeadPresets + [lead()]).sorted().map {
                    Choice(String($0), AgentFormat.duration(TimeInterval($0 * 60), locale: c.language.formattingLocale(),
                                                            style: .short))
                }
            }, get: { String(lead()) }, set: {
                if let minutes = Int($0) { d.set(minutes, forKey: DefaultsKey.notchCalendarCountdownLead) }
            }), changed: syncIsland),
            Setting("island.timeLeft", calendar.timeLeft, .toggle(DefaultsKey.notchCalendarTimeLeft),
                    help: calendar.timeLeftHint, changed: syncIsland),
            Setting("island.joinButton", calendar.joinButton, .toggle(DefaultsKey.notchCalendarJoinButton),
                    help: calendar.joinButtonHint, changed: syncIsland),
            Setting("island.weekNumbers", calendar.weekNumbers, .toggle(DefaultsKey.notchCalendarWeekNumbers)),
            Setting("island.calendars", calendar.calendars, .custom { NotchCalendarSelection() },
                    section: calendar.calendars, visible: hasAccess())
        ]
    }

    private static func islandAgents(_ c: CatalogContext) -> [Setting] {
        let text = FeatureStrings.notchAgents(c.language)
        let locale = c.language.formattingLocale()
        let d = UserDefaults.standard
        /// A saved value outside the presets stays in the menu.
        func amounts(_ key: String, _ presets: [Double], _ title: @escaping (Double) -> String) -> Control {
            .choice(options: {
                Set(presets + [d.double(forKey: key)]).sorted().map { Choice(String($0), title($0)) }
            }, get: { String(d.double(forKey: key)) }, set: {
                if let value = Double($0) { d.set(value, forKey: key) }
            })
        }
        let claude = FeatureStrings.claudeAccount(c.language).title
        let codex = FeatureStrings.codexAccounts(c.language).title
        let prices = {
            AgentUsageService.shared.pricesUpdated.map { " " + text.pricesFrom(AgentFormat.day($0, locale: locale)) } ?? ""
        }
        return [
            Setting("island.agents", text.agents, .custom { IslandAgentRows() }),
            Setting("island.agentLimits", text.limitsAs, .choice(DefaultsKey.notchAgentsLimitDisplay, [
                Choice(NotchAgentLimitDisplay.remaining.rawValue, text.remaining),
                Choice(NotchAgentLimitDisplay.used.rawValue, text.used)
            ]), section: text.liveTitle, changed: syncIsland),
            // The resting island shows this allowance whatever the live
            // reading, and the live reading uses it when it shows a limit.
            Setting("island.agentFocus", text.limitFocus, .choice(DefaultsKey.notchAgentsLimitFocus,
                NotchAgentLimitFocus.allCases.map { Choice($0.rawValue, text.limitFocus($0)) }),
                    section: text.liveTitle, changed: syncIsland),
            Setting("island.agentLive", text.liveActivity, .toggle(DefaultsKey.notchAgentsLiveActivity),
                    beside: .choice(DefaultsKey.notchAgentsReadout,
                                    NotchAgentReadout.allCases.map { Choice($0.rawValue, text.readout($0)) }),
                    section: text.liveTitle, keywords: [text.readout], changed: syncIsland),
            Setting("island.agentFinish", text.finishAlert, .toggle(DefaultsKey.notchAgentsFinishAlert),
                    beside: amounts(DefaultsKey.notchAgentsFinishMinimum, NotchAgentSupport.finishMinimums) {
                        $0 == 0 ? text.anyLength : AgentFormat.duration($0, locale: locale, style: .short)
                    }, section: text.alerts, help: text.finishAfter),
            Setting("island.agentLimit", text.limitAlert, .toggle(DefaultsKey.notchAgentsLimitAlert),
                    beside: amounts(DefaultsKey.notchAgentsLimitThreshold, NotchAgentSupport.limitThresholds) {
                        text.usedShare(AgentFormat.percent($0 / 100))
                    }, section: text.alerts, help: text.limitAt),
            Setting("island.agentBudget", text.budget,
                    amounts(DefaultsKey.notchAgentsDailyBudget, NotchAgentSupport.budgets) {
                        $0 == 0 ? text.off : AgentFormat.cost($0)
                    }, section: text.alerts),
            Setting("island.agentPrices", text.priceUpdates, .toggle(DefaultsKey.notchAgentsPriceUpdates),
                    section: text.alerts, help: text.priceUpdatesHint + prices()),
            Setting("island.agentCardsPage", text.cardsTitle, .page([
                Setting("island.agentCards", text.cardsTitle, .custom { IslandAgentCards() })
            ]), section: c.t.more),
            Setting("island.claudePage", claude, .page([
                Setting("island.claude", claude, .custom { ClaudeAccountSettings() }),
                Setting("island.claudeLimits", text.claudeLimitsTitle, .custom { IslandClaudeLimits() },
                        section: text.claudeLimitsTitle)
            ]), section: c.t.more, visible: d.bool(forKey: DefaultsKey.notchAgentsClaude)),
            Setting("island.codexPage", codex, .page([
                Setting("island.codex", codex, .custom { CodexAccountsSettings() })
            ]), section: c.t.more, visible: d.bool(forKey: DefaultsKey.notchAgentsCodex))
        ]
    }

    private static func islandTerms(_ module: NotchModule, _ c: CatalogContext) -> [String] {
        switch module {
        case .agents:
            return ["Claude", "Codex", "OpenCode", "GitHub Copilot", "Cursor", "AI", "tokens",
                    FeatureStrings.notchAgents(c.language).resetsCard]
        case .calendar: return [FeatureStrings.notchCalendar(c.language).joinMeeting]
        case .music: return ["music"]
        case .camera: return ["camera"]
        default: return []
        }
    }
}
