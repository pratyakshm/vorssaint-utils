// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Puts the strip in the title bar row, the only place there that gets clicks:
/// the empty toolbar covers the content under it. The view is no wider than
/// what it draws, so the rest of the row still drags the window.
final class SettingsTabBar {
    private final class Host: NSHostingView<SettingsTabStrip> {
        // Dragging a tab moves the tab.
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private weak var model: SettingsModel?
    private weak var window: NSWindow?
    private let host: Host
    private let accessory = NSTitlebarAccessoryViewController()
    private var resizing: NSObjectProtocol?

    init(model: SettingsModel, window: NSWindow) {
        self.model = model
        self.window = window
        host = Host(rootView: SettingsTabStrip(model: model))
        host.sizingOptions = []
        accessory.view = host
        accessory.layoutAttribute = .right
        host.setFrameSize(NSSize(width: SettingsTabStrip.plusWidth, height: 52))
        window.addTitlebarAccessoryViewController(accessory)
        resizing = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: window, queue: .main
        ) { [weak self] _ in self?.fit() }
        fit()
    }

    deinit {
        if let resizing { NotificationCenter.default.removeObserver(resizing) }
    }

    /// One tab: only the plus, at the right. More: the strip, beside the
    /// window buttons.
    func fit() {
        guard let model, let window else { return }
        let count = model.tabs.all.count
        let side: NSLayoutConstraint.Attribute = count > 1 ? .left : .right
        if accessory.layoutAttribute != side { accessory.layoutAttribute = side }
        // The window buttons and the same margin at the other end.
        let room = window.frame.width - 92
        let width = count > 1
            ? min(room, SettingsTabStrip.lead + CGFloat(count) * SettingsTabStrip.tabWidth.upperBound
                  + SettingsTabStrip.plusWidth)
            : SettingsTabStrip.plusWidth
        if host.frame.width != width { host.setFrameSize(NSSize(width: width, height: host.frame.height)) }
    }
}

struct SettingsTabStrip: View {
    static let tabWidth: ClosedRange<CGFloat> = 104...184
    static let plusWidth: CGFloat = 44
    /// Air between the window buttons and the first tab.
    static let lead: CGFloat = 6

    @ObservedObject var model: SettingsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The tab being dragged and where its left edge is.
    @State private var drag: (id: Int, x: CGFloat)?

    private var motion: Animation? {
        reduceMotion || !model.tabsMove ? nil : DS.Motion.change
    }

    var body: some View {
        let tabs = model.tabs.all
        GeometryReader { geo in
            HStack(spacing: 0) {
                if tabs.count > 1 {
                    Spacer().frame(width: Self.lead)
                    let room = geo.size.width - Self.plusWidth - Self.lead
                    let width = min(max(room / CGFloat(tabs.count), Self.tabWidth.lowerBound), Self.tabWidth.upperBound)
                    if width * CGFloat(tabs.count) > room + 0.5 {
                        ScrollViewReader { proxy in
                            ScrollView(.horizontal, showsIndicators: false) {
                                row(tabs, width).background { marks(tabs, width) }
                            }
                            .onChange(of: model.tabs.frontID, initial: true) { _, id in proxy.scrollTo(id) }
                        }
                    } else {
                        row(tabs, width)
                    }
                }
                PlusButton(title: model.catalog.context.t.newTab, action: model.newTab)
                    .frame(width: Self.plusWidth)
                    // It follows the tabs back, but is out of the way of a new one at once.
                    .animation(model.tabsClose ? motion : nil, value: tabs.count)
            }
            .frame(maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    /// Tabs are placed by hand, so the dragged one can follow the pointer
    /// while the others make room.
    private func row(_ tabs: [SettingsModel.Tab], _ width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                let label = model.label(of: tab)
                let isDragged = drag?.id == tab.id
                TabItem(label: label, isFront: tab.id == model.tabs.frontID,
                        close: model.catalog.context.s.menuClose, id: tab.id, model: model)
                    .equatable()
                    .padding(.horizontal, 2)
                    .frame(width: width)
                    .offset(x: isDragged ? drag?.x ?? 0 : CGFloat(index) * width)
                    .animation(isDragged ? nil : motion, value: index)
                    .zIndex(isDragged ? 1 : 0)
                    .gesture(dragging(tab.id, index, width, tabs.count))
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
        .frame(width: width * CGFloat(tabs.count), alignment: .leading)
        // Opening or closing one: it fades while the others make room.
        .animation(motion, value: Set(tabs.map(\.id)))
        .coordinateSpace(name: "tabs")
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    /// Where the tabs are, for scrolling: an offset does not move a view's
    /// place in the layout.
    private func marks(_ tabs: [SettingsModel.Tab], _ width: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in Color.clear.frame(width: width).id(tab.id) }
        }
    }

    /// Pressing a tab brings it to the front at once; moving on drags it.
    private func dragging(_ id: Int, _ index: Int, _ width: CGFloat, _ count: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("tabs"))
            .onChanged { value in
                if model.tabs.frontID != id { model.selectTab(id) }
                guard drag != nil || abs(value.translation.width) > 4 else { return }
                let held = value.startLocation.x.truncatingRemainder(dividingBy: width)
                let x = min(max(value.location.x - held, 0), CGFloat(count - 1) * width)
                drag = (id, x)
                let target = Int((x / width).rounded())
                if target != index { model.moveTab(id, to: target) }
            }
            .onEnded { _ in
                guard drag != nil else { return }
                withAnimation(motion) { drag = nil }
            }
    }
}

private struct TabItem: View, Equatable {
    let label: SettingsModel.PlaceLabel
    let isFront: Bool
    let close: String
    let id: Int
    let model: SettingsModel
    @State private var isHovered = false

    static func == (lhs: TabItem, rhs: TabItem) -> Bool {
        lhs.label == rhs.label && lhs.isFront == rhs.isFront
            && lhs.close == rhs.close && lhs.id == rhs.id
    }

    var body: some View {
        HStack(spacing: 7) {
            switch label.icon {
            case .symbol(let name): SettingsGlyph(name: name, tint: label.tint, side: 16)
            case .place(let id): PlaceGlyph(id: id, tint: label.tint, side: 18)
            }
            Text(label.title)
                .font(DS.Settings.cap)
                .foregroundStyle(isFront || isHovered ? DS.Settings.ink : DS.Settings.ink2)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            // Only then, so the name has all the room the rest of the time.
            if isHovered {
                Button { model.closeTab(id) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(DS.Settings.ink2)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(SettingsPressStyle(scale: 0.92))
                .help(close)
            }
        }
        .padding(.leading, 9)
        .padding(.trailing, isHovered ? 5 : 9)
        .frame(height: 30)
        .background {
            let shape = RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous)
            // The front tab changes at once: that is done all day.
            shape.fill(isFront ? DS.Settings.group : .clear)
            shape.fill(DS.Settings.hover)
                .opacity(isHovered && !isFront ? 1 : 0)
                .animation(DS.Motion.hover, value: isHovered)
        }
        .contentShape(Rectangle())
        .onHover { inside in
            isHovered = inside
            if inside { model.hoveredTab = id } else if model.hoveredTab == id { model.hoveredTab = nil }
        }
        .onDisappear { if model.hoveredTab == id { model.hoveredTab = nil } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label.title)
        .accessibilityAddTraits(isFront ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.selectTab(id) }
        .accessibilityAction(named: Text(close)) { model.closeTab(id) }
    }
}

private struct PlusButton: View {
    let title: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isHovered ? DS.Settings.ink : DS.Settings.ink2)
                .frame(width: 28, height: 28)
                .background {
                    RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous).fill(DS.Settings.hover)
                        .opacity(isHovered ? 1 : 0)
                }
                .animation(DS.Motion.hover, value: isHovered)
                .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPressStyle(scale: 0.94))
        .onHover { isHovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}

extension View {
    /// Middle click and the right-click menu open `place` in a new tab. Nil
    /// for a row that leads nowhere; `sometimes` when it may yet lead there.
    func opensInTab(_ place: SettingsModel.Place?, _ model: SettingsModel, sometimes: Bool = false) -> some View {
        modifier(OpensInTab(place: place, applies: sometimes || place != nil, model: model))
    }
}

private struct OpensInTab: ViewModifier {
    let place: SettingsModel.Place?
    /// The same for the life of a row. A switch can give its row a page, and a
    /// row that then became another view would cut its own animation short.
    let applies: Bool
    let model: SettingsModel

    @ViewBuilder
    func body(content: Content) -> some View {
        if applies {
            content
                .onHover { inside in
                    guard let place else { return }
                    if inside { model.hoveredPlace = place } else { leave(place) }
                }
                .onChange(of: place) { previous, _ in if let previous { leave(previous) } }
                .onDisappear { if let place { leave(place) } }
                .contextMenu(place.map { place in
                    ContextMenu { Button(model.catalog.context.t.openInNewTab) { model.openTab(place) } }
                })
        } else {
            content
        }
    }

    private func leave(_ place: SettingsModel.Place) {
        if model.hoveredPlace == place { model.hoveredPlace = nil }
    }
}
