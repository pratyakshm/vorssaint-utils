// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Monochrome SF Symbols for tools and App settings rows. One size, one weight,
/// one ink; never wrapped in colored tiles.
extension Tool {
    var icon: String {
        switch id {
        // Windows and Dock
        case "switcher": return "rectangle.stack"
        case "dockPreview": return "dock.rectangle"
        case "dockClick": return "cursorarrow.click.2"
        case "windowLayout": return "rectangle.split.2x2"
        case "windowMaximizer": return "arrow.up.left.and.arrow.down.right"
        case "autoQuit": return "xmark.square"
        case "quitProtection": return "shield"
        case "quitApps": return "power"

        // Mouse and keyboard
        case "scrolling": return "arrow.up.arrow.down"
        case "zoom": return "plus.magnifyingglass"
        case "mouseButtons": return "computermouse"
        case "pointer": return "cursorarrow.motionlines"
        case "superKey": return "command"
        case "keyDebounce": return "keyboard"
        case "textSnippets": return "text.quote"

        // Launch
        case "commandBar": return "magnifyingglass"
        case "quickLauncher": return "square.grid.2x2"
        case "quickToggles": return "switch.2"
        case "radialMenu": return "circle.grid.cross"
        case "scratchpad": return "note.text"

        // Clipboard and files
        case "clipboard": return "doc.on.clipboard"
        case "finder": return "folder"
        case "shelf": return "tray.full"
        case "urlCleaner": return "link"

        // Capture
        case "screenshot": return "camera.viewfinder"
        case "screenRecorder": return "record.circle"
        case "screenOCR": return "text.viewfinder"
        case "colorPicker": return "eyedropper"
        case "cameraPreview": return "video"

        // Sound
        case "mixer": return "slider.vertical.3"
        case "soundOutputSwitcher": return "speaker.wave.2"
        case "audioPriority": return "list.number"
        case "micMute": return "mic.slash"
        case "musicBlock": return "music.note"

        // Energy and display
        case "keepAwake": return "cup.and.saucer"
        case "displays": return "sun.max"
        case "bluetoothSleep": return "moon.zzz"
        case "wallpaper": return "photo"
        case "cleaningMode": return "sparkles"

        // System
        case "monitor": return "gauge.with.dots.needle.33percent"
        case "fanControl": return "fan"
        case "island": return "capsule.inset.filled"

        // Work tools
        case "uninstaller": return "trash"
        case "killProcess": return "bolt.horizontal"
        case "portManager": return "network"
        case "cleaner": return "wand.and.stars"
        case "homebrew": return "shippingbox"
        case "appUpdates": return "arrow.down.app"
        case "media": return "photo.on.rectangle.angled"

        // App settings
        case "general": return "gearshape"
        case "menuBar": return "menubar.rectangle"
        case "popover": return "rectangle.topthird.inset.filled"
        case "shortcuts": return "command.square"
        case "permissions": return "hand.raised"
        case "updates": return "arrow.triangle.2.circlepath"
        case "backup": return "externaldrive"
        case "about": return "info.circle"

        default: return "circle"
        }
    }
}
