// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Screenshot to Camera preview, Volume mixer to Music app blocker, Keep awake to
/// Cleaning Mode.
extension Catalog {
    static func captureSoundDisplay(_ c: CatalogContext) -> [Tool] {
        [
            screenshot(c),
            screenRecorder(c),
            screenOCR(c),
            colorPicker(c),
            cameraPreview(c),
            mixer(c),
            soundOutputSwitcher(c),
            audioPriority(c),
            micMute(c),
            musicBlock(c),
            keepAwake(c),
            displays(c),
            bluetoothSleep(c),
            wallpaper(c),
            cleaningMode(c),
        ]
    }

    static func captureFolderDisplayName(forKey key: String) -> String {
        let manager = FileManager.default
        let saved = UserDefaults.standard.string(forKey: key) ?? ""
        if !saved.isEmpty {
            let expanded = (saved as NSString).expandingTildeInPath
            var isDirectory: ObjCBool = false
            if manager.fileExists(atPath: expanded, isDirectory: &isDirectory), isDirectory.boolValue {
                return manager.displayName(atPath: expanded)
            }
        }
        let desktop = manager.urls(for: .desktopDirectory, in: .userDomainMask).first
        return desktop.map { manager.displayName(atPath: $0.path) } ?? "Desktop"
    }

    static func chooseCaptureFolder(forKey key: String) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            UserDefaults.standard.set(url.path, forKey: key)
        }
    }
}
