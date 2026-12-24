// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The Settings window: the sidebar, and the page beside or under it. Drawn
/// again when the sidebar opens or closes; the page is not.
struct SettingsRoot: View {
    private let model: SettingsModel
    @ObservedObject private var sidebar: SettingsSidebar

    init(model: SettingsModel = .shared) {
        self.model = model
        sidebar = model.sidebar
    }

    var body: some View {
        let look = sidebar.look
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                // Laid out once, at its new width, then only moved.
                StillPage(model: model)
                    .equatable()
                    .padding(.leading, look.inset(look.isOpen))
                    .slides(with: look, closed: look.columnLeft(false, in: width), open: look.columnLeft(true, in: width),
                            at: look.columnLeft(look.isOpen, in: width))
                if look.isOver {
                    Color.black.opacity(0.1)
                        .animation(look.moves ? DS.Motion.enter : nil) { $0.opacity(look.isOpen ? 1 : 0) }
                        .contentShape(Rectangle())
                        .onTapGesture { sidebar.uncover() }
                        .allowsHitTesting(look.isOpen)
                        .accessibilityHidden(true)
                }
                // The frame stays when the list has left, so the next one
                // comes in from the side.
                ZStack(alignment: .topLeading) {
                    if look.isDrawn { SettingsSidebarPane(model: model, height: geo.size.height) }
                }
                .frame(width: SettingsSidebar.width, height: geo.size.height, alignment: .topLeading)
                .slides(with: look, closed: -SettingsSidebar.width, open: 0, at: 0)
                .allowsHitTesting(look.isOpen)
            }
        }
        .background(DS.Settings.page)
        .ignoresSafeArea()
        .toggleStyle(SettingsToggleStyle())
        .tint(DS.Settings.ink)
    }
}

/// Keeps the page out of what the sidebar draws. Not the page itself: SwiftUI
/// also compares what closures hold, and a page equal to itself would never
/// hand its scroll view a new list.
private struct StillPage: View, Equatable {
    let model: SettingsModel

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.model === rhs.model }

    var body: some View { PageArea(model: model) }
}

/// A question or a title, and one list under it.
private struct PageArea: View {
    @ObservedObject var model: SettingsModel
    @FocusState private var searchFocused: Bool
    @State private var scrolled = false

    private var t: SettingsCatalogStrings { model.catalog.context.t }

    var body: some View {
        VStack(spacing: 0) {
            header
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(DS.Settings.rule)
                        .frame(height: 1)
                        .opacity(scrolled ? 1 : 0)
                        .animation(DS.Motion.hover, value: scrolled)
                        // Long enough to reach both edges while the page slides.
                        .padding(.horizontal, -SettingsSidebar.width)
                }
            list
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: searchFocused) { _, focused in model.searchIsFocused = focused }
        .onChange(of: model.focusRequest, initial: true) { _, _ in focusSearch() }
    }

    // MARK: - Question

    private var asks: Bool { model.place == .home || model.isSearching }

    /// The question and every title start at the column's left edge; the arrow
    /// hangs in the margin before it.
    private var header: some View {
        ZStack(alignment: .leading) {
            if asks {
                question.modifier(Entrance.title(model.arrival))
            } else {
                BackTitle(title: title, place: model.place, arrival: model.arrival,
                          back: SettingsNavigationStrings.localized(model.catalog.context.language).back, action: model.back)
            }
        }
        .frame(maxWidth: DS.Settings.column, minHeight: 40, maxHeight: 40, alignment: .leading)
        .padding(.horizontal, DS.Settings.margin)
        .padding(.top, 62)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
    }

    private var question: some View {
        ZStack(alignment: .leading) {
            // Drawn explicitly so macOS does not dim the placeholder past DS.Settings.ghost.
            if model.query.isEmpty {
                Text(t.ask)
                    .font(DS.Settings.question)
                    .tracking(-0.5)
                    .foregroundStyle(DS.Settings.ghost)
                    .allowsHitTesting(false)
            }
            TextField("", text: $model.query)
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(DS.Settings.question)
                .tracking(-0.5)
                .foregroundStyle(DS.Settings.ink)
                .tint(DS.Settings.ink)
                .focused($searchFocused)
                .accessibilityLabel(t.ask)
        }
    }

    private var title: String { model.label(of: model.place).title }

    private func focusSearch() {
        guard asks else { return }
        searchFocused = true
        // Taking the focus selects the text, and the next letter would
        // replace what was typed.
        DispatchQueue.main.async {
            guard searchFocused, let editor = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
            editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
            editor.insertionPointColor = NSColor(DS.Settings.ink)
        }
    }

    // MARK: - List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: SettingsScrollOffsetKey.self,
                            value: geo.frame(in: .named("settingsScroll")).minY)
                    }
                    .frame(height: 0)
                    Group {
                        if model.isSearching {
                            results
                        } else if case .page(let tool, let setting) = model.place {
                            page(tool, setting)
                        } else if case .place(let id) = model.place {
                            PlacePage(place: .with(id), model: model)
                        } else if model.place == .app {
                            ToolRows(tools: model.catalog.tools.filter { $0.group == .app }, model: model)
                        } else {
                            HomeTiles(model: model)
                        }
                    }
                    .modifier(Entrance.page(model.arrival))
                    .frame(maxWidth: DS.Settings.column)
                    .padding(.horizontal, DS.Settings.margin)
                    .padding(.top, 8)
                    .padding(.bottom, model.place == .home ? 8 : 28)
                    .frame(maxWidth: .infinity)
                }
            }
            .coordinateSpace(name: "settingsScroll")
            .onPreferenceChange(SettingsScrollOffsetKey.self) { minY in
                let isScrolled = minY < -2
                if isScrolled != scrolled { scrolled = isScrolled }
            }
            // A new place starts at its top instead of where the last one was.
            .id(scrollIdentity)
            .onChange(of: scrollIdentity) { _, _ in scrolled = false }
            .onChange(of: model.scrollTarget) { _, target in
                guard let target else { return }
                let anchor: UnitPoint? = target.centered ? .center : nil
                if target.animated {
                    withAnimation(DS.Motion.enter) { proxy.scrollTo(target.id, anchor: anchor) }
                } else {
                    proxy.scrollTo(target.id, anchor: anchor)
                }
            }
        }
    }

    private var scrollIdentity: String { "\(model.tabs.frontID) " + (model.isSearching ? "search" : "\(model.place)") }

    // MARK: - Page

    @ViewBuilder
    private func page(_ id: String, _ settingID: String?) -> some View {
        if let tool = model.catalog.tool(id) {
            VStack(alignment: .leading, spacing: 14) {
                if let settingID {
                    if case .editorView(let view)? = model.catalog.settings.first(where: { $0.setting.id == settingID })?.setting.control {
                        EditorHost(id: settingID, view: view).equatable()
                    } else {
                        SettingList(tool: tool, settings: model.pageSettings(tool: tool, setting: settingID),
                                    parentEnabled: model.pageAllows(tool: tool, setting: settingID),
                                    grouped: true, model: model)
                    }
                } else {
                    let state = ToolState(tool, model: model, recentlyOff: [:])
                    // Nothing to switch and nothing to fix: the title says it all.
                    if state.isOn != nil || state.needText != nil || state.needButton != nil || state.unavailableText != nil {
                        ToolPageHeader(tool: tool, state: state, model: model)
                    }
                    SettingList(tool: tool, settings: model.pageSettings(tool: tool, setting: nil),
                                grouped: true, model: model)
                }
            }
        }
    }

    // MARK: - Results

    private var results: some View {
        let match = model.query.trimmingCharacters(in: .whitespaces)
        let recentlyOff = model.recentlyOff
        let foundItems = model.found
        return LazyVStack(spacing: 0) {
            ForEach(Array(foundItems.enumerated()), id: \.element.id) { index, item in
                let position = GroupPosition(isFirst: index == 0, isLast: index == foundItems.count - 1)
                switch item {
                case .more:
                    EmptyView()
                case .place(let id):
                    PlaceRow(place: .with(id), match: match, groupPosition: position,
                             isSelected: model.selection == item || index == 0 && model.selection == nil, model: model)
                        .id(item.id)
                case .tool(let id):
                    if let tool = model.catalog.tool(id) {
                        ToolRow(tool: tool, state: ToolState(tool, model: model, recentlyOff: recentlyOff),
                                style: .found(match: match), groupPosition: position,
                                isSelected: model.selection == item,
                                isSuggested: index == 0 && model.selection == nil, model: model)
                            .equatable()
                            .id(item.id)
                    }
                case .setting(let toolID, let id):
                    if let found = model.catalog.settings.first(where: { $0.setting.id == id && $0.tool.id == toolID }),
                       found.tool.shows(found) {
                        SettingRow(tool: found.tool, setting: found.setting,
                                   state: SettingState(found.setting, of: found.tool,
                                                       parentEnabled: found.path.allSatisfy { found.tool.allows($0) }),
                                   style: .found(match: match),
                                   isSelected: model.selection == item || index == 0 && model.selection == nil,
                                   model: model)
                            .equatable()
                            .padding(.horizontal, DS.Settings.bigInset)
                            .modifier(GroupRowChrome(position: position, hasSeparator: !position.isLast, inset: DS.Settings.bigInset))
                    }
                }
            }
            if foundItems.isEmpty {
                Text(FeatureStrings.clipboard(model.catalog.context.language).noResults)
                    .font(DS.Settings.line)
                    .foregroundStyle(DS.Settings.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 12)
            }
        }
    }

    // MARK: - Footer

    @ViewBuilder
    private var footer: some View {
        if model.isSearching {
            footerBar { Text(t.keysHint).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2) }
        } else if model.place == .home {
            footerBar {
                HStack(spacing: 6) {
                    MoreLink(title: t.more, sidebar: model.sidebar)
                    Spacer(minLength: 0)
                    if FeatureRuntime.shared.needsRestartToUnload {
                        // Switched off is off; a restart only frees its memory.
                        let hub = model.catalog.context.hub
                        SettingsLink(title: hub.restartButton) { FeatureRuntime.shared.relaunchApp() }.help(hub.restartNote)
                    }
                }
                // Words, not their hover shapes, line up with the tiles.
                .padding(.horizontal, -8)
            }
        }
    }

    private func footerBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: DS.Settings.column, minHeight: 28, maxHeight: 28, alignment: .leading)
            .padding(.horizontal, DS.Settings.margin)
            .padding(.top, 8)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity)
    }
}

/// Everything Home does not show is in the sidebar, so this opens it. Gone
/// while it is open.
private struct MoreLink: View {
    let title: String
    @ObservedObject var sidebar: SettingsSidebar

    var body: some View {
        if !sidebar.look.isOpen { SettingsLink(title: title, action: sidebar.toggle) }
    }
}

/// The title of a page, and the way back. One button from page to page, so the
/// arrow stands still while only the words change.
private struct BackTitle: View {
    /// The arrow and the air after it, left of the column.
    private static let side: CGFloat = 28
    private static let gap: CGFloat = 10

    let title: String
    let place: SettingsModel.Place
    let arrival: SettingsArrival?
    let back: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Self.gap) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(isHovered ? DS.Settings.ink : DS.Settings.ink2)
                    .frame(width: Self.side, height: Self.side)
                    .background {
                        RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous).fill(DS.Settings.hover)
                            .opacity(isHovered ? 1 : 0)
                    }
                    .animation(DS.Motion.hover, value: isHovered)
                Text(title).font(DS.Settings.question).tracking(-0.5).foregroundStyle(DS.Settings.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .modifier(Entrance.title(arrival))
                    .id("\(place)")
            }
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        // Held, it only dims: a smaller title would leave its edge.
        .buttonStyle(SettingsPressStyle(scale: 1, dim: 0.72))
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text("\(back), \(title)"))
        .accessibilityAddTraits(.isHeader)
        .padding(.leading, -(Self.side + Self.gap))
    }
}

private struct SettingsScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Keeps an editor out of the window's own redraws: it watches its keys itself.
private struct EditorHost: View, Equatable {
    let id: String
    let view: () -> AnyView

    static func == (lhs: EditorHost, rhs: EditorHost) -> Bool { lhs.id == rhs.id }

    var body: some View {
        view().frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
