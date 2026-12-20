// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

#if VORSSAINT_DEVELOPMENT
import AppKit
import SwiftUI

/// Preview state the dev snapshot probe injects for `--panel-snapshot-active`.
/// Read only by dev-build code paths; nil in every normal run.
enum PanelSnapshotPreview {
    /// Fake fans under manual control, shown instead of the helper's snapshot.
    static var fan: FanControlSnapshot?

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
/// inspected without clicking the menu bar. Usage: `--panel-snapshot <dir>`,
/// or `--panel-snapshot-active <dir>` for preview states (Keep Awake 2 h
/// session set on the dial, Power charging in the accent and again with Low
/// Power Mode on in amber, Fan Control in manual mode).
/// Nothing is written to preferences and no preview touches the system; the
/// live services run only while a tab is captured.
enum PanelSnapshotProbe {
    private struct Tab {
        var section: PanelSectionID
        var name: String
        /// Active mode only: preview state set just before this capture.
        var prepare: (() -> Void)?
    }

    private static let tabs: [Tab] = [
        Tab(section: .system, name: "system"), Tab(section: .keepAwake, name: "keep-awake"),
        Tab(section: .power, name: "power"), Tab(section: .fanControl, name: "fan-control")
    ]

    /// Power twice: charging (accent), then with Low Power Mode on (amber).
    private static let activeTabs: [Tab] = [
        Tab(section: .system, name: "system"), Tab(section: .keepAwake, name: "keep-awake"),
        Tab(section: .power, name: "power-charging") {
            LowPowerModeController.shared.applySnapshotPreview(enabled: false)
        },
        Tab(section: .power, name: "power-low-power") {
            LowPowerModeController.shared.applySnapshotPreview(enabled: true)
        },
        Tab(section: .fanControl, name: "fan-control")
    ]
    private static let scale: CGFloat = 2
    private static let settleSeconds: TimeInterval = 3
    /// The System traces draw from three samples on; the monitor takes one
    /// every two seconds once the tab appears.
    private static let systemSettleSeconds: TimeInterval = 9

    private static func advance(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private static func render(_ view: NSView) -> Data? {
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
        // Fill with the near-black popover background first so the PNG is opaque.
        if let context = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            NSColor(calibratedWhite: 0.06, alpha: 1).setFill()
            NSRect(origin: .zero, size: bounds.size).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        view.cacheDisplay(in: bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }

    private static func applyActivePreviews() {
        KeepAwakeManager.shared.applySnapshotPreview(remaining: 84 * 60, totalMinutes: 120)
        SystemMonitor.snapshotPreview = PanelSnapshotPreview.chargingPower
        PanelSnapshotPreview.fan = PanelSnapshotPreview.activeFans
    }

    static func runAndExit(outputDir: String, active: Bool = false) -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let directory = URL(fileURLWithPath: (outputDir as NSString).expandingTildeInPath, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            print("PANEL SNAPSHOT FAILED: cannot create \(directory.path): \(error)")
            exit(1)
        }
        if active { applyActivePreviews() }
        // Views that only render or animate while the popover is open (Fan
        // Control, the 1 Hz countdown, flow pulses) behave as if it were.
        MenuPanelFocus.shared.setPopoverVisible(true)
        var failures: [String] = []
        for (index, tab) in (active ? activeTabs : tabs).enumerated() {
            let file = directory.appendingPathComponent("\(index + 1)-\(tab.name).png")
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
            let window = NSWindow(contentRect: CGRect(x: -20000, y: -20000, width: 356, height: 900),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .darkAqua)
            window.isOpaque = true
            window.backgroundColor = NSColor(calibratedWhite: 0.06, alpha: 1)
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.orderFrontRegardless()
            // Sampling and helper status start as the view appears; let values fill in.
            advance(tab.section == .system ? systemSettleSeconds : settleSeconds)
            host.layoutSubtreeIfNeeded()
            let size = host.fittingSize
            window.setContentSize(size)
            host.frame = CGRect(origin: .zero, size: size)
            host.layoutSubtreeIfNeeded()
            advance(0.3)
            host.layoutSubtreeIfNeeded()
            if let data = render(host) {
                do {
                    try data.write(to: file)
                    print(file.path)
                } catch {
                    failures.append("could not write \(file.path): \(error)")
                }
            } else {
                failures.append("could not render \(tab.name) at \(size)")
            }
            window.contentView = nil
            window.orderOut(nil)
            window.close()
            advance(0.1)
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
}
#endif
