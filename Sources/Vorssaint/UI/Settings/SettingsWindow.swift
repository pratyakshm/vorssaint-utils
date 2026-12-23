// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// Handles side buttons before the hosted SwiftUI controls can consume them.
class SettingsWindow: NSWindow {
    /// Outermost scroll view, before any tables or editors inside the page.
    var settingsScroller: NSScrollView? {
        guard let contentView else { return nil }
        var queue = [contentView]
        while !queue.isEmpty {
            let view = queue.removeFirst()
            if view.isHidden { continue }
            if let scroll = view as? NSScrollView, scroll.frame.height > 60 { return scroll }
            queue += view.subviews
        }
        return nil
    }

    var router = SettingsRouter.shared
    var onClosed: (() -> Void)?

    override func close() {
        super.close()
        // Let AppKit finish editing and notify the delegate before detaching SwiftUI.
        onClosed?()
        onClosed = nil
        while !titlebarAccessoryViewControllers.isEmpty { removeTitlebarAccessoryViewController(at: 0) }
        contentViewController = nil
        contentView = nil
        // Malloc keeps the freed pages of a closed window, and more with every
        // opening. Hand them back once SwiftUI has let go of its views.
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) {
            malloc_zone_pressure_relief(nil, 0)
        }
    }
    // The app supplies capture state without making the window own a global input service.
    var isMouseButtonCaptureActive: () -> Bool = { false }
    /// The Settings content sees keys first, so arrows, Space and typing work
    /// wherever the focus is. Answers whether it used the key.
    var handleKey: ((NSEvent) -> Bool)?
    /// Back inside the window. Without them the router's history answers.
    var goesBack: (() -> Bool)?
    var back: (() -> Void)?
    /// Keys with Command, offered here before the menus.
    var handleCommand: ((NSEvent) -> Bool)?
    /// A middle click anywhere in the window. Answers whether it used it.
    var middleClick: (() -> Bool)?
    private var navigationButtons: Set<Int> = []

    static func navigationMenu(language: AppLanguage) -> NSMenu {
        let strings = SettingsNavigationStrings.localized(language)
        let menu = NSMenu(title: strings.go)
        // The commands other apps declare for Back and Forward, so the key macOS
        // moves them to on this keyboard is the one the side buttons look for.
        menu.addItem(NSMenuItem(title: strings.back, action: #selector(goBack(_:)),
                                keyEquivalent: MouseNavigationSupport.commandCharacter(for: .back)))
        menu.addItem(NSMenuItem(title: strings.forward, action: #selector(goForward(_:)),
                                keyEquivalent: MouseNavigationSupport.commandCharacter(for: .forward)))
        return menu
    }

    /// The Go item for a direction, wherever `navigationMenu` sits in `mainMenu`.
    static func navigationItem(for direction: MouseNavigationDirection, in mainMenu: NSMenu) -> NSMenuItem? {
        let action = direction == .back ? #selector(goBack(_:)) : #selector(goForward(_:))
        for menu in mainMenu.items.compactMap(\.submenu) {
            if let item = menu.items.first(where: { $0.action == action }) { return item }
        }
        return nil
    }

    private var canNavigate: Bool {
        isKeyWindow && attachedSheet == nil && NSApp.modalWindow == nil && !isMouseButtonCaptureActive()
    }

    private func isPageVisible(_ page: SettingsPage) -> Bool {
        FeatureVisibilitySupport.isPageVisible(page, isAvailable: { $0.isAvailable })
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(goBack(_:)) where goesBack != nil: return canNavigate && goesBack?() == true
        case #selector(goForward(_:)) where goesBack != nil: return false
        case #selector(goBack(_:)): return canNavigate && router.canGoBack(isPageVisible: isPageVisible)
        case #selector(goForward(_:)): return canNavigate && router.canGoForward(isPageVisible: isPageVisible)
        default: return super.validateMenuItem(menuItem)
        }
    }

    @objc func goBack(_ sender: Any?) {
        guard canNavigate else { return }
        if let back {
            back()
            return
        }
        router.goBack(isPageVisible: isPageVisible)
    }

    @objc func goForward(_ sender: Any?) {
        guard canNavigate, back == nil else { return }
        router.goForward(isPageVisible: isPageVisible)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        handleCommand?(event) == true || super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .keyDown where attachedSheet == nil && handleKey?(event) == true:
            return
        case .otherMouseDown:
            let button = Int64(event.buttonNumber)
            let isFree = canNavigate && !RadialMenuSupport.claimsMouseButton(button)
                && !MouseButtonShortcutSupport.claimsButton(button)
            if isFree, button == 2, middleClick?() == true {
                navigationButtons.insert(event.buttonNumber)
                return
            }
            guard isFree, let direction = MouseNavigationSupport.direction(forButtonNumber: button) else {
                super.sendEvent(event)
                return
            }
            navigationButtons.insert(event.buttonNumber)
            switch direction {
            case .back: goBack(nil)
            case .forward: goForward(nil)
            }
        case .otherMouseUp:
            // Keep the entire gesture together, even if navigation changes focus.
            if navigationButtons.remove(event.buttonNumber) != nil { return }
            super.sendEvent(event)
        case .otherMouseDragged:
            if navigationButtons.contains(event.buttonNumber) { return }
            super.sendEvent(event)
        default:
            super.sendEvent(event)
        }
    }
}
