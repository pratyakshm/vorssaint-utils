// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// What a group file builds its tools from. A class so that the large string
/// tables are never copied.
final class CatalogContext {
    let language: AppLanguage
    /// The app's main strings.
    let s: Strings
    /// Names and one-line descriptions of features.
    let hub: FeatureHubStrings
    /// Words of the Settings window itself.
    let t: SettingsCatalogStrings

    init(_ language: AppLanguage) {
        self.language = language
        s = Strings.localized(language)
        hub = FeatureStrings.hub(language)
        t = FeatureStrings.settingsCatalog(language)
    }

    func title(_ feature: AppFeature) -> String { feature.hubTitle(s, hub: hub, language: language) }
    func line(_ feature: AppFeature) -> String { feature.hubDescription(hub) }
}

/// Every tool Settings knows, in the order All tools shows them. Built once
/// per language; what changes while the app runs is read through closures.
final class Catalog {
    /// A setting with the tool it belongs to and, for one on a pushed page,
    /// the settings that lead there.
    struct Found {
        let tool: Tool
        let setting: Setting
        let path: [Setting]
    }

    let context: CatalogContext
    let tools: [Tool]
    let settings: [Found]

    static var shared: Catalog {
        let language = L10n.shared.language
        if let current, current.context.language == language { return current }
        let built = Catalog(language)
        current = built
        return built
    }

    private static var current: Catalog?
    static func releaseCachedCatalog() { current = nil }

    init(_ language: AppLanguage) {
        let c = CatalogContext(language)
        context = c
        tools = Self.windows(c) + Self.input(c) + Self.launchFiles(c) + Self.captureSoundDisplay(c)
            + Self.system(c) + Self.island(c) + Self.app(c)
        settings = tools.flatMap { tool in Self.flatten(tool.settings, of: tool, path: []) }
        #if DEBUG || VORSSAINT_DEVELOPMENT
        check()
        #endif
    }

    private static func flatten(_ settings: [Setting], of tool: Tool, path: [Setting]) -> [Found] {
        settings.flatMap { setting -> [Found] in
            var found = [Found(tool: tool, setting: setting, path: path)]
            switch setting.control {
            case .page(let inner), .togglePage(_, _, _, let inner):
                found += flatten(inner, of: tool, path: path + [setting])
            default:
                break
            }
            return found
        }
    }

    func tool(_ id: String) -> Tool? { tools.first { $0.id == id } }
    func tool(for feature: AppFeature) -> Tool? { tools.first { $0.features.contains(feature) } }

    /// Where an old Settings destination leads now: the setting that claims
    /// it, else a tool whose feature lived there, else a tool on that page.
    func target(of destination: FeatureSettingsDestination, feature: AppFeature? = nil) -> (tool: Tool, setting: Found?)? {
        if let id = destination.catalogToolID, let tool = tool(id) {
            let setting = settings.first { $0.tool.id == id && $0.setting.id == destination.catalogSettingID }
            return (tool, setting)
        }
        if let feature, let found = settings.first(where: {
            guard case .feature(let switched) = $0.setting.control else { return false }
            return switched == feature
        }) {
            return (found.tool, found)
        }
        if destination.page == .features, feature == nil { return nil }
        if let found = settings.first(where: { $0.setting.links.contains(destination) }) {
            return (found.tool, found)
        }
        let own = feature.flatMap(tool(for:))
            ?? tools.first { $0.features.contains { $0.settingsDestination == destination } }
        if let own {
            // A tool of several features: land on that feature's switch.
            let switches = settings.first {
                guard $0.tool.id == own.id, case .feature(let switched) = $0.setting.control else { return false }
                return feature.map { $0 == switched } ?? (switched.settingsDestination == destination)
            }
            return (own, switches)
        }
        let samePage = tools.first { $0.pages.contains(destination.page) }
            ?? tools.first { $0.features.contains { $0.settingsDestination.page == destination.page } }
        return samePage.map { ($0, nil) }
    }

    /// The update digest still groups the Island and its extensions under one row.
    func releaseItems(isAvailable: (AppFeature) -> Bool) -> [SettingsSidebarItem] {
        tools.flatMap { tool -> [SettingsSidebarItem] in
            if tool.main == .notch {
                guard isAvailable(.notch) else { return [] }
                return [SettingsSidebarItem(id: .page(.notch), destination: .init(.notch),
                                            title: tool.title, icon: AppFeature.notch.symbolName)]
            }
            return tool.features.filter(isAvailable).map { feature in
                let legacy = feature.settingsDestination
                let found = target(of: legacy, feature: feature)?.setting
                let destination: FeatureSettingsDestination
                if case .window = tool.opens {
                    destination = legacy
                } else {
                    destination = .init(toolID: tool.id, settingID: found?.setting.id)
                }
                let title = tool.features.count == 1 || feature == tool.main
                    ? tool.title : found?.setting.title ?? context.title(feature)
                return SettingsSidebarItem(id: .feature(feature), destination: destination,
                                           title: title, icon: feature.symbolName)
            }
        }
    }

    #if DEBUG || VORSSAINT_DEVELOPMENT
    /// Said once per build of the catalog, so a gap shows in the console.
    private func check() {
        let missing = AppFeature.allCases.filter { tool(for: $0) == nil }.map(\.rawValue)
        if !missing.isEmpty { NSLog("Settings catalog: no tool for %@", missing.joined(separator: ", ")) }
        var seen = Set<String>()
        for id in tools.map(\.id) + settings.map(\.setting.id) where !seen.insert(id).inserted {
            NSLog("Settings catalog: id used twice: %@", id)
        }
        for tool in tools {
            if case .page = tool.opens { continue }
            // Custom views are often notices that are empty most of the time.
            let core = tool.settings.filter {
                if case .customView = $0.control { return false }
                return $0.tier == .core
            }
            guard core.count > 5 else { continue }
            NSLog("Settings catalog: more than five core settings in %@", tool.id)
        }
    }
    #endif
}
