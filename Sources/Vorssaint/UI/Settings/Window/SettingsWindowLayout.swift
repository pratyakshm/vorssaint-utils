// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The Settings window's size and frame: one column, so width only adds
/// margin, and height shows more rows.
enum SettingsWindowLayout {
    static let size = NSSize(width: 760, height: 600)
    static let minSize = NSSize(width: 700, height: 460)

    /// No visible title bar. The empty toolbar gives the window buttons the
    /// room the content leaves for them.
    static func dress(_ window: NSWindow) {
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.backgroundColor = NSColor(DS.Settings.page)
        window.contentMinSize = minSize
        window.minSize = window.frameRect(forContentRect: NSRect(origin: .zero, size: minSize)).size
        let gear = NSTitlebarAccessoryViewController()
        gear.layoutAttribute = .trailing
        gear.view = NSHostingView(rootView: SettingsGear())
        gear.view.setFrameSize(NSSize(width: 44, height: 52))
        window.addTitlebarAccessoryViewController(gear)
    }

    /// The size chosen last in this window; the older sidebar window's size,
    /// often much wider, is left alone.
    static func initialSize(availableHeight: CGFloat) -> NSSize {
        let defaults = UserDefaults.standard
        let saved = NSSize(width: defaults.double(forKey: DefaultsKey.settingsColumnWidth),
                           height: defaults.double(forKey: DefaultsKey.settingsColumnHeight))
        if saved.width >= minSize.width, saved.height >= minSize.height { return saved }
        return NSSize(width: size.width, height: max(minSize.height, min(size.height, availableHeight)))
    }

    static func save(_ window: NSWindow) {
        guard let size = window.contentView?.frame.size,
              size.width >= minSize.width, size.height >= minSize.height else { return }
        UserDefaults.standard.set(Double(size.width), forKey: DefaultsKey.settingsColumnWidth)
        UserDefaults.standard.set(Double(size.height), forKey: DefaultsKey.settingsColumnHeight)
    }
}
