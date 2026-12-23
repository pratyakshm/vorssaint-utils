// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    // MARK: - At rest

    static func islandRest(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let editor = FeatureStrings.notchEditor(c.language)
        let low = NotchLowBatteryStrings.localized(c.language)
        let d = UserDefaults.standard
        let percent: (Double) -> String = { "\(Int($0))%" }
        let scale = Double(NotchSupport.batteryLevelScale.lowerBound)...Double(NotchSupport.batteryLevelScale.upperBound)
        // A saved battery reading on a Mac without a battery rests with nothing.
        let saved = { () -> NotchIdleContent in
            let choice = NotchIdleContent(rawValue: d.string(forKey: DefaultsKey.notchIdleContent) ?? "") ?? .none
            return choice == .battery && !PowerSampler.hasInternalBattery ? .none : choice
        }
        let red = { NotchSupport.sanitizedLowBatteryThreshold(d.integer(forKey: DefaultsKey.notchLowBatteryThreshold)) }
        let amber = { NotchSupport.earlyBatteryThreshold(d.integer(forKey: DefaultsKey.notchLowBatteryEarlyThreshold), above: red()) }
        let showsBattery = { saved() == .battery && NotchSupport.canRest(with: .battery) }
        let turnsRed = { showsBattery() && d.bool(forKey: DefaultsKey.notchLowBatteryTint) }
        return [
            Setting("island.idle", t.idleContent, .choice(options: {
                // With the companion on, the island rests with it when it has
                // nothing else to show, unless it hides when idle.
                let companion = d.bool(forKey: DefaultsKey.notchEnabled) && AppFeature.notchMascot.isOn
                    && !d.bool(forKey: DefaultsKey.notchMascotHidesWhenIdle)
                return [Choice(NotchIdleContent.none.rawValue,
                               companion ? FeatureStrings.notchMascot(c.language).title : t.idleNone)]
                    + (PowerSampler.hasInternalBattery ? [Choice(NotchIdleContent.battery.rawValue, t.battery)] : [])
                    + [Choice(NotchIdleContent.music.rawValue, t.music)]
                    + (NotchSupport.canRest(with: .agents) || saved() == .agents
                        ? [Choice(NotchIdleContent.agents.rawValue, FeatureStrings.notchAgents(c.language).restingTitle)] : [])
            }, get: { saved().rawValue }, set: { d.set($0, forKey: DefaultsKey.notchIdleContent) }), changed: syncIsland),
            // A choice the island cannot rest with just now waits for this.
            Setting("island.idleFix", restBlocker(saved(), editor, c), .button(c.t.open) { openRestBlocker(saved()) },
                    visible: !NotchSupport.canRest(with: saved())),
            Setting("island.batteryRed", low.title, .toggle(DefaultsKey.notchLowBatteryTint),
                    help: low.caption, visible: showsBattery()),
            Setting("island.batteryRedLevel", low.threshold, .slider(scale, step: 1, format: percent,
                    get: { Double(red()) }, set: {
                        d.set(NotchSupport.sanitizedLowBatteryThreshold(Int($0.rounded())), forKey: DefaultsKey.notchLowBatteryThreshold)
                        // Raising red past amber carries amber along above it.
                        d.set(amber(), forKey: DefaultsKey.notchLowBatteryEarlyThreshold)
                    }), visible: turnsRed()),
            Setting("island.batteryAmber", low.early, .toggle(DefaultsKey.notchLowBatteryEarly),
                    help: low.earlyCaption, visible: turnsRed()),
            Setting("island.batteryAmberLevel", low.earlyThreshold, .slider(scale, step: 1, format: percent,
                    get: { Double(amber()) }, set: {
                        d.set(NotchSupport.earlyBatteryThreshold(Int($0.rounded()), above: red()),
                              forKey: DefaultsKey.notchLowBatteryEarlyThreshold)
                    }), visible: turnsRed() && d.bool(forKey: DefaultsKey.notchLowBatteryEarly)),
            Setting("island.batteryMenuBar", low.menuBar, .toggle(DefaultsKey.notchLowBatteryMenuBar), visible: turnsRed()),
            Setting("island.coverMenus", t.coverMenus, .toggle(DefaultsKey.notchCoversMenus),
                    help: t.coverMenusHint, changed: syncIsland)
        ]
    }

    private static func restBlocker(_ content: NotchIdleContent, _ editor: NotchEditorStrings, _ c: CatalogContext) -> String {
        switch content {
        case .none: return ""
        case .battery: return AppFeature.monitorPower.enableReason(L10n.shared)
        case .music: return editor.showPage(NotchModule.music.title(c.language))
        case .agents:
            return AppFeature.notchAgents.isAvailable ? editor.showPage(NotchModule.agents.title(c.language))
                : AppFeature.notchAgents.enableReason(L10n.shared)
        }
    }

    private static func openRestBlocker(_ content: NotchIdleContent) {
        switch content {
        case .none: break
        case .battery: AppFeature.monitorPower.showInFeatures()
        case .agents where !AppFeature.notchAgents.isAvailable: AppFeature.notchAgents.showInFeatures()
        case .music: SettingsRouter.shared.request(FeatureSettingsDestination(notch: .module(.music)))
        case .agents: SettingsRouter.shared.request(FeatureSettingsDestination(notch: .module(.agents)))
        }
    }

    // MARK: - Companion

    static func islandCompanion(_ c: CatalogContext) -> [Setting] {
        let text = FeatureStrings.notchMascot(c.language)
        let d = UserDefaults.standard
        return [
            Setting("island.companionStyle", text.style, .custom { IslandCompanionLook(part: .style) }),
            Setting("island.companionShape", text.shape, .custom { IslandCompanionLook(part: .shape) },
                    visible: IslandCompanionLook.saved(d).style == .minimal),
            Setting("island.companionColor", text.color, .custom { IslandCompanionLook(part: .color) }),
            // It rests beside a camera, real or drawn, so the side it takes
            // matters. A capsule holds it in the middle.
            Setting("island.companionSide", text.side, .choice(DefaultsKey.notchMascotSide,
                NotchMascotSide.allCases.map { Choice($0.rawValue, text.side($0)) }),
                    visible: NotchSupport.hasNotchedDisplay || NotchSilhouette.current() == .notch),
            Setting("island.companionVisits", text.visits, .toggle(DefaultsKey.notchMascotVisits),
                    beside: .choice(DefaultsKey.notchMascotVisitFrequency,
                                    NotchMascotVisitFrequency.allCases.map { Choice($0.rawValue, text.frequency($0)) }),
                    help: text.visitsHint, keywords: [text.frequency]),
            Setting("island.companionReactions", text.reactions, .toggle(DefaultsKey.notchMascotReactions),
                    help: text.reactionsHint),
            Setting("island.companionHides", text.hidesWhenIdle, .toggle(DefaultsKey.notchMascotHidesWhenIdle),
                    help: text.hidesWhenIdleHint),
            Setting("island.companionHello", text.visitMoment, .button(text.sayHi) { _ = NotchService.shared.greetMascot() },
                    help: text.sayHiHint)
        ]
    }

    /// Whether the Command Bar comes out of the island, and how.
    static func islandCommandBar(_ c: CatalogContext) -> Setting {
        let text = FeatureStrings.notchMascot(c.language)
        let d = UserDefaults.standard
        return Setting("island.commandBar", text.commandBar, .toggle(get: {
            (CommandBarOpeningStyle(rawValue: d.string(forKey: DefaultsKey.commandBarOpeningStyle) ?? "") ?? .island) == .island
        }, set: {
            d.set(($0 ? CommandBarOpeningStyle.island : .popup).rawValue, forKey: DefaultsKey.commandBarOpeningStyle)
        }), beside: .choice(options: {
            NotchCommandBarStyle.allCases.map { Choice($0.rawValue, text.commandBarStyle($0)) }
        }, get: {
            (NotchCommandBarStyle(rawValue: d.string(forKey: DefaultsKey.notchCommandBarStyle) ?? "") ?? .droplet).rawValue
        }, set: { d.set($0, forKey: DefaultsKey.notchCommandBarStyle) }),
                       help: text.commandBarHint, keywords: [text.opensAs], feature: .commandBar)
    }
}
