// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// How often each tool is used, so Settings can list the most used first.
/// Counts and times only, on this Mac only, left out of backups. Entries are
/// filed under a feature's raw value, or under a Settings tool's own id for
/// what is done in Settings. Main thread only, as every caller already is.
enum ToolUsage {
    /// Held steps of one adjustment (brightness, volume) are one use.
    private static let burstSeconds: TimeInterval = 10
    private static let writeDelay: TimeInterval = 5

    private static var usage = CommandBarUsage.decode(
        UserDefaults.standard.string(forKey: DefaultsKey.toolUsage))
    private static var writePending = false

    static func record(_ id: String) {
        let now = Date().timeIntervalSince1970
        if let last = usage[id]?.lastUsed, (0..<burstSeconds).contains(now - last) { return }
        usage = CommandBarUsage.recording(usage, id: id, now: now)
        guard !writePending else { return }
        writePending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + writeDelay) {
            writePending = false
            // Cleared since: nothing to write, and the key stays absent.
            guard !usage.isEmpty else { return }
            UserDefaults.standard.set(CommandBarUsage.encode(usage), forKey: DefaultsKey.toolUsage)
        }
    }

    static func record(_ feature: AppFeature?) {
        if let feature { record(feature.rawValue) }
    }

    static func clear() {
        usage = [:]
        UserDefaults.standard.removeObject(forKey: DefaultsKey.toolUsage)
    }

    /// Most used first, with the Command Bar's own ranking: how often, then how
    /// recently. Tools never used keep the given order, after the used ones.
    static func order(_ ids: [String]) -> [String] {
        CommandBarUsage.categoryIDs(usage: usage, available: ids)
    }

    /// The same for tools made of several features: their uses add up.
    static func order(_ tools: [(id: String, features: [AppFeature])]) -> [String] {
        order(tools, usage: usage)
    }

    static func order(_ tools: [(id: String, features: [AppFeature])],
                      usage: [String: CommandBarUse]) -> [String] {
        var combined: [String: CommandBarUse] = [:]
        for tool in tools {
            // A set, because a tool's id may equal its feature's raw value.
            let uses = Set([tool.id] + tool.features.map(\.rawValue)).compactMap { usage[$0] }
            guard let last = uses.map(\.lastUsed).max() else { continue }
            combined[tool.id] = CommandBarUse(count: uses.map(\.count).reduce(0, +), lastUsed: last)
        }
        return CommandBarUsage.categoryIDs(usage: combined, available: tools.map(\.id))
    }

    // MARK: Which feature was used

    /// The feature behind a stored shortcut. Keys of radial menu profiles and
    /// Command Bar rows belong to no role; those report what they run instead.
    static func feature(shortcutKey: String?) -> AppFeature? {
        guard let shortcutKey else { return nil }
        return GlobalShortcutRole.allCases.first { $0.storageKey == shortcutKey }?.feature
    }

    /// The feature a Command Bar row runs, read from the row's stable id
    /// (`CommandBarCatalog`); nil for rows that belong to no tool of ours,
    /// such as apps, files, links, answers and Settings pages.
    static func feature(commandBarRow id: String) -> AppFeature? {
        let parts = id.split(separator: ".", maxSplits: 2).map(String.init)
        guard let kind = parts.first else { return nil }
        let name = parts.count > 1 ? parts[1] : ""
        switch kind {
        case "toggle": return AppFeature(rawValue: name)
        case "clipboard": return .clipboardHistory
        case "snippet": return .textSnippets
        case "kill": return .killProcess
        case "uninstall": return .uninstaller
        case "selection":
            switch name {
            case "cleanLink": return .urlCleaner
            case "shelf": return .shelf
            case "uninstall": return .uninstaller
            default: return nil
            }
        case "action":
            switch name {
            case "scrollingScreenshot", "recentCaptures": return .screenshot
            case "screenQR": return .screenOCR
            case "clipboardWindow", "clipboardClearRecent": return .clipboardHistory
            case "snippetLibrary": return .textSnippets
            case "volume", "soundMute": return .mixer
            case "soundOutput": return .soundOutputSwitcher
            case "darkMode", "lockScreen", "displayOff", "screenSaver", "ejectDisks",
                 "hiddenFiles", "desktopIcons", "emptyTrash":
                return .quickToggles
            case "quitAllApps", "quitAllExceptFront": return .quitApps
            case "cleanURL": return .urlCleaner
            case "layout": return .windowLayout
            default: return AppFeature(rawValue: name)
            }
        default: return nil
        }
    }
}
