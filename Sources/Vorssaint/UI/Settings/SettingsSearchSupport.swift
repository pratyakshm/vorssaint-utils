// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

enum SettingsSearchSupport {
    private enum MatchRank {
        case exactTitle
        case title
        case keyword
    }

    /// Case-, diacritic- and width-insensitive containment: "métr" finds
    /// "Metrics", "moni" finds "Monitor". A blank query matches everything.
    /// Keywords let a page match by what lives inside it ("lid" finds
    /// Energy, "quick panel" finds Quick tools), not just by its name.
    static func matches(query: String, title: String, keywords: [String] = []) -> Bool {
        let foldedQuery = fold(query)
        guard !foldedQuery.isEmpty else { return true }
        return matchRank(foldedQuery: foldedQuery, title: title, keywords: keywords) != nil
    }


    private static func fold(_ value: String) -> String {
        // No locale: Turkish folds a dotted I to a dotless one, which would
        // make this page search answer differently there.
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                     locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Everyday words people type for an option whose label uses another
    /// term: "storage" finds "Low disk space". Keys and values are folded.
    private static let synonyms: [String: String] = [
        "storage": "disk", "drive": "disk", "ssd": "disk",
        "ram": "memory",
        "warn": "alert", "warning": "alert", "notify": "alert", "notification": "alert",
        "jiggle": "pointer slightly", "interval": "update every",
    ]

    /// The command bar ranks its own catalog, including English aliases.
    static func commandKeywords(_ labels: [String]) -> String {
        let folded = labels.map(fold)
        let aliases = synonyms.keys.sorted().filter { alias in
            guard let word = synonyms[alias] else { return false }
            return folded.contains { $0.contains(word) }
        }
        return (labels + aliases).joined(separator: " ")
    }

    /// The query itself, then the query with each synonym word replaced.
    private static func queryVariants(_ foldedQuery: String) -> [String] {
        let words = foldedQuery.split(separator: " ").map(String.init)
        let replaced = words.map { synonyms[$0] ?? $0 }
        guard replaced != words else { return [foldedQuery] }
        return [foldedQuery, replaced.joined(separator: " ")]
    }

    private static func keywordMatches(_ keyword: String, foldedQuery: String) -> Bool {
        let foldedKeyword = fold(keyword)
        return queryVariants(foldedQuery).contains { foldedKeyword.contains($0) }
    }

    private static func matchRank(foldedQuery: String,
                                   title: String,
                                   keywords: [String]) -> MatchRank? {
        if fold(title) == foldedQuery { return .exactTitle }
        if keywordMatches(title, foldedQuery: foldedQuery) { return .title }
        if keywords.contains(where: { keywordMatches($0, foldedQuery: foldedQuery) }) { return .keyword }
        return nil
    }

}

/// Content sizing for the resizable Settings window: tall enough by default
/// to show the whole sidebar without scrolling, and a size the user chose is
/// restored as is. Kept pure so the unit harness pins the rules.
enum SettingsWindowSupport {
    /// The layout's design size; the window can only grow from here.
    static let minContentWidth: Double = 772
    static let minContentHeight: Double = 528
    /// Tall default so every sidebar entry is visible on regular screens.
    static let preferredContentHeight: Double = 838
    /// Settings opens on the Space the user is looking at rather than on the
    /// Space it was last shown on. As an auxiliary window it can also join
    /// another app's full-screen Space; without that, opening it from the menu
    /// bar panel there switches to a desktop Space while the window appears
    /// somewhere else. It stays full-screen primary too, so it keeps its own
    /// full-screen mode. The behavior is set once: a window already on screen
    /// does not take a later change to it on the Space it is on.
    static let collectionBehavior: NSWindow.CollectionBehavior =
        [.moveToActiveSpace, .fullScreenPrimary, .fullScreenAuxiliary]

    /// Settings normally makes Vorssaint a regular app (Dock icon, Command
    /// Tab). Over a full-screen app it stays an accessory app instead: macOS
    /// puts a regular app's pop-up menus, and their glass backing window, on
    /// a desktop Space, so every dropdown in Settings opened out of sight.
    static func keepsAppRegular(overFullScreenApp: Bool) -> Bool {
        !overFullScreenApp
    }

    static func isValidContentSize(width: Double, height: Double) -> Bool {
        width >= minContentWidth && height >= minContentHeight
    }

    /// A saved size wins when it is at least the minimum (0 means unset);
    /// otherwise the tall default, capped to the screen's available height.
    static func initialContentSize(savedWidth: Double, savedHeight: Double,
                                   availableHeight: Double) -> (width: Double, height: Double) {
        if isValidContentSize(width: savedWidth, height: savedHeight) {
            return (savedWidth, savedHeight)
        }
        let height = min(preferredContentHeight, max(availableHeight, minContentHeight))
        return (minContentWidth, height)
    }

    /// Keep both full presentations intact. Small displays use a movable cascade
    /// rather than squeezing content or pushing a window outside the work area.
    static func tourPlacement(settingsSize: CGSize, tourSize: CGSize,
                              visibleFrame: CGRect) -> (settings: CGRect, tour: CGRect) {
        let area = visibleFrame.insetBy(dx: 20, dy: 20)
        let gap: CGFloat = 16
        var settings = CGRect(origin: area.origin, size: settingsSize)
        var tour = CGRect(origin: area.origin, size: tourSize)
        if settings.width + gap + tour.width <= area.width {
            settings.origin.x = area.midX - (settings.width + gap + tour.width) / 2
            tour.origin.x = settings.maxX + gap
            settings.origin.y = area.midY - settings.height / 2
            tour.origin.y = area.midY - tour.height / 2
        } else if settings.height + gap + tour.height <= area.height {
            settings.origin.y = area.midY - (settings.height + gap + tour.height) / 2
            tour.origin.y = settings.maxY + gap
            settings.origin.x = area.midX - settings.width / 2
            tour.origin.x = area.midX - tour.width / 2
        } else {
            tour.origin.x = area.maxX - tour.width
            tour.origin.y = area.maxY - tour.height
        }
        func contained(_ frame: CGRect) -> CGRect {
            var result = frame
            result.origin.x = max(area.minX, min(frame.minX, area.maxX - frame.width))
            result.origin.y = min(max(area.minY, frame.minY), area.maxY - frame.height)
            return result
        }
        return (contained(settings), contained(tour))
    }

    static func panelPlacement(preferredFrame: CGRect,
                               panelFrame: CGRect,
                               visibleFrame: CGRect) -> (frame: CGRect, closesPanel: Bool) {
        let avoidedFrame = frame(preferredFrame, avoiding: panelFrame, in: visibleFrame)
        let closesPanel = avoidedFrame.intersects(panelFrame)
        return (closesPanel ? clamped(preferredFrame, to: visibleFrame) : avoidedFrame,
                closesPanel)
    }

    private static func frame(_ frame: CGRect, avoiding panelFrame: CGRect,
                              in visibleFrame: CGRect) -> CGRect {
        let gap: CGFloat = 28
        let margin: CGFloat = 20
        var adjusted = frame

        let leftX = panelFrame.minX - gap - frame.width
        let rightX = panelFrame.maxX + gap
        if panelFrame.midX >= visibleFrame.midX, leftX >= visibleFrame.minX + margin {
            adjusted.origin.x = min(frame.origin.x, leftX)
        } else if panelFrame.midX < visibleFrame.midX,
                  rightX + frame.width <= visibleFrame.maxX - margin {
            adjusted.origin.x = max(frame.origin.x, rightX)
        } else {
            let belowY = panelFrame.minY - gap - frame.height
            let aboveY = panelFrame.maxY + gap
            if belowY >= visibleFrame.minY + margin {
                adjusted.origin.y = min(frame.origin.y, belowY)
            } else if aboveY + frame.height <= visibleFrame.maxY - margin {
                adjusted.origin.y = max(frame.origin.y, aboveY)
            }
        }

        return clamped(adjusted, to: visibleFrame)
    }

    private static func clamped(_ frame: CGRect, to visibleFrame: CGRect) -> CGRect {
        let margin: CGFloat = 20
        var clamped = frame
        clamped.origin.x = min(max(clamped.origin.x, visibleFrame.minX + margin),
                               visibleFrame.maxX - frame.width - margin)
        clamped.origin.y = min(max(clamped.origin.y, visibleFrame.minY + margin),
                               visibleFrame.maxY - frame.height - margin)
        return clamped
    }
}
