// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Why something new is on screen, when a click put it there.
enum SettingsArrival {
    /// A page further in, or the one before it.
    case forward, back
    /// The window opened, or what stood behind More or Add.
    case reveal
}

/// How a new view comes in: a page from the side it lies on, a tile or a card
/// from just below, one after the other. The view it replaces is gone at once,
/// so nothing is laid out twice and a click never waits for an animation.
struct Entrance: ViewModifier {
    private let x: CGFloat
    private let y: CGFloat
    private let delay: Double
    private let faint: Double
    /// Read once, when the view is made; what the model says later is about
    /// other views.
    @State private var isHere: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private init(x: CGFloat = 0, y: CGFloat = 0, delay: Double = 0, faint: Double = 0) {
        self.x = x
        self.y = y
        self.delay = delay
        self.faint = faint
        _isHere = State(initialValue: x == 0 && y == 0)
    }

    static func page(_ arrival: SettingsArrival?) -> Entrance {
        switch arrival {
        // Not from nothing: the page before it is gone, and one empty frame
        // between the two reads as a flash.
        case .forward: return Entrance(x: DS.Motion.travel, faint: 0.35)
        case .back: return Entrance(x: -DS.Motion.travel, faint: 0.35)
        case .reveal, nil: return Entrance()
        }
    }

    /// The last of many must not keep anyone waiting. `after` leaves the ones
    /// that make room the time to do so.
    static func item(_ index: Int, _ arrival: SettingsArrival?, after wait: Double = 0) -> Entrance {
        guard arrival == .reveal else { return Entrance() }
        return Entrance(y: DS.Motion.rise, delay: wait + Double(min(max(index, 0), 6)) * DS.Motion.stagger)
    }

    func body(content: Content) -> some View {
        // Not `withAnimation`: that would also fade the page being replaced and
        // keep its scroll view around, where the model looks for the new one.
        content
            .animation(DS.Motion.enter.delay(delay)) {
                $0.offset(x: isHere || reduceMotion ? 0 : x, y: isHere || reduceMotion ? 0 : y)
                    .opacity(isHere ? 1 : faint)
            }
            .onAppear { isHere = true }
    }
}
