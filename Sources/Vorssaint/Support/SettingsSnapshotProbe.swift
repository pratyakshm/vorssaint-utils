// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

#if VORSSAINT_DEVELOPMENT
import AppKit
import SwiftUI

@_silgen_name("sandbox_init")
private func enterSandbox(_ profile: UnsafePointer<CChar>, _ flags: UInt64,
                          _ error: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> Int32

/// Renders the real Settings window offscreen to PNGs, so its pages can be
/// inspected beside a running copy of the app. Usage:
/// `--settings-snapshot <dir>`, with any of
/// - `--page <name>`: only screens whose name starts with this: `home`, `app`, `search`, `place-<place id>`, `page-<tool id>` for
///   a tool with a page, `sub-<setting id>` for a page inside a tool, `tabs`
///   for a window with three tabs and `tabs-many` for more than fit (default:
///   every one); `tool` or `tool-homebrew` takes the work tools' own windows,
///   drawn as inactive ones
/// - `--query <text>`: what `search` types (default `dock`)
/// - `--size <width>x<height>`: content size (default: what a first launch gets)
/// - `--appearance light|dark` (default dark; light files end in `-light`)
/// - `--features saved|default|all`: which features count as installed
///   (default saved, this Mac's own choice; pages of others are left out)
/// - `--sidebar shown|hidden` (default shown; a window too narrow for it opens
///   without, and lays it over the page only when `shown` is asked for)
/// - `--full-height`: grows the window until the page needs no scrolling
///
/// Prints one line per page with its content height and how many windowfuls
/// that is. Reads this Mac's preferences and never writes them: every
/// `UserDefaults` write is dropped for the life of the process, and a sandbox
/// refuses every other write to the home folder outside the output directory.
/// Pages still load what they show, such as Homebrew packages.
///
/// `--settings-timing <dir>` times the same window instead of drawing it; see
/// `SettingsTimingProbe`.
enum SettingsSnapshotProbe {
    private struct Target {
        var name: String
        var show: (SettingsModel) -> Void
    }

    /// Stands in for the window's key state, which an offscreen window of a
    /// process that never activates cannot have, so controls draw as in use.
    private final class Window: SettingsWindow {
        override var isKeyWindow: Bool { true }
        override var isMainWindow: Bool { true }
        @objc func hasKeyAppearance() -> Bool { true }
        @objc func hasMainAppearance() -> Bool { true }
        override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    }

    private static let origin = CGPoint(x: -20_000, y: -20_000)
    private static let scale: CGFloat = 2
    /// Past this a list is just long; the printed height still tells.
    private static let maximumHeight: CGFloat = 7_000
    private static let settleSeconds: TimeInterval = 0.8

    static func runIfRequestedAndExit(arguments: [String] = CommandLine.arguments) {
        let modes = ["--settings-snapshot", "--settings-timing"]
        guard let flag = arguments.firstIndex(where: { modes.contains($0) }) else { return }
        func value(_ option: String) -> String? {
            arguments.firstIndex(of: option).map { arguments.dropFirst($0 + 1).first ?? "" }
        }
        guard let output = arguments.dropFirst(flag + 1).first, !output.hasPrefix("--") else {
            fail("\(arguments[flag]) needs an output directory")
        }
        let look = value("--appearance") ?? "dark"
        guard ["light", "dark"].contains(look) else { fail("--appearance needs light or dark") }
        let features = value("--features") ?? "saved"
        guard ["saved", "default", "all"].contains(features) else { fail("--features needs saved, default or all") }
        let sidebar = value("--sidebar") ?? "shown"
        guard ["shown", "hidden"].contains(sidebar) else { fail("--sidebar needs shown or hidden") }
        var size = CGSize(width: SettingsWindowLayout.size.width, height: SettingsWindowLayout.size.height)
        if let requested = value("--size") {
            let parts = requested.split(separator: "x").compactMap { Double($0) }
            guard parts.count == 2, parts[0] >= SettingsWindowLayout.minSize.width,
                  parts[1] >= SettingsWindowLayout.minSize.height else {
                fail("--size needs <width>x<height>, at least 700x460")
            }
            size = CGSize(width: parts[0], height: parts[1])
        }
        let directory = URL(fileURLWithPath: (output as NSString).expandingTildeInPath, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            fail("cannot create \(directory.path): \(error)")
        }
        refuseFileWrites(except: directory)
        dropPreferenceWrites()
        Defaults.register()
        NotchControlItem.keyboardLightIsSupported = { BrightnessService.keyboardLightIsSupported }
        overrideFeatures(features)
        override([DefaultsKey.settingsSidebarShown: sidebar == "shown"])
        if arguments[flag] == "--settings-timing" {
            SettingsTimingProbe.run(size: size, look: look, directory: directory)
        }
        run(page: value("--page"), query: value("--query") ?? "dock", size: size, look: look, fullHeight: arguments.contains("--full-height"),
            directory: directory)
    }

    private static func fail(_ message: String) -> Never {
        print("SETTINGS SNAPSHOT FAILED: \(message)")
        exit(1)
    }

    // MARK: Owner's data

    /// Services tidy their stores as they load. The clipboard history deletes
    /// images its file does not list, and the installed app may be about to
    /// list one.
    private static func refuseFileWrites(except directory: URL) {
        func quoted(_ url: URL) -> String { "\"\(url.resolvingSymlinksInPath().path)\"" }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let profile = "(version 1)(allow default)(deny file-write* (subpath \(quoted(home))))"
            + "(allow file-write* (subpath \(quoted(directory))))"
        guard enterSandbox(profile, 0, nil) == 0 else { fail("cannot guard the home folder against writes") }
        // The guard is worth nothing if a write still lands.
        let trial = home.appendingPathComponent(".settings-snapshot-probe")
        guard !FileManager.default.createFile(atPath: trial.path, contents: nil) else {
            try? FileManager.default.removeItem(at: trial)
            fail("home folder writes are not refused")
        }
    }

    /// Pages tidy their stored values as they appear, and this process shares
    /// its preferences with the installed Developer app.
    private static func dropPreferenceWrites() {
        let ignoreObject: @convention(block) (UserDefaults, Any?, String?) -> Void = { _, _, _ in }
        let ignoreBool: @convention(block) (UserDefaults, Bool, String?) -> Void = { _, _, _ in }
        let ignoreInteger: @convention(block) (UserDefaults, Int, String?) -> Void = { _, _, _ in }
        let ignoreFloat: @convention(block) (UserDefaults, Float, String?) -> Void = { _, _, _ in }
        let ignoreDouble: @convention(block) (UserDefaults, Double, String?) -> Void = { _, _, _ in }
        let ignoreKey: @convention(block) (UserDefaults, String?) -> Void = { _, _ in }
        let writers: [(String, Any)] = [
            ("setObject:forKey:", ignoreObject), ("setURL:forKey:", ignoreObject),
            ("setPersistentDomain:forName:", ignoreObject), ("setBool:forKey:", ignoreBool),
            ("setInteger:forKey:", ignoreInteger), ("setFloat:forKey:", ignoreFloat),
            ("setDouble:forKey:", ignoreDouble), ("removeObjectForKey:", ignoreKey),
            ("removePersistentDomainForName:", ignoreKey)
        ]
        for (selector, block) in writers {
            guard let method = class_getInstanceMethod(UserDefaults.self, Selector((selector))) else {
                fail("cannot guard preferences against \(selector)")
            }
            method_setImplementation(method, imp_implementationWithBlock(block))
        }
        // The guard is worth nothing if a write still lands.
        let key = "settingsSnapshotProbe"
        UserDefaults.standard.set(true, forKey: key)
        guard UserDefaults.standard.object(forKey: key) == nil else { fail("preference writes are not dropped") }
    }

    /// The volatile argument domain outranks saved preferences for this
    /// process and is never written to disk.
    private static func overrideFeatures(_ choice: String) {
        // Every run starts with one tab, whatever was left open here.
        override([DefaultsKey.settingsTabs: ""])
        guard choice != "saved" else { return }
        override(Dictionary(uniqueKeysWithValues: AppFeature.allCases.map {
            ($0.availabilityKey, choice == "all" || $0.installedByDefault)
        }))
    }

    static func override(_ values: [String: Any]) {
        let defaults = UserDefaults.standard
        let overrides = defaults.volatileDomain(forName: UserDefaults.argumentDomain).merging(values) { $1 }
        defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain)
        defaults.setVolatileDomain(overrides, forName: UserDefaults.argumentDomain)
    }

    // MARK: Targets

    private static let toolPages: [SettingsPage] = [
        .uninstaller, .killProcess, .portManager, .cleaner, .homebrew, .appUpdates, .media
    ]

    private static func targets(query: String) -> [Target] {
        var result = [
            Target(name: "home") { _ in },
            Target(name: "app") { $0.push(.app) },
            Target(name: "search") { $0.query = query },
        ]
        result += ToolPlace.all.map { place in Target(name: "place-\(place.id)") { $0.push(.place(place.id)) } }
        for tool in Catalog.shared.tools where tool.isOffered {
            guard !tool.settings.isEmpty || tool.main != nil else { continue }
            result.append(Target(name: "page-\(tool.id)") { $0.show(tool, setting: nil) })
        }
        for found in Catalog.shared.settings where found.tool.isOffered {
            switch found.setting.control {
            case .page, .editorView, .togglePage:
                result.append(Target(name: "sub-\(found.setting.id)") {
                    $0.push(.page(tool: found.tool.id, setting: found.setting.id))
                })
            default: break
            }
        }
        // Last: the tabs stay for the rest of the run.
        for (name, count) in [("tabs", 2), ("tabs-many", 9)] {
            result.append(Target(name: name) { model in
                model.openTab(.place(.sound))
                let tools = model.offeredTools.filter { $0.isOn && model.page(of: .tool($0.id)) != nil }
                for tool in tools.prefix(count - 1) { model.openTab(.page(tool: tool.id, setting: nil)) }
                model.selectTab(model.tabs.all[1].id)
            })
        }
        return result
    }

    // MARK: Rendering

    static func advance(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private static func scrollViews(in view: NSView) -> [NSScrollView] {
        ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrollViews)
    }

    /// The list's own scroll view: the largest one.
    static func scroller(in window: NSWindow) -> NSScrollView? {
        guard let content = window.contentView else { return nil }
        return scrollViews(in: content)
            .filter { !$0.isHiddenOrHasHiddenAncestor && $0.frame.height > 60 }
            .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    }

    /// Height that is cut off, which is what the window lacks to show it all.
    private static func hiddenHeight(of scroller: NSScrollView?) -> CGFloat {
        guard let scroller, let document = scroller.documentView else { return 0 }
        let insets = scroller.contentInsets
        return max(0, document.frame.height + insets.top + insets.bottom - scroller.contentView.bounds.height)
    }

    private static func capture(_ view: NSView, cropping rect: NSRect, to file: URL) -> String? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(rect.width * scale),
                                         pixelsHigh: Int(rect.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return "could not render" }
        rep.size = rect.size
        if let context = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            view.effectiveAppearance.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill()
                NSRect(origin: .zero, size: rect.size).fill()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        view.cacheDisplay(in: rect, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return "could not encode" }
        do { try data.write(to: file) } catch { return "could not write: \(error)" }
        return nil
    }

    static func prepareApplication(look: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.appearance = NSAppearance(named: look == "light" ? .aqua : .darkAqua)
    }

    /// As `AppDelegate.openSettingsWindow` builds it.
    static func makeWindow(size: CGSize) -> NSWindow {
        let host = NSHostingController(rootView: SettingsRoot().environment(\.controlActiveState, .key))
        host.sizingOptions = []
        let window = Window(contentViewController: host)
        SettingsWindowLayout.dress(window)
        SettingsModel.shared.attach(to: window)
        window.title = L10n.shared.s.settingsTitle
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.ignoresMouseEvents = true
        window.setContentSize(size)
        return window
    }

    private static func run(page: String?, query: String, size: CGSize, look: String, fullHeight: Bool, directory: URL) -> Never {
        prepareApplication(look: look)
        let window = makeWindow(size: size)
        window.setFrameOrigin(origin)
        window.orderFrontRegardless()
        SettingsWindowVisibility.shared.set(true)
        if CommandLine.arguments.contains("--sidebar"), UserDefaults.standard.bool(forKey: DefaultsKey.settingsSidebarShown),
           !SettingsModel.shared.sidebar.look.isOpen {
            SettingsModel.shared.sidebar.toggle()
        }
        advance(settleSeconds)

        var failures: [String] = []
        let suffix = look == "light" ? "-light" : ""
        /// Grows the window to the content when asked, then draws and logs it.
        func shoot(_ name: String) {
            let visible = scroller(in: window)?.contentView.bounds.height ?? size.height
            var hidden = hiddenHeight(of: scroller(in: window))
            let content = visible + hidden
            var height = size.height
            // Lazy pages learn their real height as rows come into view.
            for _ in 0..<4 where fullHeight && hidden > 0.5 && height < maximumHeight {
                height = min(maximumHeight, height + hidden)
                window.setContentSize(CGSize(width: size.width, height: height))
                advance(0.4)
                hidden = hiddenHeight(of: scroller(in: window))
            }
            let total = max(content, visible + height - size.height + hidden)
            let file = directory.appendingPathComponent("\(name)\(suffix).png")
            guard let root = window.contentView else { return }
            let frame = root.superview ?? root
            if let failure = capture(frame, cropping: frame.bounds, to: file) { failures.append("\(name): \(failure)") }
            let screens = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), total / visible)
            print("\(file.path)\t\(Int(total)) pt\t\(screens) screens")
            window.setContentSize(size)
            window.setFrameOrigin(origin)
        }

        let wanted = targets(query: query).filter { page == nil || $0.name.hasPrefix(page ?? "") }
        let tools = toolPages.filter { page == nil || "tool-\($0)".hasPrefix(page ?? "") }
        if wanted.isEmpty, tools.isEmpty { failures.append("no visible page is named \(page ?? "")") }
        for target in wanted {
            SettingsModel.shared.willOpen(wasVisible: false)
            advance(0.1)
            target.show(SettingsModel.shared)
            advance(settleSeconds)
            shoot(target.name)
        }
        for tool in tools {
            guard let toolWindow = ToolWindows.makeWindow(for: tool) else { continue }
            // AppKit moves a plain titled window back on screen; clear, it still draws.
            toolWindow.alphaValue = 0
            toolWindow.ignoresMouseEvents = true
            toolWindow.orderFrontRegardless()
            advance(settleSeconds)
            guard let root = toolWindow.contentView else { continue }
            let frame = root.superview ?? root
            let file = directory.appendingPathComponent("tool-\(tool)\(suffix).png")
            if let failure = capture(frame, cropping: frame.bounds, to: file) {
                failures.append("tool-\(tool): \(failure)")
            }
            print("\(file.path)\t\(toolWindow.title)")
            toolWindow.contentViewController = nil
            toolWindow.orderOut(nil)
        }
        failures.forEach { print("SETTINGS SNAPSHOT FAILED: \($0)") }
        exit(failures.isEmpty ? 0 : 1)
    }
}
#endif
