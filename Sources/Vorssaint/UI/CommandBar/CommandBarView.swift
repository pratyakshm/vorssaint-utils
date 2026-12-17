// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The command bar's face: one field, one list. Reads top to bottom with no
/// chrome to learn; every row is icon, name in plain words, where it lives,
/// and its shortcut so the bar teaches the faster way while being used.
struct CommandBarView: View {
    /// Short enough to sit on one line, chosen to show three different things
    /// the bar can do that a list of commands would never reveal.
    ///
    /// The battery one is the localized word, because that is the word the
    /// answer is titled with. As a fixed English "battery" the chip matched
    /// nothing in the other twelve languages and led to an empty list, which
    /// teaches the opposite of what an example is for. The other three hold
    /// everywhere: the maths is language-free, the conversion parser already
    /// takes each language's own word for "to", and the emoji names come from
    /// Unicode, which spells them in English on purpose.
    static func examples(_ text: CommandBarFeatureStrings) -> [String] {
        var examples = ["100 km to mi", "2+2*3"]
        if PowerSampler.hasInternalBattery {
            examples.append(text.answerBatteryLabel.lowercased())
        }
        examples.append("fire")
        return examples
    }
    /// As tall as the list is ever allowed to be, so the panel never grows
    /// past what a laptop screen can show above the fold.
    static let listCeiling: CGFloat = 420
    static let width: CGFloat = 560
    /// The window panel's own width: TinyCast's panel measures 750 points,
    /// and the command bar copies that width. The island and droplet copies
    /// keep the compact width above.
    static let windowWidth: CGFloat = 750
    /// The window panel's outer corner, again TinyCast's own panel radius.
    static let panelRadius: CGFloat = DS.Radius.panel
    /// A floating actions menu's fixed width, so filtering its rows never
    /// moves it under the pointer.
    static let actionsWidth: CGFloat = 320
    /// One actions row's stated height, so the capped list lands on a row.
    static let actionsRowHeight: CGFloat = 36
    /// The field alone, as the compact bar shows it.
    static let fieldHeight: CGFloat = 44
    private static let homeChipID = "category.all"

    /// Where this copy is drawn: the island's own, or the bar's window, which
    /// follows how the bar was presented.
    var presentation: CommandBarPresentation? = nil

    @ObservedObject private var service = CommandBarService.shared
    @ObservedObject private var l10n = L10n.shared
    /// Watched, not read once: a tile size picked in Settings while the grid
    /// stands open re-lays it at once instead of waiting for the next opening.
    @AppStorage(DefaultsKey.commandBarEmojiTileSize) private var emojiTileSizeRaw = CommandBarEmojiTileSize.medium.rawValue
    @ObservedObject private var uninstaller = AppUninstaller.shared
    @ObservedObject private var homebrew = HomebrewManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFocused: Bool
    @FocusState private var actionSearchFocused: Bool
    /// TinyCast's minimal look: single-line rows with a trailing kind label,
    /// no chips, examples, badges or footer. Off restores the old chrome.
    @AppStorage(DefaultsKey.commandBarMinimalLook) private var minimalLook = true
    /// What the floating actions menu is filtered to. Local, never the
    /// search: typing there must not disturb the list behind the menu.
    @State private var actionFilter = ""

    /// The mark, made a handle. Dragging rides on AppKit's own window
    /// dragging — the same machinery a title bar uses — rather than a
    /// SwiftUI gesture, whose translation is read in a coordinate space
    /// that moves with the window and jitters under its own feet.
    private struct DragHandle: NSViewRepresentable {
        func makeNSView(context: Context) -> HandleView { HandleView() }
        func updateNSView(_ view: HandleView, context: Context) {}

        final class HandleView: NSView {
            private var moveObserver: NSObjectProtocol?
            private var saveTask: DispatchWorkItem?

            deinit {
                saveTask?.cancel()
                if let moveObserver { NotificationCenter.default.removeObserver(moveObserver) }
            }

            override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

            override func resetCursorRects() {
                // Cursor rects, not a pushed NSCursor: the system hands the
                // arrow back on its own the moment the pointer leaves, even
                // if the bar hides mid-hover.
                addCursorRect(bounds, cursor: .openHand)
            }

            override func mouseDown(with event: NSEvent) {
                if event.clickCount == 2 {
                    CommandBarService.shared.resetPanelPosition()
                    return
                }
                guard let window else { return }
                NSCursor.closedHand.set()
                observeMovement(of: window)
                window.performDrag(with: event)
                scheduleSave()
                NSCursor.openHand.set()
            }

            private func observeMovement(of window: NSWindow) {
                saveTask?.cancel()
                if let moveObserver { NotificationCenter.default.removeObserver(moveObserver) }
                moveObserver = NotificationCenter.default.addObserver(
                    forName: NSWindow.didMoveNotification,
                    object: window,
                    queue: .main
                ) { [weak self] _ in
                    self?.scheduleSave()
                }
            }

            private func scheduleSave() {
                saveTask?.cancel()
                let task = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    if let moveObserver { NotificationCenter.default.removeObserver(moveObserver) }
                    moveObserver = nil
                    saveTask = nil
                    CommandBarService.shared.finishPanelDrag()
                }
                saveTask = task
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: task)
            }
        }
    }

    private var markTint: Color {
        colorScheme == .light ? Color(white: 0.03) : .white
    }

    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }

    private var shownAs: CommandBarPresentation { presentation ?? service.presentation }

    /// The window copy is wide; the island and droplet copies keep the
    /// compact width the island's geometry is built around.
    private var panelWidth: CGFloat { shownAs == .window ? Self.windowWidth : Self.width }

    /// Out of the island the bar is the island's: black, or the open island's
    /// own surface, and dark like it.
    @ViewBuilder private var backdrop: some View {
        switch shownAs {
        case .window: HUDBackdrop(cornerRadius: Self.panelRadius, contrast: .high)
        case .droplet: RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black)
        case .island: Color.clear
        }
    }

    var body: some View {
        // One lookup per render, shared by both halves of the footer's
        // decision, so a label change cannot be computed from two rows.
        let primaryTitle = primaryActionTitle
        // Top-anchored: the menu floats over the list's corner while the
        // field stays exactly where it was, whatever the menu measures.
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                searchBar
                if let warning = service.uninstallWarning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(DS.Font.panelBody)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 17)
                        .padding(.bottom, DS.Space.medium)
                }
                switch service.mode {
                case .search:
                    if showsCategoryChips {
                        Divider()
                        categoryChipsRow
                    }
                    if service.rows.isEmpty {
                        // A category with nothing in it needs the same way out a
                        // fruitless search gets, or the panel is a room with no
                        // door in it.
                        if !trimmedQuery.isEmpty || service.activeCategory != nil {
                            Divider()
                            emptyState
                        }
                    } else {
                        // The minimal look hangs the list straight under the
                        // field with no divider, the way launchers do.
                        if !minimalLook, !showsCategoryChips { Divider() }
                        resultsList
                    }
                case .argument(let entryID):
                    Divider()
                    argumentCard(entryID: entryID)
                case .confirm(let entryID):
                    Divider()
                    confirmCard(entryID: entryID)
                case .uninstallReview:
                    Divider()
                    uninstallReviewCard
                    UninstallerHomebrewLastLog(compact: true)
                case .uninstallHomebrewConfirm:
                    Divider()
                    uninstallHomebrewConfirmCard
                case .actions:
                    // The list stays up behind the floating menu, the way a
                    // popover keeps its parent visible instead of replacing it.
                    if !service.rows.isEmpty {
                        if !minimalLook { Divider() }
                        resultsList
                    }
                case .naming(let entryID):
                    Divider()
                    namingCard(entryID: entryID)
                case .capturingShortcut(let entryID):
                    Divider()
                    shortcutCard(entryID: entryID)
                }
                // A footer under a bare field reads as a second row of chrome on
                // something meant to be one strip. The minimal look swaps the
                // hint line for floating controls: a menu circle and pills.
                // Those ride as a bottom inset on the scrolling content below,
                // so rows pass under them instead of stopping above them.
                if !minimalLook, !service.isCompactHome {
                    Divider()
                    footer
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if minimalLook, !service.isCompactHome {
                    bottomBar(primaryTitle: primaryTitle)
                }
            }
            .frame(width: panelWidth)
            .environment(\.colorScheme, shownAs == .window ? colorScheme : .dark)
            .background(backdrop)
            // The ⌘K menu floats over the list's own corner instead of
            // replacing it, so dismissing it lands back where it opened.
            // Hung under the header, never over it.
            if case .actions(let entryID) = service.mode, shownAs == .window {
                actionsPanel(entryID: entryID)
                    .padding(.trailing, DS.Space.medium)
                    .padding(.top, minimalLook
                             ? DS.Size.headerPadding + DS.Size.headerHeight + DS.Space.small
                             : 64)
                    .padding(.bottom, DS.Space.medium)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: shownAs == .window ? Self.panelRadius : 22,
                                    style: .continuous))
        .onAppear {
            focusSearch()
            service.barDidAppear()
        }
        .onChange(of: service.presentationID) { _, _ in focusSearch() }
        .onChange(of: service.mode) { _, mode in
            if case .actions = mode {
                actionFilter = ""
            } else {
                focusSearch()
            }
        }
        // Typing as the drop still falls hurries it, so the bar shows what
        // is being typed right away.
        .onChange(of: service.query) { _, query in
            if !query.isEmpty, service.presentation == .droplet { CommandBarDroplet.shared.hurry() }
        }
    }

    /// Only the copy on screen asks for the keyboard: a hidden copy taking it
    /// would hand its own empty text back to the search.
    private var isShown: Bool {
        presentation == .island ? service.presentation == .island : service.presentation != .island
    }

    /// While the actions menu is up the list behind it is frozen: a scroll
    /// under the pointer must not move the row the menu acts on.
    private var isActionsOpen: Bool {
        if case .actions = service.mode { return true }
        return false
    }

    private func focusSearch() {
        DispatchQueue.main.async { if isShown { searchFocused = true } }
    }

    // MARK: - Field

    private var searchBar: some View {
        HStack(spacing: DS.Space.medium) {
            // A magnifier leads the field, the way launchers do: the mark
            // stays on the quick panel and the radial menu, not here.
            // Both axes are pinned: the panel re-fits on every keystroke and
            // a glyph left to follow the proposed height shrinks or vanishes
            // mid-layout. It is also the handle that carries the bar to
            // wherever the hand wants it; a double-click brings it home.
            if shownAs == .window {
                Image(systemName: "magnifyingglass")
                    .font(DS.Font.headerIcon)
                    .foregroundStyle(.secondary)
                    .frame(width: DS.Size.headerIconSlot, height: DS.Size.headerIconSlot)
                    .allowsHitTesting(false)
                    .overlay(
                        DragHandle()
                            .help(text.dragHint)
                    )
            } else {
                // Out of the island, the companion is the bar's face, and the
                // bar stays where the island put it.
                CommandBarMascot(service: service)
                    .frame(width: DS.Size.headerIconSlot, height: DS.Size.headerIconSlot)
            }
            if case .naming(let entryID) = service.mode,
               let entry = service.entry(withID: entryID) {
                Text(entry.title)
                    .font(DS.Font.panelTitle)
                    .foregroundStyle(Color.accentColor)
                    .lineLimit(1)
                    .padding(.horizontal, DS.Space.small)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.accentColor.opacity(0.14)))
            }
            if case .argument(let entryID) = service.mode,
               let entry = service.entry(withID: entryID) {
                Text(entry.title)
                    .font(DS.Font.panelTitle)
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, DS.Space.small)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.accentColor.opacity(0.14)))
            }
            TextField(fieldPlaceholder, text: $service.query)
                .textFieldStyle(.plain)
                .font(shownAs == .window ? DS.Font.searchField
                      : .system(size: 16))
                .focused($searchFocused)
                .disableAutocorrection(true)
                .accessibilityLabel(text.pageTitle)
            if service.isCompactHome, !minimalLook { compactHints }
            if !service.query.isEmpty {
                Button {
                    service.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(DS.Font.resultRowTitle)
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        // The minimal window header stands 36 points tall under 10 of top
        // slack, the room the field needs to breathe; the island copies stay
        // compact at the height their geometry is built around.
        .frame(minHeight: shownAs == .window
               ? (minimalLook ? DS.Size.headerHeight : 44)
               : 0)
        .padding(.horizontal, DS.Space.large)
        .padding(.top, DS.Size.headerPadding)
        .padding(.bottom, headerBottomPadding)
    }

    /// The minimal window keeps the field row fixed and changes only the
    /// bottom slack: 10 below the field while the bar is the field alone
    /// (36 + 10 + 10 = 56), none once the list is back. The top slack never
    /// changes, so typing cannot move the field itself.
    private var headerBottomPadding: CGFloat {
        if shownAs == .window, minimalLook {
            return service.isCompactHome ? DS.Size.headerPadding : 0
        }
        return minimalLook ? DS.Space.xSmall : DS.Space.small + DS.Space.micro
    }

    /// The collapsed bar has no footer, so the keys that still work (↓ to
    /// peek, Esc to close) say so inline instead, in the footer's own glyphs.
    private var compactHints: some View {
        HStack(spacing: DS.Space.xxSmall) {
            Text("↓")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
            Text(text.suggestionsLabel)
                .font(DS.Font.panelFloor)
            Text("Esc")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .padding(.leading, DS.Space.xxSmall)
        }
        .foregroundStyle(.tertiary)
        .lineLimit(1)
        .fixedSize()
    }

    /// Everything that can be done to the selected row, floating over the
    /// list's own corner instead of replacing it, so closing it lands back
    /// where it opened. A filter at its foot narrows the rows in place.
    private func actionsPanel(entryID: String) -> some View {
        let actions = service.actionRows
        let selectedID = actions.indices.contains(service.actionIndex)
            ? actions[service.actionIndex].id : nil
        let shown = filteredActions(actions)
        return VStack(spacing: 0) {
            if let entry = service.entry(withID: entryID) {
                Text(entry.title)
                    .font(DS.Font.sectionHeader)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, DS.Space.medium)
                    .padding(.top, DS.Space.small)
                    .padding(.bottom, DS.Space.xSmall)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, action in
                            if index > 0, actionsDividerAbove(action, after: shown[index - 1]) {
                                Rectangle()
                                    .fill(Color.primary.opacity(0.10))
                                    .frame(height: 1)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, DS.Space.small)
                            }
                            Button {
                                service.runAction(action)
                            } label: {
                                HStack(spacing: DS.Space.small) {
                                    Image(systemName: action.symbolName)
                                        .font(DS.Font.resultRowGlyph)
                                        .foregroundStyle(action.isDestructive
                                                         ? Color.red : Color.secondary)
                                        .frame(width: 20, height: 20)
                                    Text(action.title)
                                        .font(DS.Font.menuRow)
                                        .foregroundStyle(action.isDestructive ? Color.red : Color.primary)
                                        .lineLimit(1)
                                    Spacer(minLength: DS.Space.small)
                                    if action.id == selectedID {
                                        keyCap("↵")
                                    }
                                }
                                .padding(.horizontal, DS.Space.small)
                                .frame(maxWidth: .infinity, minHeight: Self.actionsRowHeight,
                                       maxHeight: Self.actionsRowHeight, alignment: .leading)
                                .contentShape(Rectangle())
                                .background(
                                    RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                                        .fill(action.id == selectedID
                                              ? Color.primary.opacity(0.10) : .clear)
                                )
                            }
                            .buttonStyle(.plain)
                            .id(action.id)
                        }
                    }
                    .padding(.horizontal, DS.Space.small)
                }
                .frame(maxHeight: (Self.actionsRowHeight + 1) * 5.5)
                .onChange(of: service.actionIndex) { _, _ in
                    if let selectedID { proxy.scrollTo(selectedID) }
                }
            }
            Rectangle()
                .fill(Color.primary.opacity(0.10))
                .frame(height: 1)
            // The same bottom filter the launchers this copies put under
            // their own menus.
            TextField(text.actionsSearchPlaceholder, text: $actionFilter)
                .textFieldStyle(.plain)
                .font(DS.Font.menuRow)
                .focused($actionSearchFocused)
                .disableAutocorrection(true)
                .padding(.horizontal, DS.Space.xLarge)
                .frame(height: Self.actionsRowHeight)
        }
        .frame(width: Self.actionsWidth)
        .background(HUDBackdrop(cornerRadius: DS.Radius.menuPanel, contrast: .high))
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.menuPanel, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 24, y: 8)
        .onAppear { actionSearchFocused = true }
    }

    /// The rows the filter keeps, in order. Empty shows everything, so
    /// clearing it is the way back.
    private func filteredActions(_ actions: [CommandBarService.RowAction]) -> [CommandBarService.RowAction] {
        let needle = actionFilter.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return actions }
        return actions.filter { $0.title.localizedCaseInsensitiveContains(needle) }
    }

    /// A hairline above the housekeeping group and above a newly
    /// destructive run, so one list reads as sections, not a wall.
    private func actionsDividerAbove(_ action: CommandBarService.RowAction,
                                     after prev: CommandBarService.RowAction) -> Bool {
        if action.id == "pin", prev.id != "pin" { return true }
        return action.isDestructive && !prev.isDestructive
    }

    /// One outlined keycap for a row's chord, the way launchers draw theirs.
    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(DS.Font.paletteKeyCap)
            .foregroundStyle(.secondary)
            // "↵" seats high in the system face; nudge the glyph only.
            .offset(y: text == "↵" ? 1 : 0)
            .padding(.horizontal, DS.Space.xxSmall)
            .frame(minWidth: DS.Size.keyCap, minHeight: DS.Size.keyCap)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.keyCap, style: .continuous)
                    .strokeBorder(PanelSurface.keyCapBorder(for: colorScheme), lineWidth: 1)
            )
    }

    /// Naming a row: the field becomes the name, and says so when the name is
    /// already taken instead of quietly stealing it.
    private func namingCard(entryID: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            if let entry = service.entry(withID: entryID) {
                HStack(spacing: DS.Space.rowIconGap) {
                    iconView(entry)
                    Text(entry.title)
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                }
                .padding(.horizontal, 17)
                .padding(.top, DS.Space.medium)
            }
            Text(service.aliasWarning ?? text.argumentHint)
                .font(DS.Font.panelFloor)
                .foregroundStyle(service.aliasWarning == nil
                                 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Color.orange))
                .padding(.horizontal, 17)
                .padding(.bottom, DS.Space.medium)
        }
    }

    /// Listening for the combination one row should answer to. The card says
    /// so plainly, because a field that silently swallows every key is the
    /// most confusing thing a panel can do.
    private func shortcutCard(entryID: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            if let entry = service.entry(withID: entryID) {
                HStack(spacing: DS.Space.rowIconGap) {
                    iconView(entry)
                    Text(entry.title)
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    if let existing = service.rowShortcut(for: entry) {
                        Text(existing.displayString)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                    }
                }
                .padding(.horizontal, 17)
                .padding(.top, DS.Space.medium)
            }
            Text(service.aliasWarning ?? text.shortcutCaptureHint)
                .font(DS.Font.panelFloor)
                .foregroundStyle(service.aliasWarning == nil
                                 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Color.orange))
                .padding(.horizontal, 17)
                .padding(.bottom, DS.Space.medium)
        }
    }

    private var fieldPlaceholder: String {
        if case .argument(let entryID) = service.mode,
           let range = service.entry(withID: entryID)?.numericRange {
            return String(format: text.argumentRangeFormat, range.lowerBound, range.upperBound)
        }
        if case .naming = service.mode { return text.aliasPlaceholder }
        return text.searchPlaceholder
    }

    // MARK: - Results

    private var trimmedQuery: String {
        service.query.trimmingCharacters(in: .whitespaces)
    }

    /// The chips stay up while a category is on, typing or not: a filter the
    /// person cannot see is a filter they will blame the bar for. The minimal
    /// look hides them outright; the category still clears with Esc.
    private var showsCategoryChips: Bool {
        !minimalLook && !service.categoryChips.isEmpty
            && (service.isShowingSuggestions || service.activeCategory != nil)
    }

    /// The categories, one tap deep: the same drill-in the launchers people
    /// know. "All" is home; Esc always walks back to it.
    private var categoryChipsRow: some View {
        ScrollViewReader { chips in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    categoryChip(nil, label: text.categoryAll)
                        .id(Self.homeChipID)
                    ForEach(service.categoryChips, id: \.self) { source in
                        categoryChip(source, label: service.categoryTitle(source))
                            .id(source.rawValue)
                    }
                }
                .padding(.horizontal, DS.Space.large)
                .padding(.vertical, 9)
            }
            .onChange(of: service.activeCategory) { _, category in
                // The arrow keys can walk past the edge of the row.
                withAnimation(.easeOut(duration: 0.12)) {
                    chips.scrollTo(category?.rawValue ?? Self.homeChipID)
                }
            }
        }
    }

    private var resultsList: some View {
        let isEmojiGrid = service.isEmojiGridOpen || service.isEmojiResultSet
        let hasPermissionHint = isEmojiGrid && service.rows.contains { needsPermission(for: $0) }
        let tile = CommandBarEmojiTileSize.resolved(raw: emojiTileSizeRaw)
        let gridHeaderHeight: CGFloat = hasPermissionHint ? 24 : 0
        // Glyph box + caption + stack spacing + the tile's vertical inset.
        let tileHeight = tile.glyphSize + 8 + 28 + 3 + 12
        let fullWidthColumns = CommandBarEmojiTileSize.columns(
            availableWidth: panelWidth, tileSize: tile)
        let fullWidthGridHeight = CommandBarEmojiTileSize.contentHeight(
            itemCount: service.rows.count, columns: fullWidthColumns, tileHeight: tileHeight,
            headerHeight: gridHeaderHeight)
        // A legacy scroller reserves space in the viewport. Count columns from
        // the width it leaves, but only when the grid actually needs scrolling.
        let hasLegacyScroller = NSScroller.preferredScrollerStyle == .legacy
            && fullWidthGridHeight > Self.listCeiling
        let scrollerWidth = hasLegacyScroller
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
        let gridAvailableWidth = panelWidth - scrollerWidth
        let gridColumns = CommandBarEmojiTileSize.columns(
            availableWidth: gridAvailableWidth, tileSize: tile)
        let gridHeight = CommandBarEmojiTileSize.contentHeight(
            itemCount: service.rows.count, columns: gridColumns, tileHeight: tileHeight,
            headerHeight: gridHeaderHeight)

        return VStack(alignment: .leading, spacing: 0) {
            if service.isShowingSuggestions, service.activeCategory == nil, !minimalLook {
                // A list of commands never says the bar can add up, convert or
                // reach into another app's menus. Examples do, and clicking
                // one fills the field so it can be tried on the spot.
                HStack(spacing: 5) {
                    Text(text.tryTheseLabel)
                        .font(DS.Font.section)
                        .tracking(0.5)
                        .foregroundStyle(.tertiary)
                    ForEach(CommandBarView.examples(text), id: \.self) { example in
                        Button {
                            service.query = example
                        } label: {
                            Text(example)
                                .font(DS.Font.panelFloor)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, DS.Space.xSmall)
                                .padding(.vertical, DS.Space.micro)
                                .background(Capsule().fill(Color.primary.opacity(0.06)))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, DS.Space.large)
                .padding(.top, DS.Space.rowIconGap)
            }
            ScrollViewReader { proxy in
                // The bar shows more than fits when nothing is typed, and a
                // list with no scrollbar looks like a list that ends there.
                let scroll = ScrollView(showsIndicators: isEmojiGrid
                                        ? gridHeight > Self.listCeiling
                                        : service.rows.count > 14) {
                    if isEmojiGrid {
                        VStack(spacing: 0) {
                            if hasPermissionHint {
                                Label(text.needsPermissionHint,
                                      systemImage: "exclamationmark.triangle.fill")
                                    .font(DS.Font.panelFloorEmphasis)
                                    .foregroundStyle(.orange)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, DS.Space.large)
                                    .frame(height: gridHeaderHeight)
                            }
                            emojiGrid(tile: tile, columns: gridColumns)
                        }
                    } else {
                        rowsList
                    }
                }
                Group {
                    if isEmojiGrid {
                        scroll.frame(height: min(gridHeight, Self.listCeiling))
                    } else {
                        // A short list makes the panel exactly as tall as it needs to
                        // be. A long one is pinned to its ceiling instead: asking the
                        // layout for the ideal height of a hundred rows would measure
                        // every one of them and throw the laziness away.
                        scroll
                            .frame(maxHeight: Self.listCeiling)
                            .fixedSize(horizontal: false, vertical: service.rows.count <= 14)
                            .frame(minHeight: service.rows.count > 14 ? Self.listCeiling : nil)
                    }
                }
                .onChange(of: service.selectedIndex) { _, index in
                    guard service.rows.indices.contains(index) else { return }
                    proxy.scrollTo(service.rows[index].id)
                }
            }
        }
    }

    /// The emoji category as tiles instead of rows: the glyph up front, its
    /// name under it, the way the launchers people already use lay emoji out.
    /// The grid stands for the whole emoji category, browsed empty-handed or
    /// narrowed by what is typed, and for a search whose whole result set the
    /// emoji catalog produced. A mixed result set falls back to the rows,
    /// where the matched letters can be shown.
    private func emojiGrid(tile: CommandBarEmojiTileSize, columns: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(tile.tileSize), spacing: DS.Space.xSmall),
                                 count: columns),
                  spacing: DS.Space.small) {
            ForEach(Array(service.rows.enumerated()), id: \.element.id) { index, entry in
                emojiTile(entry, index: index, tile: tile)
                    .id(entry.id)
            }
        }
        .padding(.horizontal, DS.Space.large)
        .padding(.vertical, DS.Space.small)
        // Reported for the arrow keys to walk the geometry the eyes see.
        // Cleared when the list takes the space back, so Left and Right go
        // back to walking the chips. A tile size picked in Settings re-lays
        // the standing grid, and the walk has to follow the fresh geometry.
        .onAppear { service.emojiGridColumns = columns }
        .onChange(of: columns) { _, freshColumns in
            service.emojiGridColumns = freshColumns
        }
        .onDisappear { service.emojiGridColumns = 0 }
    }

    private func needsPermission(for entry: CommandBarEntry) -> Bool {
        if case .needsPermission = entry.trouble { return true }
        return false
    }

    /// One tile of the emoji grid. The glyph reads from the title's head, the
    /// caption from the name the row answers to — the title is written
    /// "😀  grinning face", so the glyph is the first token by contract of the
    /// catalog that builds it.
    private func emojiTile(_ entry: CommandBarEntry, index: Int, tile: CommandBarEmojiTileSize) -> some View {
        let parts = entry.title.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        // A title of one token has no glyph to speak of: the word itself is
        // the caption, and putting it where the glyph goes would draw it the
        // size of an emoji. Only the catalog's own "😀  name" shape is a tile.
        let glyph = parts.count > 1 ? String(parts[0]) : ""
        let name = entry.matchTitle ?? (parts.count > 1
            ? parts.dropFirst().joined(separator: " ")
            : parts.first.map(String.init) ?? "")
        let needsPermission = needsPermission(for: entry)
        let isSelected = index == service.selectedIndex
        return Button {
            service.run(entry, fromClick: true)
        } label: {
            VStack(spacing: 3) {
                Text(glyph)
                    .font(.system(size: tile.glyphSize))
                    .frame(height: tile.glyphSize + 8)
                // Two whole lines for every tile, whatever the name's length:
                // "fox" and "smiling face with open mouth" get the same box,
                // so a row of tiles stays as tall as its neighbors and the
                // grid reads as one plate instead of a ragged rug.
                Text(name)
                    .font(DS.Font.panelFloor)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(needsPermission ? Color.orange : Color.secondary)
                    .frame(height: 28, alignment: .top)
            }
            .frame(width: tile.tileSize)
            .padding(.vertical, DS.Space.xSmall)
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                    .fill(minimalLook
                          ? (isSelected ? PanelSurface.selectionFill(for: colorScheme) : Color.primary.opacity(0.04))
                          : (isSelected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.04)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                    .strokeBorder(isSelected
                                  ? (minimalLook ? PanelSurface.raisedBorder(for: colorScheme) : Color.accentColor.opacity(0.5))
                                  : .clear,
                                  lineWidth: 1)
            )
            // The numbers ⌘1…⌘9 and the combination the person gave this emoji
            // are taught on the list's rows, and the grid keeps both: a tile is
            // the same row, only drawn wider. The number wins while Command is
            // held, exactly as it does in the list.
            .overlay(alignment: .topTrailing) {
                if let hint = CommandBarEmojiTileHint.text(
                    index: index, commandIsHeld: service.commandIsHeld,
                    shortcut: service.rowShortcut(for: entry)?.displayString) {
                    Text(hint)
                        .font(DS.Font.paletteKeyCap)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, DS.Space.xxSmall)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                        .padding(3)
                }
            }
        }
        .buttonStyle(.plain)
        .help(needsPermission ? "\(entry.title), \(text.needsPermissionHint)" : entry.title)
        .onHover { hovering in
            if hovering, !isActionsOpen { service.selectFromHover(index) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(entry))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var rowsList: some View {
        LazyVStack(spacing: minimalLook ? 0 : 1) {
            ForEach(Array(service.rows.enumerated()), id: \.element.id) { index, entry in
                // Every heading lives in the list, directly above
                // the rows it names.
                if let heading = service.sectionTitles[index] {
                    sectionHeader(
                        heading,
                        isFirst: index == (service.sectionTitles.keys.min() ?? index))
                }
                row(entry, index: index)
                    .id(entry.id)
            }
        }
        .padding(.horizontal, DS.Space.small)
        .padding(.top, minimalLook ? DS.Space.xxSmall : DS.Space.small)
        .padding(.bottom, DS.Space.small)
    }

    private func categoryChip(_ source: CommandBarSource?, label: String) -> some View {
        let isActive = service.activeCategory == source
        return Button {
            service.setCategory(source)
        } label: {
            HStack(spacing: 3) {
                if let source {
                    Image(systemName: source.symbolName)
                        .font(DS.Font.panelFloorEmphasis)
                }
                Text(label)
                    .font(.system(size: 10, weight: isActive ? .semibold : .regular))
            }
            // Tinted, never filled: white on a pale accent (yellow, orange in
            // light appearance) leaves the label invisible, and every other
            // selected surface in the panel is already accent at low opacity.
            .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(isActive
                                       ? Color.accentColor.opacity(0.18)
                                       : Color.primary.opacity(0.06)))
            .overlay(Capsule().strokeBorder(Color.accentColor.opacity(isActive ? 0.45 : 0),
                                            lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
    }

    /// One section's label, in its own case and weight: a heading names the
    /// rows under it instead of shouting over them. The first hugs the top;
    /// later ones get the spacing above, reading as the section's own.
    private func sectionHeader(_ title: String, isFirst: Bool = false) -> some View {
        Text(title)
            .font(DS.Font.sectionHeader)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Space.small)
            .padding(.top, isFirst ? DS.Space.xxSmall : DS.Space.medium)
            .padding(.bottom, DS.Space.xxSmall)
    }

    private func row(_ entry: CommandBarEntry, index: Int) -> some View {
        // Hover lives inside this row: moving the pointer redraws one row,
        // and a rebuilt list starts with no stale id to match.
        CommandBarHoverRow { isHovered in
            rowButton(entry, index: index, isHovered: isHovered)
        }
    }

    private func rowButton(_ entry: CommandBarEntry, index: Int, isHovered: Bool) -> some View {
        let isSelected = index == service.selectedIndex
        return Button {
            // By identity, not by position: a background load can rebuild the
            // list between the click and this call.
            service.run(entry, fromClick: true)
        } label: {
            HStack(spacing: DS.Space.rowIconGap) {
                iconView(entry)
                if minimalLook {
                    // One line: the name, its bound keys, then what it is on
                    // the right. Holding ⌘ turns the right side into the
                    // digit that runs the row. Any warning takes the right
                    // side instead of a kind label.
                    titleView(entry)
                    if let caps = rowKeyCaps(entry) {
                        HStack(spacing: DS.Space.micro) {
                            ForEach(caps, id: \.self) { cap in
                                keyCap(cap)
                            }
                        }
                    }
                    Spacer(minLength: DS.Space.medium)
                    if entry.trouble != nil {
                        subtitleView(entry)
                    } else if let value = entry.answerValue {
                        Text(value)
                            .font(DS.Font.resultRowValue)
                            .foregroundStyle(Color.accentColor)
                            .monospacedDigit()
                    } else if service.commandIsHeld, index < 9 {
                        HStack(spacing: DS.Space.micro) {
                            keyCap("⌘")
                            keyCap("\(index + 1)")
                        }
                    } else if !entry.subtitle.isEmpty {
                        Text(entry.subtitle)
                            .font(DS.Font.resultRowTrailing)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1.5) {
                        titleView(entry)
                        subtitleView(entry)
                    }
                    Spacer(minLength: DS.Space.medium)
                    if service.commandIsHeld, index < 9 {
                        // Holding Command turns the list into nine numbered rows.
                        Text("⌘\(index + 1)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color.accentColor.opacity(0.12))
                            )
                    } else if let value = entry.answerValue {
                        Text(value)
                            .font(DS.Font.resultRowValue)
                            .foregroundStyle(Color.accentColor)
                            .monospacedDigit()
                    } else if let shortcut = service.rowShortcut(for: entry)?.displayString
                                ?? entry.shortcut?.displayString ?? entry.menuShortcut {
                        Text(shortcut)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color.primary.opacity(0.06))
                            )
                    }
                    Image(systemName: "return")
                        .font(DS.Font.disclosure)
                        .foregroundStyle(.tertiary)
                        // Always laid out, only drawn on the selected row: without
                        // the reserved width every row shifted as the selection
                        // moved.
                        .opacity(isSelected ? 1 : 0)
                }
            }
            .padding(.horizontal, minimalLook ? DS.Space.small : 9)
            .padding(.vertical, minimalLook
                     ? DS.Space.xSmall
                     : (entry.isAnswer ? 9 : 7))
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                    .fill(rowFill(isSelected: isSelected, isHovered: isHovered))
            )
            // The fill alone drowns on the island's solid black in the legacy
            // accent look, so the selected row also carries the outline the
            // active category chip wears.
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(isSelected && !minimalLook ? 0.45 : 0),
                                  lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering, !isActionsOpen { service.selectFromHover(index) }
        }
        .modifier(FileRowDragModifier(path: Self.draggableFilePath(of: entry)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(entry))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// The row's bound combination as single caps, or nil when no chord
    /// runs it: a row shortcut first, then the row's own, then someone
    /// else's menu shortcut written out as one cap.
    private func rowKeyCaps(_ entry: CommandBarEntry) -> [String]? {
        if let shortcut = service.rowShortcut(for: entry) ?? entry.shortcut {
            return shortcut.keyCaps
        }
        if let menu = entry.menuShortcut { return [menu] }
        return nil
    }

    /// The selection is a neutral wash, the same in every list, never the
    /// accent: a blue row reads as a button about to be pressed. The minimal
    /// look also draws the pointer's fainter layer, and selection wins when a
    /// row is both.
    private func rowFill(isSelected: Bool, isHovered: Bool) -> Color {
        if minimalLook {
            if isSelected { return PanelSurface.selectionFill(for: colorScheme) }
            if isHovered { return PanelSurface.rowHoverFill(for: colorScheme) }
            return .clear
        }
        return isSelected ? Color.accentColor.opacity(0.14) : .clear
    }

    /// Only rows Spotlight found are real files someone may want to carry
    /// elsewhere; apps, commands and the rest have nothing to drag out.
    private static func draggableFilePath(of entry: CommandBarEntry) -> String? {
        guard entry.id.hasPrefix("file."), let path = entry.revealPath else { return nil }
        return path
    }

    /// Everything the eye gets from a row, said in words: the name, where it
    /// lives, its value or shortcut, and the states that are only a colour.
    private func accessibilityLabel(_ entry: CommandBarEntry) -> String {
        var parts = [entry.title, entry.subtitle]
        if let value = entry.answerValue { parts.append(value) }
        if let shortcut = service.rowShortcut(for: entry)?.displayString
            ?? entry.shortcut?.displayString ?? entry.menuShortcut { parts.append(shortcut) }
        if entry.isActive { parts.append(text.stateOn) }
        if service.isPinned(entry) { parts.append(text.pinnedTitle) }
        switch entry.trouble {
        case .needsSetup(let feature, _): parts.append(String(format: text.needsSetupFormat, feature))
        case .needsPermission: parts.append(text.needsPermissionHint)
        case .warning(let message): parts.append(message)
        case nil: break
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// The title, plain: the row shows what it is, not why it matched.
    /// The calculator's result gets the loud treatment.
    @ViewBuilder
    private func titleView(_ entry: CommandBarEntry) -> some View {
        if minimalLook {
            // One row, one size: an answer is still a row in this look, so it
            // keeps the list's rhythm and only its digits stay tabular.
            Text(entry.title)
                .font(entry.isAnswer && !entry.isColor
                      ? DS.Font.resultRowTitle.monospacedDigit()
                      : DS.Font.resultRowTitle)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(entry.isAnswer ? .middle : .tail)
                .help(entry.title)
        } else if entry.isAnswer {
            let font = Font.system(size: 17, weight: .semibold, design: .rounded)
            Text(entry.title)
                // Tabular digits keep a sum steady while typing; in a color
                // value they leave gaps between letters and digits.
                .font(entry.isColor ? font : font.monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        } else {
            let offsets = service.highlightOffsets(for: entry)
            if offsets.isEmpty {
                Text(entry.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(entry.title)
            } else {
                Text(highlighted(entry.title, offsets: offsets))
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }

    private func highlighted(_ title: String, offsets: Set<Int>) -> AttributedString {
        var result = AttributedString()
        for (index, character) in title.enumerated() {
            var piece = AttributedString(String(character))
            if offsets.contains(index) {
                piece.foregroundColor = Color.accentColor
                piece.font = .system(size: 13, weight: .bold)
            } else {
                piece.foregroundColor = .primary
            }
            result.append(piece)
        }
        return result
    }

    @ViewBuilder
    private func subtitleView(_ entry: CommandBarEntry) -> some View {
        switch entry.trouble {
        case .needsSetup(let featureTitle, _):
            Text(String(format: text.needsSetupFormat, featureTitle))
                .font(minimalLook ? DS.Font.resultRowTrailing : DS.Font.panelFloor)
                .foregroundStyle(.orange)
                .lineLimit(1)
        case .needsPermission:
            Text(text.needsPermissionHint)
                .font(minimalLook ? DS.Font.resultRowTrailing : DS.Font.panelFloor)
                .foregroundStyle(.orange)
                .lineLimit(1)
        case .warning(let message):
            Text(message)
                .font(minimalLook ? DS.Font.resultRowTrailing : DS.Font.panelFloor)
                .foregroundStyle(.orange)
                .lineLimit(2)
        case nil:
            // A row under a heading that already names its area carries no
            // caption at all, which makes the browse list read as one column
            // of names instead of a wall of repetition.
            if !entry.subtitle.isEmpty {
                Text(entry.subtitle)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    @ViewBuilder
    private func iconView(_ entry: CommandBarEntry) -> some View {
        // The minimal look draws icons bare at one size, with no plate and
        // no badge: a dot under a running app says it runs, the way Tinycast
        // hangs its own dot below the icon rather than on its corner.
        if minimalLook {
            let side = DS.Size.resultRowIcon
            iconContent(entry, side: side)
                .frame(width: side, height: side)
                .overlay(alignment: .bottom) {
                    if entry.isActive {
                        let statusColor: Color = if case .warning = entry.trouble { .orange } else { .secondary }
                        Circle()
                            .fill(statusColor)
                            .frame(width: 3, height: 3)
                            .offset(y: 3)
                    }
                }
        } else {
            ZStack(alignment: .topTrailing) {
                if entry.usesPlateIcon {
                    // An app or file icon already has its own shape and padding, so a
                    // plate behind it reads as a second frame; only glyphs get one.
                    RoundedRectangle(cornerRadius: DS.Radius.barControl, style: .continuous)
                        .fill(entry.isActive ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.06))
                        .frame(width: 30, height: 30)
                        .overlay(iconContent(entry, side: 30))
                } else {
                    iconContent(entry, side: 30)
                        .frame(width: 30, height: 30)
                }
                if entry.isActive {
                    let statusColor: Color = if case .warning = entry.trouble { .orange } else { .green }
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                        // A ring keeps the dot legible on top of a colorful icon.
                        .overlay(Circle().strokeBorder(Color(nsColor: .windowBackgroundColor), lineWidth: 1.2))
                        .offset(x: 2.5, y: -2.5)
                }
            }
        }
    }

    @ViewBuilder
    private func iconContent(_ entry: CommandBarEntry, side: CGFloat = 30) -> some View {
        switch entry.icon {
        case .symbol(let name):
            Image(systemName: name)
                .font(minimalLook
                      ? DS.Font.resultRowGlyph
                      : DS.Font.rowIcon)
                .foregroundStyle(entry.isActive && !minimalLook
                                 ? Color.accentColor : Color.primary.opacity(0.85))
        case .appIcon(let path):
            Image(nsImage: CommandBarIconCache.icon(forPath: path))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: side, height: side)
        case .clipboardImage(let name):
            ClipboardThumbnailImage(source: .stored(name: name), contentMode: .fill)
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        case .filePath(let path):
            Image(nsImage: CommandBarIconCache.icon(forPath: path))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: side, height: side)
        case .color(let color):
            ColorSwatch(color: color, size: 22)
        }
    }

    // MARK: - Empty, argument and confirm states

    private var emptyState: some View {
        VStack(spacing: 9) {
            BrandMark(width: 26, tint: markTint)
                .opacity(0.3)
                .frame(width: 26, height: 26)
                .padding(.bottom, 2)
            Text(text.noResultsTitle)
                .font(DS.Font.panelBody)
                .foregroundStyle(.secondary)
            Button {
                service.goHome()
            } label: {
                Text(text.noResultsAction)
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, DS.Space.xxSmall)
                    .background(Capsule().fill(Color.accentColor.opacity(0.12)))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private func argumentCard(entryID: String) -> some View {
        VStack(spacing: DS.Space.xxSmall) {
            if let entry = service.entry(withID: entryID) {
                HStack(spacing: DS.Space.rowIconGap) {
                    iconView(entry)
                    Text(entry.title)
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                }
                .padding(.horizontal, 17)
                .padding(.top, DS.Space.medium)
            }
            Text(text.argumentHint)
                .font(DS.Font.panelFloor)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 17)
                .padding(.bottom, DS.Space.medium)
        }
    }

    private func confirmCard(entryID: String) -> some View {
        VStack(spacing: DS.Space.xSmall) {
            if let entry = service.entry(withID: entryID) {
                HStack(spacing: DS.Space.rowIconGap) {
                    iconView(entry)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(entry.confirmationPrompt ?? entry.title)
                            .font(DS.Font.panelTitle)
                        Text(text.confirmHint)
                            .font(DS.Font.panelFloor)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    // Someone who opened the bar with the mouse has to be able
                    // to finish with the mouse.
                    Button(l10n.s.uninstallerCancel) { service.stepBack() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    Button(text.confirmButton) {
                        service.runSelected()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(DS.Space.medium)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.red.opacity(0.09))
                )
                .padding(.horizontal, DS.Space.medium)
                .padding(.vertical, DS.Space.medium)
            }
        }
    }

    // MARK: - Uninstall review

    /// The full leftover-files checklist, in place for `.uninstallReview` -
    /// the same categories, sizes and per-item toggles `UninstallerView`
    /// shows in Settings, just inline in the bar. Homebrew-managed apps are
    /// handled here too, not handed off to Settings: `.uninstallHomebrewConfirm`
    /// guards the extra confirmation `brew uninstall` needs, and
    /// the Homebrew card renders its live progress inline.
    @ViewBuilder
    private var uninstallReviewCard: some View {
        switch uninstaller.phase {
        case .empty:
            VStack(spacing: DS.Space.medium) {
                Text(l10n.s.uninstallerSelectionUnavailable)
                    .foregroundStyle(.secondary)
                Button(l10n.s.uninstallerCancel) { service.stepBack() }
            }
            .padding(DS.Space.xLarge)
        case .scanning:
            uninstallReviewBusy(l10n.s.uninstallerScanning)
        case .results:
            uninstallReviewChecklist
        case .removing:
            uninstallReviewBusy(l10n.s.uninstallerRemoving)
        case let .done(freed, failed):
            uninstallReviewDone(freed: freed, failed: failed)
        }
    }

    private func uninstallReviewBusy(_ message: String) -> some View {
        VStack(spacing: DS.Space.rowIconGap) {
            ProgressView()
                .controlSize(.small)
            Text(message)
                .font(DS.Font.panelFloor)
                .foregroundStyle(.secondary)
            if let target = uninstaller.target {
                HStack(spacing: 7) {
                    Image(nsImage: target.icon)
                        .resizable()
                        .frame(width: 18, height: 18)
                    Text(target.name)
                        .font(DS.Font.footnote.weight(.medium))
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    private var uninstallReviewChecklist: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            uninstallReviewHeader
            ScrollView {
                LazyVStack(alignment: .leading, spacing: DS.Space.small) {
                    ForEach(AppUninstaller.Category.allCases, id: \.self) { category in
                        let group = uninstaller.items.filter { $0.category == category }
                        if !group.isEmpty {
                            uninstallCategoryGroup(group, category: category)
                        }
                    }
                }
                .padding(.horizontal, 17)
            }
            .frame(maxHeight: Self.listCeiling - 90)
            Divider().padding(.horizontal, 17)
            uninstallHomebrewStatus
            uninstallReviewFooter
        }
        .padding(.vertical, DS.Space.medium)
    }

    /// Live progress for a Homebrew-managed app's removal, shown inline once
    /// confirmed - the same view the menu panel already shows in its own
    /// small floating window, so nothing here is rebuilt from scratch.
    @ViewBuilder
    private var uninstallHomebrewStatus: some View {
        if uninstaller.homebrewCheckFailed {
            UninstallerHomebrewFailureNote(onRetry: uninstaller.retryHomebrewCheck)
                .padding(.horizontal, 17)
        } else if let package = uninstaller.selectedHomebrewPackage {
            if let status = homebrew.operationStatus,
               status.action == .uninstall,
               status.package?.id == package.id {
                HomebrewOperationOutputView(homebrew: homebrew, output: .status(status), compact: true)
                    .padding(.horizontal, 17)
                if let tap = homebrew.untrustedTap {
                    HomebrewTrustCard(tap: tap, compact: true)
                        .padding(.horizontal, 17)
                }
                if let error = homebrew.errorMessage, !error.isEmpty {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(DS.Font.footnote)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 17)
                }
            } else {
                Label(String(format: l10n.s.uninstallerHomebrewPackageFormat, package.displayName),
                      systemImage: "shippingbox")
                    .font(DS.Font.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 17)
            }
            Divider().padding(.horizontal, 17)
        }
    }

    private var uninstallReviewHeader: some View {
        HStack(spacing: 9) {
            if let target = uninstaller.target {
                Image(nsImage: target.icon)
                    .resizable()
                    .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(target.name)
                        .font(DS.Font.panelTitle)
                        .lineLimit(1)
                    Text(target.bundleID ?? target.url.path)
                        .font(DS.Font.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 1) {
                Text(Self.uninstallByteString(uninstaller.totalSize))
                    .font(DS.Font.resultRowValue)
                    .monospacedDigit()
                Text(l10n.s.uninstallerFoundTitle)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 17)
    }

    private func uninstallCategoryGroup(_ group: [AppUninstaller.Leftover],
                                        category: AppUninstaller.Category) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            Text(uninstallCategoryLabel(category).uppercased())
                .font(DS.Font.section)
                .foregroundStyle(.tertiary)
            ForEach(group) { item in
                uninstallReviewRow(item)
            }
        }
    }

    private func uninstallReviewRow(_ item: AppUninstaller.Leftover) -> some View {
        HStack(spacing: 7) {
            Toggle(item.name, isOn: uninstallIncludeBinding(item))
                .labelsHidden()
                .toggleStyle(.checkbox)
                .focusable(interactions: .edit)
                .onKeyPress(.space) {
                    let included = uninstaller.items.first(where: { $0.id == item.id })?.include ?? false
                    uninstaller.setInclude(!included, for: item.id)
                    return .handled
                }
                .disabled(uninstaller.isRemoving)
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .frame(width: 16, height: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(DS.Font.panelFloor)
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 5) {
                    if item.confidence == .related {
                        Label(l10n.s.cleanerOptionalSection, systemImage: "questionmark.circle")
                            .foregroundStyle(.orange)
                    }
                    Text(item.url.deletingLastPathComponent().path
                            .replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
                .font(DS.Font.footnote)
            }
            Spacer(minLength: 0)
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            } label: {
                Image(systemName: "folder")
            }
            .buttonStyle(.plain)
            .help(l10n.s.cleanerRevealInFinder)
            .accessibilityLabel(l10n.s.cleanerRevealInFinder)
            Text(Self.uninstallByteString(item.size))
                .font(DS.Font.panelFloor)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: 22)
    }

    private var uninstallReviewFooter: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(String(format: l10n.s.uninstallerSelectedFormat,
                            uninstaller.items.filter(\.include).count, uninstaller.items.count))
                    .font(DS.Font.sectionHeader)
                Text(Self.uninstallByteString(uninstaller.selectedSize))
                    .font(DS.Font.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(l10n.s.uninstallerCancel) { service.stepBack() }
                .buttonStyle(.bordered)
                .controlSize(.small)
            Button {
                service.runSelected()
            } label: {
                Label(uninstaller.selectedHomebrewPackage == nil
                      ? l10n.s.uninstallerRemove : l10n.s.homebrewUninstall,
                      systemImage: "trash")
                    .font(DS.Font.panelFloorEmphasis)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.red)
            .disabled(!uninstaller.canRemoveSelected
                      || (uninstaller.selectedHomebrewPackage != nil && homebrew.isBusy))
        }
        .padding(.horizontal, 17)
    }

    private func uninstallReviewDone(freed: Int64, failed: [AppUninstaller.Leftover]) -> some View {
        VStack(spacing: 9) {
            Image(systemName: UninstallerSupport.doneSymbol(hasLeftovers: !failed.isEmpty))
                .font(.system(size: 28))
                .foregroundStyle(failed.isEmpty ? .green : .orange)
            Text(l10n.s.uninstallerDoneTitle)
                .font(DS.Font.panelTitle)
            Text(String(format: l10n.s.uninstallerFreedFormat, Self.uninstallByteString(freed)))
                .font(DS.Font.panelFloor)
                .foregroundStyle(.secondary)
            if !failed.isEmpty {
                UninstallFailureNote(items: failed, compact: true)
                    .padding(.horizontal, 17)
            }
            Button(l10n.s.uninstallerAnother) { service.runSelected() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    private func uninstallIncludeBinding(_ item: AppUninstaller.Leftover) -> Binding<Bool> {
        Binding(
            get: { uninstaller.items.first(where: { $0.id == item.id })?.include ?? false },
            set: { uninstaller.setInclude($0, for: item.id) }
        )
    }

    private func uninstallCategoryLabel(_ category: AppUninstaller.Category) -> String {
        switch category {
        case .app: return l10n.s.uninstallerCatApp
        case .support: return l10n.s.uninstallerCatSupport
        case .caches: return l10n.s.uninstallerCatCaches
        case .preferences: return l10n.s.uninstallerCatPreferences
        case .containers: return l10n.s.uninstallerCatContainers
        case .logs: return l10n.s.uninstallerCatLogs
        case .state: return l10n.s.uninstallerCatState
        case .other: return l10n.s.uninstallerCatOther
        }
    }

    private static func uninstallByteString(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    /// Guards a Homebrew-managed app's removal, the same extra step the
    /// Settings page and menu panel already ask for before running `brew
    /// uninstall` - styled like `confirmCard` since it is the same kind of
    /// destructive guard, just reached from the checklist instead of a row.
    private var uninstallHomebrewConfirmCard: some View {
        VStack(spacing: DS.Space.xSmall) {
            if let target = uninstaller.target, let package = uninstaller.selectedHomebrewPackage {
                HStack(spacing: DS.Space.rowIconGap) {
                    Image(nsImage: target.icon)
                        .resizable()
                        .frame(width: 26, height: 26)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(l10n.s.homebrewConfirmUninstallTitle)
                            .font(DS.Font.panelTitle)
                        Text(String(format: l10n.s.homebrewConfirmUninstallBodyFormat, package.displayName))
                            .font(DS.Font.panelFloor)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(l10n.s.uninstallerCancel) { service.stepBack() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    Button(l10n.s.homebrewUninstall) { service.runSelected() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .tint(.red)
                }
                .padding(DS.Space.medium)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.red.opacity(0.09))
                )
                .padding(.horizontal, DS.Space.medium)
                .padding(.vertical, DS.Space.medium)
            }
        }
    }

    // MARK: - Footer

    /// Floating controls instead of a hint line, copied from Tinycast's own
    /// palette: the menu circle on the left, one frosted capsule on the
    /// right holding the row's primary action and the actions chord.
    private func bottomBar(primaryTitle: String?) -> some View {
        HStack(spacing: 0) {
            CommandBarMenuCircleButton(title: text.actionOpenSettings) {
                CommandBarService.shared.hide()
                SettingsRouter.shared.page = .commandBar
                appDelegate()?.openSettingsWindow()
            }
            Spacer(minLength: 0)
            if primaryTitle != nil || showsActions {
                minimalActionGroup(primaryTitle: primaryTitle)
            }
        }
        .padding(.horizontal, DS.Space.small)
        .frame(height: DS.Size.bottomBarHeight)
        .frame(maxWidth: .infinity)
    }

    /// The pills advertise exactly what the keys do. The capsule is pinned to
    /// the trailing edge, so a label changing length never moves the circle,
    /// and it disappears whole when there is nothing to offer.
    private func minimalActionGroup(primaryTitle: String?) -> some View {
        HStack(spacing: DS.Space.micro) {
            if let primaryTitle {
                CommandBarBarButton {
                    service.runSelected()
                } label: {
                    HStack(spacing: DS.Space.xSmall) {
                        Text(primaryTitle)
                            .font(DS.Font.bar)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        keyCap("↵")
                    }
                }
                .help(primaryTitle)
            }
            if showsActions {
                CommandBarBarButton {
                    if isActionsOpen { service.stepBack() } else { service.openActions() }
                } label: {
                    HStack(spacing: DS.Space.xSmall) {
                        Text(text.actionsHint)
                            .font(DS.Font.bar)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        HStack(spacing: DS.Space.micro) {
                            keyCap("⌘")
                            keyCap("K")
                        }
                    }
                }
                .help(text.actionsHint)
            }
        }
        .padding(DS.Space.xxSmall)
        .background(Capsule().fill(.ultraThinMaterial))
        .overlay(
            Capsule().strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.7)
        )
    }

    private var showsActions: Bool { service.canOpenActions || isActionsOpen }

    /// The primary pill says what Return does to the selected row. The row
    /// facts go to `CommandBarPrimaryAction`, which names the action without
    /// touching the disk or the view.
    private var primaryActionTitle: String? {
        guard case .search = service.mode, let entry = service.selectedEntry else { return nil }
        let needsSetup: Bool
        if case .needsSetup = entry.trouble {
            needsSetup = true
        } else {
            needsSetup = false
        }
        let row = CommandBarPrimaryActionRow(
            id: entry.id,
            title: entry.title,
            isAnswer: entry.isAnswer,
            isColor: entry.isColor,
            needsSetup: needsSetup,
            uninstallAppURL: entry.uninstallAppURL,
            hasRevealPath: entry.revealPath != nil,
            revealIsFolder: entry.revealIsFolder,
            linkKind: primaryLinkKind(for: entry))
        return CommandBarPrimaryAction.title(for: row, text: text)
    }

    /// A saved link carries its kind in the symbol the catalog chose. Reading
    /// it back here keeps the footer free of the link store and its defaults.
    private func primaryLinkKind(for entry: CommandBarEntry)
        -> CommandBarPrimaryActionRow.LinkKind? {
        guard entry.id.hasPrefix("link."),
              case .symbol(let name) = entry.icon else { return nil }
        switch name {
        case "terminal": return .script
        case "folder": return .place
        default: return .link
        }
    }

    private var footer: some View {
        HStack(spacing: 5) {
            Image(systemName: "keyboard")
                .font(DS.Font.panelFloor)
                .foregroundStyle(.tertiary)
            Text(GlobalShortcut.saved(for: DefaultsKey.commandBarShortcut,
                                      fallback: .commandBarDefault).displayString)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
            Spacer()
            if service.canOpenActions {
                Text("⌘K")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.tertiary)
                Text(text.actionsHint)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
                    .padding(.trailing, DS.Space.xxSmall)
            }
            Text(service.isShowingSuggestions && !service.categoryChips.isEmpty ? "⌃P ⌃N ↑↓ ←→" : "⌃P ⌃N ↑↓")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
            if service.selectedEntry?.reusableExpression != nil {
                Text("⇥")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.tertiary)
                Text(text.reuseHint)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
            }
            Image(systemName: "return")
                .font(DS.Font.panelFloor)
                .foregroundStyle(.tertiary)
            Text("Esc")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, DS.Space.large)
        .padding(.vertical, DS.Space.small)
    }
}

/// One row's pointer state, owned by the row. A panel-level id would redraw
/// every row on each hover and could name a row the rebuilt list no longer has.
private struct CommandBarHoverRow<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var hovered = false

    var body: some View {
        content(hovered)
            .onHover { hovered = $0 }
    }
}

/// The footer's menu circle: two horizontal capsule lines, the glyph Tinycast
/// uses for the same control. Hover lives here so a sweep never re-renders
/// the list around it.
private struct CommandBarMenuCircleButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Capsule().frame(width: 14, height: 1.5)
                Capsule().frame(width: 8, height: 1.5)
            }
            .foregroundStyle(.secondary)
            .frame(width: DS.Size.menuButton, height: DS.Size.menuButton)
            .background(
                Circle().fill(hovered
                              ? PanelSurface.rowHoverFill(for: colorScheme) : Color.clear)
            )
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .background(Circle().fill(.ultraThinMaterial))
        .overlay(
            Circle().strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.7)
        )
        .onHover { hovered = $0 }
        .help(title)
        .accessibilityLabel(Text(title))
    }
}

/// A footer pill: bare until hover, then the fainter row wash. Its height and
/// horizontal padding are the same for both pills, so the capsule reads as
/// one control family.
private struct CommandBarBarButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.colorScheme) private var colorScheme
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            label
                .padding(.horizontal, DS.Space.small)
                .frame(height: DS.Size.barButtonHeight)
                .contentShape(Capsule())
                .background(
                    Capsule().fill(hovered
                                   ? PanelSurface.rowHoverFill(for: colorScheme) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

/// App and file icons resolved once and kept; NSWorkspace re-reads them from
/// disk on every call otherwise, once per row per render.
///
/// What it keeps is a small bitmap, not what the system hands over: a real
/// app icon carries every representation up to 1024 points, and a few hundred
/// of those held at full size would cost more memory than the rest of the app
/// put together. The rows draw at 28 points, so 64 pixels is already more
/// than any display needs.
enum CommandBarIconCache {
    private static let side: CGFloat = 64

    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 300
        // NSCache alone only sheds under system memory pressure, which is too
        // late; the cost ceiling keeps the whole set inside a few megabytes.
        cache.totalCostLimit = 8 * 1024 * 1024
        return cache
    }()

    static func icon(forPath path: String) -> NSImage {
        if let cached = cache.object(forKey: path as NSString) { return cached }
        let full = NSWorkspace.shared.icon(forFile: path)
        let small = downsampled(full)
        cache.setObject(small, forKey: path as NSString, cost: Int(side * side * 4))
        return small
    }

    private static func downsampled(_ image: NSImage) -> NSImage {
        let size = NSSize(width: side, height: side)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: Int(side),
                                         pixelsHigh: Int(side),
                                         bitsPerSample: 8,
                                         samplesPerPixel: 4,
                                         hasAlpha: true,
                                         isPlanar: false,
                                         colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0,
                                         bitsPerPixel: 0)
        else { return image }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: size),
                   from: .zero,
                   operation: .copy,
                   fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        let result = NSImage(size: size)
        result.addRepresentation(rep)
        return result
    }
}

/// The companion as the bar's face: it glances about as you type, thinks
/// while answers load, hops when they arrive and looks lost when nothing
/// matches.
private struct CommandBarMascot: View {
    @ObservedObject var service: CommandBarService
    @State private var cue: NotchMascotCue?
    @State private var cueID = 0

    private var mood: NotchMascotMood {
        NotchMascotSupport.commandBarMood(query: service.query, hasResults: !service.rows.isEmpty,
                                          searching: service.awaitsAnswers)
    }

    var body: some View {
        NotchMascotView(look: NotchMascotSupport.look(), mood: mood, size: 22, cue: cue, cueID: cueID)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            // Its eyes go along what is typed, and come back once typing stops.
            .onChange(of: service.query) { _, query in
                cue = .look(NotchMascotSupport.readingGaze(for: query))
                cueID += 1
            }
            // After the look, so results arriving with a keystroke win.
            .onChange(of: mood) { old, new in
                guard NotchMascotSupport.celebrates(from: old, to: new, query: service.query,
                                                    hasResults: !service.rows.isEmpty) else { return }
                cue = .celebrate
                cueID += 1
            }
    }
}

/// Lets a found file be dragged out of the bar as a copy. The drag is an
/// AppKit session carrying only the file's URL, like a Shelf tile's: SwiftUI's
/// `onDrag` copies the whole file into its own drag cache even when handed a
/// URL, while this way Finder copies the original under its own name and
/// other apps still take the file as an attachment. A plain click still
/// reaches the row's button, since the drag only starts once the pointer moves.
private struct FileRowDragModifier: ViewModifier {
    let path: String?
    @State private var source = FileDragSource()

    @ViewBuilder
    func body(content: Content) -> some View {
        if let path {
            content
                .background(FileDragAnchor(source: source))
                .simultaneousGesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { _ in source.begin(path: path) }
                )
        } else {
            content
        }
    }
}

private final class FileDragSource: NSObject, NSDraggingSource {
    weak var view: NSView?
    private var isDragging = false

    func begin(path: String) {
        // The gesture keeps reporting while the pointer moves; only the first
        // report starts a session, and only from a real drag event.
        guard !isDragging, let view, let event = NSApp.currentEvent,
              event.type == .leftMouseDragged else { return }
        isDragging = true
        let item = NSDraggingItem(pasteboardWriter: URL(fileURLWithPath: path) as NSURL)
        let point = view.convert(event.locationInWindow, from: nil)
        item.setDraggingFrame(NSRect(x: point.x - 16, y: point.y - 16, width: 32, height: 32),
                              contents: NSWorkspace.shared.icon(forFile: path))
        view.beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint,
                         operation: NSDragOperation) {
        isDragging = false
    }
}

/// The row's own AppKit view, which the drag session starts from. It never
/// takes the mouse, so clicks and hovers still land on the SwiftUI row.
private struct FileDragAnchor: NSViewRepresentable {
    let source: FileDragSource

    func makeNSView(context: Context) -> NSView {
        let view = PassthroughView()
        source.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        source.view = view
    }

    private final class PassthroughView: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
