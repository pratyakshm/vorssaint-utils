// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Tools that do work rather than hold settings (Uninstaller, Kill Process,
/// Homebrew...) each get a normal window of their own. One per tool; a second
/// request brings the open one forward.
enum ToolWindows {
    private static var controllers: [SettingsPage: ToolWindowController] = [:]

    /// Opens the page's tool. False when the page is no work tool, or its
    /// feature is switched off: Settings then shows it, where it can be
    /// switched on. One-shot router hints are left for the tool's own view.
    @discardableResult
    static func show(page: SettingsPage) -> Bool {
        guard let tool = WorkTool(page: page), tool.feature.isAvailable else { return false }
        let controller = controllers[page] ?? ToolWindowController(tool: tool) { controllers[page] = nil }
        controllers[page] = controller
        controller.show()
        SettingsRouter.shared.forgetVisit(to: page)
        return true
    }

    /// On screen or minimized, not closed.
    static func isOpen(_ page: SettingsPage) -> Bool { controllers[page] != nil }

    /// The tool's window, built but not shown.
    static func makeWindow(for page: SettingsPage) -> NSWindow? {
        WorkTool(page: page).map { makeWindow(for: $0) }
    }

    fileprivate static func makeWindow(for tool: WorkTool) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: tool.size),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: true)
        let host = NSHostingController(rootView: ToolWindowView(tool: tool, window: WeakWindow(window)))
        // The window owns its size; a long list must not grow it.
        host.sizingOptions = []
        window.contentViewController = host
        window.title = tool.title
        window.setContentSize(tool.size)
        window.contentMinSize = tool.minSize
        window.collectionBehavior = SettingsWindowSupport.collectionBehavior
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.hidesOnDeactivate = false
        window.canHide = false
        return window
    }
}

/// What a tool's window shows and how big it starts.
fileprivate struct WorkTool {
    let page: SettingsPage
    let feature: AppFeature
    let size: NSSize
    let minSize: NSSize

    init?(page: SettingsPage) {
        self.page = page
        switch page {
        case .uninstaller:
            feature = .uninstaller
            size = NSSize(width: 620, height: 640)
            minSize = NSSize(width: 480, height: 440)
        case .killProcess:
            feature = .killProcess
            size = NSSize(width: 760, height: 640)
            minSize = NSSize(width: 560, height: 420)
        case .portManager:
            feature = .portManager
            size = NSSize(width: 620, height: 520)
            minSize = NSSize(width: 460, height: 320)
        case .cleaner:
            feature = .cleaner
            size = NSSize(width: 640, height: 640)
            minSize = NSSize(width: 520, height: 460)
        case .homebrew:
            feature = .homebrew
            size = NSSize(width: 860, height: 640)
            minSize = NSSize(width: 680, height: 440)
        case .appUpdates:
            feature = .appUpdates
            size = NSSize(width: 640, height: 640)
            minSize = NSSize(width: 500, height: 420)
        case .media:
            feature = .mediaTools
            size = NSSize(width: 760, height: 680)
            minSize = NSSize(width: 600, height: 480)
        default:
            return nil
        }
    }

    var title: String {
        let l10n = L10n.shared
        return feature.hubTitle(l10n.s, hub: FeatureStrings.hub(l10n.language))
    }

    /// Outlives the window, so an export goes on after it closes and is there
    /// again when it reopens.
    private static let mediaHost = MediaWorkspaceHost()

    @ViewBuilder
    var content: some View {
        switch page {
        case .uninstaller: UninstallerView()
        case .killProcess: KillProcessView()
        case .portManager: PortManagerView()
        case .cleaner: CleanerSettings()
        case .homebrew: HomebrewSettings()
        case .appUpdates: AppUpdatesSettings()
        case .media: MediaSettings(host: Self.mediaHost)
        default: EmptyView()
        }
    }
}

/// The window holds the view, so the view may only look back at it.
fileprivate final class WeakWindow {
    weak var window: NSWindow?
    init(_ window: NSWindow) { self.window = window }
}

private struct ToolWindowView: View {
    let tool: WorkTool
    let window: WeakWindow
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared

    var body: some View {
        // Asked for an ideal size, a List answers with its full content height.
        // GeometryReader keeps that question away from it, as in Settings.
        GeometryReader { geometry in
            tool.content
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
        }
        .scrollContentBackground(.hidden)
        .onChange(of: l10n.language) { _, _ in window.window?.title = tool.title }
        .onChange(of: features.revision) { _, _ in
            if !features.isAvailable(tool.feature) { window.window?.close() }
        }
    }
}

private final class ToolWindowController: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let onClose: () -> Void
    private var keepsAppRegular = false

    init(tool: WorkTool, onClose: @escaping () -> Void) {
        window = ToolWindows.makeWindow(for: tool)
        self.onClose = onClose
        super.init()
        window.delegate = self
        // AppKit remembers size and place per tool under this name.
        let name = "toolWindow.\(tool.page)"
        let remembered = window.setFrameUsingName(name)
        window.setFrameAutosaveName(name)
        // A window opens where the person is looking, at its remembered size.
        let visible = NSScreen.pointerVisibleFrame
        if !remembered || !visible.contains(CGPoint(x: window.frame.midX, y: window.frame.midY)) {
            let size = NSSize(width: min(window.frame.width, visible.width),
                              height: min(window.frame.height, visible.height))
            window.setFrame(NSRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2,
                                   width: size.width, height: size.height).integral, display: false)
        }
    }

    /// The same order as Settings (`AppDelegate.openSettingsWindow`): over
    /// another app's full screen the window goes first and the app stays an
    /// accessory, or macOS leaves for a desktop Space.
    func show() {
        let ownFullScreen = window.styleMask.contains(.fullScreen)
        let overFullScreenApp = !ownFullScreen
            && appDelegate()?.isOnFullScreenSpace(NSScreen.withMouse) == true
        keepAppRegular(SettingsWindowSupport.keepsAppRegular(overFullScreenApp: overFullScreenApp))
        if window.isMiniaturized { window.deminiaturize(nil) }
        if overFullScreenApp { window.makeKeyAndOrderFront(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // The popover hosts the same tools; two live copies help nobody.
        appDelegate()?.closePopover()
    }

    private func keepAppRegular(_ regular: Bool) {
        guard keepsAppRegular != regular else { return }
        keepsAppRegular = regular
        if regular { WindowActivationPolicy.retain() } else { WindowActivationPolicy.release() }
    }

    func windowDidEnterFullScreen(_ notification: Notification) {
        keepAppRegular(true)
    }

    func windowWillClose(_ notification: Notification) {
        keepAppRegular(false)
        // Two windows cannot share a name, and a reopened tool gets a new one.
        window.setFrameAutosaveName("")
        onClose()
        // Taking the view out runs its onDisappear, which stops its timers and
        // scans. After the close, so the window does not empty on screen.
        DispatchQueue.main.async { [window] in
            window.contentViewController = nil
            window.contentView = nil
        }
    }
}
