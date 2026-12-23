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
        let gearView = TitlebarGearView()
        gearView.setFrameSize(NSSize(width: 44, height: 52))
        gear.view = gearView
        window.addTitlebarAccessoryViewController(gear)
    }

    /// Native AppKit button so clicks in the unified titlebar always land
    /// instead of starting a window drag.
    private final class TitlebarGearView: NSView {
        private let button = NSButton()
        private var languageObserver: NSObjectProtocol?

        override var mouseDownCanMoveWindow: Bool { false }

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            button.isBordered = false
            button.bezelStyle = .inline
            button.imagePosition = .imageOnly
            button.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 15, weight: .regular))
            button.contentTintColor = NSColor(DS.Settings.ink2)
            button.target = self
            button.action = #selector(openAppSettings)
            button.translatesAutoresizingMaskIntoConstraints = false
            addSubview(button)
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 32),
                button.heightAnchor.constraint(equalToConstant: 32),
                button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
                button.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
            updateStrings()
            languageObserver = NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: nil, queue: .main
            ) { [weak self] _ in self?.updateStrings() }
        }

        required init?(coder: NSCoder) { nil }

        deinit {
            if let languageObserver { NotificationCenter.default.removeObserver(languageObserver) }
        }

        private func updateStrings() {
            let title = FeatureStrings.settingsCatalog(L10n.shared.language).appSettings
            button.toolTip = title
            button.setAccessibilityLabel(title)
        }

        @objc private func openAppSettings() {
            SettingsModel.shared.push(.app)
        }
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
