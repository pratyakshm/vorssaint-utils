// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The Settings window: a question, and one list under it.
struct SettingsRoot: View {
    @ObservedObject var model = SettingsModel.shared
    @FocusState private var searchFocused: Bool
    @State private var scrolled = false
    @Environment(\.colorSchemeContrast) private var contrast

    private var t: SettingsCatalogStrings { model.catalog.context.t }

    var body: some View {
        VStack(spacing: 0) {
            header
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(DS.Settings.rule)
                        .frame(height: 1)
                        .opacity(scrolled ? 1 : 0)
                }
            list
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.Settings.page)
        .ignoresSafeArea()
        .toggleStyle(SettingsToggleStyle())
        .tint(DS.Settings.ink)
        .onChange(of: searchFocused) { _, focused in model.searchIsFocused = focused }
        .onChange(of: model.focusRequest, initial: true) { _, _ in focusSearch() }
    }

    // MARK: - Question

    private var asks: Bool { model.place == .home || model.isSearching }

    private var header: some View {
        ZStack(alignment: .leading) {
            if asks { question } else { pageTitle }
        }
        .frame(width: DS.Settings.column, height: 40, alignment: .leading)
        .padding(.top, 42)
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
        .opacity(model.fold.open != nil && !model.isSearching && contrast != .increased ? 0.72 : 1)
    }

    private var pageTitle: some View {
        HStack(spacing: 0) {
            Text(title).font(DS.Settings.question).tracking(-0.5).foregroundStyle(DS.Settings.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
        }
        .overlay(alignment: .leading) {
            Button(action: model.back) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
                    .frame(width: 32, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(x: -38)
            .accessibilityLabel(SettingsNavigationStrings.localized(model.catalog.context.language).back)
        }
    }

    private var title: String {
        switch model.place {
        case .home: return t.ask
        case .all: return String(format: t.allToolsFormat, model.offeredTools.count)
        case .app: return t.appSettings
        case .page(let tool, let setting):
            if let setting { return model.catalog.settings.first { $0.setting.id == setting }?.setting.title ?? "" }
            return model.catalog.tool(tool)?.title ?? ""
        }
    }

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
                        } else {
                            tools
                        }
                    }
                    .frame(width: DS.Settings.column)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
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
                    withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.22)) { proxy.scrollTo(target.id, anchor: anchor) }
                } else {
                    proxy.scrollTo(target.id, anchor: anchor)
                }
            }
        }
    }

    private var scrollIdentity: String { model.isSearching ? "search" : "\(model.place)" }

    private var tools: some View {
        let shown = model.shownTools
        let recentlyOff = model.recentlyOff
        let fold = model.fold
        let isAll = model.place == .all
        let states = shown.map { ToolState($0, model: model, recentlyOff: recentlyOff) }
        let permissions = model.place == .home ? states.compactMap(\.permission) : []
        let counts = Dictionary(permissions.map { ($0, 1) }, uniquingKeysWith: +)
        let shared = AppPermission.allCases.filter { counts[$0, default: 0] > 1 }
        return FoldLayout(opened: fold.opened, remaining: fold.remaining) {
            ForEach(shared, id: \.self) { permission in
                HStack(spacing: DS.Space.medium) {
                    Text(String(format: t.waitingFormat, permission.name(model.catalog.context.hub)))
                        .font(DS.Settings.readout)
                        .foregroundStyle(DS.Settings.warn)
                    Spacer(minLength: 0)
                    Button(t.allow) { permission.ask() }
                        .buttonStyle(SettingsPillStyle())
                }
                .padding(.horizontal, DS.Settings.rowInset)
                .frame(minHeight: DS.Settings.rowHeight)
            }
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, tool in
                let state = states[index]
                let startsGroup = index == 0 || (isAll && shown[index - 1].group != tool.group)
                let endsGroup = index == shown.count - 1 || (isAll && shown[index + 1].group != tool.group)
                let position = GroupPosition(isFirst: startsGroup, isLast: endsGroup)
                if isAll, startsGroup {
                    Text(groupTitle(tool.group))
                        .font(DS.Settings.captionEmphasis)
                        .foregroundStyle(DS.Settings.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 4)
                        .padding(.top, index == 0 ? 0 : 20)
                        .padding(.bottom, 6)
                        .accessibilityAddTraits(.isHeader)
                }
                Group {
                    // One branch for both ways, so a closing sheet stays the same view.
                    if tool.id == fold.open || tool.id == fold.closing {
                        ToolSheet(tool: tool, state: state,
                                  opened: tool.id == fold.open ? fold.opened : fold.remaining, model: model)
                            .allowsHitTesting(tool.id == fold.open)
                            .padding(.vertical, 6)
                    } else {
                        ToolRow(tool: tool, state: state.permission.map(shared.contains) == true ? state.withoutPrompt : state,
                                style: .plain,
                                groupPosition: position,
                                isDimmed: fold.open != nil, isSelected: model.selection == .tool(tool.id), model: model)
                            .equatable()
                    }
                }
                .id(SettingsModel.Item.tool(tool.id).id)
                .layoutValue(key: FoldLayout.Key.self,
                             value: tool.id == fold.open ? .opening : tool.id == fold.closing ? .closing : .still)
                .zIndex(tool.id == fold.open ? 2 : tool.id == fold.closing ? 1 : 0)
            }
        }
    }

    private func groupTitle(_ group: Tool.Group) -> String {
        let hub = model.catalog.context.hub
        switch group {
        case .windows: return hub.groupWindowsDock
        case .input: return hub.groupMouseKeyboard
        case .launch: return t.groupLaunch
        case .files: return hub.groupClipboardFiles
        case .capture: return t.groupCapture
        case .sound: return hub.groupSound
        case .display: return hub.groupEnergyDisplay
        case .system: return t.groupSystem
        case .work: return hub.groupTools
        case .app: return t.appSettings
        }
    }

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
                    ToolPageHeader(tool: tool, state: ToolState(tool, model: model, recentlyOff: [:]), model: model)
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
        return VStack(spacing: 0) {
            ForEach(Array(foundItems.enumerated()), id: \.element.id) { index, item in
                let position = GroupPosition(isFirst: index == 0, isLast: index == foundItems.count - 1)
                switch item {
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
                            .padding(.horizontal, DS.Settings.rowInset)
                            .modifier(GroupRowChrome(position: position, hasSeparator: !position.isLast, inset: DS.Settings.rowInset))
                    }
                case .more:
                    EmptyView()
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
                HStack(spacing: 26) {
                    link(String(format: t.allToolsFormat, model.offeredTools.count)) { model.push(.all) }
                    link(t.appSettings) { model.push(.app) }
                    Spacer(minLength: 0)
                    if FeatureRuntime.shared.needsRestartToUnload {
                        // Switched off is off; a restart only frees its memory.
                        let hub = model.catalog.context.hub
                        link(hub.restartButton) { FeatureRuntime.shared.relaunchApp() }.help(hub.restartNote)
                    } else {
                        Text(t.mostUsedFirst).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2)
                    }
                }
            }
        }
    }

    private func footerBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(width: DS.Settings.column, height: 22, alignment: .leading)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
    }

    private func link(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(DS.Settings.footer).foregroundStyle(DS.Settings.ink2).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The page already carries the tool's name, so its description on the left
/// and its trailing switch on the right.
private struct ToolPageHeader: View {
    let tool: Tool
    let state: ToolState
    let model: SettingsModel

    var body: some View {
        HStack(spacing: DS.Space.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.unavailableText ?? tool.line).font(DS.Settings.line).foregroundStyle(DS.Settings.ink2)
                if let need = state.needText {
                    Text(need).font(DS.Settings.line).foregroundStyle(DS.Settings.warn)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let button = state.needButton {
                Button(button) { model.need(of: tool)?.action() }.buttonStyle(SettingsPillStyle())
            }
            if let isOn = state.isOn {
                Toggle(isOn: Binding(get: { isOn }, set: { model.turn(tool, on: $0) })) { Text(tool.title) }
                    .toggleStyle(SettingsToggleStyle(showsLabel: false))
            }
        }
        .padding(.horizontal, DS.Settings.rowInset)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(GroupSurface())
        .overlay {
            if model.selection == .tool(tool.id) {
                RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous)
                    .strokeBorder(DS.Settings.accent, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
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
