// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Exercises SettingsRoot's restart visibility and the Settings switch and
/// choice controls laid out at real window widths.
enum FeatureHubLayoutTests {
    final class FeatureRuntime: ObservableObject {
        static let shared = FeatureRuntime()
        @Published var needsRestartToUnload = false
        var relaunches = 0
        func relaunchApp() { relaunches += 1 }
    }

    final class FooterModel: ObservableObject {
        enum Place: Equatable { case home, app }
        enum Item { case more }
        @Published var isSearching = false
        @Published var place = Place.home
        var pushed: [Place] = []
        let catalog = Catalog(language: .enUS, tools: [
            Tool("switcher", .windows, "Window switcher", "Switch apps", features: [.switcher]),
        ])
        @Published var showsMore = false
        var selection: Item?
        let homePlaces = (first: [ToolPlace.ID.mac], more: [ToolPlace.ID.input])
        func showMore() { showsMore = true }
        func push(_ place: Place) { pushed.append(place) }
    }

    struct RootFooter: View {
        typealias FeatureRuntime = FeatureHubLayoutTests.FeatureRuntime
        @ObservedObject var model: FooterModel
        @ObservedObject var runtime = FeatureRuntime.shared
        var t: SettingsCatalogStrings { model.catalog.context.t }
        let column = DS.Settings.wideColumn
        var body: some View { footer }
    }

    static func run(_ suite: TestSuite) {
        _ = NSApplication.shared
        checkRestartFooter(suite)
        checkSwitchLayout(suite)
        checkChoiceLayout(suite)
    }

    private static func checkRestartFooter(_ suite: TestSuite) {
        let runtime = FeatureRuntime.shared
        runtime.needsRestartToUnload = false
        runtime.relaunches = 0
        let model = FooterModel()
        let host = NSHostingView(rootView: RootFooter(model: model))
        let window = NSWindow(contentRect: NSRect(x: -10_000, y: -10_000, width: 640, height: 100),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer {
            window.close()
            runtime.needsRestartToUnload = false
            runtime.relaunches = 0
        }

        let hub = model.catalog.context.hub
        let t = model.catalog.context.t
        TestLayout.settle(host)
        let textsOff = visibleStrings(in: host)
        suite.expect(textsOff.contains(t.appSettings) && textsOff.contains(t.more) && !textsOff.contains(hub.restartButton),
                     "SettingsRoot footer stays quiet while no unload is pending")

        model.showMore()
        TestLayout.settle(host)
        suite.expect(!visibleStrings(in: host).contains(t.more), "SettingsRoot footer drops More once every place shows")

        runtime.needsRestartToUnload = true
        TestLayout.settle(host)
        let textsOn = visibleStrings(in: host)
        suite.expect(textsOn.contains(hub.restartButton),
                     "SettingsRoot footer reveals the restart link when FeatureRuntime.needsRestartToUnload turns on")

        model.isSearching = true
        TestLayout.settle(host)
        let textsSearch = visibleStrings(in: host)
        suite.expect(textsSearch.contains(t.keysHint) && !textsSearch.contains(hub.restartButton),
                     "SettingsRoot footer switches to keyboard hints during search")

        let rootSource = (try? String(contentsOfFile: "Sources/Vorssaint/UI/Settings/Window/SettingsRoot.swift",
                                      encoding: .utf8)) ?? ""
        suite.expect(rootSource.contains("if FeatureRuntime.shared.needsRestartToUnload {")
                     && rootSource.contains("FeatureRuntime.shared.relaunchApp()"),
                     "SettingsRoot binds its footer restart control to FeatureRuntime.shared.needsRestartToUnload")
    }

    private static func checkSwitchLayout(_ suite: TestSuite) {
        // Off-switch border must inset its stroke with strokeBorder so left and
        // right caps are never clipped flat against the 36x22 frame.
        let controlsSource = (try? String(contentsOfFile: "Sources/Vorssaint/UI/Settings/Window/SettingsControls.swift",
                                          encoding: .utf8)) ?? ""
        let switchArtSource = controlsSource
            .components(separatedBy: "private struct SwitchArt: View {").dropFirst().first?
            .components(separatedBy: "\n}\n").first ?? ""
        suite.expect(switchArtSource.contains("Capsule().strokeBorder(")
                     && !switchArtSource.contains("Capsule().stroke("),
                     "SwitchArt uses Capsule().strokeBorder so the off-switch outline never clips flat at its ends")

        // Render SwitchArt off and on into off-screen bitmaps at exact 36x22
        // bounds and verify rounded ends + state contrast.
        if let offRep = render(SwitchArt(isOn: false), size: NSSize(width: 36, height: 22)),
           let onRep = render(SwitchArt(isOn: true), size: NSSize(width: 36, height: 22)) {
            let cornerAlpha = alpha(in: offRep, x: 0, y: 0)
            let leftEdgeMidAlpha = alpha(in: offRep, x: 1, y: 11)
            let rightEdgeMidAlpha = alpha(in: offRep, x: 34, y: 11)
            let centerAlpha = alpha(in: offRep, x: 18, y: 11)
            suite.expect(cornerAlpha < 0.05 && leftEdgeMidAlpha > 0.2 && rightEdgeMidAlpha > 0.2,
                         "off-switch renders rounded transparent corners with visible left and right capsule caps")
            suite.expect(centerAlpha < 0.05,
                         "off-switch interior stays hollow between the dot and trailing cap")
            let onCenterAlpha = alpha(in: onRep, x: 18, y: 11)
            suite.expect(onCenterAlpha > 0.8,
                         "on-switch renders a solid filled capsule")
        } else {
            suite.expect(false, "SwitchArt renders to a bitmap for layout inspection")
        }

        // SettingsToggleStyle with and without a label fits narrow and column
        // widths without horizontal overflow, and wraps long labels vertically.
        let bareSize = NSHostingController(rootView: Toggle(isOn: .constant(false)) { Text("Bare") }
            .toggleStyle(SettingsToggleStyle(showsLabel: false)))
            .sizeThatFits(in: CGSize(width: 200, height: 200))
        suite.expect(abs(bareSize.width - 36) <= 1 && abs(bareSize.height - 22) <= 1,
                     "bare SettingsToggleStyle measures exactly 36x22 (\(Int(bareSize.width))x\(Int(bareSize.height)))")

        let shortToggle = Toggle(isOn: .constant(true)) { Text("Short label") }
            .toggleStyle(SettingsToggleStyle(showsLabel: true))
        let longToggle = Toggle(isOn: .constant(false)) {
            Text("A deliberately long localized switch description that must wrap cleanly inside the Settings column")
        }.toggleStyle(SettingsToggleStyle(showsLabel: true))

        for width: CGFloat in [260, DS.Settings.column] {
            let shortSize = NSHostingController(rootView: shortToggle)
                .sizeThatFits(in: CGSize(width: width, height: 400))
            let longSize = NSHostingController(rootView: longToggle)
                .sizeThatFits(in: CGSize(width: width, height: 400))
            suite.expect(shortSize.width <= width + 0.5 && shortSize.height >= 22,
                         "short SettingsToggleStyle fits within \(Int(width))pt")
            suite.expect(longSize.width <= width + 0.5 && longSize.height > shortSize.height,
                         "long SettingsToggleStyle wraps vertically within \(Int(width))pt without horizontal overflow")
        }
    }

    private static func checkChoiceLayout(_ suite: TestSuite) {
        let shortChoices = [Choice("a", "Off"), Choice("b", "Left"), Choice("c", "Right")]
        let fourChoices = shortChoices + [Choice("d", "Both")]
        let longChoices = [Choice("a", "Automatic"), Choice("b", "External displays"), Choice("c", "Built-in only")]
        suite.expect(SettingsChoice.fitsAsChips(shortChoices)
                     && !SettingsChoice.fitsAsChips(fourChoices)
                     && !SettingsChoice.fitsAsChips(longChoices),
                     "SettingsChoice draws chips only for up to three short options totaling at most 26 characters")

        let columnContent = DS.Settings.column - DS.Settings.gutter
        for (label, options, chosen) in [
            ("chips", shortChoices, Optional("b")),
            ("custom-chips", shortChoices, nil),
            ("menu", longChoices, Optional("a")),
            ("custom-menu", longChoices, nil),
        ] {
            let view = SettingsChoice(title: label, options: options, chosen: chosen, custom: "Custom", pick: { _ in })
            let fitted = NSHostingController(rootView: view)
                .sizeThatFits(in: CGSize(width: columnContent, height: 200))
            suite.expect(fitted.width > 0 && fitted.width <= columnContent + 0.5,
                         "SettingsChoice (\(label)) fits inside the Settings column (\(Int(fitted.width)) of \(Int(columnContent))pt)")
        }
    }

    private static func render<V: View>(_ view: V, size: NSSize) -> NSBitmapImageRep? {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: NSRect(x: -10_000, y: -10_000, width: size.width, height: size.height),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentView = host
        defer { window.close() }
        TestLayout.settle(host)
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep
    }

    private static func alpha(in rep: NSBitmapImageRep, x: Int, y: Int) -> CGFloat {
        let px = min(max(Int(round(Double(x) * Double(rep.pixelsWide) / Double(rep.size.width))), 0), rep.pixelsWide - 1)
        let py = min(max(Int(round(Double(y) * Double(rep.pixelsHigh) / Double(rep.size.height))), 0), rep.pixelsHigh - 1)
        return rep.colorAt(x: px, y: py)?.alphaComponent ?? 0
    }

    private static func visibleStrings(in view: NSView) -> Set<String> {
        var found = Set<String>()
        func walk(_ element: Any) {
            if let nsView = element as? NSView {
                if let field = nsView as? NSTextField, !field.stringValue.isEmpty {
                    found.insert(field.stringValue)
                }
                if let button = nsView as? NSButton, !button.title.isEmpty {
                    found.insert(button.title)
                }
                if let value = nsView.accessibilityValue() as? String, !value.isEmpty {
                    found.insert(value)
                }
                if let title = nsView.accessibilityTitle(), !title.isEmpty {
                    found.insert(title)
                }
                if let label = nsView.accessibilityLabel(), !label.isEmpty {
                    found.insert(label)
                }
                for child in nsView.subviews { walk(child) }
                for child in (nsView.accessibilityChildren() ?? []) { walk(child) }
            } else if let ax = element as? NSAccessibilityElement {
                if let value = ax.accessibilityValue() as? String, !value.isEmpty {
                    found.insert(value)
                }
                if let title = ax.accessibilityTitle(), !title.isEmpty {
                    found.insert(title)
                }
                if let label = ax.accessibilityLabel(), !label.isEmpty {
                    found.insert(label)
                }
                for child in (ax.accessibilityChildren() ?? []) { walk(child) }
            }
        }
        walk(view)
        return found
    }
}
