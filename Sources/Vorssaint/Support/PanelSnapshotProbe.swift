// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

#if VORSSAINT_DEVELOPMENT
import AppKit
import SwiftUI

/// Renders each menu bar popover tab offscreen to a PNG, so the panel can be
/// inspected without clicking the menu bar. Usage: `--panel-snapshot <dir>`.
/// Nothing is written to preferences; the live services run only while a tab
/// is captured.
enum PanelSnapshotProbe {
    private static let tabs: [(section: PanelSectionID, name: String)] = [
        (.system, "system"), (.keepAwake, "keep-awake"), (.power, "power"), (.fanControl, "fan-control")
    ]
    private static let scale: CGFloat = 2
    private static let settleSeconds: TimeInterval = 3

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

    static func runAndExit(outputDir: String) -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let directory = URL(fileURLWithPath: (outputDir as NSString).expandingTildeInPath, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            print("PANEL SNAPSHOT FAILED: cannot create \(directory.path): \(error)")
            exit(1)
        }
        var failures: [String] = []
        for (index, tab) in tabs.enumerated() {
            let file = directory.appendingPathComponent("\(index + 1)-\(tab.name).png")
            // Render hidden tabs too (rendering only; preferences are untouched).
            PanelLayout.snapshotForcedSection = tab.section
            guard PanelLayout.isVisibleInPanel(tab.section) else {
                failures.append("\(tab.name) is unavailable on this Mac; skipped")
                continue
            }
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
            advance(settleSeconds)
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
        SystemMonitor.shared.setMenuPanelNeeds(.none)
        FanControlService.shared.panelDidDisappear()
        advance(0.1)
        failures.forEach { print($0) }
        exit(failures.isEmpty ? 0 : 1)
    }
}
#endif
