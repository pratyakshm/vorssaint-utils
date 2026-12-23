// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

extension ToolPlace.ID: Codable {}

extension SettingsModel {
    /// One tab at rest: a few values, never a view.
    struct Tab: Identifiable, Equatable {
        let id: Int
        var stack: [Place] = [.home]
        var query = ""
        var selection: Item?
        var offset: CGFloat = 0
        /// Where the lists behind this place were left, by depth.
        var offsets: [Int: CGFloat] = [:]
        /// Screens that also show what is off.
        var opened: Set<String> = []

        var place: Place { stack.last ?? .home }
    }

    /// The window's tabs. Never empty. What the front one holds is only as
    /// fresh as the model's last `stash`.
    struct Tabs: Equatable {
        private struct Closed: Equatable {
            let tab: Tab
            let index: Int
        }

        private struct Saved: Codable {
            let stacks: [[Place]]
            let front: Int
        }

        private(set) var all = [Tab(id: 0)]
        private(set) var frontID = 0
        private var closed: [Closed] = []
        private var nextID = 1

        init() {}

        private var frontIndex: Int { all.firstIndex { $0.id == frontID } ?? 0 }

        var front: Tab {
            get { all[frontIndex] }
            set { all[frontIndex] = newValue }
        }

        mutating func open(_ stack: [Place], selection: Item? = nil, inFront: Bool) {
            all.append(Tab(id: nextID, stack: stack, selection: selection))
            if inFront { frontID = nextID }
            nextID += 1
        }

        mutating func select(_ id: Int) {
            if all.contains(where: { $0.id == id }) { frontID = id }
        }

        /// Round the ends, as in a browser.
        mutating func step(_ step: Int) {
            frontID = all[(frontIndex + step + all.count) % all.count].id
        }

        /// Counts from 1; 9 is always the last one.
        mutating func select(number: Int) {
            let index = number == 9 ? all.count - 1 : number - 1
            if all.indices.contains(index) { frontID = all[index].id }
        }

        /// The last tab stays: closing it is closing the window.
        mutating func close(_ id: Int) {
            guard all.count > 1, let index = all.firstIndex(where: { $0.id == id }) else { return }
            closed = closed.suffix(9) + [Closed(tab: all.remove(at: index), index: index)]
            if frontID == id { frontID = all[min(index, all.count - 1)].id }
        }

        mutating func reopen() {
            guard let last = closed.popLast() else { return }
            all.insert(last.tab, at: min(last.index, all.count))
            frontID = last.tab.id
        }

        mutating func move(_ id: Int, to index: Int) {
            guard all.indices.contains(index), let from = all.firstIndex(where: { $0.id == id }) else { return }
            all.insert(all.remove(at: from), at: index)
        }

        /// Puts the tab for a link from outside in front: one that already
        /// shows it, else the front tab while it is at Home, else a new one.
        /// Closest match first; of equal ones the front tab wins.
        mutating func goToTab(showing matches: [(Place) -> Bool]) {
            for match in matches {
                if match(front.place) { return }
                if let tab = all.first(where: { match($0.place) }) {
                    frontID = tab.id
                    return
                }
            }
            if front.stack != [.home] || !front.query.isEmpty { open([.home], inFront: true) }
        }

        // MARK: - Between two openings of the window

        /// Places only, and nothing for a single tab.
        var saved: Data? {
            guard all.count > 1 else { return nil }
            return try? JSONEncoder().encode(Saved(stacks: all.map(\.stack), front: frontIndex))
        }

        /// A tool that is gone takes its place, and those inside it, along.
        init?(saved data: Data, exists: (Place) -> Bool) {
            guard let saved = try? JSONDecoder().decode(Saved.self, from: data), saved.stacks.count > 1 else { return nil }
            all = saved.stacks.enumerated().map { index, stack in
                let kept = Array(stack.prefix(while: exists))
                return Tab(id: index, stack: kept.first == .home ? kept : [.home])
            }
            nextID = all.count
            frontID = min(max(saved.front, 0), all.count - 1)
        }
    }
}
