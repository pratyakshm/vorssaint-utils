// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The popover's tab bar. No tab has a box around it. The glyphs swell toward
/// the pointer instead, so the bar shows where a click will land as the
/// pointer moves along it, and the tab under the pointer says its name. The
/// chosen tab is lit in the accent color. Pressing and sliding along the bar
/// runs through the pages.
struct PanelDock: View {
    struct Tab: Identifiable {
        let id: PanelSectionID
        let title: String
        var beacon: (color: Color, pulsing: Bool)?
    }

    static let height: CGFloat = 42
    private static let glyphRow: CGFloat = 27

    let tabs: [Tab]
    let active: PanelSectionID
    let width: CGFloat
    /// -1...1: how far a swipe has pulled the page, which the dot leans with.
    var lean: CGFloat = 0
    let focus: FocusState<PanelSectionID?>.Binding
    let select: (PanelSectionID) -> Void

    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the pointer is along the bar, while it is over it.
    @State private var pointer: CGFloat?
    @State private var nameWidth: CGFloat = 0

    private var cell: CGFloat { width / CGFloat(max(1, tabs.count)) }

    private func center(_ index: Int) -> CGFloat { (CGFloat(index) + 0.5) * cell }

    private func index(at x: CGFloat) -> Int {
        min(tabs.count - 1, max(0, Int(x / cell)))
    }

    var body: some View {
        // No gaps between the cells: every point of the bar belongs to a tab.
        HStack(spacing: 0) {
            ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                Button {
                    select(tab.id)
                } label: {
                    PanelDockGlyph(symbol: tab.id.symbolName,
                                   isActive: tab.id == active,
                                   swell: swell(index),
                                   beacon: tab.beacon)
                        .frame(height: Self.glyphRow)
                        .frame(width: cell, height: Self.height, alignment: .top)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PanelDockPressStyle())
                .focused(focus, equals: tab.id)
                // Focusing a tab opens it, so its light already marks the focus.
                .focusEffectDisabled()
                // VoiceOver reads the section name, not the symbol's, and
                // hears which one is showing.
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(tab.id == active ? .isSelected : [])
            }
        }
        .frame(width: width, height: Self.height)
        .overlay(alignment: .bottomLeading) { dot }
        .overlay(alignment: .bottomLeading) { name }
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let location): follow(location.x)
            case .ended: release()
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { drag in
                    guard !tabs.isEmpty else { return }
                    follow(drag.location.x)
                    let tab = tabs[index(at: drag.location.x)].id
                    guard tab != active else { return }
                    PanelHaptics.align()
                    select(tab)
                }
                .onEnded { drag in
                    let bounds = CGRect(x: 0, y: 0, width: width, height: Self.height)
                    if !bounds.contains(drag.location) { release() }
                }
        )
    }

    /// 0...1: how close the pointer is to a tab. Only the neighbours feel it.
    private func swell(_ index: Int) -> CGFloat {
        guard let pointer else { return 0 }
        let distance = (pointer - center(index)) / (cell * 0.72)
        return exp(-distance * distance)
    }

    private func follow(_ x: CGFloat) {
        let first = pointer == nil
        // Entering eases in; after that the glyphs keep up with the pointer.
        withAnimation(first ? .spring(duration: 0.26, bounce: 0.1) : .interactiveSpring(duration: 0.12)) {
            pointer = min(width, max(0, x))
        }
    }

    private func release() {
        withAnimation(.spring(duration: 0.36, bounce: 0.12)) { pointer = nil }
    }

    /// The selection dot. It slides from tab to tab with the page, and leans a
    /// few points the way a swipe is about to go. A name takes its place while
    /// the pointer is on the bar.
    private var dot: some View {
        let position = center(tabs.firstIndex { $0.id == active } ?? 0)
        return Circle()
            .fill(accent)
            .frame(width: 4, height: 4)
            .shadow(color: accent.opacity(0.7), radius: 3)
            .offset(x: position - 2, y: -5)
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: position)
            .offset(x: -max(-1, min(1, lean)) * 10)
            .opacity(pointer == nil ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var name: some View {
        if let pointer, !tabs.isEmpty {
            let hovered = index(at: pointer)
            let half = nameWidth / 2
            Text(tabs[hovered].title)
                .font(DS.Font.tabLabel)
                .foregroundStyle(tabs[hovered].id == active ? accent : HUDInk.secondary)
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { nameWidth = $0 }
                // Long names at either end stay inside the panel.
                .offset(x: min(max(center(hovered), half), width - half) - half)
                .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0), value: hovered)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

private struct PanelDockGlyph: View {
    let symbol: String
    let isActive: Bool
    let swell: CGFloat
    let beacon: (color: Color, pulsing: Bool)?

    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A chosen glyph gives and springs back.
    @State private var bounce: CGFloat = 1

    /// Drawn at its largest size and scaled down, so it is sharp when swollen.
    private static let restScale: CGFloat = 0.78

    var body: some View {
        let grown = reduceMotion ? 0 : swell
        ZStack {
            if isActive {
                // The chosen glyph is a lamp: it gives off light rather than
                // sitting on a plate.
                glyph.instrumentInk(.lit(accent))
            } else {
                // The others are cut into the bar and rise toward the pointer.
                // Both are drawn once; only their opacity follows it.
                glyph.instrumentInk(.engraved).opacity(1 - swell)
                glyph.instrumentInk(.raised).opacity(swell)
            }
        }
            .overlay(alignment: .topTrailing) {
                if let beacon {
                    TacticalStatusDot(color: beacon.color, size: 5, pulsing: beacon.pulsing)
                        .offset(x: 6, y: -3)
                }
            }
            // `symbolEffect` would redraw a glyph of several parts, such as the
            // moon, on every frame, and hold the main thread for it.
            .scaleEffect((Self.restScale + (1 - Self.restScale) * grown) * bounce, anchor: .center)
            .offset(y: -1.5 * grown)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isActive)
            .onChange(of: isActive) { _, active in
                guard active, !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.08)) { bounce = 0.8 } completion: {
                    withAnimation(.spring(duration: 0.32, bounce: 0.5)) { bounce = 1 }
                }
            }
    }
}

private extension PanelDockGlyph {
    var glyph: some View {
        Image(systemName: symbol)
            .font(DS.Font.dockIcon)
            .symbolRenderingMode(.monochrome)
    }
}

/// The glyph gives under the press and springs back.
private struct PanelDockPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.86 : 1, anchor: UnitPoint(x: 0.5, y: 0.32))
            .animation(reduceMotion ? nil : .spring(duration: 0.18, bounce: 0.3), value: configuration.isPressed)
    }
}
