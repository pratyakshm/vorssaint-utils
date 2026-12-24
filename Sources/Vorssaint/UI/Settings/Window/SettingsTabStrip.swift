// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Puts the sidebar's button, the tabs and the plus in the title bar row, the
/// only place there that gets clicks: the empty toolbar covers the content
/// under it. With one tab the views are no wider than what they draw, so the
/// rest of the row still drags the window.
final class SettingsTabBar {
    private final class Host<Content: View>: NSHostingView<Content> {
        /// Whether nothing is drawn at this x.
        var isEmpty: ((CGFloat) -> Bool)?
        var onLayout: (() -> Void)?

        // Dragging a tab moves the tab.
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            if isEmpty?(convert(event.locationInWindow, from: nil).x) == true {
                window?.performDrag(with: event)
            } else {
                super.mouseDown(with: event)
            }
        }

        override func layout() {
            super.layout()
            onLayout?()
        }
    }

    private weak var model: SettingsModel?
    private weak var window: NSWindow?
    private let strip: Host<SettingsTabStrip>
    private let plus: Host<SettingsPlus>
    private var resizing: NSObjectProtocol?

    init(model: SettingsModel, window: NSWindow) {
        self.model = model
        self.window = window
        strip = Host(rootView: SettingsTabStrip(model: model, sidebar: model.sidebar))
        plus = Host(rootView: SettingsPlus(model: model))
        strip.sizingOptions = []
        plus.sizingOptions = []
        strip.setFrameSize(NSSize(width: SettingsTabStrip.toggleWidth, height: 52))
        plus.setFrameSize(NSSize(width: SettingsTabStrip.plusWidth, height: 52))
        let sides: [(NSView, NSLayoutConstraint.Attribute)] = [(strip, .left), (plus, .right)]
        for (view, side) in sides {
            let accessory = NSTitlebarAccessoryViewController()
            accessory.view = view
            accessory.layoutAttribute = side
            window.addTitlebarAccessoryViewController(accessory)
        }
        strip.isEmpty = { [weak self] in self?.isEmpty($0) ?? false }
        strip.onLayout = { [weak self] in
            guard let self, self.stripLeft != self.strip.rootView.left else { return }
            DispatchQueue.main.async { [weak self] in self?.fit() }
        }
        resizing = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: window, queue: .main
        ) { [weak self] _ in self?.fit() }
        fit()
    }

    deinit {
        if let resizing { NotificationCenter.default.removeObserver(resizing) }
    }

    /// Where the title bar has put the strip: after the window buttons, which a
    /// full screen hides. Until its first layout the strip keeps its guess.
    private var stripLeft: CGFloat {
        let x = strip.convert(NSPoint.zero, to: nil).x
        return x > 0 || window?.styleMask.contains(.fullScreen) == true ? x : strip.rootView.left
    }

    /// One tab: only the sidebar's button here, and the plus at the right.
    /// More: the tabs and the plus follow the button.
    func fit() {
        guard let model, let window else { return }
        model.sidebar.fit(window.frame.width)
        let left = stripLeft
        if strip.rootView.left != left { strip.rootView.left = left }
        let count = model.tabs.all.count
        // Room for the tabs where an open sidebar puts them, so that opening
        // it changes no width. The window buttons and the same margin at the
        // other end stay free.
        let wide = SettingsTabStrip.lead(true, left) + CGFloat(count) * SettingsTabStrip.tabWidth.upperBound
            + SettingsTabStrip.plusWidth
        resize(strip, count > 1 ? min(window.frame.width - 92, wide) : SettingsTabStrip.toggleWidth)
        resize(plus, count > 1 ? 0 : SettingsTabStrip.plusWidth)
    }

    private func resize(_ view: NSView, _ width: CGFloat) {
        if view.frame.width != width { view.setFrameSize(NSSize(width: width, height: view.frame.height)) }
    }

    /// The air before and after the tabs still drags the window.
    private func isEmpty(_ x: CGFloat) -> Bool {
        guard let model, model.tabs.all.count > 1 else { return false }
        let lead = SettingsTabStrip.lead(model.sidebar.look.isOpen, strip.rootView.left)
        let room = strip.bounds.width - lead - SettingsTabStrip.plusWidth
        let tabs = CGFloat(model.tabs.all.count) * SettingsTabStrip.width(of: model.tabs.all.count, in: room)
        return x > SettingsTabStrip.toggleWidth && x < lead || x > lead + min(tabs, room) + SettingsTabStrip.plusWidth
    }
}

/// The plus by itself, while there is one tab.
struct SettingsPlus: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        ZStack {
            if model.tabs.all.count == 1 {
                StripButton(symbol: "plus", title: model.catalog.context.t.newTab, action: model.newTab)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}

struct SettingsTabStrip: View {
    static let tabWidth: ClosedRange<CGFloat> = 104...184
    static let plusWidth: CGFloat = 44
    static let toggleWidth: CGFloat = 44

    @ObservedObject var model: SettingsModel
    @ObservedObject var sidebar: SettingsSidebar
    /// Where the strip itself starts in the window.
    var left: CGFloat = 78
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The tab being dragged and where its left edge is.
    @State private var drag: (id: Int, x: CGFloat)?

    private var motion: Animation? {
        reduceMotion || !model.tabsMove ? nil : DS.Motion.change
    }

    /// Where the tabs start in the strip: at the page's edge beside an open
    /// sidebar, else right after its button.
    static func lead(_ isOpen: Bool, _ left: CGFloat) -> CGFloat {
        isOpen ? max(toggleWidth, SettingsSidebar.width - left) : toggleWidth
    }

    static func width(of count: Int, in room: CGFloat) -> CGFloat {
        min(max(room / CGFloat(max(count, 1)), tabWidth.lowerBound), tabWidth.upperBound)
    }

    var body: some View {
        let tabs = model.tabs.all, look = sidebar.look
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                if tabs.count > 1 {
                    let lead = Self.lead(look.isOpen, left)
                    strip(tabs, in: geo.size.width - lead - Self.plusWidth)
                        .padding(.leading, lead)
                        .slides(with: look, closed: Self.lead(false, left), open: Self.lead(true, left), at: lead)
                }
                let words = SettingsNavigationStrings.localized(model.catalog.context.language)
                StripButton(symbol: "sidebar.left", title: look.isOpen ? words.hideSidebar : words.showSidebar,
                            action: sidebar.toggle)
                    .frame(width: Self.toggleWidth)
            }
            .frame(maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    private func strip(_ tabs: [SettingsModel.Tab], in room: CGFloat) -> some View {
        let width = Self.width(of: tabs.count, in: room)
        return HStack(spacing: 0) {
            if width * CGFloat(tabs.count) > room + 0.5 {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        row(tabs, width).background { marks(tabs, width) }
                    }
                    .frame(width: max(room, 0))
                    .onChange(of: model.tabs.frontID, initial: true) { _, id in proxy.scrollTo(id) }
                }
            } else {
                row(tabs, width)
            }
            StripButton(symbol: "plus", title: model.catalog.context.t.newTab, action: model.newTab)
                .frame(width: Self.plusWidth)
                // It follows the tabs back, but is out of the way of a new one at once.
                .animation(model.tabsClose ? motion : nil, value: tabs.count)
        }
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

/// A quiet button in the title bar row.
private struct StripButton: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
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
