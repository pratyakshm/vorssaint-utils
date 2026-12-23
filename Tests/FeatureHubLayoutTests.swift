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
        // SwiftUI creates accessibility nodes lazily. Enable them only in this
        // process and restore the previous value when the checks end.
        let attribute = "AXEnhancedUserInterface"
        let getter = NSSelectorFromString("accessibilityAttributeValue:")
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let previous = NSApp.perform(getter, with: attribute)?.takeUnretainedValue() as? NSNumber ?? false
        NSApp.perform(setter, with: true, with: attribute)
        defer { NSApp.perform(setter, with: previous, with: attribute) }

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
        let textsAll = visibleStrings(in: host)
        suite.expect(textsAll.contains(t.appSettings) && !textsAll.contains(t.more), "SettingsRoot footer drops More once every place shows")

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
        // A tool stays the same value when it is switched, so a card that only
        // holds the model is not drawn again and shows its old switch.
        let placeSource = (try? String(contentsOfFile: "Sources/Vorssaint/UI/Settings/Window/PlacePage.swift",
                                       encoding: .utf8)) ?? ""
        let toolCardSource = placeSource
            .components(separatedBy: "private struct ToolCard: View {").dropFirst().first?
            .components(separatedBy: "var body: some View {").first ?? ""
        suite.expect(toolCardSource.contains("@ObservedObject var model: SettingsModel"),
                     "a tool card on a place page watches the model, so its switch follows a click")

        // The switch is a filled capsule without an outline. Its frame leaves a
        // point around it, so neither cap is ever clipped flat.
        let controlsSource = (try? String(contentsOfFile: "Sources/Vorssaint/UI/Settings/Window/SettingsControls.swift",
                                          encoding: .utf8)) ?? ""
        let switchArtSource = controlsSource
            .components(separatedBy: "private struct SwitchArt: View {").dropFirst().first?
            .components(separatedBy: "\n}\n").first ?? ""
        suite.expect(!switchArtSource.isEmpty && !switchArtSource.contains(".stroke("),
                     "SwitchArt draws no centered outline that its frame could clip flat at the ends")

        // Render SwitchArt off and on into off-screen bitmaps at its own 38x24
        // bounds and verify rounded ends + state contrast.
        if let offRep = render(SwitchArt(isOn: false), size: NSSize(width: 38, height: 24)),
           let onRep = render(SwitchArt(isOn: true), size: NSSize(width: 38, height: 24)) {
            for (rep, state) in [(offRep, "off"), (onRep, "on")] {
                let outside = [(0, 12), (37, 12), (2, 2), (35, 2), (2, 21), (35, 21), (1, 7), (36, 7)]
                let caps = [(1, 12), (36, 12), (18, 2), (18, 21)]
                suite.expect(outside.allSatisfy { alpha(in: rep, x: $0.0, y: $0.1) < 0.05 }
                             && caps.allSatisfy { alpha(in: rep, x: $0.0, y: $0.1) > 0.8 },
                             "\(state)-switch renders rounded transparent corners with whole left and right capsule caps")
            }
            // The knob sits left when off and right when on, on a track that
            // stays neutral while off.
            suite.expect(isWhite(offRep, x: 12, y: 12) && !isWhite(offRep, x: 28, y: 12)
                         && (color(in: offRep, x: 28, y: 12)?.saturationComponent ?? 1) < 0.15,
                         "off-switch keeps a neutral track between the knob and trailing cap")
            suite.expect(isWhite(onRep, x: 26, y: 12) && !isWhite(onRep, x: 10, y: 12),
                         "on-switch moves the knob to the trailing end of its filled capsule")
        } else {
            suite.expect(false, "SwitchArt renders to a bitmap for layout inspection")
        }

        // SettingsToggleStyle with and without a label fits narrow and column
        // widths without horizontal overflow, and wraps long labels vertically.
        let bareSize = NSHostingController(rootView: Toggle(isOn: .constant(false)) { Text("Bare") }
            .toggleStyle(SettingsToggleStyle(showsLabel: false)))
            .sizeThatFits(in: CGSize(width: 200, height: 200))
        suite.expect(bareSize == CGSize(width: 38, height: 24),
                     "bare SettingsToggleStyle measures exactly 38x24, the whole switch and its margin (\(Int(bareSize.width))x\(Int(bareSize.height)))")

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

    private static func isWhite(_ rep: NSBitmapImageRep, x: Int, y: Int) -> Bool {
        guard let color = color(in: rep, x: x, y: y) else { return false }
        return color.brightnessComponent > 0.95 && color.saturationComponent < 0.05
    }

    private static func alpha(in rep: NSBitmapImageRep, x: Int, y: Int) -> CGFloat {
        color(in: rep, x: x, y: y)?.alphaComponent ?? 0
    }

    private static func color(in rep: NSBitmapImageRep, x: Int, y: Int) -> NSColor? {
        let px = min(max(Int(round(Double(x) * Double(rep.pixelsWide) / Double(rep.size.width))), 0), rep.pixelsWide - 1)
        let py = min(max(Int(round(Double(y) * Double(rep.pixelsHigh) / Double(rep.size.height))), 0), rep.pixelsHigh - 1)
        return rep.colorAt(x: px, y: py)?.usingColorSpace(.sRGB)
    }

    // SwiftUI's nodes expose the selectors without inheriting from
    // NSAccessibilityElement or declaring NSAccessibilityProtocol.
    private static func visibleStrings(in element: AnyObject) -> Set<String> {
        var found = Set(["accessibilityLabel", "accessibilityTitle", "accessibilityValue"].compactMap { name -> String? in
            let selector = NSSelectorFromString(name)
            guard let object = element as? NSObject, object.responds(to: selector) else { return nil }
            return object.perform(selector)?.takeUnretainedValue() as? String
        })
        for child in element.accessibilityChildren?() ?? [] {
            found.formUnion(visibleStrings(in: child as AnyObject))
        }
        return found
    }
}
