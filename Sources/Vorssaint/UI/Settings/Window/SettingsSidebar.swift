// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Whether the sidebar shows. Kept apart from the model: opening it moves the
/// page and draws none of it again. Main thread only.
final class SettingsSidebar: ObservableObject {
    static let width: CGFloat = 208
    /// A narrower window has no room beside its page: the sidebar lies over it.
    private static let narrow: CGFloat = 840

    struct Look: Equatable {
        var isOpen: Bool
        var isOver = false
        /// Closed, it leaves the window, but only after it has slid away.
        var isDrawn: Bool
        /// The last change was a click, and slides.
        var moves = false

        /// What an open or closed sidebar takes from the page.
        func inset(_ isOpen: Bool) -> CGFloat { isOpen && !isOver ? SettingsSidebar.width : 0 }

        /// Where the page's column starts in a window of this width.
        func columnLeft(_ isOpen: Bool, in width: CGFloat) -> CGFloat {
            let room = width - inset(isOpen)
            return inset(isOpen) + (room - min(DS.Settings.column, room - 2 * DS.Settings.margin)) / 2
        }
    }

    @Published private(set) var look: Look
    private var serial = 0

    init() {
        let isOpen = Self.isWanted
        look = Look(isOpen: isOpen, isDrawn: isOpen)
    }

    private static var isWanted: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: DefaultsKey.settingsSidebarShown) == nil
            || defaults.bool(forKey: DefaultsKey.settingsSidebarShown)
    }

    /// Over the page it is only a glance, which is not remembered.
    func toggle() {
        if !look.isOver { UserDefaults.standard.set(!look.isOpen, forKey: DefaultsKey.settingsSidebarShown) }
        show(!look.isOpen)
    }

    /// Takes the sidebar off a page it lies over. Answers whether it did.
    @discardableResult
    func uncover() -> Bool {
        guard look.isOver, look.isOpen else { return false }
        show(false)
        return true
    }

    /// For a link that asks where everything is. Also not remembered.
    func reveal() {
        if !look.isOpen { show(true) }
    }

    /// The window has a new width. Between narrow and wide nothing slides.
    func fit(_ width: CGFloat) {
        let isOver = width < Self.narrow
        guard isOver != look.isOver else { return }
        serial += 1
        let isOpen = !isOver && Self.isWanted
        look = Look(isOpen: isOpen, isOver: isOver, isDrawn: isOpen)
    }

    private func show(_ isOpen: Bool) {
        serial += 1
        let moves = DS.Motion.isClick && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        look = Look(isOpen: isOpen, isOver: look.isOver, isDrawn: isOpen || moves, moves: moves)
        guard !isOpen, moves else { return }
        let last = serial
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            if self?.serial == last { self?.look.isDrawn = false }
        }
    }
}

/// Shows a view that layout has already put in its new place on the way there.
/// Only this one number moves: nothing under it is laid out or drawn again, and
/// a second click turns it round from wherever it is.
private struct Slide: GeometryEffect {
    /// 0 with the sidebar closed, 1 with it open.
    var progress: CGFloat
    let closed: CGFloat
    let open: CGFloat
    /// Where layout has the view now.
    let at: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let x = progress == 1 ? open : closed + (open - closed) * progress
        return ProjectionTransform(CGAffineTransform(translationX: x - at, y: 0))
    }
}

extension View {
    /// Goes with the sidebar, between where it stands with it closed and open.
    func slides(with look: SettingsSidebar.Look, closed: CGFloat, open: CGFloat, at: CGFloat) -> some View {
        animation(look.moves ? DS.Motion.enter : nil) {
            $0.modifier(Slide(progress: look.isOpen ? 1 : 0, closed: closed, open: open, at: at).ignoredByLayout())
        }
    }
}

/// One line of the sidebar.
struct SidebarLine: Identifiable, Equatable {
    /// `home`, `place` or `app`: what stays chosen on the pages inside it.
    let place: SettingsModel.Place
    /// What a click opens: a place with one tool is that tool's page.
    let page: SettingsModel.Place
    let title: String

    var id: String { "\(place)" }
}

/// Reads the model and hands on only what the list draws, so a change that is
/// about the page stops here.
struct SettingsSidebarPane: View {
    @ObservedObject var model: SettingsModel
    let height: CGFloat

    var body: some View {
        SettingsSidebarList(items: model.sidebarItems, chosen: model.sidebarPlace, height: height,
                            moves: model.arrival != nil, model: model)
            .equatable()
    }
}

struct SettingsSidebarList: View, Equatable {
    /// The first line stands level with the page's title, the last one with
    /// the links under the page.
    private static let top: CGFloat = 64
    private static let bottom: CGFloat = 14
    private static let outer: CGFloat = 8
    private static let gap: CGFloat = 2
    /// Least air above App settings.
    private static let air: CGFloat = 8

    let items: [SidebarLine]
    let chosen: SettingsModel.Place?
    let height: CGFloat
    /// The choice was a click. Not part of ==: by itself it changes nothing.
    let moves: Bool
    let model: SettingsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.items == rhs.items && lhs.chosen == rhs.chosen && lhs.height == rhs.height
    }

    /// 36, or what a very low window leaves: every line stays in sight without
    /// a scroll view.
    private static func rowHeight(_ count: Int, in height: CGFloat) -> CGFloat {
        let room = height - top - bottom - air - CGFloat(count) * gap
        return min(36, max(24, (room / CGFloat(max(count, 1))).rounded(.down)))
    }

    /// A line's top edge in the window. Lines have one height, so the pill
    /// knows its place without measuring any.
    private static func y(_ index: Int, of count: Int, in height: CGFloat) -> CGFloat {
        let row = rowHeight(count, in: height)
        return index == count - 1 ? height - bottom - row : top + CGFloat(index) * (row + gap)
    }

    /// The middle of a line, from the top of the window, for a test click.
    static func middle(_ index: Int, of count: Int, in height: CGFloat) -> CGFloat {
        y(index, of: count, in: height) + rowHeight(count, in: height) / 2
    }

    var body: some View {
        let row = Self.rowHeight(items.count, in: height)
        ZStack(alignment: .topLeading) {
            if let index = items.firstIndex(where: { $0.place == chosen }) {
                RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous)
                    .fill(fill(items[index].place))
                    .frame(height: row)
                    .offset(y: Self.y(index, of: items.count, in: height))
                    .animation(moves && !reduceMotion ? DS.Motion.change : nil, value: chosen)
                    .accessibilityHidden(true)
            }
            VStack(spacing: Self.gap) {
                ForEach(items.dropLast()) { line($0, row) }
                Spacer(minLength: 0)
                if let last = items.last { line(last, row) }
            }
            .padding(.top, Self.top)
            .padding(.bottom, Self.bottom)
        }
        .padding(.horizontal, Self.outer)
        .frame(width: SettingsSidebar.width, height: height, alignment: .top)
        .background(DS.Settings.sidebar)
        .accessibilityElement(children: .contain)
    }

    private func fill(_ place: SettingsModel.Place) -> Color {
        if case .place(let id) = place { return DS.Settings.placeFill(id) }
        return DS.Settings.fill
    }

    /// What is chosen stays outside the row, which is then not drawn again.
    private func line(_ item: SidebarLine, _ height: CGFloat) -> some View {
        SettingsSidebarRow(item: item, height: height, model: model)
            .equatable()
            .accessibilityAddTraits(item.place == chosen ? .isSelected : [])
    }
}

private struct SettingsSidebarRow: View, Equatable {
    let item: SidebarLine
    let height: CGFloat
    let model: SettingsModel
    @State private var isHovered = false

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.item == rhs.item && lhs.height == rhs.height }

    var body: some View {
        Button { model.pick(item.page) } label: {
            HStack(spacing: 10) {
                icon
                Text(item.title)
                    .font(DS.Settings.controlEmphasis)
                    .foregroundStyle(DS.Settings.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            // The pictures start under the window's close button.
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .frame(height: height)
            .background {
                RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous).fill(DS.Settings.hover)
                    .opacity(isHovered ? 1 : 0)
                    .animation(DS.Motion.hover, value: isHovered)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPressStyle.row)
        .onHover { isHovered = $0 }
        .opensInTab(item.page, model)
    }

    @ViewBuilder
    private var icon: some View {
        if case .place(let id) = item.place {
            PlaceGlyph(id: id, tint: DS.Settings.placeTint(id), side: 22)
        } else if item.place == .home {
            SettingsGlyph(name: "house", tint: DS.Settings.ink2, side: 22)
        } else {
            SettingsGlyph(name: "gearshape", tint: DS.Settings.tint(for: .app), side: 22)
        }
    }
}
