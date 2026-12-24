// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

/// What the Settings window shows, and everything a click or a key does to it.
/// Views only draw. Main thread only.
final class SettingsModel: ObservableObject {
    private(set) static weak var current: SettingsModel?
    static var shared: SettingsModel {
        if let current { return current }
        let model = SettingsModel()
        current = model
        return model
    }

    enum Place: Equatable, Codable {
        /// The question, and the few tools used most.
        case home
        /// One place: its tools that are on, then what can be added.
        case place(ToolPlace.ID)
        case app
        /// A tool's own page, or with `setting` a page inside the tool.
        case page(tool: String, setting: String?)
    }

    let sidebar = SettingsSidebar()

    /// One thing the arrow keys stop at.
    enum Item: Equatable {
        case place(ToolPlace.ID)
        case tool(String)
        case setting(tool: String, id: String)
        /// Shows the rest of a place: its tools that are off.
        case more

        /// Also the scroll position's name.
        var id: String {
            switch self {
            case .place(let id): return "place/" + id.rawValue
            case .more: return "more"
            case .tool(let id): return "tool/" + id
            case .setting(_, let id): return id
            }
        }
    }

    // Read AppKit once per push. Geometry preferences can reset to zero
    // while SwiftUI dismantles the outgoing scroll view.
    private var scrollOffsets: [Int: CGFloat] = [:]

    private func rememberScroll() {
        scrollOffsets[stack.count] = window?.settingsScroller?.contentView.bounds.minY
    }

    private func restoreScroll() {
        guard let offset = scrollOffsets.removeValue(forKey: stack.count) else { return }
        scroll(to: offset)
    }

    private func scroll(to offset: CGFloat) {
        guard offset > 0 else { return }
        let destination = place, tab = tabs.frontID, searched = query
        DispatchQueue.main.async { [weak self] in
            guard let self, self.place == destination, self.tabs.frontID == tab, self.query == searched,
                  let window = self.window else { return }
            window.contentView?.layoutSubtreeIfNeeded()
            guard let scroll = window.settingsScroller else { return }
            let clip = scroll.contentView
            var bounds = clip.bounds
            bounds.origin.y = offset
            clip.scroll(to: clip.constrainBoundsRect(bounds).origin)
            scroll.reflectScrolledClipView(clip)
        }
    }

    /// How the views made right now come in. Nil after a key, a link from
    /// elsewhere or a change of tabs: those show their page at once.
    private(set) var arrival: SettingsArrival?
    private var arrivalSerial = 0

    private func arrive(_ arrival: SettingsArrival) {
        arrivalSerial += 1
        guard DS.Motion.isClick else {
            self.arrival = nil
            return
        }
        self.arrival = arrival
        let serial = arrivalSerial
        // Whatever is made later was not put there by this click.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            if self?.arrivalSerial == serial { self?.arrival = nil }
        }
    }

    @Published private(set) var stack: [Place] = [.home] {
        didSet {
            arrive(stack.count < oldValue.count ? .back : .forward)
            settle()
        }
    }
    @Published var query = "" {
        didSet {
            guard query != oldValue, !isSwapping else { return }
            arrival = nil
            let wasSearching = !oldValue.trimmingCharacters(in: .whitespaces).isEmpty
            if !wasSearching && isSearching { rememberScroll() }
            if wasSearching && !isSearching { restoreScroll() }
            selection = nil
            found = places(named: query) + search(query)
        }
    }
    @Published private(set) var found: [Item] = []
    /// Set by the arrow keys and drawn as a ring.
    @Published private(set) var selection: Item?
    /// The control a link landed on, for a moment.
    @Published private(set) var highlight: String?
    /// The tabs of the window. The front one lives in the values above; the
    /// others are only what `stash` wrote down.
    @Published private(set) var tabs = Tabs()
    /// Bumped when anything a row shows may have changed.
    @Published private(set) var tick = 0
    /// Bumped to put the caret in the question.
    @Published private(set) var focusRequest = 0
    /// Where the list should bring its rows into view, once per id.
    @Published private(set) var scrollTarget: ScrollTarget?

    struct ScrollTarget: Equatable {
        let id: String
        let centered: Bool
        let animated: Bool
        let serial: Int
    }

    var searchIsFocused = false
    /// Home's tools, fixed while the window is open so nothing moves away
    /// from the pointer.
    private var homeIDs: [String] = []
    /// What counted as on when this screen appeared, so a tool switched on or
    /// off keeps its place until the next one.
    private var settled: Set<String> = []
    /// Screens that show the rest as well.
    @Published private var opened: Set<String> = []
    private var isVisible = false
    private var hasOpened = false
    private var isSwapping = false
    private var asksFromInside = false
    /// What a middle click would open or close, told by whatever is under the
    /// pointer.
    var hoveredPlace: Place?
    var hoveredTab: Int?
    /// Tabs slide for the pointer only.
    private(set) var tabsMove = false
    /// The last change took one away and left others to close the gap.
    private(set) var tabsClose = false
    private var strip: SettingsTabBar?
    private var tickPending = false
    /// The change the next tick shows was made by a click.
    private var tickMoves = false
    private var scrollSerial = 0
    private var highlightSerial = 0
    private var defaultsObserver: NSObjectProtocol?
    private var activationObserver: NSObjectProtocol?
    private var minute: Timer?
    private var watching: Set<AnyCancellable> = []
    private let permissionDemand = UUID()
    private weak var window: SettingsWindow?

    private init() {
        SettingsRouter.shared.objectWillChange.sink { [weak self] _ in
            if let window = self?.window { self?.asksFromInside = NSApp.currentEvent?.window === window }
            DispatchQueue.main.async { self?.answerRouter() }
        }.store(in: &watching)
        SettingsWindowVisibility.shared.$isVisible.sink { [weak self] visible in
            self?.setVisible(visible)
        }.store(in: &watching)
        L10n.shared.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.languageChanged() }
        }.store(in: &watching)
        NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification).sink { [weak self] _ in
            if self?.window != nil { self?.saveTabs() }
        }.store(in: &watching)
    }

    // MARK: - Window

    func attach(to window: SettingsWindow) {
        self.window = window
        window.onClosed = { [weak self] in
            guard let self else { return }
            self.saveTabs()
            self.strip = nil
            self.window = nil
            self.setVisible(false)
            self.watching.removeAll()
            if Self.current === self {
                Self.current = nil
                Catalog.releaseCachedCatalog()
            }
        }
        window.handleKey = { [weak self] in self?.handle($0) ?? false }
        window.goesBack = { [weak self] in self?.canGoBack ?? false }
        window.back = { [weak self] in self?.back() }
        window.handleCommand = { [weak self] in self?.command($0) ?? false }
        window.middleClick = { [weak self] in self?.middleClick() ?? false }
        strip = SettingsTabBar(model: self, window: window)
    }

    /// Before the window comes forward. A fresh opening starts at Home, or
    /// with the tabs it was closed with; one that was only behind other
    /// windows stays where it was.
    func willOpen(wasVisible: Bool) {
        if !wasVisible {
            let offered = offeredTools
            let on = Set(offered.filter(\.isOn).map(\.id))
            let used = ToolUsage.order(offered.map { (id: $0.id, features: $0.features) })
            homeIDs = Array((used.filter(on.contains) + used.filter { !on.contains($0) }).prefix(HomeTiles.most))
            if hasOpened { openHome() } else { restoreTabs() }
            hasOpened = true
            arrive(.reveal)
        }
        answerRouter()
    }

    private func setVisible(_ visible: Bool) {
        guard visible != isVisible else { return }
        isVisible = visible
        if visible {
            if homeIDs.isEmpty { willOpen(wasVisible: false) }
            defaultsObserver = DefaultsChangeObserver.observe { [weak self] in self?.touch() }
            activationObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                Permissions.shared.refresh()
                self?.touch()
            }
            Permissions.shared.refresh()
            // Readouts such as time left move on their own.
            let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.touch() }
            timer.tolerance = 10
            RunLoop.main.add(timer, forMode: .common)
            minute = timer
            Permissions.shared.objectWillChange.sink { [weak self] _ in self?.touch() }.store(in: &live)
            FeatureRuntime.shared.objectWillChange.sink { [weak self] _ in self?.touch() }.store(in: &live)
            SecureInputMonitor.shared.objectWillChange.sink { [weak self] _ in self?.touch() }.store(in: &live)
            touch()
        } else {
            if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
            defaultsObserver = nil
            if let activationObserver { NotificationCenter.default.removeObserver(activationObserver) }
            activationObserver = nil
            minute?.invalidate()
            minute = nil
            live = []
            Permissions.shared.setActivePermissionSurface(permissionDemand, visible: false)
            asksForPermissions = false
        }
    }

    private var live: Set<AnyCancellable> = []

    /// Many keys can change at once; the rows look again once, after them.
    /// What a click changed slides into place; everything else is just there.
    func touch(moves: Bool = false) {
        if moves { tickMoves = true }
        guard !tickPending else { return }
        tickPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.tickPending = false
            if self.isSearching {
                self.found = self.places(named: self.query) + self.search(self.query)
                if let selection = self.selection, !self.found.contains(selection) { self.selection = nil }
            }
            let moves = self.tickMoves
            self.tickMoves = false
            if moves, let motion = self.motion {
                withAnimation(motion) { self.tick &+= 1 }
            } else {
                self.tick &+= 1
            }
            self.watchPermissions()
        }
    }

    /// Permissions are polled only when a row actually in view waits for one
    /// (Home and a place say so on top; an open page is on screen).
    private var asksForPermissions = false

    private func watchPermissions() {
        let asks: Bool
        if !isVisible {
            asks = false
        } else if case .page(let id, _) = place, let tool = catalog.tool(id) {
            asks = need(of: tool) != nil
        } else if !isSearching {
            asks = !waitingPermissions.isEmpty
        } else {
            asks = false
        }
        guard asks != asksForPermissions else { return }
        asksForPermissions = asks
        Permissions.shared.setActivePermissionSurface(permissionDemand, visible: asks)
    }

    private func languageChanged() {
        found = places(named: query) + search(query)
        tick &+= 1
    }

    // MARK: - What is listed

    var catalog: Catalog { .shared }
    private var tools: [Tool] { catalog.tools }
    var place: Place { stack.last ?? .home }
    var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }
    var canGoBack: Bool { isSearching || stack.count > 1 }

    var offeredTools: [Tool] { tools.filter { $0.group != .app && $0.isOffered } }

    func tools(in place: ToolPlace) -> [Tool] {
        place.tools.compactMap(catalog.tool).filter(\.isOffered)
    }

    private func settle() {
        let recent = recentlyOff
        settled = Set(offeredTools.filter { $0.isOn || recent[$0.id] != nil }.map(\.id))
    }

    var showsMore: Bool { opened.contains("\(place)") }
    /// A click on Add, or the same by key.
    func showMore() {
        arrive(.reveal)
        guard DS.Motion.isClick, let motion else {
            openMore()
            return
        }
        withAnimation(motion) { openMore() }
    }

    /// Together with a change of page: never in `withAnimation`, which would
    /// draw the new page first and leave it without this.
    private func openMore() { opened.insert("\(place)") }

    private var motion: Animation? {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : DS.Motion.change
    }

    /// Tools first that are on, then, under Add, the others.
    func split(_ place: ToolPlace) -> (on: [Tool], off: [Tool]) {
        let all = tools(in: place), more = opened.contains("\(Place.place(place.id))")
        let on = all.filter { settled.contains($0.id) || !more && $0.isOn }
        return (on, all.filter { tool in !on.contains { $0.id == tool.id } })
    }

    /// The tools used most. Where everything is, the sidebar says.
    var homeTools: [Tool] { homeIDs.compactMap(catalog.tool).filter(\.isOffered) }

    /// Editors that fill a page however few settings they are.
    private static let fullPages: Set = ["radialMenu"]

    /// A tool with three settings or fewer has no page: they stand under its
    /// row in its place, while it is on.
    func isInline(_ tool: Tool) -> Bool {
        tool.group != .app && tool.settings.count <= 3 && !Self.fullPages.contains(tool.id)
    }

    func inlineSettings(of tool: Tool) -> [Setting] {
        guard isInline(tool), tool.unavailableNote?() == nil, tool.main?.isOn ?? true else { return [] }
        return tool.settings.filter(tool.shows)
    }

    /// The sidebar's places, in an order that never changes.
    private static let sidebarOrder: [ToolPlace.ID] = [.launch, .windows, .island, .apps, .write, .capture, .mac,
                                                       .sleep, .sound, .input]

    /// Home, the places that offer a tool, and App settings, always last.
    var sidebarItems: [SidebarLine] {
        let c = catalog.context
        var items = [SidebarLine(place: .home, page: .home,
                                         title: SettingsNavigationStrings.localized(c.language).home)]
        for id in Self.sidebarOrder where !tools(in: .with(id)).isEmpty {
            items.append(SidebarLine(place: .place(id), page: page(of: .place(id)) ?? .place(id),
                                             title: ToolPlace.with(id).title(c)))
        }
        items.append(SidebarLine(place: .app, page: .app, title: c.t.appSettings))
        return items
    }

    /// The line the front page belongs to. Results belong to none.
    var sidebarPlace: Place? {
        guard !isSearching else { return nil }
        guard case .page(let id, _) = place else { return place }
        guard let tool = catalog.tool(id) else { return nil }
        return tool.group == .app ? .app : ToolPlace.of(tool).map { .place($0.id) }
    }

    /// What Home or a place asks for once, on top of its tiles or rows.
    var waitingPermissions: [AppPermission] {
        let shown: [Tool]
        switch place {
        case .home: shown = offeredTools
        case .place(let id): shown = tools(in: .with(id))
        default: return []
        }
        let missing = shown.compactMap { need(of: $0)?.permission }
        return AppPermission.allCases.filter(missing.contains)
    }

    /// The tools of the list on screen; empty elsewhere.
    private var shownTools: [Tool] {
        switch place {
        case .place(let id):
            let split = split(.with(id))
            return split.on + (showsMore || split.on.isEmpty ? split.off : [])
        case .app: return tools.filter { $0.group == .app }
        case .home, .page: return []
        }
    }

    func core(of tool: Tool) -> [Setting] { tool.settings.filter { $0.tier == .core && tool.shows($0) } }

    /// The settings of a pushed page.
    func pageSettings(tool: Tool, setting: String?) -> [Setting] {
        guard let setting else { return tool.settings.filter(tool.shows) }
        guard let control = catalog.settings.first(where: { $0.setting.id == setting })?.setting.control
        else { return [] }
        switch control {
        case .page(let inner), .togglePage(_, _, _, let inner):
            return inner.filter(tool.shows)
        default:
            return []
        }
    }

    /// Whether every ancestor of a pushed page is enabled.
    func pageAllows(tool: Tool, setting: String?) -> Bool {
        guard let setting,
              let found = catalog.settings.first(where: { $0.setting.id == setting && $0.tool.id == tool.id })
        else { return true }
        return tool.allows(found)
    }

    private var showsEditor: Bool {
        guard case .page(_, let id?) = place,
              case .editorView? = catalog.settings.first(where: { $0.setting.id == id })?.setting.control
        else { return false }
        return true
    }

    private var items: [Item] {
        if isSearching { return found }
        if case .page(let id, let setting) = place {
            guard let tool = catalog.tool(id) else { return [] }
            return (setting == nil && tool.main != nil ? [.tool(id)] : [])
                + pageSettings(tool: tool, setting: setting).map { .setting(tool: id, id: $0.id) }
        }
        if place == .home { return homeTools.map { .tool($0.id) } }
        let hasMore: Bool
        if case .place(let id) = place {
            let split = split(.with(id))
            hasMore = !showsMore && !split.on.isEmpty && !split.off.isEmpty
        } else {
            hasMore = false
        }
        return shownTools.flatMap { tool in
            [.tool(tool.id)] + inlineSettings(of: tool).map { .setting(tool: tool.id, id: $0.id) }
        } + (hasMore ? [.more] : [])
    }

    // MARK: - What a tool needs

    /// Which of the two permissions a tool cannot work without is missing for
    /// a feature that is on right now.
    func need(of tool: Tool, isOn: Bool? = nil) -> ToolNeed? {
        guard isOn ?? tool.isOn else { return nil }
        for permission in [AppPermission.accessibility, .screenRecording] where permission.access == .missing {
            guard tool.features.contains(where: { $0.permissions.contains(permission) }),
                  users(of: permission).contains(where: tool.features.contains) else { continue }
            let t = catalog.context.t
            return ToolNeed(permission: permission, text: String(format: t.waitingFormat, permission.name(catalog.context.hub)),
                            button: t.allow, action: permission.ask)
        }
        return tool.need()
    }

    /// Asked once per tick, not once per row.
    private func users(of permission: AppPermission) -> [AppFeature] {
        if knownUsers.tick == tick, let known = knownUsers.features[permission] { return known }
        if knownUsers.tick != tick { knownUsers = (tick, [:]) }
        let features = AppFeature.activeFeatures(using: permission)
        knownUsers.features[permission] = features
        return features
    }

    private var knownUsers: (tick: Int, features: [AppPermission: [AppFeature]]) = (-1, [:])

    // MARK: - Switching and changing

    /// Tools switched off in Settings during the last day, which stay on Home.
    var recentlyOff: [String: Date] {
        let saved = UserDefaults.standard.dictionary(forKey: DefaultsKey.settingsSwitchedOff) as? [String: Date] ?? [:]
        return saved.filter { $0.value.timeIntervalSinceNow > -86_400 }
    }

    func turn(_ tool: Tool, on: Bool) {
        guard tool.unavailableNote?() == nil, let main = tool.main else { return }
        main.turn(on: on)
        var recent = recentlyOff
        recent[tool.id] = on ? nil : Date()
        UserDefaults.standard.set(recent, forKey: DefaultsKey.settingsSwitchedOff)
        ToolUsage.record(tool.id)
        touch(moves: DS.Motion.isClick)
    }

    /// The one way any control writes: the value, then the call its service
    /// waits for.
    func change(_ setting: Setting, of tool: Tool, _ write: () -> Void) {
        write()
        setting.changed()
        ToolUsage.record(tool.id)
        touch(moves: DS.Motion.isClick)
    }

    func openWindow(of tool: Tool) {
        guard case .window(let page) = tool.opens else { return }
        ToolUsage.record(tool.id)
        ToolWindows.show(page: page)
    }

    // MARK: - Moving around

    func goHome() {
        query = ""
        scrollOffsets.removeAll()
        opened = []
        stack = [.home]
        selection = nil
        highlight = nil
        focusRequest += 1
    }

    /// "Open Settings", with nothing named. Several tabs stay as they are.
    func openHome() {
        if tabs.all.count == 1 { goHome() } else { focusRequest += 1 }
    }

    /// Opens a place from the one on screen. Every row and link comes through
    /// here or `show`, so a Command-click opens a tab behind this one instead.
    func push(_ place: Place, newTab: Bool? = nil) {
        if newTab ?? isCommandClick {
            openTab(place)
            return
        }
        query = ""
        selection = nil
        guard self.place != place else { return }
        rememberScroll()
        stack.append(place)
        if case .page(let tool, let setting) = place {
            if setting == nil, let owner = catalog.tool(tool) { refreshNotices(for: owner) }
            ToolUsage.record(tool)
        }
    }

    /// A click in the sidebar: the page replaces whatever this tab was showing,
    /// also when that lies deeper in the same place.
    func pick(_ page: Place) {
        if isCommandClick {
            openTab(page)
            return
        }
        sidebar.uncover()
        let next: [Place] = page == .home ? [.home] : [.home, page]
        guard stack != next || isSearching else { return }
        if page == .home {
            goHome()
        } else {
            query = ""
            scrollOffsets.removeAll()
            opened = []
            selection = nil
            highlight = nil
            stack = next
            if case .page(let id, _) = page, let tool = catalog.tool(id) {
                refreshNotices(for: tool)
                ToolUsage.record(id)
            }
        }
        arrive(.pick)
    }

    func back() {
        if isSearching {
            query = ""
        } else if stack.count > 1 {
            highlight = nil
            stack.removeLast()
            selection = nil
            restoreScroll()
        }
        focusRequest += 1
    }

    /// A click or Return on a place. One tool alone opens straight away.
    func activate(_ place: ToolPlace) {
        if let tool = onlyTool(in: place) { activate(tool) } else { push(.place(place.id)) }
    }

    /// The one tool of a place, unless it lives on the place's own page.
    private func onlyTool(in place: ToolPlace) -> Tool? {
        let tools = tools(in: place)
        return tools.count == 1 && !isInline(tools[0]) ? tools[0] : nil
    }

    /// A click or Return on a tool's row.
    func activate(_ tool: Tool) {
        if !opensPage(tool), case .window = tool.opens {
            openWindow(of: tool)
        } else if isSearching || !opensPage(tool) {
            show(tool, setting: nil, newTab: isCommandClick)
        } else {
            push(.page(tool: tool.id, setting: nil))
        }
    }

    private var isCommandClick: Bool {
        guard let event = NSApp.currentEvent, event.type == .leftMouseUp else { return false }
        return event.modifierFlags.contains(.command)
    }

    /// Notices that read external state refresh only when their tool opens,
    /// never on window launch, and stay hidden unless something needs attention.
    private func refreshNotices(for tool: Tool) {
        switch tool.id {
        case "mouseButtons" where AppFeature.middleClick.isOn:
            MiddleClickService.shared.refreshDragGestureConflict()
        case "screenRecorder" where AppFeature.screenRecorder.isAvailable:
            ScreenRecorderService.shared.refreshRecoverableAudio()
        case "finder" where AppFeature.finderNewFile.isOn:
            FinderNewFileExtensionState.refresh { [weak self] in self?.touch() }
        default:
            break
        }
    }

    private func scroll(to id: String, centered: Bool = false, animated: Bool) {
        scrollSerial += 1
        scrollTarget = ScrollTarget(id: id, centered: centered, animated: animated, serial: scrollSerial)
    }

    /// Brings a tool on screen from anywhere, with one of its controls in view.
    /// Never bypasses a disabled or hidden parent page: lands on the first
    /// blocked ancestor so the user can enable it first.
    func show(_ tool: Tool, setting: Catalog.Found?, newTab: Bool = false) {
        let (path, target) = way(to: tool, setting: setting)
        let landing = target.map { Item.setting(tool: tool.id, id: $0.id) } ?? (isInline(tool) ? .tool(tool.id) : nil)
        if newTab {
            openTab(path, selection: landing)
            ToolUsage.record(tool.id)
            return
        }
        query = ""
        selection = nil
        scrollOffsets.removeAll()
        stack = path
        refreshNotices(for: tool)
        ToolUsage.record(tool.id)
        selection = landing
        showSelection()
        guard let target else {
            focusRequest += 1
            return
        }
        highlightSerial += 1
        let serial = highlightSerial
        highlight = target.id
        // After the page it is in has been laid out.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard self?.highlightSerial == serial, self?.highlight == target.id else { return }
            self?.scroll(to: target.id, centered: true, animated: false)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard let self, self.highlightSerial == serial else { return }
            withAnimation(DS.Motion.change) { self.highlight = nil }
        }
    }

    /// A tool that is off may stand behind Add.
    private func showSelection() {
        if let selection, case .place = place, !items.contains(selection) { openMore() }
    }

    /// The places from Home to a tool, or to the page one of its controls is
    /// on, and the control to land on there.
    private func way(to tool: Tool, setting: Catalog.Found?) -> (stack: [Place], target: Setting?) {
        var landedSetting = setting?.setting
        var landedOuter = setting?.path.last
        if let setting, let blockedIndex = setting.path.firstIndex(where: { !tool.shows($0) || !tool.allows($0) }) {
            landedSetting = setting.path[blockedIndex]
            landedOuter = blockedIndex > 0 ? setting.path[blockedIndex - 1] : nil
        }
        var stack = path(to: tool) + (isInline(tool) ? [] : [.page(tool: tool.id, setting: nil)])
        for ancestor in setting?.path ?? [] {
            guard landedOuter != nil else { break }
            stack.append(.page(tool: tool.id, setting: ancestor.id))
            if ancestor.id == landedOuter?.id { break }
        }
        // Under a row there are settings only while the tool is on.
        let isThere = { (setting: Setting) in
            stack.count > 2 || !self.isInline(tool) || self.inlineSettings(of: tool).contains { $0.id == setting.id }
        }
        return (stack, landedSetting.flatMap { tool.shows($0) && isThere($0) ? $0 : nil })
    }

    /// The way back from a tool: Home, then its place unless it is alone there.
    private func path(to tool: Tool) -> [Place] {
        if tool.group == .app { return [.home, .app] }
        guard let place = ToolPlace.of(tool), onlyTool(in: place) == nil else { return [.home] }
        return [.home, .place(place.id)]
    }

    /// Follows a link made with `SettingsRouter`, from anywhere in the app.
    private func answerRouter() {
        let router = SettingsRouter.shared
        guard isVisible || window != nil else { return }
        let isRequest = router.pendingDestinationRequest != nil
        let feature = router.pendingFeatureTarget?.feature ?? (router.notchCompanion ? .notchMascot : nil)
            ?? router.sidebarFeature
        guard let destination = router.takeAsk() else { return }
        if let request = router.pendingDestinationRequest { router.consumeDestinationRequest(id: request.id) }
        if let target = router.pendingFeatureTarget { router.consumeFeatureTarget(id: target.id) }
        if router.notchCompanion { router.notchCompanion = false }
        // "Open Settings", with nothing named, sets this page without a request.
        if destination.page == .general, destination.sectionAnchor == nil, !isRequest {
            openHome()
            return
        }
        // A link on a page of this window stays in its tab.
        let isInside = asksFromInside && window?.isKeyWindow == true
        asksFromInside = false
        if let target = catalog.target(of: destination, feature: feature) {
            let id = target.tool.id
            func isTool(_ place: Place) -> Bool {
                if case .page(id, _) = place { return true }
                return false
            }
            let itsPlace = ToolPlace.of(target.tool).map { Place.place($0.id) }
            if !isInside { changeTabs { $0.goToTab(showing: [isTool, { $0 == itsPlace }]) } }
            if target.setting != nil || !isTool(place) { show(target.tool, setting: target.setting) }
        } else if destination.page == .features {
            if !isInside { changeTabs { $0.goToTab(showing: [{ $0 == .home }]) } }
            goHome()
            sidebar.reveal()
        } else if FeatureVisibilitySupport.features(for: destination.page).isEmpty {
            if !isInside { changeTabs { $0.goToTab(showing: [{ $0 == .app }]) } }
            if place != .app { stack = [.home, .app] }
        }
    }

    // MARK: - Tabs

    struct PlaceLabel: Equatable {
        enum Icon: Equatable {
            case symbol(String)
            case place(ToolPlace.ID)
        }

        let title: String
        let icon: Icon
        let tint: Color

        init(_ title: String, _ icon: Icon, _ tint: Color) {
            self.title = title
            self.icon = icon
            self.tint = tint
        }
    }

    /// What a tab, or the title of its page, says a place is.
    func label(of place: Place) -> PlaceLabel {
        let t = catalog.context.t
        switch place {
        case .home: return PlaceLabel(t.newTab, .symbol("magnifyingglass"), DS.Settings.ink2)
        case .place(let id):
            let place = ToolPlace.with(id)
            return PlaceLabel(place.title(catalog.context), .place(id), place.tint)
        case .app: return PlaceLabel(t.appSettings, .symbol("gearshape"), DS.Settings.tint(for: .app))
        case .page(let id, let setting):
            guard let tool = catalog.tool(id) else { return PlaceLabel("", .symbol("questionmark"), DS.Settings.ink2) }
            let title = setting.flatMap { id in catalog.settings.first { $0.setting.id == id }?.setting.title }
            return PlaceLabel(title ?? tool.title, .symbol(tool.icon), DS.Settings.tint(for: tool.group))
        }
    }

    /// A tab that is searching goes by what it searches for.
    func label(of tab: Tab) -> PlaceLabel {
        let isFront = tab.id == tabs.frontID
        let searched = (isFront ? query : tab.query).trimmingCharacters(in: .whitespaces)
        let label = label(of: isFront ? place : tab.place)
        return searched.isEmpty ? label : PlaceLabel(searched, .symbol("magnifyingglass"), DS.Settings.ink2)
    }

    func newTab() { changeTabs { $0.open([.home], inFront: true) } }
    func selectTab(_ id: Int) { changeTabs { $0.select(id) } }
    func moveTab(_ id: Int, to index: Int) { changeTabs { $0.move(id, to: index) } }
    func closeTab(_ id: Int) { changeTabs { $0.close(id) } }

    /// Opens a place in a tab behind this one.
    func openTab(_ place: Place) {
        if case .page(let id, let setting) = place {
            guard let tool = catalog.tool(id) else { return }
            show(tool, setting: catalog.settings.first { $0.setting.id == setting && $0.tool.id == id }, newTab: true)
        } else {
            openTab(place == .home ? [.home] : [.home, place])
        }
    }

    private func openTab(_ stack: [Place], selection: Item? = nil) {
        changeTabs { $0.open(stack, selection: selection, inFront: false) }
    }

    /// The page a row leads to, for a new tab. Nil for a control that is used
    /// where it stands and for a tool that is only a window.
    func page(of item: Item) -> Place? {
        switch item {
        case .more: return nil
        case .place(let id):
            return onlyTool(in: .with(id)).map { .page(tool: $0.id, setting: nil) } ?? .place(id)
        case .tool(let id):
            guard let tool = catalog.tool(id) else { return nil }
            // From Home, a tool without a page of its own leads to its place.
            guard opensPage(tool) else { return isOnHome ? ToolPlace.of(tool).map { .place($0.id) } : nil }
            let page = Place.page(tool: id, setting: nil)
            return isSearching || place != page ? page : nil
        case .setting(let tool, let id):
            guard let (owner, found) = control(at: item) else { return nil }
            let page = Place.page(tool: tool, setting: id)
            if isSearching { return page }
            guard owner.allows(found) else { return nil }
            switch found.setting.control {
            case .page, .editorView: return page
            case .togglePage(_, _, let canOpen, _): return canOpen() ? page : nil
            default: return nil
            }
        }
    }

    func opensPage(_ tool: Tool) -> Bool { !isInline(tool) }

    /// Whether a click on a tool's row leads anywhere.
    func opens(_ tool: Tool) -> Bool {
        if case .window = tool.opens { return true }
        return opensPage(tool) || isSearching
    }

    private func changeTabs(_ change: (inout Tabs) -> Void) {
        stash()
        var next = tabs
        change(&next)
        guard next != tabs else { return }
        let switches = next.frontID != tabs.frontID
        switch NSApp.currentEvent?.type {
        case .leftMouseDown, .leftMouseDragged, .leftMouseUp, .otherMouseDown: tabsMove = true
        default: tabsMove = false
        }
        tabsClose = next.all.count < tabs.all.count && next.all.count > 1
        tabs = next
        if tabsClose, tabsMove {
            // The strip keeps its width until they have, or it would cut them.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.strip?.fit() }
        } else {
            strip?.fit()
        }
        if switches { unstash() }
    }

    private func stash() {
        var tab = tabs.front
        tab.stack = stack
        tab.query = query
        tab.selection = selection
        tab.offsets = scrollOffsets
        tab.opened = opened
        tab.offset = window?.settingsScroller?.contentView.bounds.minY ?? 0
        if tab != tabs.front { tabs.front = tab }
    }

    private func unstash() {
        let tab = tabs.front
        isSwapping = true
        query = tab.query
        isSwapping = false
        found = places(named: query) + search(query)
        opened = tab.opened
        stack = tab.stack
        arrival = nil
        selection = tab.selection
        showSelection()
        scrollOffsets = tab.offsets
        highlight = nil
        highlightSerial += 1
        hoveredPlace = nil
        if case .page(let id, nil) = place, let tool = catalog.tool(id) { refreshNotices(for: tool) }
        focusRequest += 1
        watchPermissions()
        if tab.offset > 0 {
            scroll(to: tab.offset)
        } else if let selection {
            DispatchQueue.main.async { [weak self] in
                if self?.selection == selection { self?.scroll(to: selection.id, animated: false) }
            }
        }
    }

    private func restoreTabs() {
        let saved = UserDefaults.standard.data(forKey: DefaultsKey.settingsTabs)
        guard let saved, let restored = Tabs(saved: saved, exists: { [catalog] place in
            guard case .page(let id, let setting) = place else { return true }
            guard let tool = catalog.tool(id), setting != nil || self.opensPage(tool) else { return false }
            return tool.isOffered
                && (setting == nil || catalog.settings.contains { $0.setting.id == setting && $0.tool.id == id })
        }) else {
            goHome()
            return
        }
        tabs = restored
        strip?.fit()
        unstash()
    }

    private func saveTabs() {
        stash()
        if let saved = tabs.saved {
            UserDefaults.standard.set(saved, forKey: DefaultsKey.settingsTabs)
        } else {
            UserDefaults.standard.removeObject(forKey: DefaultsKey.settingsTabs)
        }
    }

    private func middleClick() -> Bool {
        if let hoveredTab {
            if tabs.all.count > 1 { closeTab(hoveredTab) }
        } else if let hoveredPlace {
            openTab(hoveredPlace)
        } else {
            return false
        }
        return true
    }

    // MARK: - Search

    private func places(named query: String) -> [Item] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return [] }
        // One with a single tool is that tool, which is found anyway.
        return ToolPlace.all.filter {
            tools(in: $0).count > 1 && SettingsSearchSupport.matches(query: query, title: $0.title(catalog.context))
        }.map { .place($0.id) }
    }

    /// Tools by name first, the best one with its main controls, then settings
    /// by name, then whatever only a keyword found.
    private func search(_ query: String) -> [Item] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return [] }
        var result: [Item] = []
        func add(_ item: Item) { if !result.contains(item) { result.append(item) } }
        func names(_ title: String) -> Bool { SettingsSearchSupport.matches(query: query, title: title) }

        let offered = tools.filter(\.isOffered)
        let named = offered.filter { names($0.title) }
            .sorted { $0.title.count < $1.title.count }
        let offeredIDs = Set(offered.map(\.id))
        let settings = catalog.settings
        for (index, tool) in named.enumerated() {
            add(.tool(tool.id))
            if result.count == 40 { return result }
            guard index == 0 else { continue }
            for setting in core(of: tool).filter({ $0.control.isLiveInResults }).prefix(3) {
                add(.setting(tool: tool.id, id: setting.id))
            }
        }
        for found in settings where offeredIDs.contains(found.tool.id) && names(found.setting.title) && found.tool.shows(found) {
            add(.setting(tool: found.tool.id, id: found.setting.id))
            if result.count == 40 { return result }
        }
        for tool in offered where SettingsSearchSupport.matches(query: query, title: tool.line, keywords:
            tool.keywords + tool.features.map { catalog.context.title($0) }) {
            add(.tool(tool.id))
            if result.count == 40 { return result }
        }
        for found in settings where offeredIDs.contains(found.tool.id) && SettingsSearchSupport.matches(query: query, title: "", keywords:
            found.setting.keywords + found.setting.optionTitles) && found.tool.shows(found) {
            add(.setting(tool: found.tool.id, id: found.setting.id))
            if result.count == 40 { return result }
        }
        return Array(result.prefix(40))
    }

    // MARK: - Keys

    /// The keys of a browser. Asked before the menus, which would close the
    /// window on Command-W.
    private func command(_ event: NSEvent) -> Bool {
        guard let window, window.isKeyWindow, window.attachedSheet == nil, NSApp.modalWindow == nil,
              (window.firstResponder as? RecorderButton)?.isRecording != true else { return false }
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let key = Int(event.keyCode)
        if key == kVK_Tab, flags.subtracting(.shift) == .control {
            changeTabs { $0.step(flags.contains(.shift) ? -1 : 1) }
            return true
        }
        // As the menus read a key on a keyboard without Latin letters.
        let letter = event.characters(byApplyingModifiers: .command)?.lowercased()
        if flags == [.control, .command], letter == "s" {
            if !event.isARepeat { sidebar.toggle() }
            return true
        }
        guard flags.subtracting(.shift) == .command else { return false }
        if flags.contains(.shift) {
            switch (letter, key) {
            case ("t", _): changeTabs { $0.reopen() }
            case ("[", _), (_, kVK_ANSI_LeftBracket): changeTabs { $0.step(-1) }
            case ("]", _), (_, kVK_ANSI_RightBracket): changeTabs { $0.step(1) }
            default: return false
            }
            return true
        }
        switch (letter, key) {
        case ("t", _):
            if !event.isARepeat { newTab() }
        case ("w", _):
            // A held key stops at one tab instead of taking the window too.
            if event.isARepeat { return true }
            guard tabs.all.count > 1 else { return false }
            closeTab(tabs.frontID)
        case (_, kVK_Return), (_, kVK_ANSI_KeypadEnter):
            guard searchIsFocused || !(window.firstResponder is NSTextView),
                  let item = selection ?? (isSearching ? found.first : nil), let page = page(of: item) else { return false }
            openTab(page)
        default:
            // By key, since some keyboards type their digits with Shift.
            guard let digit = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6,
                               kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9].firstIndex(of: key) else { return false }
            changeTabs { $0.select(number: digit + 1) }
        }
        return true
    }

    /// Arrows, Space, Return and Esc, and typing from anywhere. Whatever is
    /// being edited or recorded keeps its keys.
    private func handle(_ event: NSEvent) -> Bool {
        if command(event) { return true }
        guard let window, window.isKeyWindow, NSApp.modalWindow == nil else { return false }
        let responder = window.firstResponder
        if (responder as? RecorderButton)?.isRecording == true { return false }
        let editor = responder as? NSTextView
        if editor?.hasMarkedText() == true { return false }

        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "f" {
            if place != .home { query = ""; stack = [.home] }
            focusRequest += 1
            return true
        }
        guard flags.subtracting(.shift).isEmpty else { return false }
        if event.keyCode == 53, sidebar.uncover() { return true }
        // A text line, a table, or a page that is an editor: its keys are its own.
        if editor != nil, !searchIsFocused { return false }
        if responder is NSTableView { return false }
        if showsEditor, !isSearching {
            guard event.keyCode == 53 else { return false }
            back()
            return true
        }

        switch Int(event.keyCode) {
        case 125: return move(onTiles ? HomeTiles.columns : 1)
        case 126: return move(onTiles ? -HomeTiles.columns : -1)
        case 123: return onTiles ? move(-1) : nudge(-1)
        case 124: return onTiles ? move(1) : nudge(1)
        case 53:
            guard isSearching || stack.count > 1 || selection != nil else { return false }
            if !isSearching, stack.count == 1 {
                selection = nil
            } else {
                back()
            }
            return true
        case 49:
            guard let selection else { return typed(event, into: editor) }
            return flip(selection)
        case 36, 76:
            guard let item = selection ?? (isSearching ? found.first : nil) else { return false }
            return press(item)
        case 48:
            selection = nil
            return false
        default:
            return typed(event, into: editor)
        }
    }

    private func typed(_ event: NSEvent, into editor: NSTextView?) -> Bool {
        guard editor == nil, let characters = event.characters,
              let first = characters.unicodeScalars.first,
              !CharacterSet.controlCharacters.contains(first), !(0xF700...0xF8FF).contains(first.value),
              !(characters == " " && !isSearching) else { return false }
        query += characters
        focusRequest += 1
        return true
    }

    /// Home is a grid: up and down move by a row of tiles.
    private var onTiles: Bool { isOnHome && selection != nil }
    private var isOnHome: Bool { place == .home && !isSearching }

    private func move(_ step: Int) -> Bool {
        let items = items
        guard !items.isEmpty else { return false }
        let current = selection.flatMap(items.firstIndex(of:))
        // Results show the first one as chosen before any arrow is pressed.
        let start = current ?? (isSearching ? (step > 0 ? 0 : 1) : step > 0 ? -1 : items.count)
        let next = min(max(start + step, 0), items.count - 1)
        selection = items[next]
        scroll(to: items[next].id, animated: false)
        return true
    }

    private func control(at item: Item) -> (tool: Tool, found: Catalog.Found)? {
        guard case .setting(let toolID, let id) = item, let tool = catalog.tool(toolID),
              let found = catalog.settings.first(where: { $0.setting.id == id && $0.tool.id == toolID }),
              tool.shows(found) else { return nil }
        return (tool, found)
    }

    private func flip(_ item: Item) -> Bool {
        if item == .more || isOnHome { return press(item) }
        if case .place = item { return press(item) }
        if case .tool(let id) = item, let tool = catalog.tool(id), tool.unavailableNote?() == nil,
           let main = tool.main {
            turn(tool, on: !main.isOn)
            return true
        }
        guard let (tool, found) = control(at: item), tool.allows(found) else { return true }
        let setting = found.setting
        switch setting.control {
        case .toggle(let get, let set), .togglePage(let get, let set, _, _): change(setting, of: tool) { set(!get()) }
        case .feature(let feature): change(setting, of: tool) { feature.turn(on: !feature.isOn) }
        case .choice, .tiles: return nudge(1, wrapping: true)
        default: break
        }
        return true
    }

    /// Left and right on a slider or a choice.
    private func nudge(_ step: Int, wrapping: Bool = false) -> Bool {
        guard let item = selection, let (tool, found) = control(at: item) else { return false }
        guard tool.allows(found) else { return true }
        let setting = found.setting
        switch setting.control {
        case .slider(let spec):
            let value = spec.get(), next = spec.moved(value, by: Double(step))
            if next != value { change(setting, of: tool) { spec.set(next) } }
        case .choice(let options, let get, let set), .tiles(let options, let get, let set):
            let ids = options().map(\.id)
            guard !ids.isEmpty else { return true }
            let index = get().flatMap(ids.firstIndex(of:)) ?? (step > 0 ? -1 : ids.count)
            let next = wrapping ? (index + step) % ids.count : min(max(index + step, 0), ids.count - 1)
            if next != index { change(setting, of: tool) { set(ids[next]) } }
        default: break
        }
        return true
    }

    private func press(_ item: Item) -> Bool {
        switch item {
        case .place(let id): activate(.with(id))
        case .more:
            let next = items.count - 1
            showMore()
            if items.indices.contains(next) { selection = items[next] }
        case .tool(let id):
            guard let tool = catalog.tool(id) else { return false }
            if case .page(id, _) = place, !isSearching { return flip(item) }
            if !opens(tool), !isOnHome { return flip(item) }
            activate(tool)
        case .setting(let id, let settingID):
            guard let tool = catalog.tool(id),
                  let found = catalog.settings.first(where: { $0.setting.id == settingID && $0.tool.id == id }),
                  tool.shows(found)
            else { return false }
            if isSearching {
                show(tool, setting: found)
                return true
            }
            guard tool.allows(found) else { return true }
            switch found.setting.control {
            case .page, .editorView: push(.page(tool: id, setting: settingID))
            case .togglePage(_, _, let canOpen, _):
                if canOpen() { push(.page(tool: id, setting: settingID)) } else { return flip(item) }
            case .button(_, _, let action): change(found.setting, of: tool, action)
            case .permission(let permission): permission.ask()
            case .shortcut(let role): recorder(for: role)?.beginRecording()
            default: return flip(item)
            }
        }
        return true
    }

    private func recorder(for role: GlobalShortcutRole) -> RecorderButton? {
        func find(in view: NSView) -> RecorderButton? {
            if let button = view as? RecorderButton, button.identifier?.rawValue == role.storageKey { return button }
            return view.subviews.lazy.compactMap(find(in:)).first
        }
        return window?.contentView.flatMap(find(in:))
    }
}

extension Setting {
    var optionTitles: [String] {
        switch control {
        case .choice(let options, _, _), .tiles(let options, _, _): return options().map(\.title)
        default: return []
        }
    }
}

extension Control {
    /// Can be used right in a list of results; the others open their tool.
    var isLiveInResults: Bool {
        switch self {
        case .toggle, .feature, .togglePage, .choice, .slider, .shortcut, .button, .permission, .value, .text: return true
        case .tiles, .apps, .page, .editorView, .customView: return false
        }
    }
}
