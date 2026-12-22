// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine
import SwiftUI

extension Notification.Name {
    static let menuPanelWillShow = Notification.Name("VorssaintMenuPanelWillShow")
}

struct MenuPanelFocusRequest: Equatable {
    let target: MenuPanelFocusTarget
    let serial: Int
}

enum MenuPanelFocusTarget: Equatable {
    case normal
    case section(PanelSectionID)
    case metric(MetricDetailKind)
}

final class MenuPanelFocus: ObservableObject {
    static let shared = MenuPanelFocus()

    /// Not published: most of the panel observes this object for
    /// `popoverIsVisible`, and none of that should redraw for a tab switch.
    private(set) var request: MenuPanelFocusRequest? {
        didSet { if let request { requests.send(request) } }
    }
    let requests = PassthroughSubject<MenuPanelFocusRequest, Never>()
    private(set) var activeMetric: MetricDetailKind?
    @Published private(set) var isSwitchingMetricAnchor = false
    @Published private(set) var popoverIsVisible = false
    private var serial = 0

    private init() {}

    func showNormalPanel() {
        serial += 1
        activeMetric = nil
        request = MenuPanelFocusRequest(target: .normal, serial: serial)
    }

    func focus(_ section: PanelSectionID) {
        serial += 1
        activeMetric = nil
        request = MenuPanelFocusRequest(target: .section(section), serial: serial)
    }

    func focus(_ metric: MetricDetailKind) {
        serial += 1
        activeMetric = metric
        request = MenuPanelFocusRequest(target: .metric(metric), serial: serial)
    }

    func clearMetricFocus() {
        activeMetric = nil
    }

    func setSwitchingMetricAnchor(_ switching: Bool) {
        isSwitchingMetricAnchor = switching
    }

    func setPopoverVisible(_ visible: Bool) {
        guard popoverIsVisible != visible else { return }
        if visible { shownAt = ProcessInfo.processInfo.systemUptime }
        popoverIsVisible = visible
    }

    private var shownAt: TimeInterval = 0

    /// True while the popover is still opening. Page and height changes in
    /// that time apply at once, so it never opens at one size and slides to
    /// another.
    var popoverIsOpening: Bool {
        ProcessInfo.processInfo.systemUptime - shownAt < 0.25
    }
}

/// Content of the menu bar popover: keep-awake controls, the volume mixer and
/// the system monitor.
struct MenuPanelView: View {
    @State private var mediaHost = MediaWorkspaceHost()
    var notchSize: CGSize? = nil
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var updates = UpdateService.shared
    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @ObservedObject private var awake = KeepAwakeManager.shared
    @ObservedObject private var fanControl = FanControlService.shared
    @ObservedObject private var monitor = SystemMonitor.shared
    @ObservedObject private var toolbarBridge = PanelToolbarBridge.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(DefaultsKey.panelAccent) private var panelAccentRaw = PanelAccent.fallback.rawValue
    @AppStorage(DefaultsKey.monitorShowMixer) private var showMixer = true
    @AppStorage(DefaultsKey.monitorShowSystem) private var showSystem = true
    @AppStorage(DefaultsKey.monitorShowNetwork) private var showNetwork = true
    @AppStorage(DefaultsKey.monitorShowDisk) private var showDisk = true
    @AppStorage(DefaultsKey.monitorShowPower) private var showPower = true
    @AppStorage(DefaultsKey.panelShowFanControl) private var showFanControl = true
    @AppStorage(DefaultsKey.panelShowKeepAwake) private var showKeepAwake = true
    @AppStorage(DefaultsKey.panelShowBrightness) private var showBrightness = true
    @AppStorage(DefaultsKey.brightnessControlEnabled) private var brightnessEnabled = false
    @AppStorage(DefaultsKey.panelShowUtilities) private var showUtilities = true
    @AppStorage(DefaultsKey.panelShowControls) private var showControls = true
    @AppStorage(DefaultsKey.panelShowToggles) private var showToggles = true
    @AppStorage(DefaultsKey.panelShowWallpaper) private var showWallpaper = true
    @AppStorage(DefaultsKey.panelShowBuds) private var showBuds = false
    @AppStorage(DefaultsKey.panelSectionOrder) private var sectionOrderRaw = ""
    /// The section's height in the island, whose own size never follows it.
    @State private var embeddedContentHeight: CGFloat = 0
    /// The pages and the popover's height live outside this view's state: a
    /// switch moves them every frame, and none of those frames runs this body.
    @State private var pager = PanelPager()
    @State private var popoverHeight = PanelHeight()
    /// How far a swipe has dragged the page, for the dock's dot.
    @State private var swipeOffset: CGFloat = 0
    @State private var dockIsVisible = true
    @State private var updateBannerHeight: CGFloat = 0
    @State private var selectedSection: PanelSectionID = PanelLayout.order.first ?? .keepAwake
    @State private var selectedMetric: MetricDetailKind?
    @FocusState private var focusedSection: PanelSectionID?

    private static let panelWidth: CGFloat = 356
    private static let panelPadding: CGFloat = 14
    private static let innerWidth: CGFloat = 328
    private static let topBarHeight: CGFloat = 30
    private static let dockHeight: CGFloat = 34
    /// How far a page slides while it fades in or out.
    private static let pageTravel: CGFloat = 32
    private static let pageSpring = Animation.spring(duration: PanelHeight.duration, bounce: 0)

    /// Cap the panel to the usable screen height so it never overflows the menu
    /// bar; taller content scrolls inside. Measured against the display the
    /// menu bar icon is on, which is not always the one holding the key window.
    /// The popover's window is the panel plus 13 pt for the arrow and 13 pt
    /// below it, and a window taller than the usable height makes AppKit open
    /// the popover beside the icon instead of under it. The cap leaves those
    /// 26 pt and 2 more.
    private var maxHeight: CGFloat {
        let anchored = PanelInteractionState.shared.anchorScreen
            .flatMap { anchor in anchor.isStillAttached ? anchor : nil }
        return max(360, ((anchored ?? NSScreen.withMenuBar)?.visibleFrame.height ?? 760) - 28)
    }

    var body: some View {
        Group {
            if let notchSize {
                embeddedPanel(size: notchSize)
            } else {
                navigablePanel
            }
        }
        // The island is always black; the popover follows the app appearance.
        .environment(\.colorScheme, notchSize == nil ? colorScheme : .dark)
        .environment(\.panelAccent, PanelAccent.sanitized(panelAccentRaw).color)
        .onAppear {
            applyFocus(panelFocus.request)
            settlePages()
            KeepAwakeManager.shared.refreshPasswordlessStatus()
            OnePlusBudsPresence.check()
            syncMonitorSampling()
        }
        .onReceive(NotificationCenter.default.publisher(for: .menuPanelWillShow)) { _ in
            // Moving an open popover to another anchor posts this too; only a
            // real opening starts from a settled page.
            if panelFocus.popoverIsOpening { settlePages() }
            OnePlusBudsPresence.check()
            syncMonitorSampling()
        }
        .onDisappear {
            pager.sampling?.cancel()
            if !panelFocus.isSwitchingMetricAnchor {
                SystemMonitor.shared.setMenuPanelNeeds(.none)
            }
        }
        .onChange(of: monitorNeeds) { _, _ in
            // A switch starts other samplers, in a pass after the page's own.
            // Their first readings can add a line to it, so they still come
            // while the popover is moving and join that move.
            pager.sampling?.cancel()
            guard pagesMayAnimate else {
                syncMonitorSampling()
                return
            }
            let sampling = DispatchWorkItem { syncMonitorSampling() }
            pager.sampling = sampling
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: sampling)
        }
        .onChange(of: updates.state) { _, state in
            if !state.showsMenuPanelBanner {
                updateBannerHeight = 0
            }
        }
        .onReceive(panelFocus.requests) { request in
            applyFocus(request)
        }
        .modifier(PanelFocusFollower(focus: $focusedSection) { section in
            // A focus that moved by itself outranks one still on its way.
            pager.focusing?.cancel()
            selectedSection = section
        })
        .onChange(of: selectedSection) { _, _ in
            toolbarBridge.stopEditing()
        }
        .onChange(of: activeSection) { _, _ in
            toolbarBridge.stopEditing()
        }
        .onChange(of: selectedMetric) { _, metric in
            if metric != nil {
                toolbarBridge.stopEditing()
            }
        }
        .onChange(of: canSwipeSections) { _, enabled in
            if !enabled { swipeCancelled() }
        }
        .onChange(of: panelFocus.popoverIsVisible) { _, visible in
            if visible { settlePages() }
        }
        // Click, keyboard, swipe, focus requests and hidden tabs all end up here.
        .onChange(of: currentPage) { old, page in
            showPage(page, replacing: old)
        }
        .onChange(of: pageInputs(for: currentPage)) { _, _ in
            guard notchSize == nil else { return }
            _ = host(for: currentPage)
        }
    }

    private var monitorNeeds: SystemMonitorPanelNeeds {
        if let selectedMetric {
            return selectedMetric.monitorNeeds
        }
        switch activeSection {
        case .system: return SystemMonitorPanelNeeds(system: true)
        case .network: return SystemMonitorPanelNeeds(network: true)
        case .disk: return SystemMonitorPanelNeeds(disk: true)
        case .power: return SystemMonitorPanelNeeds(power: true, powerCard: true)
        default: return .none
        }
    }

    private func syncMonitorSampling() {
        SystemMonitor.shared.setMenuPanelNeeds(monitorNeeds)
    }

    private func applyFocus(_ request: MenuPanelFocusRequest?) {
        guard let request else { return }
        switch request.target {
        case .normal:
            selectedMetric = nil
        case .section(let section):
            guard isSectionVisible(section) else { return }
            selectedMetric = nil
            openTab(section)
        case .metric(let metric):
            focusedSection = nil
            selectedMetric = metric
            selectedSection = metric.panelSection
        }
    }

    /// Uses the same sections and actions inside an existing surface. The
    /// host already supplies the title and material; one native scroll view
    /// keeps long sections usable without nesting two scroll regions.
    private func embeddedPanel(size: CGSize) -> some View {
        VStack(spacing: DS.Space.medium) {
            Group {
                if let selectedMetric { metricNavigationHeader(selectedMetric) }
                else { sectionNavigation }
            }
            .frame(height: 38)
            OverlayScrollView(measuredHeight: $embeddedContentHeight) {
                Group {
                    if let selectedMetric { MetricDetailView(kind: selectedMetric) }
                    else { section(for: activeSection, collapsible: false) }
                }
                .frame(width: size.width)
                .environment(\.notchPresentation, true)
                .environment(\.colorScheme, .dark)
            }
            .frame(width: size.width, height: max(0, size.height - 96))
            footer
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    /// The popover: tabs and metric pages share this one shell, so moving
    /// between any two of them keeps the top bar and runs the same transition.
    private var navigablePanel: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            if updates.state.showsMenuPanelBanner {
                UpdateBanner()
                    .reportHeight($updateBannerHeight)
            }
            // The title swaps in place; only the page and the dock move.
            panelTopBar(metric: selectedMetric)
                .transaction { $0.animation = nil }
            if dockIsVisible {
                sectionNavigation
                    .allowsHitTesting(selectedMetric == nil)
                    .transition(.opacity)
            }
            pageStack
        }
        .padding(Self.panelPadding)
        .modifier(PanelHeightFrame(width: Self.panelWidth, popover: popoverHeight, resting: { navigablePanelHeight }))
        // The popover window can trail the content by a frame while it
        // resizes. Holding the top keeps the chrome still in that frame.
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        .background(sectionShortcutButtons)
        .panelGlassSurface()
    }

    /// Every page keeps its own full height, pinned to the top, while the
    /// popover's edge moves over it: content is clipped, never squashed.
    private var pageStack: some View {
        PanelPageStack(stack: pager.stack,
                       tallest: max(80, maxHeight - navigableChromeHeight),
                       first: { host(for: currentPage) })
        .frame(width: Self.innerWidth)
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        .overlay {
            NotchSectionSwipeCatcher(
                enabled: canSwipeSections,
                takesOnlyScrolls: true,
                onChanged: { swipeChanged($0) },
                onCommit: { swipeCommitted($0) },
                onCancelled: { swipeCancelled() }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: Pages

    private var currentPage: PanelPage {
        if let selectedMetric { return .metric(selectedMetric) }
        return .section(activeSection)
    }

    /// The page's host, built once and kept: a tab that was shown before comes
    /// back as it was, with nothing to build. While its host is out of the
    /// window a page is paused, its sections having disappeared.
    private func host(for page: PanelPage) -> PanelPageHost {
        let inputs = pageInputs(for: page)
        if let known = pager.hosts[page] {
            if known.inputs != inputs { known.update(pageContent(page), inputs: inputs) }
            return known
        }
        let host = PanelPageHost(page: page, content: pageContent(page), inputs: inputs,
                                 width: Self.innerWidth, estimate: estimatedHeight(of: page))
        host.onHeightChange = { [weak host] in
            if let host { pageHeightChanged(host) }
        }
        pager.hosts[page] = host
        return host
    }

    /// Everything `pageContent` reads from this view.
    private func pageInputs(for page: PanelPage) -> PanelPageInputs {
        PanelPageInputs(accent: panelAccentRaw,
                        shown: shownSections + [AppFeature.mixer.isAvailable],
                        popoverIsVisible: page != .section(.fanControl) || panelFocus.popoverIsVisible)
    }

    /// The page lives in its own hosting view, which inherits none of this
    /// view's environment. What it reads from this view belongs in
    /// `pageInputs`, or the page will not follow it.
    private func pageContent(_ page: PanelPage) -> AnyView {
        let accent = PanelAccent.sanitized(panelAccentRaw).color
        switch page {
        case .section(let id):
            return AnyView(
                VStack(alignment: .leading, spacing: DS.Space.medium) {
                    section(for: id, collapsible: false)
                }
                .frame(width: Self.innerWidth)
                .environment(\.panelChromeHostsHeader, true)
                .environment(\.panelAccent, accent)
            )
        case .metric(let kind):
            return AnyView(
                MetricDetailView(kind: kind)
                    .frame(width: Self.innerWidth)
                    .environment(\.panelAccent, accent)
            )
        }
    }

    /// Every way of choosing a tab. The keyboard focus follows once the page
    /// has landed: moving it makes SwiftUI search the whole panel for what can
    /// take it, which costs a frame of the switch.
    private func openTab(_ id: PanelSectionID) {
        toolbarBridge.stopEditing()
        selectedSection = id
        pager.focusing?.cancel()
        guard pagesMayAnimate, notchSize == nil else {
            focusedSection = id
            return
        }
        let focusing = DispatchWorkItem {
            if selectedMetric == nil, selectedSection == id { focusedSection = id }
        }
        pager.focusing = focusing
        DispatchQueue.main.asyncAfter(deadline: .now() + PanelPageHost.transition + 0.2, execute: focusing)
    }

    private var pagesMayAnimate: Bool {
        panelFocus.popoverIsVisible && !panelFocus.popoverIsOpening
    }

    /// Which side the next page comes from: 1 is the right.
    private func travelDirection(from old: PanelPage, to new: PanelPage) -> CGFloat {
        switch (old, new) {
        case (_, .metric): return 1
        case (.metric, .section): return -1
        case (.section(let from), .section(let to)):
            let order = orderedSections
            return (order.firstIndex(of: to) ?? 0) >= (order.firstIndex(of: from) ?? 0) ? 1 : -1
        }
    }

    /// The one place a switch moves anything: the incoming page, the outgoing
    /// pages, the dock and the popover height start together from wherever
    /// they are now, so a switch can interrupt another at any point.
    private func showPage(_ page: PanelPage, replacing old: PanelPage) {
        let swipe = pager.swipeDirection
        pager.swipeDirection = nil
        endSwipe()
        guard notchSize == nil else { return }
        guard pagesMayAnimate else {
            settlePages()
            return
        }
        pager.direction = swipe ?? travelDirection(from: old, to: page)
        // In a pass of its own, after the dock has moved.
        DispatchQueue.main.async {
            if page == currentPage, pager.settledPage != page { bringIn(page) }
        }
    }

    private func bringIn(_ page: PanelPage) {
        guard pagesMayAnimate else {
            settlePages()
            return
        }
        let travel = pager.direction * Self.pageTravel
        let host = host(for: page)
        let wasShowing = pager.stack.attach(host)
        host.measure()
        host.enter(from: travel, interrupting: wasShowing, reduceMotion: reduceMotion)
        for other in pager.stack.pages where other !== host && !other.isLeaving {
            other.leave(by: travel, reduceMotion: reduceMotion)
            detachAfterFade(other)
        }
        pager.settledPage = page
        pager.movingUntil = ProcessInfo.processInfo.systemUptime + PanelPageHost.transition

        let height = popoverHeight.moving ?? navigablePanelHeight
        popoverHeight.content = host.height
        if dockIsVisible != (selectedMetric == nil) {
            withAnimation(reduceMotion ? nil : Self.pageSpring) { dockIsVisible = selectedMetric == nil }
        }
        movePopover(from: height)
    }

    /// Takes a page out of the window once it can no longer be seen, which
    /// makes its sections disappear and stop their work.
    private func detachAfterFade(_ host: PanelPageHost) {
        let serial = host.leaveSerial
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            guard host.isLeaving, host.leaveSerial == serial else { return }
            pager.stack.detach(host)
        }
    }

    /// Shows the current page at its own height with nothing in motion: the
    /// first appearance, every opening, and changes made while closed.
    private func settlePages() {
        guard notchSize == nil else { return }
        let page = currentPage
        let host = host(for: page)
        pager.stack.attach(host)
        pager.stack.pages.filter { $0 !== host }.forEach(pager.stack.detach)
        host.rest()
        host.measure()
        // Hidden tabs and readings go for good; the other tabs are kept.
        let kept = Set(visibleSections.map(PanelPage.section) + [page])
        pager.hosts = pager.hosts.filter { kept.contains($0.key) }
        pager.settledPage = page
        pager.movingUntil = 0
        withTransaction(Transaction(animation: nil)) { dockIsVisible = selectedMetric == nil }
        popoverHeight.content = host.height
        popoverHeight.rest()
        warmPages()
    }

    /// Builds the tabs not shown yet, one at a time and while nothing moves,
    /// so even a tab's first visit finds its page ready.
    private func warmPages() {
        #if VORSSAINT_DEVELOPMENT
        if PanelSnapshotPreview.skipsWarmPages { return }
        #endif
        pager.warming?.cancel()
        let warming = DispatchWorkItem {
            // Opening the popover starts over.
            guard panelFocus.popoverIsVisible else { return }
            guard ProcessInfo.processInfo.systemUptime > pager.movingUntil + 0.2 else {
                warmPages()
                return
            }
            guard let next = visibleSections.first(where: { pager.hosts[.section($0)] == nil }) else { return }
            host(for: .section(next)).warm()
            warmPages()
        }
        pager.warming = warming
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: warming)
    }

    private func pageHeightChanged(_ host: PanelPageHost) {
        guard host.page == currentPage, pager.settledPage == currentPage, !host.isLeaving else { return }
        resizeContent(to: host.height)
    }

    /// Content that animates its own size reports every frame and is followed
    /// directly. One big step, or a change while the popover is still moving,
    /// goes through the spring instead.
    private func resizeContent(to height: CGFloat) {
        let step = abs(height - popoverHeight.content)
        guard step > 0.5 else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let shown = popoverHeight.moving ?? navigablePanelHeight
        popoverHeight.content = height
        guard pagesMayAnimate, !reduceMotion, step > 8 || now < pager.movingUntil else {
            popoverHeight.rest()
            return
        }
        pager.movingUntil = now + PanelPageHost.transition
        movePopover(from: shown)
    }

    /// Springs the popover from `height` to where its content now puts it.
    private func movePopover(from height: CGFloat) {
        guard !reduceMotion else {
            popoverHeight.rest()
            return
        }
        popoverHeight.spring(from: height, to: navigablePanelHeight, on: pager.stack.window?.screen)
    }

    /// The major sections in the user's saved order. Reading `sectionOrderRaw`
    /// (the @AppStorage backing) establishes the dependency so reordering in
    /// Settings refreshes the live panel; PanelLayout fills in any sections the
    /// saved order omits.
    private var orderedSections: [PanelSectionID] {
        _ = sectionOrderRaw
        return PanelLayout.order
    }

    /// Asked for many times in one layout pass, so the answer is kept until
    /// something it depends on changes.
    private var visibleSections: [PanelSectionID] {
        #if VORSSAINT_DEVELOPMENT
        let forced = PanelLayout.snapshotForcedSection
        #else
        let forced: PanelSectionID? = nil
        #endif
        let key = PanelTabsKey(order: sectionOrderRaw, shown: shownSections, features: features.revision, forced: forced)
        if let known = pager.tabs, known.key == key { return known.sections }
        let sections = orderedSections.filter(isSectionVisible)
        pager.tabs = (key, sections)
        return sections
    }

    /// The "show in panel" switches. Reading them is what makes the tabs and
    /// the pages follow Settings.
    private var shownSections: [Bool] {
        [showKeepAwake, showBrightness, brightnessEnabled, showMixer, showSystem, showNetwork, showDisk,
         showPower, showFanControl, showUtilities, showControls, showToggles, showWallpaper, showBuds]
    }

    private var activeSection: PanelSectionID {
        visibleSections.contains(selectedSection) ? selectedSection : (visibleSections.first ?? .keepAwake)
    }

    private var navigableContentHeight: CGFloat { popoverHeight.content }

    private var navigableScrollHeight: CGFloat {
        let measured = navigableContentHeight == 0 ? estimatedNavigableContentHeight : navigableContentHeight
        return min(measured, max(80, maxHeight - navigableChromeHeight))
    }

    private var navigablePanelHeight: CGFloat {
        min(maxHeight, max(220, (navigableScrollHeight + navigableChromeHeight).rounded(.up)))
    }

    /// Everything around the page, to the point. The dock is as tall with
    /// four tabs as with any other number.
    private var navigableChromeHeight: CGFloat {
        let bannerHeight = updates.state.showsMenuPanelBanner
            ? (max(updateBannerHeight, 48) + DS.Space.small)
            : 0
        let dockHeight = dockIsVisible ? Self.dockHeight + DS.Space.small : 0
        return Self.panelPadding * 2 + Self.topBarHeight + DS.Space.small + dockHeight + bannerHeight
    }

    /// Only the first layout asks for this, and by then the first page has
    /// been measured.
    private var estimatedNavigableContentHeight: CGFloat {
        host(for: currentPage).height
    }

    private func estimatedHeight(of page: PanelPage) -> CGFloat {
        switch page {
        case .section(let id): return Self.estimatedSectionHeight(id)
        case .metric(let kind): return Self.estimatedMetricHeight(kind)
        }
    }

    private static func estimatedSectionHeight(_ id: PanelSectionID) -> CGFloat {
        switch id {
        case .keepAwake: return 276
        case .brightness: return 140
        case .mixer: return 250
        case .system: return 460
        case .network: return 190
        case .disk: return 360
        case .power: return 170
        case .fanControl: return 220
        case .utilities: return 500
        case .controls: return 360
        case .toggles: return 420
        case .wallpaper: return 480
        case .buds: return 500
        }
    }

    private static func estimatedMetricHeight(_ kind: MetricDetailKind) -> CGFloat {
        switch kind {
        case .cpu, .gpu, .memory: return 430
        case .network: return 330
        case .disk: return 360
        case .battery, .power: return 360
        case .fan, .connectedDevices: return 240
        }
    }

    /// Renders the section for an id, honoring its "show in panel" toggle. Each
    /// section self-hides when it has nothing to show, so the order is stable
    /// whether or not a section is currently populated.
    @ViewBuilder
    private func section(for id: PanelSectionID, collapsible: Bool = true) -> some View {
        switch id {
        case .keepAwake: KeepAwakeCard(collapsible: collapsible)
        case .brightness: if showBrightness { BrightnessSection(collapsible: collapsible) }
        case .mixer: if showMixer { mixerOrPrioritySection(collapsible: collapsible) }
        case .system:
            if showSystem {
                SystemSection(collapsible: collapsible) {
                    focusedSection = nil
                    selectedMetric = .connectedDevices
                }
            }
        case .network: if showNetwork { NetworkSection(collapsible: collapsible) }
        case .disk: if showDisk { DiskSection(collapsible: collapsible) }
        case .power: if showPower { PowerSection(collapsible: collapsible) }
        case .fanControl:
            // The popover retains its host after closing; detach the curve editor
            // so cooling heartbeats cannot keep laying out an unseen panel.
            if showFanControl, notchSize != nil || panelFocus.popoverIsVisible {
                FanControlSection(collapsible: collapsible)
            }
        case .utilities: UtilitiesSection(mediaHost: mediaHost, collapsible: collapsible, startCleaning: startCleaning)
        case .controls: QuickControlsSection(collapsible: collapsible)
        case .toggles: QuickTogglesSection(collapsible: collapsible)
        case .wallpaper: if showWallpaper { WallpaperSection(collapsible: collapsible) }
        case .buds: OnePlusBudsSection(collapsible: collapsible)
        }
    }

    /// Shows the full mixer when installed, or the priority lists on their own.
    @ViewBuilder
    private func mixerOrPrioritySection(collapsible: Bool) -> some View {
        if AppFeature.mixer.isAvailable {
            MixerSection(collapsible: collapsible)
        } else {
            AudioPrioritySection(collapsible: collapsible)
        }
    }

    /// The rule lives in PanelLayout; reading the @AppStorage values here is
    /// what keeps the tabs refreshing when Settings flips one of them.
    private func isSectionVisible(_ id: PanelSectionID) -> Bool {
        _ = shownSections
        if notchSize != nil, !id.showsInIsland { return false }
        return PanelLayout.isVisibleInPanel(id)
    }

    private var sectionNavigation: some View {
        let dockScheme: ColorScheme = notchSize != nil ? .dark : colorScheme
        let accent = PanelAccent.sanitized(panelAccentRaw).color
        let dockHeight = Self.dockHeight
        let idleTint = notchSize == nil ? HUDInk.idle : Color.white.opacity(0.4)

        return HStack(spacing: DS.Space.micro) {
            ForEach(visibleSections) { id in
                let isActive = activeSection == id
                let beacon = tabStatusBeacon(for: id, scheme: dockScheme)

                Button {
                    openTab(id)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: id.symbolName)
                            .font(notchSize == nil ? DS.Font.dockIcon : DS.Font.rowIcon)
                            // The popover's status dot rides the glyph's corner.
                            .overlay(alignment: .topTrailing) {
                                if notchSize == nil, let beacon {
                                    TacticalStatusDot(color: beacon.color, size: 5, pulsing: beacon.pulsing)
                                        .offset(x: 6, y: -3)
                                }
                            }
                            // One height for every symbol keeps the row of glyphs level
                            // and the dot under them on one line.
                            .frame(height: notchSize == nil ? 20 : nil)
                        // The popover draws one dot for the whole dock instead.
                        Circle()
                            .fill(isActive && notchSize != nil ? accent : Color.clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: dockHeight)
                    .overlay(alignment: .topTrailing) {
                        if notchSize != nil, let beacon {
                            TacticalStatusDot(color: beacon.color, size: 5, pulsing: beacon.pulsing)
                                .padding(.top, 4)
                                .padding(.trailing, 14)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.96))
                .focused($focusedSection, equals: id)
                .foregroundStyle(isActive ? accent : idleTint)
                .help(id.title(l10n.s))
                // VoiceOver reads the section name, not the symbol's, and
                // hears which one is showing.
                .accessibilityLabel(id.title(l10n.s))
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : Self.pageSpring, value: activeSection)
        .frame(height: dockHeight)
        .overlay(alignment: .bottomLeading) {
            if notchSize == nil { dockDot(accent: accent) }
        }
    }

    /// The selection dot. It slides from tab to tab with the page, and leans a
    /// few points the way a swipe is about to go.
    private func dockDot(accent: Color) -> some View {
        let count = CGFloat(max(1, visibleSections.count))
        let cell = (Self.innerWidth - DS.Space.micro * (count - 1)) / count
        let index = CGFloat(visibleSections.firstIndex(of: activeSection) ?? 0)
        let center = index * (cell + DS.Space.micro) + cell / 2
        let lean = -max(-1, min(1, swipeOffset / Self.innerWidth)) * 10
        return Circle()
            .fill(accent)
            .frame(width: 4, height: 4)
            .offset(x: center - 2, y: -3.5)
            .animation(reduceMotion ? nil : Self.pageSpring, value: center)
            .offset(x: lean)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func tabStatusBeacon(for id: PanelSectionID, scheme: ColorScheme) -> (color: Color, pulsing: Bool)? {
        let accent = PanelAccent.sanitized(panelAccentRaw).color
        switch id {
        case .keepAwake:
            guard awake.isActive else { return nil }
            return (accent, true)
        case .fanControl:
            guard fanControl.snapshot.isCooling else { return nil }
            return (accent, true)
        case .power:
            guard let power = monitor.snapshot.power else { return nil }
            if power.isCharging {
                return (accent, false)
            }
            if !power.externalConnected, (power.chargePercent ?? 100) < 20 {
                return (PanelAccent.critical, true)
            }
            return nil
        case .system:
            switch monitor.snapshot.memoryPressure {
            case .warning: return (accent, false)
            case .critical: return (PanelAccent.critical, true)
            case .normal, .unknown: return nil
            }
        default:
            return nil
        }
    }

    private var canSwipeSections: Bool {
        notchSize == nil && visibleSections.count > 1 && !toolbarBridge.isEditing && selectedMetric == nil
    }

    private func swipeTarget(_ direction: NotchSectionSwipeDirection) -> PanelSectionID? {
        guard visibleSections.count > 1,
              let index = visibleSections.firstIndex(of: activeSection) else { return nil }
        let offset = direction == .previous ? visibleSections.count - 1 : 1
        return visibleSections[(index + offset) % visibleSections.count]
    }

    /// The settled page itself carries the swipe, so a committed one leaves
    /// from under the fingers.
    private var swipedPage: PanelPageHost? {
        guard pager.settledPage == currentPage, let host = pager.hosts[currentPage],
              !host.isLeaving else { return nil }
        return host
    }

    private func swipeChanged(_ offset: CGFloat) {
        guard canSwipeSections, !reduceMotion, let page = swipedPage else { return }
        page.drag(to: offset)
        swipeOffset = offset
    }

    private func swipeCancelled() {
        swipedPage?.release(reduceMotion: reduceMotion)
        endSwipe()
    }

    private func endSwipe() {
        guard swipeOffset != 0 else { return }
        withAnimation(reduceMotion ? nil : Self.pageSpring) { swipeOffset = 0 }
    }

    private func swipeCommitted(_ direction: NotchSectionSwipeDirection) {
        guard canSwipeSections, let target = swipeTarget(direction) else {
            swipeCancelled()
            return
        }
        guard target != activeSection else {
            swipeCancelled()
            return
        }
        PanelHaptics.align()
        // Past the last tab a swipe wraps around; the page still follows the
        // fingers rather than the dock.
        pager.swipeDirection = direction == .next ? 1 : -1
        openTab(target)
    }

    private var sectionShortcutButtons: some View {
        ZStack {
            ForEach(0..<9, id: \.self) { index in
                Button("Tab \(index + 1)") {
                    guard selectedMetric == nil,
                          visibleSections.indices.contains(index) else { return }
                    let target = visibleSections[index]
                    openTab(target)
                }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            }
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func panelTopBar(metric: MetricDetailKind?) -> some View {
        let showBetaPill = AppInfo.isBeta || (metric == nil && activeSection == .fanControl) || metric == .fan
        let titleText = metric?.title(l10n.s) ?? activeSection.title(l10n.s)

        return HStack(spacing: DS.Space.xSmall) {
            if let kind = metric {
                PanelIconButton(systemImage: "chevron.left", help: l10n.s.actionBack) {
                    toolbarBridge.isEditing = false
                    selectedMetric = nil
                    selectedSection = kind.panelSection
                    MenuPanelFocus.shared.clearMetricFocus()
                }
            }

            BrandMark(width: 22, tint: HUDInk.primary)
                .accessibilityHidden(true)

            Text(titleText)
                .font(DS.Font.cardTitle)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.tail)

            if showBetaPill {
                PanelBetaBadge(text: l10n.s.betaBadgeLabel)
            }

            Spacer(minLength: DS.Space.xxSmall)

            HStack(spacing: DS.Space.xxSmall) {
                if metric == nil, toolbarBridge.supportsEditing, toolbarBridge.editButtonVisible {
                    if toolbarBridge.isEditing {
                        if let resetAction = toolbarBridge.resetAction {
                            PanelIconButton(systemImage: "arrow.counterclockwise",
                                            help: l10n.s.mixerOutputDefault,
                                            action: resetAction)
                        }
                        Button {
                            toolbarBridge.isEditing = false
                        } label: {
                            Label("OK", systemImage: "checkmark")
                                .font(DS.Font.panelFloorEmphasis)
                                .labelStyle(.titleAndIcon)
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, DS.Space.small)
                                .frame(height: 26)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(Color.accentColor)
                                )
                        }
                        .buttonStyle(TactilePressStyle())
                        .help(l10n.s.uninstallerDoneTitle)
                        .accessibilityLabel(l10n.s.uninstallerDoneTitle)
                    } else {
                        PanelIconButton(systemImage: "slider.horizontal.3",
                                        help: l10n.s.menuEdit) {
                            toolbarBridge.isEditing = true
                        }
                    }
                }

                if AppInfo.isBeta {
                    PanelIconButton(systemImage: "bubble.left.and.text.bubble.right",
                                    help: FeatureStrings.feedback(l10n.language).openButton) {
                        appDelegate()?.openFeedbackWindow()
                    }
                }

                PanelIconButton(systemImage: "gearshape", help: l10n.s.panelSettings) {
                    SettingsRouter.shared.page = settingsDestinationPage
                    appDelegate()?.openSettingsWindow()
                }

                PanelIconButton(systemImage: "power",
                                help: l10n.s.panelQuit,
                                hoverTint: PanelMetricColor.red(for: colorScheme)) {
                    NSApp.terminate(nil)
                }
            }
            .layoutPriority(1)
        }
        .frame(height: Self.topBarHeight)
    }

    private var settingsDestinationPage: SettingsPage {
        if let hosted = PanelInteractionState.shared.hostedSettingsPage {
            return hosted
        }
        let targetSection = selectedMetric?.panelSection ?? activeSection
        switch targetSection {
        case .keepAwake, .brightness:
            return .energy
        case .system, .network, .disk, .power, .fanControl, .mixer:
            return .monitor
        case .toggles:
            return .quickTools
        default:
            return .general
        }
    }

    private func metricNavigationHeader(_ kind: MetricDetailKind) -> some View {
        HStack(spacing: DS.Space.small) {
            Button {
                selectedMetric = nil
                selectedSection = kind.panelSection
                MenuPanelFocus.shared.clearMetricFocus()
            } label: {
                Image(systemName: "chevron.left")
                    .font(DS.Font.panelFloorEmphasis)
                    .frame(width: 24, height: 24)
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(PanelSurface.cardFill(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.7)
            )

            Label(kind.title(l10n.s), systemImage: kind.symbolName)
                .font(DS.Font.panelTitle)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Starts cleaning mode and closes the panel so the lock overlay is the only
    /// thing on screen. The footer button and the right-click menu both call this.
    private func startCleaning() {
        // Close the panel first so, if activate() has to show the Accessibility
        // alert, it isn't stranded on top of the still-open panel.
        appDelegate()?.closePopover()
        CleaningModeManager.shared.activate()
    }

    private var footer: some View {
        HStack(spacing: DS.Space.small) {
            footerButton(l10n.s.panelSettings,
                         systemImage: "gearshape",
                         horizontalPadding: 7) {
                SettingsRouter.shared.page = settingsDestinationPage
                appDelegate()?.openSettingsWindow()
            }

            footerButton(l10n.s.panelQuit,
                         systemImage: "power",
                         horizontalPadding: 7) {
                NSApp.terminate(nil)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 30)
        .padding(.top, DS.Space.xxSmall)
    }

    private func footerButton(_ title: String, systemImage: String,
                              horizontalPadding: CGFloat = 8,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(DS.Font.sectionHeader)
                .lineLimit(1)
                .truncationMode(.tail)
                .minimumScaleFactor(0.78)
                .labelStyle(.titleAndIcon)
                .padding(.horizontal, horizontalPadding)
                .frame(maxWidth: .infinity, minHeight: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(notchSize != nil ? .black : PanelSurface.cardFill(for: colorScheme))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.8)
                )
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
    }
}

private enum UtilityPanelItem: String, PanelOrderItem, Identifiable {
    // Case order IS the default panel order (PanelLayout.itemOrder falls back
    // to allCases). Screenshot leads in 3.1.13; existing orders that predate it
    // are migrated once without disturbing the rest of the user's layout.
    case screenshot, quickLauncher, appUpdates, cleaner, homebrew, media, clipboard, windowLayout,
         uninstaller, cleanURL, cleaning, screenOCR, colorPicker, cameraPreview, scratchpad,
         commandBar, screenRecorder, portManager

    var id: String { rawValue }

    /// The hub feature behind the tile; off in the hub removes it everywhere,
    /// including the edit and hidden lists.
    var feature: AppFeature {
        switch self {
        case .quickLauncher: return .quickLauncher
        case .cleaner: return .cleaner
        case .homebrew: return .homebrew
        case .appUpdates: return .appUpdates
        case .media: return .mediaTools
        case .clipboard: return .clipboardHistory
        case .windowLayout: return .windowLayout
        case .uninstaller: return .uninstaller
        case .cleanURL: return .urlCleaner
        case .cleaning: return .cleaningMode
        case .screenOCR: return .screenOCR
        case .colorPicker: return .colorPicker
        case .screenshot: return .screenshot
        case .screenRecorder: return .screenRecorder
        case .cameraPreview: return .cameraPreview
        case .scratchpad: return .scratchpad
        case .commandBar: return .commandBar
        case .portManager: return .portManager
        }
    }
}

struct UtilitiesSection: View {
    let mediaHost: MediaWorkspaceHost
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @State private var showUninstaller = false
    @State private var showCleanerPanel = false
    @State private var showURLCleaner = false
    @State private var showHomebrewPanel = false
    @State private var showAppUpdatesPanel = false
    @State private var showMediaPanel = false
    @State private var showClipboardPanel = false
    @State private var showRecentCapturesPanel = false
    @State private var showWindowLayoutPanel = false
    @State private var showPortManagerPanel = false
    @AppStorage(DefaultsKey.panelUtilityCleaning) private var showCleaning = true
    @AppStorage(DefaultsKey.panelUtilityURLCleaner) private var showCleanURL = true
    @AppStorage(DefaultsKey.panelUtilityUninstaller) private var showUninstallerAction = true
    @AppStorage(DefaultsKey.panelUtilityCleaner) private var showCleanerAction = true
    @AppStorage(DefaultsKey.panelUtilityHomebrew) private var showHomebrew = true
    @AppStorage(DefaultsKey.panelUtilityAppUpdates) private var showAppUpdates = true
    @AppStorage(DefaultsKey.panelUtilityMedia) private var showMedia = true
    @AppStorage(DefaultsKey.panelUtilityClipboard) private var showClipboard = true
    @AppStorage(DefaultsKey.panelUtilityWindowLayout) private var showWindowLayout = true
    @AppStorage(DefaultsKey.panelUtilityScreenOCR) private var showScreenOCR = true
    @AppStorage(DefaultsKey.panelUtilityScreenshot) private var showScreenshot = true
    @AppStorage(DefaultsKey.panelUtilityQuickLauncher) private var showQuickLauncher = true
    @AppStorage(DefaultsKey.panelUtilityColorPicker) private var showColorPicker = true
    @AppStorage(DefaultsKey.panelUtilityCameraPreview) private var showCameraPreview = true
    @AppStorage(DefaultsKey.panelUtilityScratchpad) private var showScratchpad = true
    @AppStorage(DefaultsKey.panelUtilityCommandBar) private var showCommandBar = true
    @AppStorage(DefaultsKey.panelUtilityScreenRecorder) private var showScreenRecorder = true
    @AppStorage(DefaultsKey.panelUtilityPortManager) private var showPortManager = true
    @ObservedObject private var recorder = ScreenRecorderService.shared
    @AppStorage(DefaultsKey.clipboardHistoryEnabled) private var clipboardEnabled = false
    @AppStorage(DefaultsKey.panelUtilityOrder) private var utilityOrderRaw = ""
    @State private var draggingItem: UtilityPanelItem?
    var collapsible = true
    var startCleaning: () -> Void

    var body: some View {
        PanelSection(.utilities, title: l10n.s.utilitiesSection, collapsible: collapsible,
                     supportsEditing: true,
                     editButtonVisible: !isHostingUtility,
                     resetAction: resetPanelDefaults) { editing in
            if showUninstaller {
                PanelUninstallerView {
                    showUninstaller = false
                }
            } else if showCleanerPanel {
                PanelCleanerView {
                    showCleanerPanel = false
                }
            } else if showURLCleaner {
                PanelURLCleanerView {
                    showURLCleaner = false
                }
            } else if showHomebrewPanel {
                PanelHomebrewView {
                    showHomebrewPanel = false
                }
            } else if showMediaPanel {
                PanelMediaView(host: mediaHost) {
                    PanelInteractionState.shared.viewKeepsPopoverOpen = false
                    showMediaPanel = false
                }
            } else if showClipboardPanel {
                PanelClipboardView {
                    PanelInteractionState.shared.viewKeepsPopoverOpen = false
                    showClipboardPanel = false
                }
            } else if showRecentCapturesPanel {
                PanelRecentCapturesView {
                    PanelInteractionState.shared.viewKeepsPopoverOpen = false
                    showRecentCapturesPanel = false
                }
            } else if showWindowLayoutPanel {
                PanelWindowLayoutView {
                    PanelInteractionState.shared.viewKeepsPopoverOpen = false
                    showWindowLayoutPanel = false
                }
            } else if showAppUpdatesPanel {
                PanelAppUpdatesView {
                    PanelInteractionState.shared.viewKeepsPopoverOpen = false
                    showAppUpdatesPanel = false
                }
            } else if showPortManagerPanel {
                PanelPortManagerView {
                    PanelInteractionState.shared.viewKeepsPopoverOpen = false
                    showPortManagerPanel = false
                }
            } else {
                PanelRowGroup(items: items(editing: editing), showsDragHandles: editing) { item in
                    PanelReorderableItem(item: item,
                                         isEnabled: editing,
                                         previewsAsCard: true,
                                         order: itemOrderBinding,
                                         dragging: $draggingItem) {
                        itemView(item, editing: editing)
                    }
                }
            }
        }
        .onChange(of: hostedUtilityKeepsPopoverOpen) { _, keepsOpen in
            PanelInteractionState.shared.viewKeepsPopoverOpen = keepsOpen
        }
        .onChange(of: hostedSettingsPage) { _, page in
            PanelInteractionState.shared.hostedSettingsPage = page
        }
        .onDisappear {
            // Another section, or a metric, replacing this one takes the
            // tool off screen with it; a closed panel does not, and keeps it.
            PanelInteractionState.shared.viewKeepsPopoverOpen = false
            PanelInteractionState.shared.hostedSettingsPage = nil
        }
    }

    /// The Settings page that belongs to whichever tool the section is
    /// showing, derived from the same state as `isHostingUtility` so every
    /// hosted tool is covered by the one list. Mirrored by the `onChange`
    /// beside it, and cleared only where this section leaves the screen.
    private var hostedSettingsPage: SettingsPage? {
        if showUninstaller { return .uninstaller }
        if showCleanerPanel { return .cleaner }
        if showURLCleaner { return .urlCleaner }
        if showHomebrewPanel { return .homebrew }
        if showMediaPanel { return .media }
        if showClipboardPanel { return .clipboard }
        if showRecentCapturesPanel { return .screenshot }
        if showWindowLayoutPanel { return .windowLayout }
        if showAppUpdatesPanel { return .appUpdates }
        if showPortManagerPanel { return .portManager }
        return nil
    }

    /// True while the section is showing one of the tools instead of its own
    /// list. A hosted tool turns the panel into a work surface, so clicks
    /// elsewhere in the app must not dismiss it.
    private var isHostingUtility: Bool {
        showUninstaller || showCleanerPanel || showURLCleaner || showHomebrewPanel
            || showMediaPanel || showClipboardPanel || showRecentCapturesPanel
            || showWindowLayoutPanel || showAppUpdatesPanel || showPortManagerPanel
    }

    /// Homebrew browsing behaves like an ordinary popover. Other hosted tools
    /// intentionally span interaction with apps and windows outside the panel.
    private var hostedUtilityKeepsPopoverOpen: Bool {
        isHostingUtility && !showHomebrewPanel
    }

    private var cleaningNeedsAccessibility: Bool {
        showCleaning && !permissions.accessibility
    }

    private var cleaningCaption: String {
        cleaningNeedsAccessibility
            ? "\(l10n.s.permissionRequired): \(l10n.s.permissionAccessibility)"
            : l10n.s.cleaningPanelCaption
    }

    private var orderedItems: [UtilityPanelItem] {
        _ = utilityOrderRaw
        return PanelLayout.itemOrder(UtilityPanelItem.self, key: DefaultsKey.panelUtilityOrder)
    }

    private var itemOrderBinding: Binding<[UtilityPanelItem]> {
        Binding {
            orderedItems
        } set: { newValue in
            PanelLayout.setItemOrder(newValue, key: DefaultsKey.panelUtilityOrder)
        }
    }

    private func items(editing: Bool) -> [UtilityPanelItem] {
        orderedItems.filter { $0.feature.isAvailable && (editing || isVisible($0)) }
    }

    private func isVisible(_ item: UtilityPanelItem) -> Bool {
        switch item {
        case .homebrew: return showHomebrew
        case .appUpdates: return showAppUpdates
        case .media: return showMedia
        case .clipboard: return showClipboard
        case .windowLayout: return showWindowLayout
        case .uninstaller: return showUninstallerAction
        case .cleaner: return showCleanerAction
        case .cleanURL: return showCleanURL
        case .cleaning: return showCleaning
        case .screenOCR: return showScreenOCR
        case .colorPicker: return showColorPicker
        case .cameraPreview: return showCameraPreview
        case .scratchpad: return showScratchpad
        case .commandBar: return showCommandBar
        case .quickLauncher: return showQuickLauncher
        case .screenshot: return showScreenshot
        case .screenRecorder: return showScreenRecorder
        case .portManager: return showPortManager
        }
    }

    @ViewBuilder
    private func itemView(_ item: UtilityPanelItem, editing: Bool) -> some View {
        switch item {
        case .homebrew:
            UtilityActionButton(title: l10n.s.homebrewName,
                                caption: l10n.s.homebrewEnableCaption,
                                systemImage: "shippingbox",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showHomebrew,
                                action: {
                                    showHomebrewPanel = true
                                })
        case .appUpdates:
            UtilityActionButton(title: FeatureStrings.appUpdates(l10n.language).pageTitle,
                                caption: FeatureStrings.appUpdates(l10n.language).panelCaption,
                                systemImage: "arrow.down.app",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showAppUpdates,
                                action: {
                                    showAppUpdatesPanel = true
                                })
        case .media:
            UtilityActionButton(title: l10n.s.mediaName,
                                caption: l10n.s.mediaEnableCaption,
                                systemImage: "photo.on.rectangle.angled",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showMedia,
                                action: {
                                    showMediaPanel = true
                                })
        case .clipboard:
            UtilityActionButton(title: FeatureStrings.clipboard(l10n.language).title,
                                caption: clipboardEnabled
                                    ? FeatureStrings.clipboard(l10n.language).caption
                                    : FeatureStrings.clipboard(l10n.language).disabled,
                                systemImage: "doc.on.clipboard",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showClipboard,
                                captionStaysVisible: !clipboardEnabled,
                                shortcutHint: shortcutHint(.clipboard),
                                action: {
                                    showClipboardPanel = true
                                })
        case .windowLayout:
            UtilityActionButton(title: FeatureStrings.windowLayout(l10n.language).title,
                                caption: FeatureStrings.windowLayout(l10n.language).caption,
                                systemImage: "rectangle.3.group",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showWindowLayout,
                                action: {
                                    showWindowLayoutPanel = true
                                })
        case .uninstaller:
            UtilityActionButton(title: l10n.s.uninstallerName,
                                caption: l10n.s.uninstallerEnableCaption,
                                systemImage: "trash",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showUninstallerAction,
                                action: {
                                    showUninstaller = true
                                })
        case .cleaner:
            UtilityActionButton(title: l10n.s.cleanerName,
                                caption: l10n.s.cleanerPanelCaption,
                                systemImage: "sparkle",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showCleanerAction,
                                action: {
                                    showCleanerPanel = true
                                })
        case .cleanURL:
            UtilityActionButton(title: l10n.s.urlCleanerName,
                                caption: l10n.s.urlCleanerEnableCaption,
                                systemImage: "link",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showCleanURL,
                                action: {
                                    showURLCleaner = true
                                })
        case .cleaning:
            UtilityActionButton(title: l10n.s.cleaningMenuItem,
                                caption: cleaningCaption,
                                systemImage: "keyboard",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showCleaning,
                                needsAttention: cleaningNeedsAccessibility,
                                permissionButtonTitle: l10n.s.permissionRequest,
                                permissionAction: cleaningNeedsAccessibility ? grantAccessibility : nil,
                                action: startCleaning)
        case .screenOCR:
            UtilityActionButton(title: l10n.s.ocrName,
                                caption: ocrCaption,
                                systemImage: "text.viewfinder",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showScreenOCR,
                                needsAttention: !permissions.screenRecording,
                                permissionButtonTitle: l10n.s.permissionRequest,
                                permissionAction: permissions.screenRecording ? nil : grantScreenRecordingPermission,
                                shortcutHint: shortcutHint(.screenOCR),
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                        ScreenTextService.shared.capture()
                                    }
                                })
        case .screenshot:
            UtilityActionButton(title: FeatureStrings.screenshot(l10n.language).pageTitle,
                                caption: screenshotCaption,
                                systemImage: "camera.viewfinder",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showScreenshot,
                                needsAttention: !permissions.screenRecording,
                                permissionButtonTitle: l10n.s.permissionRequest,
                                permissionAction: permissions.screenRecording ? nil : grantScreenRecordingPermission,
                                shortcutHint: shortcutHint(.screenshot),
                                accessoryTitle: FeatureStrings.recentCaptures(l10n.language).title,
                                accessorySystemImage: "clock.arrow.circlepath",
                                accessoryAction: showRecentCaptures,
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                        ScreenshotService.shared.capture()
                                    }
                                })
        case .screenRecorder:
            UtilityActionButton(title: screenRecorderTitle,
                                caption: screenRecorderCaption,
                                systemImage: recorder.isRecording ? "stop.circle" : "record.circle",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showScreenRecorder,
                                needsAttention: !permissions.screenRecording,
                                captionStaysVisible: recorder.isRecording,
                                permissionButtonTitle: l10n.s.permissionRequest,
                                permissionAction: permissions.screenRecording ? nil : grantScreenRecordingPermission,
                                shortcutHint: shortcutHint(.screenRecorder),
                                accessoryTitle: recorder.isRecording
                                    ? nil
                                    : FeatureStrings.recentCaptures(l10n.language).title,
                                accessorySystemImage: "clock.arrow.circlepath",
                                accessoryAction: recorder.isRecording ? nil : showRecentCaptures,
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                        ScreenRecorderService.shared.toggle()
                                    }
                                })
        case .colorPicker:
            UtilityActionButton(title: l10n.s.colorPickerName,
                                caption: l10n.s.colorPickerCaption,
                                systemImage: "eyedropper",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showColorPicker,
                                shortcutHint: shortcutHint(.colorPicker),
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                        ColorSamplerService.shared.pick()
                                    }
                                })
        case .cameraPreview:
            UtilityActionButton(title: FeatureStrings.cameraPreview(l10n.language).pageTitle,
                                caption: cameraPreviewCaption,
                                systemImage: "web.camera",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showCameraPreview,
                                needsAttention: permissions.camera == .denied,
                                permissionButtonTitle: l10n.s.permissionOpenSettings,
                                permissionAction: permissions.camera == .denied
                                    ? { Permissions.shared.openCameraSettings() }
                                    : nil,
                                shortcutHint: shortcutHint(.cameraPreview),
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                        CameraPreviewService.shared.show()
                                    }
                                })
        case .scratchpad:
            UtilityActionButton(title: FeatureStrings.scratchpad(l10n.language).pageTitle,
                                caption: FeatureStrings.scratchpad(l10n.language).panelCaption,
                                systemImage: "note.text",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showScratchpad,
                                shortcutHint: shortcutHint(.scratchpad),
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                        ScratchpadService.shared.show()
                                    }
                                })
        case .quickLauncher:
            UtilityActionButton(title: l10n.s.launcherName,
                                caption: l10n.s.launcherCaption,
                                systemImage: "square.grid.2x2",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showQuickLauncher,
                                shortcutHint: shortcutHint(.quickLauncher),
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                        QuickLauncherService.shared.show()
                                    }
                                })
        case .commandBar:
            UtilityActionButton(title: FeatureStrings.commandBar(l10n.language).pageTitle,
                                caption: FeatureStrings.commandBar(l10n.language).panelCaption,
                                systemImage: "command",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showCommandBar,
                                shortcutHint: shortcutHint(.commandBar),
                                action: {
                                    appDelegate()?.closePopover()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                        CommandBarService.shared.show()
                                    }
                                })
        case .portManager:
            UtilityActionButton(title: FeatureStrings.portManager(l10n.language).title,
                                caption: FeatureStrings.portManager(l10n.language).listeningCaption,
                                systemImage: "network",
                                isEditing: editing,
                                showsDragHandle: true,
                                visibility: $showPortManager,
                                action: { showPortManagerPanel = true })
        }
    }

    /// The row's key hint: only when the shortcut is actually REGISTERED,
    /// using the same gates the services use (the clipboard needs both the
    /// feature and its shortcut toggle), so the badge never advertises a
    /// combo that does nothing.
    private func shortcutHint(_ role: GlobalShortcutRole) -> String? {
        guard role.isAvailable(using: { $0.isAvailable }),
              role.requiredEnableKeys.allSatisfy({ UserDefaults.standard.bool(forKey: $0) })
        else { return nil }
        return role.assignedShortcut()?.displayString
    }

    private var ocrCaption: String {
        permissions.screenRecording
            ? l10n.s.ocrCaption
            : "\(l10n.s.permissionRequired): \(l10n.s.permissionScreenRecording)"
    }

    /// While a recording runs the tile becomes the way to end it, so the
    /// panel never shows an action the person cannot take.
    private var screenRecorderTitle: String {
        let strings = FeatureStrings.recorder(l10n.language)
        return recorder.isRecording ? strings.stopButton : strings.pageTitle
    }

    private var screenRecorderCaption: String {
        guard permissions.screenRecording else {
            return "\(l10n.s.permissionRequired): \(l10n.s.permissionScreenRecording)"
        }
        let strings = FeatureStrings.recorder(l10n.language)
        return recorder.isRecording
            ? RecorderSupport.elapsedLabel(seconds: recorder.elapsedSeconds)
            : strings.panelCaption
    }

    private var screenshotCaption: String {
        permissions.screenRecording
            ? FeatureStrings.screenshot(l10n.language).panelCaption
            : "\(l10n.s.permissionRequired): \(l10n.s.permissionScreenRecording)"
    }

    private var cameraPreviewCaption: String {
        permissions.camera == .denied
            ? "\(l10n.s.permissionRequired): \(FeatureStrings.cameraPreview(l10n.language).permName)"
            : FeatureStrings.cameraPreview(l10n.language).panelCaption
    }

    private func grantScreenRecordingPermission() {
        Permissions.shared.requestScreenRecording()
    }

    private func showRecentCaptures() {
        showRecentCapturesPanel = true
    }

    private func resetPanelDefaults() {
        PanelLayout.resetItemOrder(key: DefaultsKey.panelUtilityOrder)
        utilityOrderRaw = ""
        showHomebrew = true
        showAppUpdates = true
        showMedia = true
        showClipboard = true
        showWindowLayout = true
        showUninstallerAction = true
        showCleanerAction = true
        showCleanURL = true
        showCleaning = true
        showScreenOCR = true
        showScreenshot = true
        showColorPicker = true
        showCameraPreview = true
        showScratchpad = true
        showQuickLauncher = true
        showCommandBar = true
        showPortManager = true
    }

    private func grantAccessibility() {
        Permissions.shared.requestAccessibility()
        Permissions.shared.openAccessibilitySettings()
    }
}

private enum ControlPanelItem: String, PanelOrderItem, Identifiable {
    case mouseScroll, smoothScroll, linearScroll, focusFollowsMouse, mouseAcceleration, mouseNavigation, switcher, cutPaste, autoQuit, shelf, windowMaximize, dockPreview, keyDebounce,
         dockClick, dockClickHide, dockClickCycle, middleClick, textSnippets, radialMenu, mouseButtonShortcuts, superKey,
         mouseClickDebounce, notch, spacesOrder

    var id: String { rawValue }

    /// The hub feature behind the toggle; off in the hub removes the row
    /// everywhere, including the edit and hidden lists.
    var feature: AppFeature {
        switch self {
        case .mouseScroll: return .scrollInverter
        case .smoothScroll: return .smoothScroll
        case .linearScroll: return .linearScroll
        case .focusFollowsMouse: return .focusFollowsMouse
        case .mouseAcceleration: return .mouseAcceleration
        case .mouseNavigation: return .mouseNavigation
        case .switcher: return .switcher
        case .cutPaste: return .finderCutPaste
        case .autoQuit: return .autoQuit
        case .shelf: return .shelf
        case .windowMaximize: return .windowMaximizer
        case .dockPreview: return .dockPreview
        case .keyDebounce: return .keyboardDebounce
        case .dockClick, .dockClickHide, .dockClickCycle: return .dockClick
        case .middleClick: return .middleClick
        case .textSnippets: return .textSnippets
        case .notch: return .notch
        case .spacesOrder: return .spacesOrder
        case .radialMenu: return .radialMenu
        case .mouseButtonShortcuts: return .mouseButtonShortcuts
        case .superKey: return .superKey
        case .mouseClickDebounce: return .mouseClickDebounce
        }
    }
}

/// Groups the quick controls so the section stays short: categories start
/// collapsed and remember whether the user opened them.
private enum ControlCategory: String, CaseIterable, Identifiable {
    case windows, inputDevices, files

    var id: String { rawValue }

    static func category(for item: ControlPanelItem) -> ControlCategory {
        switch item {
        case .switcher, .dockPreview, .dockClick, .dockClickHide, .dockClickCycle, .windowMaximize, .autoQuit, .notch,
             .spacesOrder:
            return .windows
        case .mouseScroll, .smoothScroll, .linearScroll, .focusFollowsMouse, .mouseAcceleration, .mouseNavigation, .mouseButtonShortcuts, .middleClick, .keyDebounce,
             .textSnippets, .radialMenu, .superKey, .mouseClickDebounce:
            return .inputDevices
        case .cutPaste, .shelf:
            return .files
        }
    }
}

struct QuickControlsSection: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @ObservedObject private var inverter = ScrollInverter.shared
    @ObservedObject private var switcher = AppSwitcher.shared
    @ObservedObject private var dockPreview = DockPreviewService.shared
    @ObservedObject private var cutPaste = FinderCutPaste.shared
    @ObservedObject private var autoQuit = AutoQuitService.shared
    @ObservedObject private var windowMaximizer = WindowMaximizer.shared
    @ObservedObject private var keyDebounce = KeyboardDebounceService.shared
    @ObservedObject private var middleClick = MiddleClickService.shared
    @ObservedObject private var shelf = ShelfService.shared
    @AppStorage(DefaultsKey.scrollInverterEnabled) private var invertVertical = false
    @AppStorage(DefaultsKey.scrollInverterHorizontalEnabled) private var invertHorizontal = false
    @AppStorage(DefaultsKey.focusFollowsMouseEnabled) private var focusFollowsMouseEnabled = false
    @AppStorage(DefaultsKey.mouseNavigationEnabled) private var mouseNavigationEnabled = false
    @AppStorage(DefaultsKey.switcherEnabled) private var switcherEnabled = true
    @AppStorage(DefaultsKey.switcherShortcut) private var switcherShortcutStorage = GlobalShortcut.switcherDefault.storageValue
    @AppStorage(DefaultsKey.switcherIconRowMode) private var switcherIconRowMode = false
    @AppStorage(DefaultsKey.switcherSimpleMode) private var switcherSimpleMode = false
    @AppStorage(DefaultsKey.dockPreviewEnabled) private var dockPreviewEnabled = false
    @AppStorage(DefaultsKey.finderCutPasteEnabled) private var cutPasteEnabled = false
    @AppStorage(DefaultsKey.autoQuitEnabled) private var autoQuitEnabled = false
    @AppStorage(DefaultsKey.shelfEnabled) private var shelfEnabled = false
    @AppStorage(DefaultsKey.windowMaximizeEnabled) private var windowMaximizeEnabled = false
    @AppStorage(DefaultsKey.keyboardDebounceEnabled) private var keyDebounceEnabled = false
    @AppStorage(DefaultsKey.keyboardDebounceWindowMs) private var keyDebounceWindow = Defaults.defaultKeyboardDebounceWindowMs
    @AppStorage(DefaultsKey.dockClickMinimize) private var dockClickEnabled = false
    @AppStorage(DefaultsKey.dockClickHide) private var dockClickHideEnabled = false
    @AppStorage(DefaultsKey.dockClickCycleWindows) private var dockClickCycleEnabled = false
    @AppStorage(DefaultsKey.spacesOrderEnabled) private var spacesOrderEnabled = false
    @AppStorage(DefaultsKey.middleClickEnabled) private var middleClickEnabled = false
    @AppStorage(DefaultsKey.textSnippetsEnabled) private var textSnippetsEnabled = false
    @AppStorage(DefaultsKey.notchEnabled) private var notchEnabled = false
    @AppStorage(DefaultsKey.panelControlNotch) private var showNotch = true
    @AppStorage(DefaultsKey.radialMenuEnabled) private var radialMenuEnabled = false
    @AppStorage(DefaultsKey.mouseButtonShortcutsEnabled) private var mouseButtonShortcutsEnabled = false
    @AppStorage(DefaultsKey.mouseSpacesGestureEnabled) private var spacesEnabled = false
    @AppStorage(DefaultsKey.superKeyEnabled) private var superKeyEnabled = false
    @AppStorage(DefaultsKey.mouseAccelerationDisabled) private var mouseAccelerationDisabled = false
    @AppStorage(DefaultsKey.linearScrollEnabled) private var linearScrollEnabled = false
    @AppStorage(DefaultsKey.smoothScrollEnabled) private var smoothScrollEnabled = false
    @AppStorage(DefaultsKey.mouseClickDebounceEnabled) private var mouseClickDebounceEnabled = false
    @AppStorage(DefaultsKey.superKeyModifiers) private var superKeyModifierStorage =
        SuperKeySupport.defaultModifierStorageValue
    @AppStorage(DefaultsKey.superKeySource) private var superKeySourceRaw =
        SuperKeySource.capsLock.rawValue
    @AppStorage(DefaultsKey.panelControlMouseScroll) private var showScroll = true
    @AppStorage(DefaultsKey.panelControlLinearScroll) private var showLinearScroll = true
    @AppStorage(DefaultsKey.panelControlSmoothScroll) private var showSmoothScroll = true
    @AppStorage(DefaultsKey.panelControlFocusFollowsMouse) private var showFocusFollowsMouse = true
    @AppStorage(DefaultsKey.panelControlMouseNavigation) private var showMouseNavigation = true
    @AppStorage(DefaultsKey.panelControlSwitcher) private var showSwitcher = true
    @AppStorage(DefaultsKey.panelControlDockPreview) private var showDockPreview = true
    @AppStorage(DefaultsKey.panelControlCutPaste) private var showCutPaste = true
    @AppStorage(DefaultsKey.panelControlAutoQuit) private var showAutoQuit = true
    @AppStorage(DefaultsKey.panelControlShelf) private var showShelf = true
    @AppStorage(DefaultsKey.panelControlWindowMaximize) private var showWindowMaximize = true
    @AppStorage(DefaultsKey.panelControlKeyDebounce) private var showKeyDebounce = true
    @AppStorage(DefaultsKey.panelControlDockClick) private var showDockClick = true
    @AppStorage(DefaultsKey.panelControlDockClickHide) private var showDockClickHide = true
    @AppStorage(DefaultsKey.panelControlDockClickCycle) private var showDockClickCycle = true
    @AppStorage(DefaultsKey.panelControlSpacesOrder) private var showSpacesOrder = true
    @AppStorage(DefaultsKey.panelControlMiddleClick) private var showMiddleClick = true
    @AppStorage(DefaultsKey.panelControlTextSnippets) private var showTextSnippets = true
    @AppStorage(DefaultsKey.panelControlRadialMenu) private var showRadialMenu = true
    @AppStorage(DefaultsKey.panelControlMouseButtonShortcuts) private var showMouseButtonShortcuts = true
    @AppStorage(DefaultsKey.panelControlSuperKey) private var showSuperKey = true
    @AppStorage(DefaultsKey.panelControlMouseAcceleration) private var showMouseAcceleration = true
    @AppStorage(DefaultsKey.panelControlMouseClickDebounce) private var showMouseClickDebounce = true
    @AppStorage(DefaultsKey.panelControlWindowsExpanded) private var windowsExpanded = false
    @AppStorage(DefaultsKey.panelControlInputExpanded) private var inputExpanded = false
    @AppStorage(DefaultsKey.panelControlFilesExpanded) private var filesExpanded = false
    @AppStorage(DefaultsKey.panelControlOrder) private var controlOrderRaw = ""
    @State private var draggingItem: ControlPanelItem?
    var collapsible = true

    var body: some View {
        PanelSection(.controls, title: l10n.s.quickControlsSection, collapsible: collapsible,
                     supportsEditing: true,
                     resetAction: resetPanelDefaults) { editing in
            VStack(alignment: .leading, spacing: DS.Space.rowIconGap) {
                ForEach(ControlCategory.allCases) { category in
                    categoryView(category, editing: editing)
                }
            }
            .onAppear {
                MiddleClickService.shared.refreshDragGestureConflict()
            }
        }
    }

    @ViewBuilder
    private func categoryView(_ category: ControlCategory, editing: Bool) -> some View {
        let categoryItems = items(editing: editing).filter { ControlCategory.category(for: $0) == category }
        if !categoryItems.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                categoryHeader(category, items: categoryItems, editing: editing)
                if editing || isExpanded(category) {
                    PanelRowGroup(items: categoryItems, showsDragHandles: editing) { item in
                        PanelReorderableItem(item: item,
                                             isEnabled: editing,
                                             previewsAsCard: true,
                                             order: itemOrderBinding,
                                             dragging: $draggingItem) {
                            itemView(item, editing: editing)
                        }
                    }
                }
            }
        }
    }

    private func categoryHeader(_ category: ControlCategory,
                                items categoryItems: [ControlPanelItem],
                                editing: Bool) -> some View {
        let enabledCount = categoryItems.filter(isEnabled).count
        return Button {
            guard !editing else { return }
            withAnimation(.easeOut(duration: 0.15)) {
                setExpanded(category, !isExpanded(category))
            }
        } label: {
            HStack(spacing: DS.Space.xSmall) {
                Image(systemName: "chevron.right")
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(editing || isExpanded(category) ? 90 : 0))
                Text(title(for: category).uppercased())
                    .font(DS.Font.section)
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                Spacer(minLength: 0)
                Text("\(enabledCount)/\(categoryItems.count)")
                    .font(DS.Font.resultRowValue)
                    .foregroundStyle(enabledCount > 0 ? Color.accentColor : Color.secondary)
                    .monospacedDigit()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(editing)
    }

    private func title(for category: ControlCategory) -> String {
        switch category {
        case .windows: return l10n.s.panelCategoryWindows
        case .inputDevices: return l10n.s.panelCategoryInput
        case .files: return l10n.s.panelCategoryFiles
        }
    }

    private func isExpanded(_ category: ControlCategory) -> Bool {
        switch category {
        case .windows: return windowsExpanded
        case .inputDevices: return inputExpanded
        case .files: return filesExpanded
        }
    }

    private func setExpanded(_ category: ControlCategory, _ expanded: Bool) {
        switch category {
        case .windows: windowsExpanded = expanded
        case .inputDevices: inputExpanded = expanded
        case .files: filesExpanded = expanded
        }
    }

    private func isEnabled(_ item: ControlPanelItem) -> Bool {
        switch item {
        case .mouseScroll: return scrollDirectionEnabled
        case .smoothScroll: return smoothScrollEnabled
        case .linearScroll: return linearScrollEnabled
        case .focusFollowsMouse: return focusFollowsMouseEnabled
        case .mouseAcceleration: return mouseAccelerationDisabled
        case .mouseNavigation: return mouseNavigationEnabled
        case .switcher: return switcherEnabled
        case .cutPaste: return cutPasteEnabled
        case .autoQuit: return autoQuitEnabled
        case .shelf: return shelfEnabled
        case .windowMaximize: return windowMaximizeEnabled
        case .dockPreview: return dockPreviewEnabled
        case .keyDebounce: return keyDebounceEnabled
        case .dockClick: return dockClickEnabled
        case .dockClickHide: return dockClickHideEnabled
        case .dockClickCycle: return dockClickCycleEnabled
        case .spacesOrder: return spacesOrderEnabled
        case .middleClick: return middleClickEnabled
        case .textSnippets: return textSnippetsEnabled
        case .notch: return notchEnabled
        case .radialMenu: return radialMenuEnabled
        case .mouseButtonShortcuts: return mouseButtonShortcutsEnabled || spacesEnabled
        case .superKey: return superKeyEnabled
        case .mouseClickDebounce: return mouseClickDebounceEnabled
        }
    }

    /// The simple layout never captures the screen, so the panel must not
    /// nag for Screen Recording while it is active (the Settings page
    /// already follows the same rule).
    private var switcherNeedsScreenRecording: Bool {
        SwitcherSupport.needsScreenRecording(switcherEnabled: switcherEnabled,
                                             simpleMode: switcherSimpleMode,
                                             dockPreviewEnabled: false)
    }

    private var switcherCaption: String {
        guard switcherEnabled else { return l10n.s.switcherEnableCaption }
        if !permissions.accessibility { return missingPermission(l10n.s.permissionAccessibility) }
        if switcherNeedsScreenRecording, !permissions.screenRecording {
            return missingPermission(l10n.s.permissionScreenRecording)
        }
        return l10n.s.switcherEnableCaption
    }

    private var dockPreviewCaption: String {
        guard dockPreviewEnabled else { return l10n.s.dockPreviewEnableCaption }
        if !permissions.accessibility { return missingPermission(l10n.s.permissionAccessibility) }
        if !permissions.screenRecording { return missingPermission(l10n.s.permissionScreenRecording) }
        switch dockPreview.blockedReason {
        case .dockUnavailable: return l10n.s.dockPreviewDockUnavailable
        default:
            return l10n.s.dockPreviewEnableCaption
        }
    }

    private var dockPreviewNeedsAttention: Bool {
        !permissions.accessibility
            || !permissions.screenRecording
            || dockPreview.blockedReason != nil
    }

    private var orderedItems: [ControlPanelItem] {
        _ = controlOrderRaw
        return PanelLayout.itemOrder(ControlPanelItem.self, key: DefaultsKey.panelControlOrder)
    }

    private var itemOrderBinding: Binding<[ControlPanelItem]> {
        Binding {
            orderedItems
        } set: { newValue in
            PanelLayout.setItemOrder(newValue, key: DefaultsKey.panelControlOrder)
        }
    }

    private func items(editing: Bool) -> [ControlPanelItem] {
        orderedItems.filter { $0.feature.isAvailable && (editing || isVisible($0)) }
    }

    private func isVisible(_ item: ControlPanelItem) -> Bool {
        switch item {
        case .mouseScroll: return showScroll
        case .smoothScroll: return showSmoothScroll
        case .linearScroll: return showLinearScroll
        case .focusFollowsMouse: return showFocusFollowsMouse
        case .mouseAcceleration: return showMouseAcceleration
        case .mouseNavigation: return showMouseNavigation
        case .switcher: return showSwitcher
        case .keyDebounce: return showKeyDebounce
        case .cutPaste: return showCutPaste
        case .autoQuit: return showAutoQuit
        case .shelf: return showShelf
        case .windowMaximize: return showWindowMaximize
        case .dockPreview: return showDockPreview
        case .dockClick: return showDockClick
        case .dockClickHide: return showDockClickHide
        case .dockClickCycle: return showDockClickCycle
        case .spacesOrder: return showSpacesOrder
        case .middleClick: return showMiddleClick
        case .textSnippets: return showTextSnippets
        case .notch: return showNotch
        case .radialMenu: return showRadialMenu
        case .mouseButtonShortcuts: return showMouseButtonShortcuts
        case .superKey: return showSuperKey
        case .mouseClickDebounce: return showMouseClickDebounce
        }
    }

    @ViewBuilder
    private func itemView(_ item: ControlPanelItem, editing: Bool) -> some View {
        switch item {
        case .mouseScroll:
            PanelToggleRow(title: l10n.s.invertMouseScroll,
                           caption: caption(l10n.s.invertMouseScrollCaption,
                                            needsAccessibility: scrollDirectionEnabled),
                           systemImage: "computermouse",
                           isOn: scrollDirectionBinding,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showScroll,
                           needsAttention: scrollDirectionEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(scrollDirectionEnabled))
                .onChange(of: scrollDirectionEnabled) { _, enabled in
                    ScrollInverter.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .smoothScroll:
            PanelToggleRow(title: l10n.s.smoothScrollName,
                           caption: caption(l10n.s.smoothScrollCaption,
                                            needsAccessibility: smoothScrollEnabled),
                           systemImage: AppFeature.smoothScroll.symbolName,
                           isOn: $smoothScrollEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showSmoothScroll,
                           needsAttention: smoothScrollEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(smoothScrollEnabled))
                .onChange(of: smoothScrollEnabled) { _, enabled in
                    SmoothScrollService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .linearScroll:
            PanelToggleRow(title: l10n.s.linearScrollName,
                           caption: caption(l10n.s.linearScrollCaption,
                                            needsAccessibility: linearScrollEnabled),
                           systemImage: "arrow.up.and.down.text.horizontal",
                           isOn: $linearScrollEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showLinearScroll,
                           needsAttention: linearScrollEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(linearScrollEnabled))
                .onChange(of: linearScrollEnabled) { _, enabled in
                    ScrollInverter.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .focusFollowsMouse:
            PanelToggleRow(title: l10n.s.focusFollowsMouseName,
                           caption: caption(l10n.s.focusFollowsMouseCaption,
                                            needsAccessibility: focusFollowsMouseEnabled),
                           systemImage: "cursorarrow.and.square.on.square.dashed",
                           isOn: $focusFollowsMouseEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showFocusFollowsMouse,
                           needsAttention: focusFollowsMouseEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(focusFollowsMouseEnabled))
                .onChange(of: focusFollowsMouseEnabled) { _, enabled in
                    FocusFollowsMouseService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .mouseNavigation:
            PanelToggleRow(title: l10n.s.mouseNavigationEnable,
                           caption: caption(l10n.s.mouseNavigationCaption,
                                            needsAccessibility: mouseNavigationEnabled),
                           systemImage: "arrow.left.arrow.right",
                           isOn: $mouseNavigationEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showMouseNavigation,
                           needsAttention: mouseNavigationEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(mouseNavigationEnabled))
                .onChange(of: mouseNavigationEnabled) { _, enabled in
                    MouseNavigationService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .switcher:
            VStack(alignment: .leading, spacing: 0) {
                PanelToggleRow(title: l10n.s.switcherSection,
                               caption: switcherCaption,
                               systemImage: "rectangle.on.rectangle",
                               isOn: $switcherEnabled,
                               isEditing: editing,
                               showsDragHandle: true,
                               visibility: $showSwitcher,
                               needsAttention: switcherEnabled && (!permissions.accessibility
                                   || (switcherNeedsScreenRecording && !permissions.screenRecording)),
                               permissionButtonTitle: l10n.s.permissionRequest,
                               permissionAction: switcherPermissionAction)
                    .onChange(of: switcherEnabled) { _, enabled in
                        AppSwitcher.shared.syncWithPreferences()
                        guard enabled else { return }
                        if !permissions.accessibility {
                            grantAccessibility()
                        } else if switcherNeedsScreenRecording, !permissions.screenRecording {
                            grantScreenRecording()
                        }
                    }
                if switcherEnabled && !editing {
                    switcherIconRowOption
                }
            }
        case .keyDebounce:
            VStack(alignment: .leading, spacing: 0) {
                PanelToggleRow(title: l10n.s.keyDebounceName,
                               caption: keyDebounceCaption,
                               systemImage: "keyboard",
                               isOn: $keyDebounceEnabled,
                               isEditing: editing,
                               showsDragHandle: true,
                               visibility: $showKeyDebounce,
                               needsAttention: keyDebounceEnabled && !permissions.accessibility,
                               permissionButtonTitle: l10n.s.permissionRequest,
                               permissionAction: accessibilityPermissionAction(keyDebounceEnabled))
                    .onChange(of: keyDebounceEnabled) { _, enabled in
                        KeyboardDebounceService.shared.syncWithPreferences()
                        requestAccessibilityIfNeeded(enabled)
                    }
                if keyDebounceEnabled && !editing {
                    keyDebounceWindowControl
                }
            }
        case .cutPaste:
            PanelToggleRow(title: l10n.s.cutPasteName,
                           caption: caption(l10n.s.cutPasteEnableCaption, needsAccessibility: cutPasteEnabled),
                           systemImage: "scissors",
                           isOn: $cutPasteEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showCutPaste,
                           needsAttention: cutPasteEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(cutPasteEnabled))
                .onChange(of: cutPasteEnabled) { _, enabled in
                    FinderCutPaste.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .autoQuit:
            PanelToggleRow(title: l10n.s.autoQuitName,
                           caption: caption(l10n.s.autoQuitEnableCaption, needsAccessibility: autoQuitEnabled),
                           systemImage: "xmark.rectangle",
                           isOn: $autoQuitEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showAutoQuit,
                           needsAttention: autoQuitEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(autoQuitEnabled))
                .onChange(of: autoQuitEnabled) { _, enabled in
                    AutoQuitService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .shelf:
            PanelToggleRow(title: l10n.s.shelfName,
                           caption: l10n.s.shelfEnableCaption,
                           systemImage: "tray.full",
                           isOn: $shelfEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showShelf,
                           accessoryTitle: shelfEnabled && shelf.itemCount > 0
                               ? "\(l10n.s.shelfMenuItem) (\(shelf.itemCount))" : nil,
                           accessoryAction: {
                               appDelegate()?.closePopover()
                               ShelfService.shared.expandDocked()
                           })
                .onChange(of: shelfEnabled) { _, _ in
                    ShelfService.shared.syncWithPreferences()
                }
        case .windowMaximize:
            PanelToggleRow(title: l10n.s.windowMaximizeName,
                           caption: caption(l10n.s.windowMaximizeCaption, needsAccessibility: windowMaximizeEnabled),
                           systemImage: "arrow.up.left.and.arrow.down.right",
                           isOn: $windowMaximizeEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showWindowMaximize,
                           needsAttention: windowMaximizeEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(windowMaximizeEnabled))
                .onChange(of: windowMaximizeEnabled) { _, enabled in
                    WindowMaximizer.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .dockPreview:
            PanelToggleRow(title: l10n.s.dockPreviewName,
                           caption: dockPreviewCaption,
                           systemImage: "dock.rectangle",
                           isOn: $dockPreviewEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showDockPreview,
                           needsAttention: dockPreviewEnabled && dockPreviewNeedsAttention,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: dockPreviewPermissionAction)
                .onChange(of: dockPreviewEnabled) { _, enabled in
                    DockPreviewService.shared.syncWithPreferences()
                    guard enabled else { return }
                    if !permissions.accessibility {
                        grantAccessibility()
                    } else if !permissions.screenRecording {
                        grantScreenRecording()
                    }
                }
        case .dockClick:
            PanelToggleRow(title: l10n.s.dockClickMinimize,
                           caption: caption(l10n.s.dockClickMinimizeCaption, needsAccessibility: dockClickEnabled),
                           systemImage: "dock.arrow.down.rectangle",
                           isOn: $dockClickEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showDockClick,
                           needsAttention: dockClickEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(dockClickEnabled))
                .onChange(of: dockClickEnabled) { _, enabled in
                    if enabled { dockClickHideEnabled = false }
                    DockClickService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .dockClickHide:
            PanelToggleRow(title: l10n.s.dockClickHide,
                           caption: caption(l10n.s.dockClickHideCaption, needsAccessibility: dockClickHideEnabled),
                           systemImage: "eye.slash",
                           isOn: $dockClickHideEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showDockClickHide,
                           needsAttention: dockClickHideEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(dockClickHideEnabled))
                .onChange(of: dockClickHideEnabled) { _, enabled in
                    if enabled { dockClickEnabled = false }
                    DockClickService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .dockClickCycle:
            PanelToggleRow(title: l10n.s.dockClickCycleWindows,
                           caption: caption(l10n.s.dockClickCycleWindowsCaption, needsAccessibility: dockClickCycleEnabled),
                           systemImage: "dock.rectangle",
                           isOn: $dockClickCycleEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showDockClickCycle,
                           needsAttention: dockClickCycleEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(dockClickCycleEnabled))
                .onChange(of: dockClickCycleEnabled) { _, enabled in
                    DockClickService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .middleClick:
            PanelToggleRow(title: l10n.s.middleClickEnable,
                           caption: middleClickCaption,
                           systemImage: "cursorarrow.click.2",
                           isOn: $middleClickEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showMiddleClick,
                           needsAttention: middleClickEnabled
                               && (!permissions.accessibility || middleClick.touchDeviceMissing),
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(middleClickEnabled))
                .onChange(of: middleClickEnabled) { _, enabled in
                    MiddleClickService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .textSnippets:
            let snippetStrings = FeatureStrings.snippets(l10n.language)
            PanelToggleRow(title: snippetStrings.pageTitle,
                           caption: caption(snippetStrings.enableCaption, needsAccessibility: textSnippetsEnabled),
                           systemImage: "text.append",
                           isOn: $textSnippetsEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showTextSnippets,
                           needsAttention: textSnippetsEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(textSnippetsEnabled),
                           accessoryTitle: textSnippetsEnabled ? snippetStrings.manageButton : nil,
                           accessoryAction: {
                               SettingsRouter.shared.page = .textSnippets
                               appDelegate()?.openSettingsWindow()
                           })
                .onChange(of: textSnippetsEnabled) { _, enabled in
                    TextSnippetService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .notch:
            let text = FeatureStrings.notch(l10n.language)
            PanelToggleRow(title: text.title,
                           caption: text.description,
                           systemImage: "macbook",
                           isOn: $notchEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showNotch,
                           accessoryTitle: l10n.s.menuSettings,
                           accessoryAction: {
                               SettingsRouter.shared.page = .notch
                               appDelegate()?.openSettingsWindow()
                           })
                .onChange(of: notchEnabled) { _, _ in
                    NotchService.shared.syncWithPreferences()
                }
        case .radialMenu:
            let radialStrings = FeatureStrings.radialMenu(l10n.language)
            // Only wheels that press keys for the user (shortcut or media
            // slices) or watch a side button involve Accessibility.
            let needsAccessibility = RadialMenuSupport.needsAccessibility(
                RadialMenuSupport.decodeProfiles(UserDefaults.standard.data(forKey: DefaultsKey.radialMenuProfiles)))
            PanelToggleRow(title: radialStrings.pageTitle,
                           caption: radialMenuEnabled && needsAccessibility && !permissions.accessibility
                               ? missingPermission(l10n.s.permissionAccessibility)
                               : radialStrings.panelCaption,
                           systemImage: "circle.grid.cross",
                           isOn: $radialMenuEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showRadialMenu,
                           needsAttention: radialMenuEnabled && needsAccessibility
                               && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: needsAccessibility
                               ? accessibilityPermissionAction(radialMenuEnabled)
                               : nil,
                           accessoryTitle: radialMenuEnabled ? radialStrings.manageButton : nil,
                           accessoryAction: {
                               SettingsRouter.shared.page = .radialMenu
                               appDelegate()?.openSettingsWindow()
                           })
                .onChange(of: radialMenuEnabled) { _, enabled in
                    RadialMenuService.shared.syncWithPreferences()
                    if needsAccessibility {
                        requestAccessibilityIfNeeded(enabled)
                    }
                }
        case .mouseButtonShortcuts:
            let buttonStrings = FeatureStrings.mouseButtons(l10n.language)
            // Either switch drives the same tap and needs the same grant
            // (issue #1012), so every surface on this row reads them
            // together. Widening one and not the rest is what leaves the
            // row asking for a permission its own button cannot grant.
            let buttonsEngaged = mouseButtonShortcutsEnabled || spacesEnabled
            PanelToggleRow(title: buttonStrings.pageTitle,
                           caption: caption(buttonStrings.panelCaption,
                                            needsAccessibility: buttonsEngaged),
                           systemImage: "button.programmable",
                           isOn: $mouseButtonShortcutsEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showMouseButtonShortcuts,
                           needsAttention: buttonsEngaged && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(buttonsEngaged),
                           accessoryTitle: buttonsEngaged ? buttonStrings.manageButton : nil,
                           accessoryAction: {
                               SettingsRouter.shared.page = .mouse
                               appDelegate()?.openSettingsWindow()
                           })
                .onChange(of: mouseButtonShortcutsEnabled) { _, enabled in
                    MouseButtonShortcutService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .superKey:
            let superKeyStrings = FeatureStrings.superKey(l10n.language)
            let superKeySource = SuperKeySource.sanitized(superKeySourceRaw)
            let keyCaps = SuperKeySupport.modifiers(from: superKeyModifierStorage).keyCaps.joined()
            let modifierCaption = String(
                format: superKeyStrings.panelCaptionFormat,
                superKeyStrings.sourceLabel(superKeySource),
                keyCaps
            )
            // Issue #2896: while the key is on with Accessibility, the
            // Settings link names the mapping. Only the key and its key caps,
            // because the sentence gets cut in a mini button at the panel
            // width in several languages (in Italian the cut hides the key
            // caps). Without Accessibility nothing is mapped yet, so the link
            // keeps Set up… beside the warning, and a switched-off row shows
            // no link, like Text Snippets, Radial Menu and Mouse buttons.
            let mappingLabel = "\(superKeyStrings.sourceLabel(superKeySource)) \(keyCaps)"
            PanelToggleRow(title: superKeyStrings.pageTitle,
                           caption: caption(modifierCaption,
                                            needsAccessibility: superKeyEnabled),
                           systemImage: superKeySource.systemImage,
                           isOn: $superKeyEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showSuperKey,
                           needsAttention: superKeyEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(superKeyEnabled),
                           accessoryTitle: superKeyEnabled
                               ? (permissions.accessibility ? mappingLabel : superKeyStrings.manageButton)
                               : nil,
                           accessoryAction: {
                               SettingsRouter.shared.page = .superKey
                               appDelegate()?.openSettingsWindow()
                           })
                .onChange(of: superKeyEnabled) { _, enabled in
                    SuperKeyService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        case .mouseAcceleration:
            PanelToggleRow(title: l10n.s.mouseAccelerationName,
                           caption: l10n.s.mouseAccelerationCaption,
                           systemImage: "cursorarrow.rays",
                           isOn: $mouseAccelerationDisabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showMouseAcceleration)
                .onChange(of: mouseAccelerationDisabled) { _, _ in
                    MouseAccelerationService.shared.syncWithPreferences()
                }
        case .spacesOrder:
            PanelToggleRow(title: l10n.s.spacesOrderName,
                           caption: l10n.s.spacesOrderCaption,
                           systemImage: "rectangle.split.3x1",
                           isOn: $spacesOrderEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showSpacesOrder)
                .onChange(of: spacesOrderEnabled) { _, _ in
                    SpacesOrderHold.shared.syncWithPreferences()
                }
        case .mouseClickDebounce:
            let debounceStrings = FeatureStrings.mouseClickDebounce(l10n.language)
            PanelToggleRow(title: debounceStrings.title,
                           caption: caption(debounceStrings.caption,
                                            needsAccessibility: mouseClickDebounceEnabled),
                           systemImage: "cursorarrow.click",
                           isOn: $mouseClickDebounceEnabled,
                           isEditing: editing,
                           showsDragHandle: true,
                           visibility: $showMouseClickDebounce,
                           needsAttention: mouseClickDebounceEnabled && !permissions.accessibility,
                           permissionButtonTitle: l10n.s.permissionRequest,
                           permissionAction: accessibilityPermissionAction(mouseClickDebounceEnabled))
                .onChange(of: mouseClickDebounceEnabled) { _, enabled in
                    MouseClickDebounceService.shared.syncWithPreferences()
                    requestAccessibilityIfNeeded(enabled)
                }
        }
    }

    private var middleClickCaption: String {
        guard middleClickEnabled else { return l10n.s.middleClickEnableCaption }
        if !permissions.accessibility { return missingPermission(l10n.s.permissionAccessibility) }
        // Without a readable trackpad, turning off three-finger drag would not help yet.
        if middleClick.touchDeviceMissing { return l10n.s.middleClickNoTrackpad }
        if middleClick.systemDragGestureConflict { return l10n.s.middleClickDragConflict }
        return l10n.s.middleClickEnableCaption
    }

    private func resetPanelDefaults() {
        PanelLayout.resetItemOrder(key: DefaultsKey.panelControlOrder)
        controlOrderRaw = ""
        showScroll = true
        showFocusFollowsMouse = true
        showMouseNavigation = true
        showSwitcher = true
        showCutPaste = true
        showAutoQuit = true
        showShelf = true
        showWindowMaximize = true
        showDockPreview = true
        showKeyDebounce = true
        showDockClick = true
        showDockClickHide = true
        showDockClickCycle = true
        showSpacesOrder = true
        showMiddleClick = true
        showTextSnippets = true
        showRadialMenu = true
        showMouseButtonShortcuts = true
        showSuperKey = true
        showMouseAcceleration = true
        showLinearScroll = true
        showSmoothScroll = true
        showMouseClickDebounce = true
        windowsExpanded = false
        inputExpanded = false
        filesExpanded = false
    }

    private func caption(_ text: String, needsAccessibility: Bool) -> String {
        needsAccessibility && !permissions.accessibility
            ? missingPermission(l10n.s.permissionAccessibility)
            : text
    }

    private func missingPermission(_ name: String) -> String {
        "\(l10n.s.permissionRequired): \(name)"
    }

    private func requestAccessibilityIfNeeded(_ enabled: Bool) {
        guard enabled, !permissions.accessibility else { return }
        grantAccessibility()
    }

    private var keyDebounceCaption: String {
        guard keyDebounceEnabled else { return l10n.s.keyDebounceCaption }
        guard permissions.accessibility else { return missingPermission(l10n.s.permissionAccessibility) }
        let window = Defaults.sanitizedKeyboardDebounceWindow(keyDebounceWindow)
        return "\(l10n.s.keyDebounceGlobalWindow): \(window) ms"
    }

    private var keyDebounceWindowControl: some View {
        Stepper(value: keyDebounceWindowBinding,
                in: Defaults.allowedKeyboardDebounceWindowRange,
                step: Defaults.keyboardDebounceWindowStep) {
            HStack(spacing: DS.Space.xSmall) {
                Text(l10n.s.keyDebounceGlobalWindow)
                    .font(DS.Font.sectionHeader)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text("\(Defaults.sanitizedKeyboardDebounceWindow(keyDebounceWindow)) ms")
                    .font(DS.Font.sectionHeader)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .controlSize(.small)
        .panelSubRowInsets()
    }

    private var keyDebounceWindowBinding: Binding<Int> {
        Binding {
            Defaults.sanitizedKeyboardDebounceWindow(keyDebounceWindow)
        } set: { value in
            keyDebounceWindow = Defaults.sanitizedKeyboardDebounceWindow(value)
            KeyboardDebounceService.shared.syncWithPreferences()
        }
    }

    private var scrollDirectionEnabled: Bool {
        invertVertical || invertHorizontal
    }

    private var scrollDirectionBinding: Binding<Bool> {
        Binding {
            scrollDirectionEnabled
        } set: { enabled in
            invertVertical = enabled
            invertHorizontal = enabled
        }
    }

    private func accessibilityPermissionAction(_ enabled: Bool) -> (() -> Void)? {
        guard enabled, !permissions.accessibility else { return nil }
        return { grantAccessibility() }
    }

    private var switcherShortcutDisplayString: String {
        (GlobalShortcut(storageValue: switcherShortcutStorage) ?? .switcherDefault).displayString
    }

    private var switcherIconRowOption: some View {
        HStack(spacing: DS.Space.small) {
            let title = String(format: l10n.s.switcherIconRowMode, switcherShortcutDisplayString)
            Text(title)
                .font(DS.Font.sectionHeader)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Toggle(title, isOn: $switcherIconRowMode)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .disabled(switcherSimpleMode)
                .accessibilityHint(l10n.s.switcherIconRowModeCaption)
                .onChange(of: switcherIconRowMode) { _, _ in
                    AppSwitcher.shared.syncWithPreferences()
                }
        }
        .help(l10n.s.switcherIconRowModeCaption)
        .panelSubRowInsets()
    }

    private var switcherPermissionAction: (() -> Void)? {
        guard switcherEnabled else { return nil }
        if !permissions.accessibility {
            return { grantAccessibility() }
        }
        if switcherNeedsScreenRecording, !permissions.screenRecording {
            return { grantScreenRecording() }
        }
        return nil
    }

    private var dockPreviewPermissionAction: (() -> Void)? {
        guard dockPreviewEnabled else { return nil }
        if !permissions.accessibility {
            return { grantAccessibility() }
        }
        if !permissions.screenRecording {
            return { grantScreenRecording() }
        }
        return nil
    }

    private func grantAccessibility() {
        Permissions.shared.requestAccessibility()
        Permissions.shared.openAccessibilitySettings()
    }

    private func grantScreenRecording() {
        Permissions.shared.requestScreenRecording()
        Permissions.shared.openScreenRecordingSettings()
    }
}

// Internal (not private): the quick toggles tab builds its rows from the same
// component, so every action row in the panel looks and behaves the same.
struct UtilityActionButton: View {
    let title: String
    let caption: String
    let systemImage: String
    var badge: String? = nil
    var isEditing = false
    var showsDragHandle = false
    var visibility: Binding<Bool>? = nil
    var needsAttention = false
    /// The caption reports something happening now or warns about a side
    /// effect (a recording's time, a failed action, the Finder restarting),
    /// so it stays on the row the way a permission note does. Any other
    /// caption only describes the tool.
    var captionStaysVisible = false
    var permissionButtonTitle: String? = nil
    var permissionAction: (() -> Void)? = nil
    /// The feature's enabled global shortcut, shown as a quiet key hint so
    /// the panel row doubles as a reminder that the keyboard path exists.
    var shortcutHint: String? = nil
    var accessoryTitle: String? = nil
    var accessorySystemImage: String? = nil
    var accessoryAction: (() -> Void)? = nil
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Group {
            if isEditing {
                rowContent(showChevron: false)
                    .panelRowInsets()
            } else if permissionAction != nil || accessoryAction != nil {
                VStack(alignment: .leading, spacing: 7) {
                    if permissionAction != nil {
                        rowContent(showChevron: false)
                    } else {
                        mainButton
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        if permissionAction != nil {
                            permissionButton
                        }
                        accessoryButton
                    }
                    .padding(.leading, 31)
                }
                .panelRowInsets()
            } else {
                Button(action: action) {
                    rowContent(showChevron: true)
                        .panelRowInsets()
                        .background(PanelRowHighlight(isVisible: hovering))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
            }
        }
        .panelRowDescription(showsCaption ? nil : caption)
    }

    /// The panel is where tools are used, and the Features page and Settings
    /// explain them. A plain description waits in the tooltip and the
    /// VoiceOver help, so the list stays one line per tool. It comes back in
    /// edit mode, where deciding what to keep is the whole point.
    private var showsCaption: Bool {
        needsAttention || captionStaysVisible || isEditing
    }

    private var mainButton: some View {
        Button(action: action) {
            rowContent(showChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var accessoryButton: some View {
        if let accessoryTitle, let accessoryAction {
            Button(action: accessoryAction) {
                Label(accessoryTitle, systemImage: accessorySystemImage ?? "clock")
                    .font(DS.Font.panelFloorEmphasis)
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
    }

    private func rowContent(showChevron: Bool) -> some View {
        HStack(spacing: PanelRowMetrics.iconSpacing) {
            if isEditing && showsDragHandle {
                PanelDragHandle()
            }
            Image(systemName: systemImage)
                .font(DS.Font.cardTitle)
                .foregroundStyle(iconColor)
                .frame(width: PanelRowMetrics.iconWidth)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(DS.Font.panelTitle)
                        .foregroundStyle(isHiddenInEditor ? Color.secondary : Color.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let badge {
                        PanelBetaBadge(text: badge)
                    }
                }
                if showsCaption {
                    Text(caption)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(captionColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if isEditing, let visibility {
                if !visibility.wrappedValue {
                    PanelHiddenBadge()
                }
                PanelInlineHideButton(isVisible: visibility)
            } else {
                if let shortcutHint {
                    Text(shortcutHint)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, DS.Space.micro)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                }
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private var permissionButton: some View {
        Button {
            permissionAction?()
        } label: {
            Label(permissionButtonTitle ?? "", systemImage: "hand.raised.fill")
                .font(DS.Font.panelFloorEmphasis)
        }
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }

    private var iconColor: Color {
        if isHiddenInEditor { return .secondary }
        return needsAttention ? .orange : .accentColor
    }

    private var captionColor: Color {
        if isHiddenInEditor { return Color.secondary.opacity(0.55) }
        return needsAttention ? .orange : .secondary
    }

    private var isHiddenInEditor: Bool {
        isEditing && visibility?.wrappedValue == false
    }
}


/// Shared switch row used by Quick Controls and Quick toggles.
struct PanelToggleRow: View {
    let title: String
    let caption: String
    let systemImage: String
    @Binding var isOn: Bool
    var badge: String? = nil
    var isEditing = false
    var showsDragHandle = false
    var visibility: Binding<Bool>? = nil
    var isActive = false
    var activeText: String? = nil
    var needsAttention = false
    var permissionButtonTitle: String? = nil
    var permissionAction: (() -> Void)? = nil
    /// Optional inline action under the title (e.g. "Open the shelf (3)"),
    /// shown only outside edit mode.
    var accessoryTitle: String? = nil
    var accessoryAction: (() -> Void)? = nil

    var body: some View {
        rowContent
            .panelRowInsets()
            .panelRowDescription(showsCaption ? nil : caption)
    }

    /// Only a problem to fix is spelled out on the row, and every description
    /// in edit mode. Otherwise what the switch does is the tooltip, like on
    /// every other panel row.
    private var showsCaption: Bool {
        needsAttention || isEditing
    }

    private var rowContent: some View {
        HStack(spacing: PanelRowMetrics.iconSpacing) {
            if isEditing && showsDragHandle {
                PanelDragHandle()
            }
            Image(systemName: systemImage)
                .font(DS.Font.cardTitle)
                .foregroundStyle(iconColor)
                .frame(width: PanelRowMetrics.iconWidth)
            VStack(alignment: .leading, spacing: DS.Space.micro) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(DS.Font.panelTitle)
                        .foregroundStyle(isHiddenInEditor ? Color.secondary : Color.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let badge {
                        PanelBetaBadge(text: badge)
                    }
                }
                if showsCaption {
                    Text(caption)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(captionColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isActive, let activeText {
                    Label(activeText, systemImage: "checkmark.circle.fill")
                        .font(DS.Font.sectionHeader)
                        .foregroundStyle(.green)
                        .lineLimit(1)
                }
                if needsAttention, let permissionAction {
                    Button {
                        permissionAction()
                    } label: {
                        Label(permissionButtonTitle ?? "", systemImage: "hand.raised.fill")
                            .font(DS.Font.panelFloorEmphasis)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
                if !isEditing, let accessoryTitle, let accessoryAction {
                    Button {
                        accessoryAction()
                    } label: {
                        Label(accessoryTitle, systemImage: "arrow.up.forward.square")
                            .font(DS.Font.panelFloorEmphasis)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            Spacer(minLength: 0)
            trailingControl
        }
    }

    @ViewBuilder
    private var trailingControl: some View {
        if isEditing, let visibility {
            if !visibility.wrappedValue {
                PanelHiddenBadge()
            }
            PanelInlineHideButton(isVisible: visibility)
        } else {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .controlSize(.small)
                .toggleStyle(.switch)
                .accessibilityHint(showsCaption ? "" : caption)
        }
    }

    private var iconColor: Color {
        if isHiddenInEditor { return .secondary }
        if needsAttention { return .orange }
        return isOn ? .accentColor : .secondary
    }

    private var captionColor: Color {
        if isHiddenInEditor { return Color.secondary.opacity(0.55) }
        return needsAttention ? .orange : .secondary
    }

    private var isHiddenInEditor: Bool {
        isEditing && visibility?.wrappedValue == false
    }
}

// MARK: - Grouped rows

/// Spacing shared by the rows inside a `PanelRowGroup`. The insets match
/// the padding of the other panel cards, so a row's text lines up with
/// them, and separators start under the titles rather than the icons.
enum PanelRowMetrics {
    static let iconWidth: CGFloat = 22
    static let iconSpacing: CGFloat = DS.Space.medium
    static let dragHandleWidth: CGFloat = 16

    static func horizontalInset(island: Bool) -> CGFloat { island ? DS.Space.medium : DS.Space.medium }

    static func verticalInset(island: Bool) -> CGFloat { island ? DS.Space.small : DS.Space.small }

    static func separatorInset(island: Bool) -> CGFloat {
        horizontalInset(island: island) + iconWidth + iconSpacing
    }
}

/// One card for a list of panel rows, split by hairlines the way the mixer
/// lists its apps: a long list reads as one block instead of a stack of
/// separate boxes, and every row stays its own target.
struct PanelRowGroup<Item: Hashable, Row: View>: View {
    let items: [Item]
    /// Edit mode puts a drag handle before every icon, so the separators
    /// move over with the titles.
    var showsDragHandles = false
    @ViewBuilder let row: (Item) -> Row
    @Environment(\.notchPresentation) private var notchPresentation

    var body: some View {
        if !items.isEmpty {
            rows
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element) { index, item in
                if index > 0 {
                    Divider()
                        .padding(.leading, PanelRowMetrics.separatorInset(island: notchPresentation)
                                    + (showsDragHandles ? PanelRowMetrics.dragHandleWidth + PanelRowMetrics.iconSpacing : 0))
                        .padding(.trailing, PanelRowMetrics.horizontalInset(island: notchPresentation))
                        .accessibilityHidden(true)
                }
                row(item)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelCard(interactive: false, padded: false)
    }
}

/// The hover fill of a tappable row, inset from the group's edges so it
/// never crosses the rounded corners of the card around it.
struct PanelRowHighlight: View {
    let isVisible: Bool
    @Environment(\.notchPresentation) private var notchPresentation

    var body: some View {
        RoundedRectangle(cornerRadius: notchPresentation ? DS.Radius.card : 7, style: .continuous)
            .fill((notchPresentation ? Color.white : Color.primary)
                .opacity(isVisible ? (notchPresentation ? 0.08 : 0.06) : 0))
            .padding(notchPresentation ? DS.Space.xxSmall : 3)
    }
}

private struct PanelRowInsets: ViewModifier {
    @Environment(\.notchPresentation) private var notchPresentation

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, PanelRowMetrics.horizontalInset(island: notchPresentation))
            .padding(.vertical, PanelRowMetrics.verticalInset(island: notchPresentation))
    }
}

private struct PanelSubRowInsets: ViewModifier {
    @Environment(\.notchPresentation) private var notchPresentation

    func body(content: Content) -> some View {
        content
            .padding(.leading, PanelRowMetrics.separatorInset(island: notchPresentation))
            .padding(.trailing, PanelRowMetrics.horizontalInset(island: notchPresentation))
            .padding(.bottom, PanelRowMetrics.verticalInset(island: notchPresentation))
    }
}

extension View {
    /// The padding a row gets inside a `PanelRowGroup`.
    func panelRowInsets() -> some View {
        modifier(PanelRowInsets())
    }

    /// An option that belongs to the row above it, such as the switcher's
    /// large icons, lined up under that row's title.
    func panelSubRowInsets() -> some View {
        modifier(PanelSubRowInsets())
    }

    /// A row's description as its tooltip, and through it the VoiceOver
    /// help, whenever the row does not print it. An empty help keeps the
    /// row one view while its caption comes and goes, so a switch that turns
    /// on into a permission note is not rebuilt mid-animation.
    func panelRowDescription(_ description: String?) -> some View {
        help(description ?? "")
    }
}

/// A small "Beta" pill, used to flag a control as still experimental. The
/// popover draws it in the panel accent with no outline; the island keeps
/// the orange pill.
struct PanelBetaBadge: View {
    let text: String
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var accent

    var body: some View {
        let hud = !notchPresentation
        let tint = hud ? accent : Color.orange
        Text(text.uppercased())
            .font(DS.Font.panelFloorEmphasis)
            .tracking(0.4)
            .foregroundStyle(tint)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(
                Capsule(style: .continuous).fill(tint.opacity(hud ? 0.14 : 0.16))
            )
            .overlay(
                Capsule(style: .continuous).strokeBorder(tint.opacity(hud ? 0 : 0.35), lineWidth: 0.5)
            )
            .accessibilityLabel(text)
    }
}

// MARK: - Overlay scroll container

/// A vertical scroll container that always uses an overlay scroller, so it never
/// reserves a legacy gutter on the right (which, when the system is set to always
/// show scroll bars, would push the fixed-width panel content off-center). The
/// content is pinned to the full width and reports its natural height back after
/// every layout pass, so the popover sizes itself to fit and only scrolls once the
/// content is taller than the screen.
private struct OverlayScrollView<Content: View>: NSViewRepresentable {
    @Binding var measuredHeight: CGFloat
    let content: Content

    init(measuredHeight: Binding<CGFloat>, @ViewBuilder content: () -> Content) {
        _measuredHeight = measuredHeight
        self.content = content()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder

        let host = HeightReportingHostingView(rootView: content)
        host.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = host
        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            host.topAnchor.constraint(equalTo: clip.topAnchor),
            host.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
            host.widthAnchor.constraint(equalTo: clip.widthAnchor),
        ])
        context.coordinator.host = host
        installReporter(on: host)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        scroll.scrollerStyle = .overlay
        guard let host = context.coordinator.host else { return }
        host.rootView = content
        installReporter(on: host)               // re-bind to the latest measuredHeight
        let h = host.fittingSize.height          // catch content changes with no new layout pass
        if h > 1, abs(h - measuredHeight) > 0.5 {
            DispatchQueue.main.async { measuredHeight = h }
        }
    }

    /// Wire the hosting view to report its natural height into `measuredHeight`
    /// after every AppKit layout pass — including the frames of a collapse/expand
    /// animation — so the popover tracks the real content height instead of a
    /// single stale reading taken when SwiftUI happened to re-run updateNSView.
    /// The 0.5pt guard also breaks the measure → resize → measure feedback loop.
    private func installReporter(on host: HeightReportingHostingView<Content>) {
        let binding = $measuredHeight
        host.onLayout = { [weak host] in
            guard let host else { return }
            let h = host.fittingSize.height
            guard h > 1, abs(h - binding.wrappedValue) > 0.5 else { return }
            DispatchQueue.main.async { binding.wrappedValue = h }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var host: HeightReportingHostingView<Content>? }
}

/// An `NSHostingView` that fires `onLayout` after each AppKit layout pass. The
/// island uses it because collapsing or expanding a section flips state inside
/// this view's own SwiftUI graph and never re-runs the surrounding `updateNSView`
/// — so the height has to be read from here, where the change actually lands.
private final class HeightReportingHostingView<Content: View>: NSHostingView<Content> {
    var onLayout: (() -> Void)?

    required init(rootView: Content) {
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        onLayout?()
    }
}

// MARK: - Popover pages

/// One full page of the popover: a tab, or the detail of one reading.
private enum PanelPage: Hashable {
    case section(PanelSectionID)
    case metric(MetricDetailKind)
}

/// What a page's content takes from the panel. The content is handed to its
/// host again only when one of these changes.
private struct PanelPageInputs: Equatable {
    var accent: String
    /// The "show in panel" toggles and other switches the content branches on.
    var shown: [Bool]
    var popoverIsVisible: Bool
}

/// What the list of tabs depends on.
private struct PanelTabsKey: Equatable {
    var order: String
    var shown: [Bool]
    var features: Int
    var forced: PanelSectionID?
}

/// Transition bookkeeping that never needs to redraw anything by itself.
@MainActor
private final class PanelPager {
    let stack = PanelPageStackView()
    var tabs: (key: PanelTabsKey, sections: [PanelSectionID])?
    /// Every page built so far, showing or not.
    var hosts: [PanelPage: PanelPageHost] = [:]
    /// The page the popover's height was last set for.
    var settledPage: PanelPage?
    var direction: CGFloat = 1
    /// Set by a committed swipe, used by the switch it causes.
    var swipeDirection: CGFloat?
    /// Until when the popover's height is still springing.
    var movingUntil: TimeInterval = 0
    var warming: DispatchWorkItem?
    var sampling: DispatchWorkItem?
    var focusing: DispatchWorkItem?
}

/// The popover's height while it moves. SwiftUI must not animate it: AppKit
/// lays the popover out until its size stops changing, and an animated height
/// is a new one on every pass, so a growing popover held the main thread for
/// the rest of the animation. A display link sets one height per frame, and
/// only the frame around the panel observes it.
@MainActor
private final class PanelHeight: NSObject, ObservableObject {
    static let duration = 0.3

    /// The page height the popover is sized for.
    var content: CGFloat = 0
    /// The panel's height on its way to its resting one; nil at rest.
    private(set) var moving: CGFloat?
    private var target: CGFloat = 0
    /// Distance to the target and its rate, in points and seconds.
    private var distance: Double = 0
    private var velocity: Double = 0
    private var link: CADisplayLink?
    private var lastTime: CFTimeInterval = 0

    /// Shows the resting height now.
    func rest() {
        stop()
        objectWillChange.send()
    }

    /// Springs to `target`, keeping the speed of a move under way.
    func spring(from height: CGFloat, to target: CGFloat, on screen: NSScreen?) {
        guard abs(target - height) >= 1, let screen = screen ?? NSScreen.main else {
            rest()
            return
        }
        self.target = target
        distance = Double(height - target)
        objectWillChange.send()
        moving = height
        guard link == nil else { return }
        velocity = 0
        lastTime = 0
        // The first step waits until the new page has been laid out, so the
        // two never share one pass.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.moving != nil, self.link == nil else { return }
            self.start(on: screen)
        }
    }

    private func start(on screen: NSScreen) {
        let link = screen.displayLink(target: self, selector: #selector(step))
        // Resizing a popover costs AppKit most of a 120 Hz frame. At 60 every
        // step is on time, and the pages, which are layers, still run at 120.
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func stop() {
        link?.invalidate()
        link = nil
        moving = nil
    }

    /// Critically damped, solved exactly, so a late frame lands where it
    /// should.
    @objc private func step(_ link: CADisplayLink) {
        let time = lastTime == 0 ? link.targetTimestamp - link.timestamp : link.targetTimestamp - lastTime
        lastTime = link.targetTimestamp
        let rate = 2 * Double.pi / Self.duration
        let push = velocity + rate * distance
        let decay = exp(-rate * max(0, time))
        distance = (distance + push * time) * decay
        velocity = push * decay - rate * distance
        guard abs(distance) >= 0.5 || abs(velocity) >= 20 else {
            rest()
            return
        }
        let height = target + CGFloat(distance)
        // The panel sits on whole points; between two there is nothing to do.
        guard height.rounded() != moving?.rounded() else { return }
        objectWillChange.send()
        moving = height
    }
}

/// Opens the tab that takes the keyboard focus. The focus is read in here so
/// that moving it does not run the whole panel's body a second time.
private struct PanelFocusFollower: ViewModifier {
    let focus: FocusState<PanelSectionID?>.Binding
    let open: (PanelSectionID) -> Void

    func body(content: Content) -> some View {
        content.onChange(of: focus.wrappedValue) { _, section in
            if let section { open(section) }
        }
    }
}

/// A page's content at its natural height, reported as it changes.
private struct PanelPageRoot: View {
    let content: AnyView
    let onHeightChange: (CGFloat) -> Void

    var body: some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeightChange($0) }
            // Holds the content to the top in a frame that trails its height.
            .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// A page's scroll view and hosting view, kept for as long as the tab exists.
/// Pages slide and fade as layers, so a switch redraws neither of them.
@MainActor
private final class PanelPageHost {
    /// Until everything a switch moves has come to rest.
    static let transition: TimeInterval = 0.35

    let page: PanelPage
    let scroll = PanelPageScrollView()
    var onHeightChange: (() -> Void)?
    private(set) var inputs: PanelPageInputs
    /// The content's natural height; an empty page keeps its last one, or its
    /// usual one.
    private(set) var height: CGFloat
    /// How much of the page the screen has room for; the rest scrolls.
    var tallest: CGFloat = .infinity {
        didSet { if tallest != oldValue { layOut() } }
    }
    private(set) var leaveSerial = 0
    private let controller: NSHostingController<PanelPageRoot>
    private let report: (CGFloat) -> Void
    private let width: CGFloat

    var isLeaving: Bool { scroll.isLeaving }

    init(page: PanelPage, content: AnyView, inputs: PanelPageInputs, width: CGFloat, estimate: CGFloat) {
        final class Relay { weak var host: PanelPageHost? }
        let relay = Relay()
        self.page = page
        self.inputs = inputs
        self.width = width
        height = estimate
        report = { height in
            // After this layout pass, never inside it.
            DispatchQueue.main.async { relay.host?.heightReported(height) }
        }
        controller = NSHostingController(rootView: PanelPageRoot(content: content, onHeightChange: report))
        // The panel sets the size itself; constraints would measure the page
        // several times over in every layout pass.
        controller.sizingOptions = []
        controller.safeAreaRegions = []
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.automaticallyAdjustsContentInsets = false
        scroll.wantsLayer = true
        scroll.documentView = controller.view
        layOut()
        relay.host = self
        measure()
    }

    func update(_ content: AnyView, inputs: PanelPageInputs) {
        self.inputs = inputs
        controller.rootView = PanelPageRoot(content: content, onHeightChange: report)
    }

    /// Reads the content's height now instead of after the next layout pass.
    func measure() {
        let natural = controller.sizeThatFits(in: CGSize(width: width, height: 0)).height
        if natural > 1 { height = natural }
        layOut()
    }

    /// Lays the page out ahead of its first visit.
    func warm() {
        controller.view.layoutSubtreeIfNeeded()
    }

    private func heightReported(_ natural: CGFloat) {
        guard natural > 1, abs(natural - height) > 0.5 else { return }
        height = natural
        layOut()
        onHeightChange?()
    }

    private func layOut() {
        // The user's scroll bar setting can put the legacy style back.
        if scroll.scrollerStyle != .overlay { scroll.scrollerStyle = .overlay }
        let viewport = CGSize(width: width, height: min(height, tallest))
        if scroll.frame.size != viewport { scroll.setFrameSize(viewport) }
        let content = CGRect(x: 0, y: 0, width: width, height: height)
        if controller.view.frame != content { controller.view.frame = content }
    }

    // MARK: Motion

    /// Slides in from `offset`. A page still on its way out turns around from
    /// where it is.
    func enter(from offset: CGFloat, interrupting: Bool, reduceMotion: Bool) {
        let start = interrupting ? shownOffset : (reduceMotion ? 0 : offset)
        let opacity = interrupting ? shownOpacity : 0
        rest()
        animate("transform.translation.x", from: start, to: 0)
        if reduceMotion {
            fade(from: opacity, to: 1, duration: 0.2, timing: .easeInEaseOut)
        } else {
            animate("opacity", from: opacity, to: 1)
        }
    }

    /// Slides out and fades, faster than the next page lands, so the two are
    /// never both readable. The page stays unseen until it is detached.
    func leave(by travel: CGFloat, reduceMotion: Bool) {
        scroll.isLeaving = true
        leaveSerial += 1
        let start = shownOffset - scroll.frame.minX
        animate("transform.translation.x", from: start, to: reduceMotion ? start : start - travel, holds: true)
        fade(from: shownOpacity, to: 0, duration: reduceMotion ? 0.2 : 0.15,
             timing: reduceMotion ? .easeInEaseOut : .easeOut)
    }

    /// In place, with nothing in motion.
    func rest() {
        scroll.isLeaving = false
        leaveSerial += 1
        scroll.layer?.removeAllAnimations()
        scroll.setFrameOrigin(.zero)
        scroll.alphaValue = 1
    }

    /// Follows the fingers during a swipe, dimming a little on the way.
    func drag(to offset: CGFloat) {
        scroll.layer?.removeAnimation(forKey: "transform.translation.x")
        scroll.setFrameOrigin(CGPoint(x: offset, y: 0))
        scroll.alphaValue = 1 - min(0.25, abs(offset) / width * 0.6)
    }

    func release(reduceMotion: Bool) {
        let start = scroll.frame.minX, opacity = scroll.alphaValue
        guard start != 0 else { return }
        rest()
        guard !reduceMotion else { return }
        animate("transform.translation.x", from: start, to: 0)
        animate("opacity", from: opacity, to: 1)
    }

    private var shownOffset: CGFloat {
        let moved = scroll.layer?.presentation()?.value(forKeyPath: "transform.translation.x") as? CGFloat
        return scroll.frame.minX + (moved ?? 0)
    }

    private var shownOpacity: CGFloat {
        CGFloat(scroll.layer?.presentation()?.opacity ?? Float(scroll.alphaValue))
    }

    private func animate(_ keyPath: String, from start: CGFloat, to end: CGFloat, holds: Bool = false) {
        let spring = CASpringAnimation(perceptualDuration: PanelHeight.duration, bounce: 0)
        spring.keyPath = keyPath
        spring.fromValue = start
        spring.toValue = end
        spring.duration = spring.settlingDuration
        add(spring, holds: holds)
    }

    private func fade(from start: CGFloat, to end: CGFloat, duration: TimeInterval, timing: CAMediaTimingFunctionName) {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = start
        fade.toValue = end
        fade.duration = duration
        fade.timingFunction = CAMediaTimingFunction(name: timing)
        add(fade, holds: end == 0)
    }

    private func add(_ animation: CABasicAnimation, holds: Bool) {
        if holds {
            animation.fillMode = .forwards
            animation.isRemovedOnCompletion = false
        }
        scroll.layer?.add(animation, forKey: animation.keyPath)
    }
}

private final class PanelPageScrollView: NSScrollView {
    /// On its way out: seen for a moment longer, but no longer there to click
    /// or to be read out.
    var isLeaving = false {
        didSet { if isLeaving != oldValue { setAccessibilityHidden(isLeaving) } }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        isLeaving ? nil : super.hitTest(point)
    }
}

/// Holds the page showing, plus any page still fading out, pinned to the top
/// while the popover's edge moves over them.
private final class PanelPageStackView: NSView {
    private(set) var pages: [PanelPageHost] = []
    var tallest: CGFloat = .infinity {
        didSet { if tallest != oldValue { pages.forEach { $0.tallest = tallest } } }
    }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        clipsToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    /// Puts a page on top; returns whether it was already there.
    @discardableResult
    func attach(_ page: PanelPageHost) -> Bool {
        page.tallest = tallest
        if pages.contains(where: { $0 === page }) { return true }
        pages.append(page)
        addSubview(page.scroll)
        return false
    }

    func detach(_ page: PanelPageHost) {
        pages.removeAll { $0 === page }
        page.scroll.removeFromSuperview()
        page.rest()
    }
}

private struct PanelPageStack: NSViewRepresentable {
    let stack: PanelPageStackView
    let tallest: CGFloat
    /// The page of the first layout, before the panel appears.
    let first: () -> PanelPageHost

    func makeNSView(context: Context) -> PanelPageStackView {
        stack.tallest = tallest
        if stack.pages.isEmpty { stack.attach(first()) }
        return stack
    }

    func updateNSView(_ stack: PanelPageStackView, context: Context) {
        stack.tallest = tallest
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: PanelPageStackView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 0, height: 0))
    }
}

/// The popover's height, always on a whole point, so the window follows it
/// without its fixed top edge ever landing between two pixels.
private struct PanelHeightFrame: ViewModifier {
    let width: CGFloat
    @ObservedObject var popover: PanelHeight
    let resting: () -> CGFloat

    func body(content: Content) -> some View {
        content.frame(width: width, height: (popover.moving ?? resting()).rounded(), alignment: .top)
    }
}

private struct MenuPanelHeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private extension View {
    func reportHeight(_ height: Binding<CGFloat>) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(key: MenuPanelHeightPreferenceKey.self,
                                       value: proxy.size.height)
            }
        )
        .onPreferenceChange(MenuPanelHeightPreferenceKey.self) { value in
            guard abs(value - height.wrappedValue) > 0.5 else { return }
            DispatchQueue.main.async {
                height.wrappedValue = value
            }
        }
    }
}

private extension UpdateService.State {
    var showsMenuPanelBanner: Bool {
        switch self {
        case .available, .downloading, .installing:
            return true
        default:
            return false
        }
    }
}

// MARK: - Update banner

/// Discreet "update available" row shown above everything when a newer release
/// is found. Tapping it installs the update (which quits and relaunches).
struct UpdateBanner: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var updates = UpdateService.shared

    var body: some View {
        switch updates.state {
        case let .available(version):
            let isBeta = UpdateServiceSupport.SemanticVersion(raw: version)?.isPrerelease ?? false
            let tintColor: Color = isBeta ? .orange : .accentColor

            Button {
                appDelegate()?.showUpdatePreview()
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(DS.Font.cardTitle)
                        .foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(l10n.s.updateBannerTitle)
                            .font(DS.Font.panelTitle)
                            .foregroundStyle(.white)
                        // The title above already says an update is waiting,
                        // so this line carries the version instead of saying
                        // the same words a second time.
                        Text("\(l10n.s.versionPrefix) \(version)")
                            .font(DS.Font.panelFloor)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    Spacer()
                    Text(l10n.s.updateBannerAction)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(tintColor)
                        .padding(.horizontal, DS.Space.rowIconGap)
                        .padding(.vertical, DS.Space.xxSmall)
                        .background(Capsule().fill(.white))
                }
                .padding(.horizontal, DS.Space.medium)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                        .fill(tintColor)
                )
            }
            .buttonStyle(.plain)
        case let .downloading(progress):
            progressRow(l10n.s.updateDownloading, fraction: progress)
        case .installing:
            progressRow(l10n.s.updateInstalling)
        default:
            EmptyView()
        }
    }

    /// With a known fraction the row shows a real bar and percentage; while
    /// the size is unknown (or for the install step) it keeps the spinner.
    private func progressRow(_ text: String, fraction: Double? = nil) -> some View {
        HStack(spacing: DS.Space.small) {
            if fraction == nil {
                ProgressView().controlSize(.small)
            }
            Text(text).font(DS.Font.sectionHeader)
            if let fraction {
                ProgressView(value: fraction)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                Text("\(Int(fraction * 100))%")
                    .font(DS.Font.sectionHeader.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Spacer()
            }
        }
        .padding(.horizontal, DS.Space.medium)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
    }
}

// MARK: - Keep awake

struct KeepAwakeCard: View {
    private enum OptionsTab: Hashable {
        case rules
        case icon
    }

    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var awake = KeepAwakeManager.shared
    @ObservedObject private var permissions = Permissions.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(DefaultsKey.defaultDuration) private var defaultDuration: Int = 0
    @AppStorage(DefaultsKey.keepAwakeAutoStart) private var keepAwakeAutoStart = false
    @AppStorage(DefaultsKey.keepAwakeAllowDisplaySleep) private var keepAwakeAllowDisplaySleep = false
    @AppStorage(DefaultsKey.keepAwakeExternalDisplay) private var keepAwakeExternalDisplay = false
    @AppStorage(DefaultsKey.keepAwakeConnectedToPower) private var keepAwakeConnectedToPower = false
    @AppStorage(DefaultsKey.keepAwakeRunningApps) private var keepAwakeRunningApps = false
    @AppStorage(DefaultsKey.keepAwakePauseWhenLocked) private var keepAwakePauseWhenLocked = false
    @AppStorage(DefaultsKey.keepAwakeIconTint) private var keepAwakeIconTint = KeepAwakeIconTint.orange.rawValue
    @AppStorage(DefaultsKey.keepAwakeActiveIcon) private var keepAwakeActiveIcon = KeepAwakeActiveIcon.vorssaint.rawValue
    @AppStorage(DefaultsKey.keepAwakeMouseJiggleEnabled) private var keepAwakeMouseJiggle = false
    @AppStorage(DefaultsKey.keepAwakeMouseJiggleInterval) private var keepAwakeMouseJiggleInterval = 5
    @State private var optionsExpanded = false
    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    /// Longest remaining time seen this session, so the cooldown arc stays 0...1 after extensions.
    @State private var heroTotalSeconds: TimeInterval = 0
    @State private var countdownHovering = false
    @State private var countdownScrollAccum: CGFloat = 0
    @State private var countdownScrollMonitor: Any?
    @State private var optionsTab: OptionsTab = .rules
    /// The last started end time, which the popover opens on.
    @AppStorage(DefaultsKey.keepAwakeUntilTime) private var savedUntilTime = 0.0
    /// An edit not started yet; only starting saves it, so the switch keeps
    /// restarting the session that actually ran.
    @State private var untilDraft: Date?
    /// The `KeepAwakeDial` stop under the dragged gauge pointer, until release.
    @State private var dialDrag: Int?

    /// Only the hour and minute matter; `resolvedUntilDate` picks the next one.
    private var untilTime: Binding<Date> {
        Binding(
            get: {
                untilDraft ?? (savedUntilTime > 0 ? Date(timeIntervalSinceReferenceDate: savedUntilTime)
                    : Date().addingTimeInterval(3600))
            },
            set: { untilDraft = $0 }
        )
    }
    var collapsible = true

    private var heroTint: Color {
        awake.isActive ? PanelPalette.awakeActive(for: colorScheme) : PanelPalette.awakeIdle(for: colorScheme)
    }

    var body: some View {
        PanelSection(.keepAwake, title: l10n.s.keepAwakeTitle, collapsible: collapsible) {
            VStack(alignment: .leading, spacing: DS.Space.small) {
                if notchPresentation {
                    heroStatusCard
                } else {
                    popoverHero
                }

                VStack(alignment: .leading, spacing: DS.Space.rowIconGap) {
                    // The popover sets the length on the gauge instead.
                    if notchPresentation {
                        durationPadGrid
                        behaviorTiles
                    }

                    TimelineView(.periodic(from: .now, by: 30)) { _ in
                        if let percent = awake.batteryProtectionPercent() {
                            batteryNoteView(percent)
                        }
                    }

                    if notchPresentation {
                        Divider()
                    }
                    optionsDisclosure
                }
                .panelCard()
            }
            .overlay {
                if optionsExpanded {
                    PanelDetailCover(title: l10n.s.keepAwakeOptions,
                                     onClose: { optionsExpanded = false }) {
                        optionsCoverContent
                    }
                }
            }
        }
        .onAppear { syncHeroTotal() }
        .onChange(of: awake.endDate) { _, _ in syncHeroTotal() }
        .onChange(of: awake.sessionMinutes) { _, _ in
            heroTotalSeconds = 0
            syncHeroTotal()
        }
        .onDisappear { removeCountdownScrollMonitor() }
        .onAppear {
            defaultDuration = Defaults.sanitizedDefaultDuration(defaultDuration)
            keepAwakeIconTint = Defaults.sanitizedKeepAwakeIconTint(keepAwakeIconTint).rawValue
            keepAwakeActiveIcon = Defaults.sanitizedKeepAwakeActiveIcon(keepAwakeActiveIcon).rawValue
            keepAwakeMouseJiggleInterval = Defaults.sanitizedKeepAwakeMouseJiggleInterval(keepAwakeMouseJiggleInterval)
        }
    }

    private var heroStatusCard: some View {
        let tint = heroTint
        let cardRadius = notchPresentation ? 18 : DS.Radius.card
        let shape = RoundedRectangle(cornerRadius: cardRadius, style: .continuous)

        return VStack(alignment: .leading, spacing: DS.Space.small) {
            HStack(spacing: DS.Space.medium) {
                heroBeacon(tint: tint)

                heroStatusText(tint: tint)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Toggle(l10n.s.keepAwakeTitle, isOn: activeBinding)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }

            if awake.isActive, awake.endDate != nil {
                HStack(spacing: DS.Space.xSmall) {
                    ForEach([15, 30, 60], id: \.self) { minutes in
                        Button("+" + DurationPicker.shortTitle(for: minutes, l10n.s, l10n.language)) {
                            awake.extend(minutes: minutes)
                        }
                        .buttonStyle(KeepAwakeChipStyle(compact: true))
                    }
                }
            }
        }
        .padding(DS.Space.medium)
        .background {
            if awake.isActive {
                RadialGradient(
                    colors: [
                        tint.opacity(0.12),
                        tint.opacity(0.03),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 4,
                    endRadius: 210
                )
                .clipShape(shape)
            }
        }
        .overlay {
            if notchPresentation {
                HUDCornerReticle(color: tint.opacity(0.28), length: 6, inset: 9)
            }
        }
        .panelCard(interactive: false, padded: false)
        .help(heroTooltip)
        .accessibilityHint(heroTooltip)
    }

    // MARK: Popover hero

    private var popoverHero: some View {
        VStack(spacing: DS.Space.heroGap) {
            heroGauge
                .onHover { inside in
                    countdownHovering = inside
                    if inside {
                        installCountdownScrollMonitor()
                    } else {
                        removeCountdownScrollMonitor()
                    }
                }

            PanelMetaGrid(items: metaItems)
        }
        .frame(maxWidth: .infinity)
        .padding(DS.Space.medium)
        .panelCard(interactive: false, padded: false)
        .help(heroTooltip)
    }

    /// One gauge in every state, so a drag keeps its view while the readout
    /// switches. It ticks once a second only while a timed session runs, the
    /// popover is on screen and no drag is under way.
    private var heroGauge: some View {
        let ticking = panelFocus.popoverIsVisible && awake.isActive && awake.endDate != nil && dialDrag == nil
        return TimelineView(.animation(minimumInterval: 1, paused: !ticking)) { _ in
            let reading = dialReading
            gaugeView(value: reading.value, isOn: reading.isOn, readout: reading.readout, tint: reading.tint)
        }
    }

    private var dialReading: (value: Double?, isOn: Bool, readout: String?, tint: Color?) {
        if let index = dialDrag {
            let fraction = KeepAwakeDial.stops[index].fraction
            return (fraction, index > 0, dialLabel(index), PanelGaugeRamp.color(for: fraction))
        }
        guard awake.isActive else { return (nil, false, nil, nil) }
        guard let end = awake.endDate else { return (1, true, "∞", PanelGaugeRamp.color(for: 1)) }
        let fraction = KeepAwakeDial.fraction(minutes: end.timeIntervalSinceNow / 60)
        return (fraction, true, Self.countdownText(until: end), PanelGaugeRamp.color(for: fraction))
    }

    /// A tap toggles the session; dragging the pointer picks its length, and
    /// the longer the pick the hotter the dial runs (green to amber to red).
    /// A running session keeps that color at the same needle position.
    private func gaugeView(value: Double?, isOn: Bool, readout: String?, tint: Color?) -> some View {
        HeroGauge(value: value,
                  isOn: isOn,
                  readout: readout,
                  caption: dialDrag.map(dialCaption) ?? popoverHeroCaption,
                  scale: ("0", "∞"),
                  tint: tint,
                  readoutTint: tint,
                  marks: KeepAwakeDial.marks,
                  accessibilityLabel: l10n.s.keepAwakeTitle,
                  accessibilityValue: readout ?? hudStrings.off,
                  action: { activeBinding.wrappedValue.toggle() },
                  drag: HeroGauge.Drag(changed: dragDial, ended: commitDial),
                  adjust: adjustDial)
    }

    private func dialLabel(_ index: Int) -> String {
        guard let minutes = KeepAwakeDial.stops[index].minutes else { return hudStrings.off.uppercased() }
        return DurationPicker.shortTitle(for: minutes, l10n.s, l10n.language).uppercased()
    }

    /// The end time the dragged length gives. Off and ∞ keep a blank line, so
    /// the number does not jump at the ends of the scale.
    private func dialCaption(_ index: Int) -> String {
        guard let minutes = KeepAwakeDial.stops[index].minutes, minutes > 0 else { return "\u{00A0}" }
        let end = Date().addingTimeInterval(TimeInterval(minutes) * 60)
        return "\(hudStrings.ends) \(end.formatted(date: .omitted, time: .shortened))"
    }

    private func dragDial(_ fraction: Double) {
        let index = KeepAwakeDial.stop(at: fraction, current: dialDrag)
        guard index != dialDrag else { return }
        if KeepAwakeDial.stops[index].major {
            PanelHaptics.align()
        } else {
            PanelHaptics.detent()
        }
        dialDrag = index
    }

    private func commitDial() {
        guard let index = dialDrag else { return }
        dialDrag = nil
        PanelHaptics.tap()
        startDial(index)
    }

    /// Moves the session one dial stop up or down (VoiceOver).
    private func adjustDial(_ direction: Int) {
        let stops = KeepAwakeDial.stops
        var index = 0
        if awake.isActive {
            let position = awake.endDate.map { KeepAwakeDial.fraction(minutes: $0.timeIntervalSinceNow / 60) } ?? 1
            index = KeepAwakeDial.nearestStop(to: position)
        }
        let next = min(stops.count - 1, max(0, index + direction))
        guard next != index else { return }
        startDial(next)
    }

    /// Starts or restarts the session at a stop's length; off stops it.
    private func startDial(_ index: Int) {
        guard let minutes = KeepAwakeDial.stops[index].minutes else {
            if awake.isActive { awake.toggle() }
            return
        }
        if DurationPicker.choices.contains(minutes) {
            awake.activate(minutes: minutes)
        } else {
            // `activate(minutes:)` takes only the preset lengths and turns any
            // other into an open-ended session, so a length between them
            // starts as an end time.
            awake.activate(until: Date().addingTimeInterval(TimeInterval(minutes) * 60))
        }
    }

    /// Only an automation session needs a caption; the panel title already
    /// says what a manual session is.
    private var popoverHeroCaption: String? {
        guard awake.isActive, awake.sessionTrigger == .automation || awake.waitingForPower else { return nil }
        return activeTriggerLabel
    }

    private var hudStrings: KeepAwakeHUDStrings {
        FeatureStrings.keepAwakeHUD(l10n.language)
    }

    /// Start on the left and end on the right, with the launch toggle between
    /// them; the behavior toggles below. Icons only where the glyph reads at a
    /// glance (lid, display).
    private var metaItems: [PanelMetaItem] {
        let hud = hudStrings
        let dash = "—"
        let infinity = "∞"
        let endsValue: String
        if awake.isActive {
            endsValue = awake.endDate.map { $0.formatted(date: .omitted, time: .shortened) } ?? infinity
        } else {
            endsValue = dash
        }
        var startedValue = dash
        if awake.isActive, let start = awake.sessionStartDate {
            startedValue = start.formatted(date: .omitted, time: .shortened)
        }
        let lidWarning = clamshellInlineWarning
        let critical = PanelAccent.critical
        func state(_ on: Bool) -> String { (on ? hud.on : hud.off).uppercased() }

        return [
            PanelMetaItem(label: hud.started, value: startedValue,
                          dimmed: !awake.isActive),
            PanelMetaItem(label: hud.auto,
                          value: state(keepAwakeAutoStart),
                          isOn: keepAwakeAutoStart,
                          action: {
                              PanelHaptics.detent()
                              keepAwakeAutoStart.toggle()
                          },
                          help: l10n.s.keepAwakeAutoStartCaption),
            PanelMetaItem(label: hud.ends, value: endsValue,
                          dimmed: !awake.isActive),
            PanelMetaItem(icon: "laptopcomputer",
                          label: hud.lid,
                          value: lidWarning ?? state(awake.clamshellPreferred),
                          isOn: awake.clamshellPreferred,
                          action: {
                              guard !awake.clamshellSetupInProgress else { return }
                              PanelHaptics.detent()
                              awake.clamshellPreferred.toggle()
                          },
                          valueColor: lidWarning != nil ? critical : nil,
                          help: clamshellCaption),
            PanelMetaItem(icon: "display",
                          label: hud.display,
                          value: state(keepAwakeAllowDisplaySleep),
                          isOn: keepAwakeAllowDisplaySleep,
                          action: {
                              PanelHaptics.detent()
                              keepAwakeAllowDisplaySleep.toggle()
                          },
                          help: displaySleepStrings.allowDisplaySleepCaption),
            PanelMetaItem(label: hud.jiggle,
                          value: state(keepAwakeMouseJiggle),
                          isOn: keepAwakeMouseJiggle,
                          action: {
                              PanelHaptics.detent()
                              keepAwakeMouseJiggle.toggle()
                          },
                          valueColor: mouseJiggleNeedsAccessibility ? critical : nil,
                          help: mouseJiggleCaption)
        ]
    }

    @ViewBuilder
    private func batteryNoteView(_ percent: Int) -> some View {
        if notchPresentation {
            Label(batteryNote(percent), systemImage: "battery.25percent")
                .font(DS.Font.panelFloor)
                .foregroundStyle(PanelMetricColor.orange(for: colorScheme))
                .padding(.horizontal, DS.Space.small)
                .padding(.vertical, DS.Space.xSmall)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .fill(PanelMetricColor.orange(for: colorScheme).opacity(0.12))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .strokeBorder(PanelMetricColor.orange(for: colorScheme).opacity(0.28), lineWidth: 0.7)
                )
        } else {
            HStack(alignment: .top, spacing: DS.Space.xSmall) {
                Image(systemName: "battery.25percent")
                    .font(DS.Font.hudIcon)
                    .foregroundStyle(PanelAccent.critical)
                    .accessibilityHidden(true)
                PanelTag(batteryNote(percent), color: PanelAccent.critical, lines: 3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func syncHeroTotal() {
        guard let end = awake.endDate, awake.isActive else {
            heroTotalSeconds = 0
            return
        }
        let seeded = Double(awake.sessionMinutes ?? 0) * 60
        heroTotalSeconds = max(heroTotalSeconds, seeded, end.timeIntervalSinceNow)
    }

    private func heroProgress(until end: Date) -> Double {
        let remaining = max(0, end.timeIntervalSinceNow)
        let total = max(heroTotalSeconds, remaining, 1)
        return min(1, remaining / total)
    }

    /// Clicking the core toggles the session. The cooldown arc only ticks
    /// (once a second) while the popover is on screen.
    @ViewBuilder
    private func heroBeacon(tint: Color) -> some View {
        Button {
            activeBinding.wrappedValue.toggle()
        } label: {
            if awake.isActive, let end = awake.endDate {
                if panelFocus.popoverIsVisible || notchPresentation {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        orbitalBeacon(tint: tint, progress: heroProgress(until: end))
                    }
                } else {
                    orbitalBeacon(tint: tint, progress: heroProgress(until: end))
                }
            } else {
                orbitalBeacon(tint: tint, progress: nil)
            }
        }
        .buttonStyle(TactilePressStyle(scale: 0.94))
        .accessibilityLabel(l10n.s.keepAwakeTitle)
        .accessibilityAddTraits(awake.isActive ? [.isButton, .isSelected] : .isButton)
    }

    private func orbitalBeacon(tint: Color, progress: Double?) -> some View {
        OrbitalCoreBeacon(isActive: awake.isActive, tint: tint, size: 42, progress: progress) {
            heroGlyph
        }
    }

    private func installCountdownScrollMonitor() {
        guard countdownScrollMonitor == nil else { return }
        countdownScrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            guard countdownHovering, awake.isActive, awake.endDate != nil else { return event }
            // Momentum is ignored so a flick stops where the finger lifts.
            guard event.momentumPhase.isEmpty else { return nil }
            let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 8 : 1
            countdownScrollAccum += event.scrollingDeltaY
            while abs(countdownScrollAccum) >= threshold {
                // Scrolling up adds time, down removes it.
                adjustSession(minutes: countdownScrollAccum > 0 ? 5 : -5)
                countdownScrollAccum += countdownScrollAccum > 0 ? -threshold : threshold
            }
            return nil
        }
    }

    private func removeCountdownScrollMonitor() {
        if let monitor = countdownScrollMonitor { NSEvent.removeMonitor(monitor) }
        countdownScrollMonitor = nil
        countdownScrollAccum = 0
        countdownHovering = false
    }

    /// Shifts the end of the running timed session; never leaves under a minute.
    private func adjustSession(minutes: Int) {
        guard awake.isActive, let end = awake.endDate else { return }
        var delta = minutes
        if delta < 0 {
            let spare = Int((end.timeIntervalSinceNow - 60) / 60)
            guard spare > 0 else { return }
            delta = -min(-delta, spare)
        }
        awake.extend(minutes: delta)
        PanelHaptics.detent()
    }

    @ViewBuilder
    private var heroGlyph: some View {
        let icon = Defaults.sanitizedKeepAwakeActiveIcon(keepAwakeActiveIcon)
        let tint = Defaults.sanitizedKeepAwakeIconTint(keepAwakeIconTint)
        if awake.isActive, let nsImage = BlackHoleGlyph.activeImage(style: icon, tint: tint) {
            Image(nsImage: nsImage)
                .renderingMode(tint == .none ? .template : .original)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundStyle(heroTint)
                .frame(width: 22, height: 18)
        } else {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(heroTint)
        }
    }

    @ViewBuilder
    private func heroStatusText(tint: Color) -> some View {
        if awake.isActive {
            if let end = awake.endDate {
                VStack(alignment: .leading, spacing: 1) {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(Self.countdownText(until: end))
                            .font(DS.Font.metricValue)
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText())
                            .lineLimit(1)
                    }
                    .onHover { inside in
                        countdownHovering = inside
                        if inside {
                            installCountdownScrollMonitor()
                        } else {
                            removeCountdownScrollMonitor()
                        }
                    }
                    Text(activeTriggerLabel)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(tint)
                        .lineLimit(1)
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.s.keepAwakeTitle)
                        .font(DS.Font.panelTitle)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(activeIndefiniteSubtitle)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(tint)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(automationStrings.automationOff)
                    .font(DS.Font.panelTitle)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(l10n.s.keepAwakeTitle)
                    .font(DS.Font.panelFloor)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
    }

    private var activeTriggerLabel: String {
        if awake.sessionTrigger == .automation || awake.waitingForPower {
            return automationStrings.activeStatus(for: awake.activeAutomationConditions,
                                                  waitingForPower: awake.waitingForPower)
        }
        return l10n.s.keepAwakeTitle
    }

    private var activeIndefiniteSubtitle: String {
        if awake.sessionTrigger == .automation || awake.waitingForPower {
            return automationStrings.activeStatus(for: awake.activeAutomationConditions,
                                                  waitingForPower: awake.waitingForPower)
        }
        return l10n.s.keepAwakeUntilDisabled
    }

    private var heroTooltip: String {
        guard awake.isActive else { return l10n.s.keepAwakeNormalRules }
        if awake.sessionTrigger == .automation || awake.waitingForPower {
            return automationStrings.activeStatus(for: awake.activeAutomationConditions,
                                                  waitingForPower: awake.waitingForPower)
        }
        if let end = awake.endDate {
            return "\(l10n.s.keepAwakeEndsIn) \(Self.remainingText(until: end))"
        }
        return l10n.s.keepAwakeUntilDisabled
    }

    private var durationPadGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(minimum: 0), spacing: DS.Space.xSmall), count: 4)
        return LazyVGrid(columns: columns, spacing: DS.Space.xSmall) {
            ForEach(DurationPicker.choices, id: \.self, content: durationChip)
            untilChip
        }
    }

    private var behaviorTiles: some View {
        let activeTint = PanelPalette.awakeActive(for: colorScheme)
        return HStack(spacing: DS.Space.small) {
            Toggle(l10n.s.clamshellTitle, isOn: $awake.clamshellPreferred)
                .toggleStyle(KeepAwakeBehaviorTileStyle(
                    systemImage: "laptopcomputer",
                    activeTint: activeTint,
                    dotTint: awake.clamshellSetupFailed ? PanelMetricColor.red(for: colorScheme) : activeTint,
                    statusCaption: clamshellInlineWarning,
                    captionIsError: awake.clamshellSetupFailed
                ))
                .disabled(awake.clamshellSetupInProgress)
                .help(clamshellCaption)
                .accessibilityHint(clamshellCaption)

            Toggle(displaySleepStrings.allowDisplaySleep, isOn: $keepAwakeAllowDisplaySleep)
                .toggleStyle(KeepAwakeBehaviorTileStyle(
                    systemImage: "display",
                    activeTint: activeTint,
                    dotTint: activeTint,
                    statusCaption: nil,
                    captionIsError: false
                ))
                .help(displaySleepStrings.allowDisplaySleepCaption)
                .accessibilityHint(displaySleepStrings.allowDisplaySleepCaption)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var clamshellInlineWarning: String? {
        if awake.clamshellSetupInProgress { return l10n.s.configuring }
        if awake.clamshellSetupFailed { return l10n.s.sudoersFailed }
        return nil
    }

    private var optionsDisclosure: some View {
        Button {
            PanelHaptics.tap()
            optionsExpanded = true
        } label: {
            HStack(spacing: DS.Space.xSmall) {
                if notchPresentation {
                    Image(systemName: "chevron.right")
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(optionsExpanded ? 90 : 0))
                        .frame(width: 12)
                    Text(l10n.s.keepAwakeOptions)
                        .font(DS.Font.panelFloorEmphasis)
                        .foregroundStyle(.secondary)
                } else {
                    Image(systemName: "chevron.right")
                        .font(DS.Font.hudIcon)
                        .foregroundStyle(accent)
                        .rotationEffect(.degrees(optionsExpanded ? 90 : 0))
                        .frame(width: 12)
                    PanelTag(l10n.s.keepAwakeOptions)
                }
                Spacer(minLength: DS.Space.xSmall)
                if notchPresentation {
                    optionsPreviewPills
                } else {
                    optionsPreviewIcons
                }
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The options page, opened as an overlay over the section so the popover
    /// keeps its height and nothing behind it moves.
    private var optionsCoverContent: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            // The popover's gauge has no end-time detent; an exact
            // end time lives here.
            if !notchPresentation {
                untilChip
            }
            Picker(l10n.s.keepAwakeOptions, selection: $optionsTab) {
                Text(FeatureStrings.notchEditor(l10n.language).behavior)
                    .tag(OptionsTab.rules)
                Text(FeatureStrings.radialMenu(l10n.language).iconLabel)
                    .tag(OptionsTab.icon)
            }
            .pickerStyle(.segmented)
            .controlSize(.small)
            .labelsHidden()

            switch optionsTab {
            case .rules:
                rulesOptionsContent
            case .icon:
                KeepAwakeIconPicker(iconValue: $keepAwakeActiveIcon,
                                    tintValue: $keepAwakeIconTint,
                                    compact: true)
            }
        }
    }

    private var rulesOptionsContent: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            compactOptionToggle(
                icon: "play.circle",
                title: l10n.s.keepAwakeAutoStart,
                help: l10n.s.keepAwakeAutoStartCaption,
                isOn: $keepAwakeAutoStart
            )

            Divider()

            VStack(alignment: .leading, spacing: DS.Space.small) {
                Label(automationStrings.automationSection, systemImage: "bolt.fill")
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
                KeepAwakeAutomationEditor(compact: true)
                compactOptionToggle(
                    icon: "lock.fill",
                    title: automationStrings.pauseWhenLockedToggle,
                    help: automationStrings.pauseWhenLockedCaption,
                    isOn: $keepAwakePauseWhenLocked
                )
            }

            Divider()

            compactOptionToggle(
                icon: "cursorarrow.motionlines",
                title: l10n.s.keepAwakeMouseJiggle,
                help: l10n.s.keepAwakeMouseJiggleCaption,
                isOn: $keepAwakeMouseJiggle,
                errorText: mouseJiggleNeedsAccessibility ? mouseJiggleCaption : nil
            )
            if keepAwakeMouseJiggle {
                mouseJiggleIntervalRow
                if mouseJiggleNeedsAccessibility {
                    Button(l10n.s.permissionRequest) {
                        grantAccessibility()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    /// Popover version of the options summary: bare accent icons, no badges.
    private var optionsPreviewIcons: some View {
        let icon = Defaults.sanitizedKeepAwakeActiveIcon(keepAwakeActiveIcon)
        let tint = Defaults.sanitizedKeepAwakeIconTint(keepAwakeIconTint)

        return HStack(spacing: DS.Space.xSmall) {
            if keepAwakeExternalDisplay {
                optionsBareIcon("display", color: accent)
            }
            if keepAwakeConnectedToPower {
                optionsBareIcon("powerplug.fill", color: accent)
            }
            if keepAwakeRunningApps {
                optionsBareIcon("app.fill", color: accent)
            }
            if keepAwakePauseWhenLocked {
                optionsBareIcon("lock.fill", color: accent)
            }
            if keepAwakeMouseJiggle {
                optionsBareIcon("cursorarrow.motionlines",
                                color: mouseJiggleNeedsAccessibility ? PanelAccent.critical : accent)
            }
            if let nsImage = BlackHoleGlyph.activeImage(style: icon, tint: tint) {
                Image(nsImage: nsImage)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(accent)
                    .frame(width: 12, height: 11)
                    .accessibilityHidden(true)
            }
        }
    }

    private func optionsBareIcon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(DS.Font.hudIcon)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }

    private var optionsPreviewPills: some View {
        let icon = Defaults.sanitizedKeepAwakeActiveIcon(keepAwakeActiveIcon)
        let tint = Defaults.sanitizedKeepAwakeIconTint(keepAwakeIconTint)
        let activeTint = PanelPalette.awakeActive(for: colorScheme)

        return HStack(spacing: DS.Space.xxSmall) {
            if keepAwakeExternalDisplay {
                optionsStatusBadge("display", tint: activeTint)
            }
            if keepAwakeConnectedToPower {
                optionsStatusBadge("powerplug.fill", tint: activeTint)
            }
            if keepAwakeRunningApps {
                optionsStatusBadge("app.fill", tint: activeTint)
            }
            if keepAwakePauseWhenLocked {
                optionsStatusBadge("lock.fill", tint: activeTint)
            }
            if keepAwakeMouseJiggle {
                optionsStatusBadge(
                    "cursorarrow.motionlines",
                    tint: mouseJiggleNeedsAccessibility ? PanelMetricColor.orange(for: colorScheme) : activeTint
                )
            }
            Group {
                if let nsImage = BlackHoleGlyph.activeImage(style: icon, tint: tint) {
                    Image(nsImage: nsImage)
                        .renderingMode(tint == .none ? .template : .original)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(.secondary)
                } else {
                    Image(systemName: "circle.fill")
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(activeTint)
                }
            }
            .frame(width: 12, height: 11)
            .padding(.horizontal, 5)
            .frame(height: 18)
            .background(
                Capsule(style: .continuous)
                    .fill(PanelSurface.tileFill(for: colorScheme))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.6)
            )
        }
    }

    private func optionsStatusBadge(_ icon: String, tint: Color) -> some View {
        Image(systemName: icon)
            .font(DS.Font.panelFloorEmphasis)
            .foregroundStyle(tint)
            .frame(width: 18, height: 18)
            .background(Circle().fill(tint.opacity(0.14)))
    }

    private func compactOptionToggle(icon: String,
                                     title: String,
                                     help: String,
                                     isOn: Binding<Bool>,
                                     errorText: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: DS.Space.xSmall) {
                Image(systemName: icon)
                    .font(DS.Font.sectionHeader)
                    .foregroundStyle(.secondary)
                    .frame(width: 15)
                Text(title)
                    .font(DS.Font.sectionHeader)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DS.Space.small)
                Toggle(title, isOn: isOn)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
                    .accessibilityHint(help)
            }
            .help(help)
            if let errorText {
                Text(errorText)
                    .font(DS.Font.footnote)
                    .foregroundStyle(PanelMetricColor.red(for: colorScheme))
                    .padding(.leading, 21)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var mouseJiggleIntervalRow: some View {
        HStack(spacing: DS.Space.small) {
            Text(l10n.s.keepAwakeMouseJiggleInterval)
                .font(DS.Font.panelFloor)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            KeepAwakeMouseJiggleIntervalPicker(selection: $keepAwakeMouseJiggleInterval)
        }
    }

    private var mouseJiggleNeedsAccessibility: Bool {
        keepAwakeMouseJiggle && !permissions.accessibility
    }

    private var mouseJiggleCaption: String {
        mouseJiggleNeedsAccessibility
            ? "\(l10n.s.permissionRequired): \(l10n.s.permissionAccessibility)"
            : l10n.s.keepAwakeMouseJiggleCaption
    }

    private func durationChip(_ minutes: Int) -> some View {
        let selected = showsSessionPick && awake.sessionMinutes == minutes
        return Button {
            PanelHaptics.detent()
            if selected {
                awake.toggle()
            } else {
                awake.activate(minutes: minutes)
            }
        } label: {
            // The popover's gauge already counts down, so its chip keeps the label.
            let countsDown = selected && awake.endDate != nil && notchPresentation
            ZStack {
                Text(DurationPicker.shortTitle(for: minutes, l10n.s, l10n.language))
                    .opacity(countsDown ? 0 : 1)
                if countsDown, let end = awake.endDate {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(Self.countdownText(until: end))
                            .fixedSize()
                    }
                }
            }
        }
        .buttonStyle(KeepAwakeChipStyle(isSelected: selected))
        .accessibilityLabel(DurationPicker.title(for: minutes, l10n.s))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var untilChip: some View {
        KeepAwakeEndTimePicker(selection: untilTime,
                               activeEnd: showsSessionPick && awake.sessionMinutes == nil ? awake.endDate : nil,
                               onStop: { awake.toggle() }) {
            awake.activate(until: KeepAwakeAutomationSupport.resolvedUntilDate(picked: untilTime.wrappedValue, now: Date()))
            untilDraft = nil
        }
    }

    private var showsSessionPick: Bool {
        awake.isActive && awake.sessionTrigger != .automation
    }

    /// "58:12" or "1:05:12" for the highlighted chip.
    static func countdownText(until end: Date) -> String {
        let total = max(0, Int(end.timeIntervalSinceNow))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%d:%02d", minutes, seconds)
    }

    private func batteryNote(_ percent: Int) -> String {
        switch l10n.language {
        case .enUS: return "Battery at \(percent)%. Plug in or lower the battery limit to start"
        case .nl: return "Batterij op \(percent)%. Sluit de netvoeding aan of verlaag de batterijlimiet om te starten"
        case .ptBR: return "Bateria em \(percent)%. Conecte o carregador ou reduza o limite de bateria para iniciar"
        case .tr: return "Pil %\(percent). Başlatmak için şarja takın veya pil sınırını düşürün"
        case .ru: return "Заряд \(percent)%. Подключите питание или снизьте порог заряда, чтобы начать"
        case .es: return "Batería al \(percent) %. Conecta el cargador o baja el límite de batería para empezar"
        case .ca: return "Bateria al \(percent)\u{00A0}%. Connecta el carregador o abaixa el límit de bateria per començar"
        case .sk: return "Batéria na \(percent) %. Pripojte napájanie alebo znížte limit batérie a spustite"
        case .cs: return "Baterie je na \(percent) %. Pro spuštění připojte napájení nebo snižte limit baterie"
        case .de: return "Batterie bei \(percent) %. Zum Starten Netzteil anschließen oder Batteriegrenze senken"
        case .fr: return "Batterie à \(percent)\u{00A0}%. Brancher le chargeur ou baisser la limite de batterie pour démarrer"
        case .it: return "Batteria al \(percent)%. Collega l’alimentatore o abbassa il limite della batteria per iniziare"
        case .ja: return "バッテリー残量 \(percent)%。電源に接続するかバッテリーの下限を下げると開始できます"
        case .ko: return "배터리 \(percent)%. 전원을 연결하거나 배터리 한도를 낮추면 시작할 수 있습니다"
        case .uk: return "Заряд \(percent)%. Підключіть живлення або знизьте поріг заряду, щоб почати"
        case .zhHans: return "电量 \(percent)%。接通电源或调低电量下限即可开始"
        case .zhTW, .zhHK: return "電量 \(percent)%。接上電源或調低電量下限即可開始"
        }
    }

    private var automationStrings: KeepAwakeAutomationStrings {
        FeatureStrings.keepAwakeAutomation(l10n.language)
    }

    private var displaySleepStrings: KeepAwakeDisplaySleepStrings {
        FeatureStrings.keepAwakeDisplaySleep(l10n.language)
    }

    private var clamshellCaption: String {
        if awake.clamshellSetupInProgress {
            return l10n.s.configuring
        }
        if awake.clamshellSetupFailed {
            return l10n.s.sudoersFailed
        }
        if awake.clamshellActive {
            return l10n.s.clamshellOnCaption
        }
        if awake.clamshellPreferred {
            return l10n.s.clamshellNeedsSession
        }
        return awake.passwordlessClamshell ? l10n.s.clamshellReady : l10n.s.clamshellNeedsPassword
    }

    private var activeBinding: Binding<Bool> {
        Binding(
            get: { awake.isActive },
            set: { on in
                PanelHaptics.tap()
                if on {
                    awake.startLastPick()
                } else if awake.isActive {
                    awake.toggle()
                }
            }
        )
    }

    private func grantAccessibility() {
        Permissions.shared.requestAccessibility()
        Permissions.shared.openAccessibilitySettings()
    }

    /// "1 h 05 min" style countdown, shared with the Energy page's status line.
    static func remainingText(until end: Date) -> String {
        let total = max(0, Int(end.timeIntervalSinceNow))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 { return String(format: "%d h %02d min", hours, minutes) }
        if minutes > 0 { return String(format: "%d min %02d s", minutes, seconds) }
        return "\(seconds) s"
    }
}

private struct KeepAwakeBehaviorTileStyle: ToggleStyle {
    let systemImage: String
    let activeTint: Color
    let dotTint: Color
    let statusCaption: String?
    let captionIsError: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        let shape = RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
        return Button {
            configuration.isOn.toggle()
        } label: {
            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                HStack(spacing: DS.Space.xSmall) {
                    Image(systemName: systemImage)
                        .font(DS.Font.rowIcon)
                        .foregroundStyle(isOn ? activeTint : Color.secondary)
                    Spacer(minLength: DS.Space.xxSmall)
                    TacticalStatusDot(
                        color: isOn ? dotTint : Color.secondary.opacity(0.32),
                        size: 6,
                        pulsing: false
                    )
                }
                configuration.label
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(isOn ? .primary : .secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let statusCaption {
                    Text(statusCaption)
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(captionIsError ? PanelMetricColor.red(for: colorScheme) : Color.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(DS.Space.small)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                shape.fill(isOn
                    ? activeTint.opacity(colorScheme == .light ? 0.11 : 0.16)
                    : PanelSurface.tileFill(for: colorScheme))
                    .overlay(
                        shape.fill(Color.primary.opacity(isHovered ? 0.04 : 0))
                    )
            )
            .overlay(
                shape.strokeBorder(
                    isOn
                        ? activeTint.opacity(colorScheme == .light ? 0.36 : 0.45)
                        : PanelSurface.tileBorder(for: colorScheme),
                    lineWidth: isOn ? 1.0 : 0.7
                )
            )
            .contentShape(shape)
        }
        .buttonStyle(TactilePressStyle())
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isOn)
    }
}

/// The Keep Awake dial's scale: off, the preset lengths and ∞ as evenly spaced
/// major stops, with finer minor stops between them.
private enum KeepAwakeDial {
    struct Stop {
        /// nil is off, 0 is ∞.
        let minutes: Int?
        let fraction: Double
        let major: Bool
    }

    private static let timed = DurationPicker.choices.filter { $0 > 0 }
    /// Major intervals: one per timed length, then the jump to ∞.
    private static let intervals = Double(timed.count + 1)
    /// How far a major reaches for the needle, as a fraction of the sweep.
    private static let magnet = 0.0225
    /// Extra travel needed to leave the current stop. A major holds on longer,
    /// but always lets go inside its neighbor's window, so no stop is skipped.
    private static let hysteresis = 0.0025
    private static let majorHysteresis = 0.008

    static let stops: [Stop] = {
        var result = [Stop(minutes: nil, fraction: 0, major: true)]
        var lower = 0
        for upper in timed {
            let step = upper <= 60 ? 5 : upper <= 120 ? 10 : upper <= 240 ? 15 : 30
            for minutes in stride(from: lower + step, through: upper, by: step) {
                result.append(Stop(minutes: minutes, fraction: fraction(minutes: Double(minutes)),
                                   major: minutes == upper))
            }
            lower = upper
        }
        result.append(Stop(minutes: 0, fraction: 1, major: true))
        return result
    }()

    static let marks: [HeroGauge.Mark] = stops.map { stop in
        var label: String?
        if stop.major, let minutes = stop.minutes, minutes > 0 {
            label = minutes < 60 ? "\(minutes)" : "\(minutes / 60)H"
        }
        return HeroGauge.Mark(fraction: stop.fraction, major: stop.major, label: label)
    }

    /// `edges[i]` parts stop i from stop i + 1. A major pulls its edge out by
    /// the magnet, but never past 70 percent of the way to a minor neighbor,
    /// so every minor keeps a window that is easy to hit.
    private static let edges: [Double] = zip(stops, stops.dropFirst()).map { low, high in
        let gap = high.fraction - low.fraction
        guard low.major != high.major else { return low.fraction + gap / 2 }
        let reach = max(gap / 2, min(magnet, gap * 0.7))
        return low.major ? low.fraction + reach : high.fraction - reach
    }

    /// The stop the needle locks to, holding `current` until it is clearly left.
    static func stop(at fraction: Double, current: Int?) -> Int {
        if let current {
            let hold = stops[current].major ? majorHysteresis : hysteresis
            let floor = current > 0 ? edges[current - 1] - hold : -Double.infinity
            let ceiling = current < edges.count ? edges[current] + hold : Double.infinity
            if fraction >= floor, fraction <= ceiling { return current }
        }
        return edges.firstIndex { fraction < $0 } ?? edges.count
    }

    static func nearestStop(to fraction: Double) -> Int {
        stops.indices.min { abs(stops[$0].fraction - fraction) < abs(stops[$1].fraction - fraction) } ?? 0
    }

    /// Where a length sits on the sweep, linear between the majors around it,
    /// so the needle settles toward off as a session runs down.
    static func fraction(minutes: Double) -> Double {
        let minutes = max(0, minutes)
        var lower = 0.0
        for (index, major) in timed.enumerated() {
            let upper = Double(major)
            if minutes <= upper {
                return (Double(index) + (minutes - lower) / (upper - lower)) / intervals
            }
            lower = upper
        }
        // Past the longest length (an end time far ahead): short of ∞.
        return (Double(timed.count) + 0.5 * min(1, (minutes - lower) / max(lower, 1))) / intervals
    }
}

/// Session durations shared by the panel chips and Settings.
enum DurationPicker {
    /// The offered durations in minutes; 0 keeps the session open until it
    /// is switched off.
    static let choices = [15, 30, 60, 120, 240, 480, 0]

    static func title(for minutes: Int, _ s: Strings) -> String {
        switch minutes {
        case 15: return s.minutes15
        case 30: return s.minutes30
        case 60: return s.hour1
        case 120: return s.hours2
        case 240: return s.hours4
        case 480: return s.hours8
        default: return s.indefinite
        }
    }

    /// Chip-sized label ("15m", "1h" in English), localized by Foundation.
    static func shortTitle(for minutes: Int, _ s: Strings, _ language: AppLanguage) -> String {
        guard minutes > 0 else { return "∞" }
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = Locale(identifier: language.rawValue)
        formatter.calendar = calendar
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = [.hour, .minute]
        return formatter.string(from: TimeInterval(minutes * 60)) ?? title(for: minutes, s)
    }
}

/// Tactile rounded pad used for the Keep awake presets and extensions.
struct KeepAwakeChipStyle: ButtonStyle {
    var isSelected = false
    var compact = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var accent

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        if notchPresentation {
            notchBody(configuration)
        } else {
            flatBody(configuration)
        }
    }

    /// Popover chip: a machined key. Resting keys are a quiet tile shaded
    /// from above (a gradient, no stroke); the selected key is solid accent
    /// with contrasting text. Labels use the uniform HUD label size.
    private func flatBody(_ configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
        let pressed = configuration.isPressed
        let restTop = HUDInk.adaptive(dark: 0xFFFFFF, pressed ? 0.06 : 0.085, light: 0x12161C, pressed ? 0.12 : 0.05)
        let restBottom = HUDInk.adaptive(dark: 0xFFFFFF, pressed ? 0.06 : 0.035, light: 0x12161C, pressed ? 0.12 : 0.09)
        let rest = LinearGradient(colors: [restTop, restBottom], startPoint: .top, endPoint: .bottom)
        let lit = LinearGradient(colors: [accent.opacity(pressed ? 0.85 : 1),
                                          accent.opacity(pressed ? 0.75 : 0.86)],
                                 startPoint: .top, endPoint: .bottom)
        return configuration.label
            .font(DS.Font.hudLabel)
            .tracking(0.5)
            .textCase(.uppercase)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .foregroundStyle(isSelected ? HUDInk.onAccent
                : HUDInk.adaptive(dark: 0xFFFFFF, 0.82, light: 0x12161C, 0.85))
            .padding(.horizontal, compact ? DS.Space.small : DS.Space.xSmall)
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 24 : 30)
            .background(shape.fill(isSelected ? lit : rest))
            .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: pressed)
            .contentShape(shape)
    }

    private func notchBody(_ configuration: Configuration) -> some View {
        let glowTint = PanelPalette.awakeActive(for: colorScheme)
        let solidFill = PanelPalette.awakeActive(for: .light)
        let shape = RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)

        return configuration.label
            .font(DS.Font.panelFloorEmphasis)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, compact ? DS.Space.small : DS.Space.xSmall)
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 24 : 30)
            .background(
                shape.fill(isSelected
                    ? solidFill.opacity(configuration.isPressed ? 0.85 : 1)
                    : PanelSurface.tileFill(for: colorScheme))
                    .overlay(
                        shape.fill(Color.primary.opacity(!isSelected && configuration.isPressed ? 0.08 : 0))
                    )
            )
            .overlay(
                shape.strokeBorder(
                    isSelected ? glowTint.opacity(0.45) : PanelSurface.tileBorder(for: colorScheme),
                    lineWidth: 0.7
                )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.94 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(shape)
    }
}

struct KeepAwakeMouseJiggleIntervalPicker: View {
    @ObservedObject private var l10n = L10n.shared
    @Binding var selection: Int

    var body: some View {
        Picker(l10n.s.keepAwakeMouseJiggleInterval, selection: $selection) {
            ForEach(Defaults.allowedKeepAwakeMouseJiggleIntervals, id: \.self) { minutes in
                Text(Self.label(for: minutes)).tag(minutes)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .controlSize(.small)
        .fixedSize()
    }

    static func label(for minutes: Int) -> String {
        "\(minutes) min"
    }
}
