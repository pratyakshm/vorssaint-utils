// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

#if VORSSAINT_DEVELOPMENT
import AppKit
import SwiftUI

/// Preview state the dev snapshot probe injects outside its live mode.
/// Read only by dev-build code paths; nil in every normal run.
enum PanelSnapshotPreview {
    /// Fake fans under manual control, shown instead of the helper's snapshot.
    static var fan: FanControlSnapshot?
    /// Leaves tabs unbuilt until their first visit, to time a cold one.
    static var skipsWarmPages = false

    static let activeFans = FanControlSnapshot(
        fans: [
            FanControlFanReading(index: 0, actualRPM: 3_480, minimumRPM: 1_200, maximumRPM: 6_000,
                                 targetRPM: 3_600, isManuallyControlled: true),
            FanControlFanReading(index: 1, actualRPM: 3_720, minimumRPM: 1_200, maximumRPM: 6_000,
                                 targetRPM: 3_600, isManuallyControlled: true)
        ],
        isCooling: true,
        endsAt: nil,
        stopReason: nil,
        coolingLevel: 60,
        configuration: .manual(level: 60),
        temperatures: [
            FanControlTemperatureReading(source: .hottestSoC, celsius: 74),
            FanControlTemperatureReading(source: .hottestCPU, celsius: 71),
            FanControlTemperatureReading(source: .hottestGPU, celsius: 58)
        ],
        gpuPoweredDown: false
    )

    /// The same fans under macOS control: live RPM, nothing targeted.
    static let systemFans = FanControlSnapshot(
        fans: [
            FanControlFanReading(index: 0, actualRPM: 2_310, minimumRPM: 1_200, maximumRPM: 6_000,
                                 targetRPM: 0, isManuallyControlled: false),
            FanControlFanReading(index: 1, actualRPM: 2_480, minimumRPM: 1_200, maximumRPM: 6_000,
                                 targetRPM: 0, isManuallyControlled: false)
        ],
        isCooling: false,
        endsAt: nil,
        stopReason: nil,
        coolingLevel: nil,
        configuration: FanControlConfiguration(mode: .system,
                                               manualLevel: FanControlPolicy.defaultCoolingLevel,
                                               curves: []),
        temperatures: [
            FanControlTemperatureReading(source: .hottestSoC, celsius: 56),
            FanControlTemperatureReading(source: .hottestCPU, celsius: 54),
            FanControlTemperatureReading(source: .hottestGPU, celsius: 47)
        ],
        gpuPoweredDown: false
    )

    private static let powerLock = NSLock()
    private static var powerIdleStorage = false

    /// Which power preview the monitor's queue injects: charging, or idle.
    static var powerIdle: Bool {
        get { powerLock.withLock { powerIdleStorage } }
        set { powerLock.withLock { powerIdleStorage = newValue } }
    }

    static func power(_ snapshot: inout SystemSnapshot) {
        if powerIdle { idlePower(&snapshot) } else { chargingPower(&snapshot) }
    }

    /// Plugged in with the battery held at 82 percent: the adapter feeds the
    /// Mac and nothing flows to or from the battery.
    static func idlePower(_ snapshot: inout SystemSnapshot) {
        chargingPower(&snapshot)
        guard var power = snapshot.power else { return }
        power.isCharging = false
        power.chargePercent = 82
        power.adapterWatts = 13
        power.systemWatts = 12
        power.batteryWatts = 0
        snapshot.power = power
    }

    /// A charging Mac on a 70 W adapter with a live wattage trace.
    static func chargingPower(_ snapshot: inout SystemSnapshot) {
        var power = snapshot.power ?? PowerReading()
        power.hasBattery = true
        power.externalConnected = true
        power.isCharging = true
        power.chargePercent = 64
        power.adapterMaxWatts = 70
        power.adapterWatts = 41.6
        power.systemWatts = 12.4
        power.batteryWatts = 28.3
        power.timeRemainingSeconds = nil
        if power.healthPercent == nil { power.healthPercent = 92 }
        if power.cycleCount == nil { power.cycleCount = 307 }
        snapshot.power = power
        snapshot.systemPowerHistory = (0..<48).map { index in
            let t = Double(index)
            return 11 + 2.4 * sin(t / 4.2) + 1.3 * sin(t / 1.7 + 0.8) + (index > 36 ? 2.2 : 0)
        }
    }
}

/// Renders each menu bar popover tab offscreen to a PNG, so the panel can be
/// inspected without clicking the menu bar. Usage:
/// - `--panel-snapshot <dir>`: every tab with this Mac's live readings.
/// - `--panel-snapshot-active <dir>`: preview states (Keep Awake off and with
///   a 2 h session, Power charging, with Low Power Mode on, and idle, Fan
///   Control manual and under macOS control, OnePlus Buds connected) and the
///   opened detail of each tab.
/// - `--panel-switch-frames <dir>`: height log and frames of tab switches.
/// - `--panel-switch-stalls <dir>`: how long each tab switch blocks the main
///   thread, on each tab's first visit and on later ones. Compare runs of the
///   same build type (`--dev --optimized`).
/// `--appearance light|dark` beside any of them picks the look (default dark);
/// light files end in `-light`. Nothing is written to preferences and no
/// preview touches the system or Bluetooth; the live services run only while a
/// tab is captured.
enum PanelSnapshotProbe {
    /// Logs read the same whatever the Mac's region.
    private static let posix = Locale(identifier: "en_US_POSIX")

    enum Mode {
        case live, active, switchFrames, switchStalls
    }

    enum Look: String {
        case light, dark

        var appearance: NSAppearance? { NSAppearance(named: self == .light ? .aqua : .darkAqua) }

        /// Stands in for the popover material behind the panel.
        var background: NSColor {
            self == .light
                ? NSColor(srgbRed: 0xEC / 255, green: 0xEC / 255, blue: 0xEE / 255, alpha: 1)
                : NSColor(calibratedWhite: 0.06, alpha: 1)
        }

        var fileSuffix: String { self == .light ? "-light" : "" }
    }

    private struct Tab {
        var section: PanelSectionID
        var name: String
        var settle: TimeInterval = PanelSnapshotProbe.settleSeconds
        /// Preview state set just before this capture.
        var prepare: (() -> Void)?
        /// Text of a button pressed before the capture, to open its detail.
        var press: (() -> String)?
    }

    private static let settleSeconds: TimeInterval = 3
    /// The System traces draw from three samples on; the monitor takes one
    /// every two seconds once the tab appears.
    private static let systemSettleSeconds: TimeInterval = 9
    private static let scale: CGFloat = 2
    private static let panelWidth: CGFloat = 356
    private static let windowOrigin = CGPoint(x: -20_000, y: -20_000)

    /// Buds come last: their preview must be in place before the tab shows,
    /// and it lights a dock dot the live tabs should not carry.
    private static let tabs: [Tab] = [
        Tab(section: .system, name: "system", settle: systemSettleSeconds),
        Tab(section: .keepAwake, name: "keep-awake"),
        Tab(section: .power, name: "power"),
        Tab(section: .fanControl, name: "fan-control"),
        Tab(section: .buds, name: "buds", prepare: { OnePlusBudsService.shared.applySnapshotPreview() })
    ]

    /// Keep Awake off is captured before the session preview starts, because
    /// the preview has no way back.
    private static let activeTabs: [Tab] = [
        Tab(section: .system, name: "system", settle: systemSettleSeconds),
        Tab(section: .system, name: "system-detail", press: { L10n.shared.s.cpuLabel }),
        Tab(section: .keepAwake, name: "keep-awake-off"),
        Tab(section: .keepAwake, name: "keep-awake-session", prepare: { startKeepAwakePreview() }),
        Tab(section: .keepAwake, name: "keep-awake-detail", press: { L10n.shared.s.keepAwakeOptions }),
        Tab(section: .power, name: "power-charging", prepare: {
            LowPowerModeController.shared.applySnapshotPreview(enabled: false)
        }),
        Tab(section: .power, name: "power-low-power", prepare: {
            LowPowerModeController.shared.applySnapshotPreview(enabled: true)
        }),
        // Long enough for a sample with the idle numbers at any usual interval.
        Tab(section: .power, name: "power-idle", settle: 6, prepare: {
            LowPowerModeController.shared.applySnapshotPreview(enabled: false)
            PanelSnapshotPreview.powerIdle = true
        }),
        Tab(section: .power, name: "power-detail", press: { L10n.shared.s.energyAppsTitle }),
        Tab(section: .fanControl, name: "fan-control-manual", prepare: {
            PanelSnapshotPreview.fan = PanelSnapshotPreview.activeFans
        }),
        Tab(section: .fanControl, name: "fan-control-system", prepare: {
            PanelSnapshotPreview.fan = PanelSnapshotPreview.systemFans
        }),
        Tab(section: .fanControl, name: "fan-control-detail", press: {
            FeatureStrings.fanControl(L10n.shared.language).customCurveButton
        }),
        Tab(section: .buds, name: "buds"),
        Tab(section: .buds, name: "buds-detail", press: { FeatureStrings.onePlusBuds(L10n.shared.language).equalizer })
    ]

    /// Presses the first button whose spoken label holds `text`. Each page has
    /// a hosting view of its own, which its parent does not list as a child.
    private static func press(_ text: String, in node: AnyObject) -> Bool {
        if node.accessibilityRole?() == .button,
           node.accessibilityLabel?()?.localizedCaseInsensitiveContains(text) == true {
            return node.accessibilityPerformPress?() ?? false
        }
        if (node.accessibilityChildren?() ?? []).contains(where: { press(text, in: $0 as AnyObject) }) { return true }
        return (node as? NSView)?.subviews.contains { press(text, in: $0) } ?? false
    }

    private static func startKeepAwakePreview() {
        KeepAwakeManager.shared.applySnapshotPreview(remaining: 84 * 60, totalMinutes: 120)
    }

    private static func advance(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    // MARK: Rendering

    private static func bitmap(of view: NSView, look: Look) -> NSBitmapImageRep? {
        let bounds = view.bounds
        guard bounds.width > 0, bounds.height > 0,
              let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: Int(bounds.width * scale),
                                         pixelsHigh: Int(bounds.height * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        // Points stay at the view's size, so the extra pixels are density.
        rep.size = bounds.size
        // Fill with the popover background first so the PNG is opaque.
        if let context = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            look.background.setFill()
            NSRect(origin: .zero, size: bounds.size).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        view.cacheDisplay(in: bounds, to: rep)
        return rep
    }

    /// Writes one PNG; returns what went wrong, or nil.
    private static func write(_ rep: NSBitmapImageRep?, to file: URL) -> String? {
        guard let data = rep?.representation(using: .png, properties: [:]) else {
            return "could not render \(file.lastPathComponent)"
        }
        do {
            try data.write(to: file)
            print(file.path)
            return nil
        } catch {
            return "could not write \(file.path): \(error)"
        }
    }

    private static func makeWindow(hosting host: NSView, look: Look) -> NSWindow {
        let window = NSWindow(contentRect: CGRect(origin: windowOrigin, size: CGSize(width: panelWidth, height: 900)),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = look.appearance
        window.isOpaque = true
        window.backgroundColor = look.background
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        return window
    }

    private static func close(_ window: NSWindow) {
        window.contentView = nil
        window.orderOut(nil)
        window.close()
        advance(0.1)
    }

    // MARK: Runs

    static func runAndExit(outputDir: String, mode: Mode, look: Look) -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.appearance = look.appearance
        let directory = URL(fileURLWithPath: (outputDir as NSString).expandingTildeInPath, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            print("PANEL SNAPSHOT FAILED: cannot create \(directory.path): \(error)")
            exit(1)
        }
        if mode != .live {
            SystemMonitor.snapshotPreview = PanelSnapshotPreview.power
            PanelSnapshotPreview.fan = PanelSnapshotPreview.activeFans
            OnePlusBudsService.shared.applySnapshotPreview()
        }
        // Views that only render or animate while the popover is open (Fan
        // Control, the 1 Hz countdown, flow pulses) behave as if it were.
        MenuPanelFocus.shared.setPopoverVisible(true)
        let failures: [String]
        switch mode {
        case .live: failures = captureTabs(tabs, in: directory, look: look)
        case .active: failures = captureTabs(activeTabs, in: directory, look: look)
        case .switchFrames: failures = captureSwitches(in: directory, look: look)
        case .switchStalls: failures = measureStalls(in: directory, look: look)
        }
        PanelLayout.snapshotForcedSection = nil
        MenuPanelFocus.shared.setPopoverVisible(false)
        SystemMonitor.shared.setMenuPanelNeeds(.none)
        if PanelSnapshotPreview.fan == nil {
            FanControlService.shared.panelDidDisappear()
        }
        advance(0.1)
        failures.forEach { print($0) }
        exit(failures.isEmpty ? 0 : 1)
    }

    private static func captureTabs(_ tabs: [Tab], in directory: URL, look: Look) -> [String] {
        var failures: [String] = []
        if tabs.contains(where: { $0.press != nil }) {
            // SwiftUI lists its buttons only once an assistive app asks.
            NSApp.perform(Selector(("accessibilitySetValue:forAttribute:")), with: true,
                          with: "AXEnhancedUserInterface")
        }
        for (index, tab) in tabs.enumerated() {
            let file = directory.appendingPathComponent("\(index + 1)-\(tab.name)\(look.fileSuffix).png")
            // Render hidden and unavailable tabs too (rendering only; preferences are untouched).
            PanelLayout.snapshotForcedSection = tab.section
            guard PanelLayout.isVisibleInPanel(tab.section) else {
                failures.append("\(tab.name) could not be shown; skipped")
                continue
            }
            tab.prepare?()
            // The panel reads this request as it appears and selects the tab.
            MenuPanelFocus.shared.focus(tab.section)
            let host = NSHostingView(rootView: MenuPanelView())
            let window = makeWindow(hosting: host, look: look)
            // Sampling and helper status start as the view appears; let values fill in.
            advance(tab.settle)
            if let text = tab.press?() {
                if !press(text, in: host) { failures.append("\(tab.name): no button \"\(text)\"") }
                advance(settleSeconds)
            }
            host.layoutSubtreeIfNeeded()
            let size = host.fittingSize
            window.setContentSize(size)
            host.frame = CGRect(origin: .zero, size: size)
            host.layoutSubtreeIfNeeded()
            advance(0.3)
            host.layoutSubtreeIfNeeded()
            if let failure = write(bitmap(of: host, look: look), to: file) {
                failures.append(failure)
            }
            close(window)
        }
        return failures
    }

    // MARK: Tab switches

    private static let switchRoute: [(section: PanelSectionID, name: String)] = [
        (.system, "system"), (.keepAwake, "keep-awake"), (.power, "power"),
        (.fanControl, "fan-control"), (.buds, "buds"), (.system, "system")
    ]
    private static let switchSeconds: TimeInterval = 0.6
    private static let sampleSeconds: TimeInterval = 0.016
    private static let framesPerSwitch = 6

    /// Shows every tab on the route together, as the real dock would, through
    /// the volatile argument domain: it outranks saved preferences for this
    /// process and is never written to disk.
    private static func showRouteTabs() {
        let defaults = UserDefaults.standard
        var overrides = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        for (section, _) in switchRoute {
            overrides[section.visibilityKey] = true
            if !section.isAvailable {
                for feature in section.featureGate { overrides[feature.availabilityKey] = true }
            }
        }
        defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain)
        defaults.setVolatileDomain(overrides, forName: UserDefaults.argumentDomain)
    }

    /// Resizes the window to the panel with its top edge held, as the popover
    /// does under the menu bar. Returns the panel height.
    @discardableResult
    private static func fit(_ window: NSWindow, to host: NSView, top: CGFloat) -> CGFloat {
        host.layoutSubtreeIfNeeded()
        let height = host.fittingSize.height
        if abs(window.frame.height - height) > 0.01 || abs(window.frame.maxY - top) > 0.01 {
            window.setFrame(CGRect(x: windowOrigin.x, y: top - height, width: panelWidth, height: height),
                            display: false)
            host.layoutSubtreeIfNeeded()
        }
        return height
    }

    /// Distance from the window's fixed top edge down to the section's scroll
    /// view. SwiftUI exposes no view for the top bar, but the two sit a fixed
    /// distance apart, so this moves exactly when the top bar does.
    private static func scrollTop(in host: NSView, top: CGFloat) -> CGFloat? {
        var queue: [NSView] = [host]
        while !queue.isEmpty {
            let view = queue.removeFirst()
            if view is NSScrollView, let window = view.window, view.bounds.height > 0 {
                return top - window.convertToScreen(view.convert(view.bounds, to: nil)).maxY
            }
            queue.append(contentsOf: view.subviews)
        }
        return nil
    }

    /// Walks the route twice: first only sampling, so rendering cannot disturb
    /// the timing, then again for the frames.
    private static func captureSwitches(in directory: URL, look: Look) -> [String] {
        startKeepAwakePreview()
        LowPowerModeController.shared.applySnapshotPreview(enabled: false)
        showRouteTabs()
        let hidden = switchRoute.filter { !PanelLayout.isVisibleInPanel($0.section) }.map(\.name)
        guard hidden.isEmpty else { return ["could not show: \(hidden.joined(separator: ", "))"] }

        MenuPanelFocus.shared.focus(switchRoute[0].section)
        let host = NSHostingView(rootView: MenuPanelView())
        let window = makeWindow(hosting: host, look: look)
        let top = window.frame.maxY
        advance(systemSettleSeconds)
        fit(window, to: host, top: top)
        advance(0.3)
        fit(window, to: host, top: top)
        // The panel's own padding puts the top bar 14 pt under the edge.
        let barOffset = (scrollTop(in: host, top: top) ?? 0) - 14

        var failures: [String] = []
        for capturing in [false, true] {
            for index in 1..<switchRoute.count {
                let name = "\(switchRoute[index - 1].name)-to-\(switchRoute[index].name)"
                if capturing {
                    let frames = switchFrames(to: switchRoute[index].section, host: host,
                                              window: window, top: top, look: look)
                    for (step, frame) in frames.enumerated() {
                        let file = "switch-\(index)-\(name)-frame-\(step + 1)-\(frame.milliseconds)ms\(look.fileSuffix).png"
                        if let failure = write(frame.bitmap, to: directory.appendingPathComponent(file)) {
                            failures.append(failure)
                        }
                    }
                } else {
                    print("SWITCH \(index) \(name)")
                    sampleSwitch(to: switchRoute[index], host: host, window: window, top: top, barOffset: barOffset)
                }
                // Let the new tab finish its own springs and first samples.
                settle(window, host: host, top: top)
            }
        }
        close(window)
        return failures
    }

    private static func settle(_ window: NSWindow, host: NSView, top: CGFloat) {
        for _ in 0..<20 {
            advance(0.1)
            fit(window, to: host, top: top)
        }
    }

    private static func sampleSwitch(to target: (section: PanelSectionID, name: String), host: NSView,
                                     window: NSWindow, top: CGFloat, barOffset: CGFloat) {
        let before = fit(window, to: host, top: top)
        var heights: [CGFloat] = []
        var bars: [CGFloat] = []
        var largestStep: CGFloat = 0
        let start = Date()
        MenuPanelFocus.shared.focus(target.section)
        var elapsed: TimeInterval = 0
        while elapsed < switchSeconds {
            advance(sampleSeconds)
            let height = fit(window, to: host, top: top)
            elapsed = Date().timeIntervalSince(start)
            let bar = scrollTop(in: host, top: top).map { $0 - barOffset }
            largestStep = max(largestStep, abs(height - (heights.last ?? before)))
            heights.append(height)
            if let bar { bars.append(bar) }
            print(String(format: "%4d ms  %@  height %.1f  topbar-y %@", locale: posix, Int((elapsed * 1000).rounded()),
                         target.name, Double(height), bar.map { String(format: "%.1f", locale: posix, Double($0)) } ?? "-"))
        }
        let drift = (bars.max() ?? 0) - (bars.min() ?? 0)
        print(String(format: "SUMMARY %@  height %.1f -> %.1f  min %.1f  max %.1f  largest step %.1f  topbar drift %.1f", locale: posix,
                     target.name, Double(before), Double(heights.last ?? before), Double(heights.min() ?? before),
                     Double(heights.max() ?? before), Double(largestStep), Double(drift)))
    }

    private static func switchFrames(to section: PanelSectionID, host: NSView, window: NSWindow,
                                     top: CGFloat, look: Look) -> [(milliseconds: Int, bitmap: NSBitmapImageRep?)] {
        fit(window, to: host, top: top)
        var frames: [(milliseconds: Int, bitmap: NSBitmapImageRep?)] = []
        let start = Date()
        MenuPanelFocus.shared.focus(section)
        for step in 1...framesPerSwitch {
            let due = switchSeconds * Double(step) / Double(framesPerSwitch)
            repeat {
                advance(sampleSeconds)
                fit(window, to: host, top: top)
            } while Date().timeIntervalSince(start) < due
            let milliseconds = Int((Date().timeIntervalSince(start) * 1000).rounded())
            frames.append((milliseconds, bitmap(of: host, look: look)))
        }
        return frames
    }

    // MARK: Main-thread stalls

    private static let repeatWalks = 6
    private static let stallSeconds: TimeInterval = 0.5

    /// Times every switch in a real NSPopover set up as the app's own, so the
    /// numbers include AppKit resizing the popover window each frame. Only the
    /// window's transparency differs: it is on screen (an offscreen window has
    /// no display to pace its animations) but fully clear and ignores the
    /// pointer. What the window server spends compositing is not in here, nor
    /// what the app does on its own when the popover's window resizes.
    /// The first popover keeps its tabs unbuilt until they are visited; the
    /// second has them built while it is idle, as in the app.
    private static func measureStalls(in directory: URL, look: Look) -> [String] {
        startKeepAwakePreview()
        LowPowerModeController.shared.applySnapshotPreview(enabled: false)
        showRouteTabs()
        PanelSnapshotPreview.skipsWarmPages = true
        let cold = timeSwitches(walks: 1, look: look)
        PanelSnapshotPreview.skipsWarmPages = false
        let walks = timeSwitches(walks: 1 + repeatWalks, look: look)
        guard let cold = cold.first, let first = walks.first else { return ["the popover did not open"] }

        var lines = ["Longest main run loop pass per switch, ms. In brackets the longest stretch of passes with no sleep between.",
                     "unbuilt: first visit, tab never built. first: first visit after the open popover was idle.",
                     "again: \(repeatWalks) later visits. >8: passes over 8 ms, all later visits together.",
                     "switch                      unbuilt         first           again median    again worst     >8"]
        for index in cold.indices {
            let name = "\(switchRoute[index].name) > \(switchRoute[index + 1].name)"
            let again = walks.dropFirst().map { $0[index] }.sorted { $0.longest < $1.longest }
            lines.append(name.padding(toLength: 26, withPad: " ", startingAt: 0)
                + [cold[index], first[index], again[again.count / 2], again[again.count - 1]]
                    .map { String(format: "%6.1f (%5.1f)  ", locale: posix, $0.longest, $0.stretch) }.joined()
                + "\(again.map(\.slow).reduce(0, +))")
        }
        let report = lines.joined(separator: "\n")
        print(report)
        let file = directory.appendingPathComponent("switch-stalls\(look.fileSuffix).txt")
        do { try (report + "\n").write(to: file, atomically: true, encoding: .utf8) } catch {
            return ["could not write \(file.path): \(error)"]
        }
        return []
    }

    /// Opens a popover and walks the route; one row per walk.
    private static func timeSwitches(walks: Int, look: Look) -> [[MainThreadClock.Stall]] {
        guard let screen = NSScreen.withMenuBar else { return [] }
        MenuPanelFocus.shared.focus(switchRoute[0].section)

        let anchor = NSWindow(contentRect: CGRect(x: screen.visibleFrame.midX, y: screen.visibleFrame.maxY - 2,
                                                  width: 20, height: 2),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        anchor.alphaValue = 0
        anchor.ignoresMouseEvents = true
        anchor.isReleasedWhenClosed = false
        let anchorView = NSView(frame: CGRect(x: 0, y: 0, width: 20, height: 2))
        anchor.contentView = anchorView
        anchor.orderFrontRegardless()
        let popover = NSPopover()
        popover.behavior = .applicationDefined
        popover.animates = false
        popover.hasFullSizeContent = PanelSurface.popoverHostsFullSizeContent
        popover.appearance = look.appearance
        let host = NSHostingController(rootView: MenuPanelView())
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        host.view.layoutSubtreeIfNeeded()
        popover.show(relativeTo: anchorView.bounds, of: anchorView, preferredEdge: .minY)
        guard popover.isShown, let window = host.view.window else { return [] }
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        advance(settleSeconds)

        let clock = MainThreadClock()
        let result = (0..<walks).map { _ in
            (1..<switchRoute.count).map { index in
                clock.start()
                MenuPanelFocus.shared.focus(switchRoute[index].section)
                advance(stallSeconds)
                let stall = clock.stop()
                advance(1)
                return stall
            }
        }
        popover.close()
        anchor.close()
        advance(0.5)
        return result
    }

    /// Times each pass of the main run loop, from waking to going back to
    /// sleep: while it lasts the app takes no event and shows no frame. The
    /// observers bracket everything else in the pass, Core Animation's commit
    /// included.
    private final class MainThreadClock {
        struct Stall {
            var longest = 0.0
            /// Longest run of passes with under 0.2 ms of sleep between them.
            var stretch = 0.0
            /// Passes over 8 ms.
            var slow = 0
        }

        private var observers: [CFRunLoopObserver] = []
        private var began: Double?
        private var stretchBegan = 0.0
        private var ended = 0.0
        private var result = Stall()

        private static var now: Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e6 }

        func start() {
            result = Stall()
            let now = Self.now
            began = now
            stretchBegan = now
            let wake: CFRunLoopActivity = [.entry, .afterWaiting]
            let sleep: CFRunLoopActivity = [.beforeWaiting, .exit]
            observers = [(wake, CFIndex.min), (sleep, CFIndex.max)].compactMap { activity, order in
                CFRunLoopObserverCreateWithHandler(nil, activity.rawValue, true, order) { [weak self] _, activity in
                    if wake.contains(activity) { self?.woke() } else { self?.slept() }
                }
            }
            observers.forEach { CFRunLoopAddObserver(CFRunLoopGetMain(), $0, .commonModes) }
        }

        private func woke() {
            let now = Self.now
            began = now
            if now - ended >= 0.2 { stretchBegan = now }
        }

        private func slept() {
            guard let began else { return }
            self.began = nil
            ended = Self.now
            result.longest = max(result.longest, ended - began)
            result.stretch = max(result.stretch, ended - stretchBegan)
            if ended - began > 8 { result.slow += 1 }
        }

        func stop() -> Stall {
            slept()
            observers.forEach { CFRunLoopRemoveObserver(CFRunLoopGetMain(), $0, .commonModes) }
            observers = []
            return result
        }
    }
}
#endif
