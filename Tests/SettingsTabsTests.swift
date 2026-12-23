// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The production `SettingsModel.Tabs`, over the production places.
enum SettingsTabsTests {
    private typealias Place = SettingsModel.Place

    static func run(_ suite: TestSuite) {
        let dock = Place.page(tool: "dock", setting: nil), mouse = Place.page(tool: "mouse", setting: nil)
        let deep = Place.page(tool: "mouse", setting: "mouse.zoom")
        func isTool(_ id: String) -> (Place) -> Bool {
            { place in
                if case .page(id, _) = place { return true }
                return false
            }
        }

        // Open, go round and close.
        var tabs = SettingsModel.Tabs()
        suite.expect(tabs.all.count == 1 && tabs.front.place == .home, "Settings starts with one tab at Home")
        let first = tabs.frontID
        tabs.close(first)
        suite.expect(tabs.all.count == 1, "the last tab does not close by itself")
        tabs.open([.home, dock], inFront: false)
        tabs.open([.home, .place(.input), deep], inFront: false)
        suite.expect(tabs.frontID == first && tabs.all.map(\.place) == [.home, dock, deep],
                     "tabs opened behind go to the end and leave the front one alone")
        tabs.step(-1)
        suite.expect(tabs.front.place == deep, "stepping back from the first tab reaches the last")
        tabs.step(1)
        suite.expect(tabs.frontID == first, "stepping on from the last tab reaches the first")
        tabs.select(number: 2)
        suite.expect(tabs.front.place == dock, "Command-2 is the second tab")
        tabs.select(number: 8)
        suite.expect(tabs.front.place == dock, "a number without a tab changes nothing")
        tabs.select(number: 9)
        suite.expect(tabs.front.place == deep, "Command-9 is the last tab")

        // Close and bring back.
        tabs.front.query = "zoom"
        let last = tabs.frontID
        tabs.close(last)
        suite.expect(tabs.front.place == dock, "closing the last tab in line goes to the one before it")
        tabs.close(first)
        suite.expect(tabs.all.count == 1 && tabs.front.place == dock, "closing a tab behind keeps the front one")
        tabs.reopen()
        suite.expect(tabs.frontID == first && tabs.all.first?.id == first, "a tab comes back where it was")
        tabs.reopen()
        suite.expect(tabs.frontID == last && tabs.front.query == "zoom" && tabs.front.stack == [.home, .place(.input), deep],
                     "a tab comes back with its search and its way back")
        tabs.reopen()
        suite.expect(tabs.all.count == 3, "with nothing closed there is nothing to bring back")

        // Order.
        tabs.move(last, to: 0)
        suite.expect(tabs.all.map(\.place) == [deep, .home, dock] && tabs.frontID == last,
                     "a moved tab stays in front")
        tabs.move(last, to: 7)
        suite.expect(tabs.all.first?.id == last, "a tab does not move past the end")

        // Links from outside.
        tabs.goToTab(showing: [isTool("dock")])
        suite.expect(tabs.front.place == dock && tabs.all.count == 3, "a link goes to the tab that shows its tool")
        tabs.goToTab(showing: [isTool("none"), { $0 == .place(.input) }])
        suite.expect(tabs.all.count == 4 && tabs.front.stack == [.home], "a link from another page gets a tab of its own")
        tabs.goToTab(showing: [isTool("none")])
        suite.expect(tabs.all.count == 4, "a link takes over a front tab that is at Home")
        tabs.front.query = "sound"
        tabs.goToTab(showing: [isTool("none")])
        suite.expect(tabs.all.count == 5, "a link leaves a search alone")
        tabs.open([.home, mouse], inFront: true)
        tabs.goToTab(showing: [isTool("mouse")])
        suite.expect(tabs.front.place == mouse, "of two tabs with the tool the front one wins")
        tabs.select(first)
        tabs.goToTab(showing: [{ $0 == .place(.input) }, isTool("dock")])
        suite.expect(tabs.front.place == dock, "without the closest match the next best tab is used")

        // Between two openings of the window.
        var kept = SettingsModel.Tabs()
        suite.expect(kept.saved == nil, "one tab is not remembered")
        kept.open([.home, dock], inFront: false)
        kept.open([.home, .place(.input), mouse, deep], inFront: true)
        guard let data = kept.saved, let back = SettingsModel.Tabs(saved: data, exists: { _ in true }) else {
            suite.expect(false, "two or more tabs are remembered")
            return
        }
        suite.expect(back.all.map(\.stack) == kept.all.map(\.stack) && back.front.place == deep,
                     "the remembered tabs open with their places and the same one in front")
        var gone = SettingsModel.Tabs(saved: data, exists: { $0 != deep && $0 != dock })
        suite.expect(gone?.all.map(\.stack) == [[.home], [.home], [.home, .place(.input), mouse]],
                     "a page that is gone falls back to the one before it")
        gone?.open([.home], inFront: true)
        suite.expect(Set(gone?.all.map(\.id) ?? []).count == 4, "a tab opened after the remembered ones is its own")
        suite.expect(SettingsModel.Tabs(saved: Data("x".utf8), exists: { _ in true }) == nil, "damaged tabs are ignored")
        suite.expect(SettingsBackupSupport.machineStateKeys.contains(DefaultsKey.settingsTabs), "open tabs stay out of backups")
    }
}
