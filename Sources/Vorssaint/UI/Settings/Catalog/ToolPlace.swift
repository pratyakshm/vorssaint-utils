// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// A part of the Mac, holding the tools that belong together. Home lists
/// these; the catalog still owns every tool and setting.
struct ToolPlace: Identifiable {
    enum ID: String, CaseIterable, Codable {
        case mac, write, launch, island, sleep, sound, capture, windows, input, apps
    }

    let id: ID
    /// Ids of its tools, most telling first: the first one that is on and has
    /// a fact speaks for the place.
    let tools: [String]

    static let all: [ToolPlace] = [
        ToolPlace(id: .mac, tools: ["monitor", "fanControl", "killProcess", "portManager"]),
        ToolPlace(id: .write, tools: ["clipboard", "textSnippets", "urlCleaner", "scratchpad"]),
        ToolPlace(id: .launch, tools: ["commandBar", "quickLauncher", "quickToggles", "radialMenu"]),
        ToolPlace(id: .island, tools: ["island"]),
        ToolPlace(id: .sleep, tools: ["keepAwake", "bluetoothSleep", "displays", "wallpaper", "cleaningMode"]),
        ToolPlace(id: .sound, tools: ["mixer", "soundOutputSwitcher", "audioPriority", "micMute", "musicBlock"]),
        ToolPlace(id: .capture, tools: ["screenshot", "screenRecorder", "screenOCR", "colorPicker", "cameraPreview"]),
        ToolPlace(id: .windows, tools: ["switcher", "dockPreview", "dockClick", "windowLayout", "windowMaximizer",
                                        "autoQuit", "quitProtection", "quitApps"]),
        ToolPlace(id: .input, tools: ["scrolling", "zoom", "mouseButtons", "pointer", "superKey", "keyDebounce"]),
        ToolPlace(id: .apps, tools: ["homebrew", "appUpdates", "uninstaller", "cleaner", "finder", "shelf", "media"]),
    ]

    static func with(_ id: ID) -> ToolPlace { all[ID.allCases.firstIndex(of: id)!] }
    static func of(_ tool: Tool) -> ToolPlace? { all.first { $0.tools.contains(tool.id) } }

    func title(_ c: CatalogContext) -> String {
        let words = SettingsPlaceStrings.localized(c.language)
        switch id {
        case .mac: return words.mac
        case .write: return words.write
        case .launch: return words.launch
        case .island: return FeatureStrings.notch(c.language).title
        case .sleep: return words.sleep
        case .sound: return c.hub.groupSound
        case .capture: return c.t.groupCapture
        case .windows: return words.windows
        case .input: return words.input
        case .apps: return words.apps
        }
    }

    var tint: Color { DS.Settings.placeTint(id) }

    /// The one live number or key a tile shows, from what is already known:
    /// asking must never start a measurement.
    func fact(_ tools: [Tool]) -> String? {
        let on = tools.filter(\.isOn)
        if id == .mac, let celsius = SystemMonitor.shared.snapshot.cpuTemperature {
            let unit = TemperatureUnit(rawValue: UserDefaults.standard.string(forKey: DefaultsKey.temperatureUnit) ?? "")
            return MetricFormat.temperature(celsius, unit: unit ?? .celsius)
        }
        if id == .sleep, let end = KeepAwakeManager.shared.endDate {
            return KeepAwakeCard.remainingText(until: end)
        }
        // A color format says nothing about the place.
        return on.lazy.filter { $0.id != "colorPicker" }.compactMap { $0.readout() }.first
    }
}
