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
/// - `--page <name>`: only destinations whose name starts with this, such as
///   `mouse`, `notch` or `screenshot-colorPicker` (default: every page and the
///   whole sidebar, whose name is `sidebar`); `tool` or `tool-homebrew` takes
///   the work tools' own windows, drawn as inactive ones
/// - `--size <width>x<height>`: content size (default: what a first launch gets)
/// - `--appearance light|dark` (default dark; light files end in `-light`)
/// - `--features saved|default|all`: which features count as installed
///   (default saved, this Mac's own choice; pages of others are left out)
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
        var destination: FeatureSettingsDestination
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
    /// The landing glow around a requested section lasts a little over two seconds.
    private static let settleSeconds: TimeInterval = 3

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
        var size = CGSize(width: SettingsWindowSupport.minContentWidth,
                          height: SettingsWindowSupport.preferredContentHeight)
        if let requested = value("--size") {
            let parts = requested.split(separator: "x").compactMap { Double($0) }
            guard parts.count == 2, SettingsWindowSupport.isValidContentSize(width: parts[0], height: parts[1]) else {
                fail("--size needs <width>x<height>, at least 772x528")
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
        if arguments[flag] == "--settings-timing" {
            SettingsTimingProbe.run(size: size, look: look, directory: directory)
        }
        run(page: value("--page"), size: size, look: look, fullHeight: arguments.contains("--full-height"),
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
        guard choice != "saved" else { return }
        let defaults = UserDefaults.standard
        var overrides = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        for feature in AppFeature.allCases {
            overrides[feature.availabilityKey] = choice == "all" || feature.installedByDefault
        }
        defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain)
        defaults.setVolatileDomain(overrides, forName: UserDefaults.argumentDomain)
    }

    // MARK: Targets

    private static let toolPages: [SettingsPage] = [
        .uninstaller, .killProcess, .portManager, .cleaner, .homebrew, .appUpdates, .media
    ]

    /// Every distinct screen the sidebar leads to: shared pages once, pages
    /// that show one tool per row once a row, and each tab of the island.
    private static func targets() -> [Target] {
        let l10n = L10n.shared
        var seen = Set<FeatureSettingsDestination>()
        var result: [Target] = []
        for item in SettingsDirectory.sidebarItems(l10n.s, language: l10n.language, isAvailable: { $0.isAvailable }) {
            let page = item.destination.page
            let showsOneTool = [.general, .energy, .screenshot].contains(page)
            let destination = showsOneTool ? item.destination : FeatureSettingsDestination(page)
            guard seen.insert(destination).inserted else { continue }
            guard page == .notch else {
                let tool = destination.sectionAnchor.map { "-\($0.rawValue)" } ?? ""
                result.append(Target(name: "\(page)\(tool)", destination: destination))
                continue
            }
            let locations: [NotchSettingsLocation] = [.layout, .activity, .behavior] + NotchModule.allCases.map { .module($0) }
            result += locations.map {
                Target(name: "notch-" + $0.id.replacingOccurrences(of: ".", with: "-"),
                       destination: FeatureSettingsDestination(notch: $0))
            }
            if AppFeature.notchMascot.isAvailable {
                result.append(Target(name: "notch-companion", destination: FeatureSettingsDestination(.notchMascot)))
            }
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

    private static func isInSidebar(_ view: NSView) -> Bool {
        view.convert(view.bounds, to: nil).minX < 1
    }

    /// The page's own scroll view, or the sidebar's: the largest on its side.
    private static func scroller(in window: NSWindow, sidebar: Bool) -> NSScrollView? {
        guard let content = window.contentView else { return nil }
        return scrollViews(in: content)
            .filter { isInSidebar($0) == sidebar && !$0.isHiddenOrHasHiddenAncestor && $0.frame.height > 60 }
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
        let host = NSHostingController(rootView: SettingsView().environment(\.controlActiveState, .key))
        host.sizingOptions = []
        let window = Window(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.title = L10n.shared.s.settingsTitle
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.ignoresMouseEvents = true
        window.setContentSize(size)
        return window
    }

    private static func run(page: String?, size: CGSize, look: String, fullHeight: Bool, directory: URL) -> Never {
        prepareApplication(look: look)
        let window = makeWindow(size: size)
        window.setFrameOrigin(origin)
        window.orderFrontRegardless()
        SettingsWindowVisibility.shared.set(true)
        advance(settleSeconds)

        var failures: [String] = []
        let suffix = look == "light" ? "-light" : ""
        /// Grows the window to the content when asked, then draws and logs it.
        func shoot(_ name: String, sidebar: Bool) {
            let visible = scroller(in: window, sidebar: sidebar)?.contentView.bounds.height ?? size.height
            var hidden = hiddenHeight(of: scroller(in: window, sidebar: sidebar))
            let content = visible + hidden
            var height = size.height
            // Lazy pages learn their real height as rows come into view.
            for _ in 0..<4 where (fullHeight || sidebar) && hidden > 0.5 && height < maximumHeight {
                height = min(maximumHeight, height + hidden)
                window.setContentSize(CGSize(width: size.width, height: height))
                advance(0.4)
                hidden = hiddenHeight(of: scroller(in: window, sidebar: sidebar))
            }
            let total = max(content, visible + height - size.height + hidden)
            let file = directory.appendingPathComponent("\(name)\(suffix).png")
            guard let root = window.contentView else { return }
            let frame = root.superview ?? root
            var crop = frame.bounds
            if sidebar, let list = scroller(in: window, sidebar: true) { crop.size.width = list.frame.width }
            if let failure = capture(frame, cropping: crop, to: file) { failures.append("\(name): \(failure)") }
            print("\(file.path)\t\(Int(total)) pt\t\(String(format: "%.1f", total / visible)) screens")
            window.setContentSize(size)
            window.setFrameOrigin(origin)
        }

        if page == nil || page == "sidebar" { shoot("sidebar", sidebar: true) }
        let wanted = targets().filter { page == nil || $0.name.hasPrefix(page ?? "") }
        let tools = toolPages.filter { page == nil || "tool-\($0)".hasPrefix(page ?? "") }
        if wanted.isEmpty, tools.isEmpty, page != "sidebar" { failures.append("no visible page is named \(page ?? "")") }
        for target in wanted {
            SettingsRouter.shared.request(target.destination)
            advance(settleSeconds)
            shoot(target.name, sidebar: false)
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
        let rows = SettingsDirectory.sidebarSections(L10n.shared.s, language: L10n.shared.language,
                                                     isAvailable: { $0.isAvailable })
        print("sidebar: \(rows.map { "\($0.title) \($0.items.count)" }.joined(separator: ", "))")
        failures.forEach { print("SETTINGS SNAPSHOT FAILED: \($0)") }
        exit(failures.isEmpty ? 0 : 1)
    }
}
#endif
