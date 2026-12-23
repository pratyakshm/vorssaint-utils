// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Verifies Catalog ID uniqueness, localized search visibility, reachable
/// addresses, required permission surfaces, and Command Bar alias projection.
enum SettingsSearchCoverageTests {
    static func run(_ suite: TestSuite) {
        let catalogDir = "Sources/Vorssaint/UI/Settings/Catalog"
        let catalogFiles = (try? FileManager.default.contentsOfDirectory(atPath: catalogDir))?
            .filter { $0.hasSuffix(".swift") }
            .sorted()
            .map { catalogDir + "/" + $0 } ?? []
        suite.expect(catalogFiles.count >= 10,
                     "Catalog directory contains its group files (\(catalogFiles.count))")

        var toolIDs: [(id: String, location: String)] = []
        var settingIDs: [(id: String, location: String)] = []
        var combinedCatalogSource = ""
        let toolPattern = try! NSRegularExpression(pattern: #"\bTool\(\s*"([^"]+)"\s*,"#)
        let settingPattern = try! NSRegularExpression(pattern: #"\bSetting\(\s*"([^"]+)"\s*,"#)
        let plainLiteralTitlePattern = try! NSRegularExpression(
            pattern: #"\b(?:Tool|Setting)\(\s*"[^"]+"\s*,(?:\s*\.\w+\s*,)?\s*"([^"\\]*)"\s*,"#)

        for path in catalogFiles {
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
            combinedCatalogSource += text + "\n"
            let codeOnly = text.components(separatedBy: "\n")
                .map { line -> String in
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    return trimmed.hasPrefix("//") ? "" : line
                }
                .joined(separator: "\n")
            let nsCode = codeOnly as NSString
            let fullRange = NSRange(location: 0, length: nsCode.length)
            for match in toolPattern.matches(in: codeOnly, range: fullRange) {
                let id = nsCode.substring(with: match.range(at: 1))
                let line = codeOnly[..<Range(match.range, in: codeOnly)!.lowerBound]
                    .filter { $0 == "\n" }.count + 1
                toolIDs.append((id, "\(path):\(line)"))
            }
            for match in settingPattern.matches(in: codeOnly, range: fullRange) {
                let id = nsCode.substring(with: match.range(at: 1))
                // Dynamic helper prefixes like `"island." + key` end with a dot.
                guard !id.hasSuffix(".") else { continue }
                let line = codeOnly[..<Range(match.range, in: codeOnly)!.lowerBound]
                    .filter { $0 == "\n" }.count + 1
                settingIDs.append((id, "\(path):\(line)"))
            }
            for match in plainLiteralTitlePattern.matches(in: codeOnly, range: fullRange) {
                let title = nsCode.substring(with: match.range(at: 1))
                suite.expect(false, "\(path): Catalog entry uses an unlocalized literal title \"\(title)\"")
            }
        }

        suite.expect(toolIDs.count >= 40, "Catalog defines its tool inventory (\(toolIDs.count))")
        suite.expect(settingIDs.count >= 350, "Catalog defines its setting inventory (\(settingIDs.count))")

        var seenTools: [String: String] = [:]
        for entry in toolIDs {
            suite.expect(seenTools[entry.id] == nil,
                         "Catalog tool id \(entry.id) is unique (\(entry.location) vs \(seenTools[entry.id] ?? ""))")
            seenTools[entry.id] = entry.location
        }
        var seenSettings: [String: String] = [:]
        for entry in settingIDs {
            suite.expect(seenSettings[entry.id] == nil,
                         "Catalog setting id \(entry.id) is unique (\(entry.location) vs \(seenSettings[entry.id] ?? ""))")
            suite.expect(seenTools[entry.id] == nil,
                         "Catalog setting id \(entry.id) does not collide with a tool id")
            seenSettings[entry.id] = entry.location
        }

        // Every feature, standalone anchor, and Island location must remain
        // reachable in the Catalog.
        for feature in AppFeature.allCases {
            suite.expect(combinedCatalogSource.contains(".\(feature.rawValue)"),
                         "Catalog covers feature .\(feature.rawValue)")
        }
        for anchor: SettingsSectionAnchor in [
            .panelConfiguration, .screenshotScrolling, .screenQR,
            .keyboardBrightnessShortcuts, .monitorAlerts, .fanControl, .spacesOrder,
        ] {
            suite.expect(combinedCatalogSource.contains(".\(anchor.rawValue)"),
                         "Catalog claims standalone anchor .\(anchor.rawValue)")
        }
        let islandFiles = catalogFiles.filter { $0.contains("CatalogIsland") }
        let islandSource = islandFiles.compactMap { try? String(contentsOfFile: $0, encoding: .utf8) }.joined(separator: "\n")
        suite.expect(islandSource.contains("notch: .layout")
                     && islandSource.contains("notch: .activity")
                     && islandSource.contains("notch: .behavior")
                     && islandSource.contains("notch: .module(module)"),
                     "CatalogIsland links layout, activity, behavior, and every module destination")

        // New Catalog string tables are non-empty and searchable in every language.
        for (language, _) in LocalizationTests.languages {
            let catalogStrings = FeatureStrings.settingsCatalog(language)
            let appStrings = CatalogAppStrings.localized(language)
            let launchStrings = FeatureStrings.launchSettings(language)
            let captureStrings = FeatureStrings.captureCatalog(language)
            let windowsStrings = FeatureStrings.windowsInput(language)
            let optionStrings = SettingsOptionStrings(language)
            let labels = [catalogStrings.appSettings, appStrings.readings, launchStrings.results,
                          captureStrings.videoAndGIF, windowsStrings.mouseButtonsTitle, optionStrings.popUps, optionStrings.black]
            let tools = labels.enumerated().map { index, title in
                Tool("localized.\(index)", .windows, title, "", features: [.switcher])
            }
            let model = SettingsFeatureTests.SearchModel(catalog: Catalog(language: language, tools: tools))
            for (index, label) in labels.enumerated() {
                suite.expect(!label.isEmpty && model.search(label).contains(.tool(tools[index].id)),
                             "\(language.rawValue): Catalog string \"\(label)\" is non-empty and searchable")
            }
        }

        // Required permission text stays wired on Window tool rows and in the
        // hosted Permissions portal.
        let modelSource = (try? String(contentsOfFile: "Sources/Vorssaint/UI/Settings/Window/SettingsModel.swift",
                                       encoding: .utf8)) ?? ""
        let toolRowSource = (try? String(contentsOfFile: "Sources/Vorssaint/UI/Settings/Window/ToolRow.swift",
                                         encoding: .utf8)) ?? ""
        let catalogAppSource = (try? String(contentsOfFile: "Sources/Vorssaint/UI/Settings/Catalog/CatalogApp.swift",
                                            encoding: .utf8)) ?? ""
        suite.expect(modelSource.contains("for permission in [AppPermission.accessibility, .screenRecording]")
                     && modelSource.contains("t.waitingFormat")
                     && modelSource.contains("t.allow")
                     && toolRowSource.contains("state.needText")
                     && toolRowSource.contains("state.needButton"),
                     "Window tool rows surface missing required permission text and action buttons")
        suite.expect(catalogAppSource.contains("PermissionsPortalSections(")
                     && catalogAppSource.contains("visiblePermissions: AppPermission.allCases")
                     && catalogAppSource.contains("keywords: AppPermission.allCases.map { $0.name(c.hub) }"),
                     "CatalogApp hosts every permission and search finds each one by name")

        // Verify Command Bar alias projection and uniqueness through the
        // extracted production catalogSettingsEntries helper.
        CatalogTestState.reset()
        defer { CatalogTestState.reset() }
        let catalog = Catalog(language: .enUS, tools: [
            Tool("switcher", .windows, "Window switcher", "Switch apps",
                 features: [.switcher],
                 settings: [Setting("switcher.takeOver", "Take over", .toggle(DefaultsKey.switcherTakeOverSystemShortcuts), tier: .core)]),
            Tool("dockClick", .windows, "Dock clicks", "Dock actions",
                 features: [.dockClick, .spacesOrder],
                 settings: [
                    Setting("dockClick.spacesOrder", "Keep Spaces in a fixed order", .feature(.spacesOrder), tier: .core),
                 ]),
            Tool("cleaner", .work, "Cleaner", "Free space",
                 features: [.cleaner], opens: .window(.cleaner)),
        ])
        var actions = [
            CommandBarEntry(id: "action.cleaner", title: "Cleaner", subtitle: "", icon: .symbol("sparkles"), run: { _ in }),
        ]
        let entries = SettingsFeatureTests.SearchCommands.catalogSettingsEntries(
            catalog, settingsTitle: Strings.enUS.settingsTitle, actions: &actions)
        let allEntries = entries + actions
        suite.expect(Set(allEntries.map(\.id)).count == allEntries.count,
                     "Command Bar catalog settings projection emits unique primary IDs")
        let switcherRow = entries.first { $0.id == "settings.switcher" || $0.alternateKeys.contains("settings.switcher") }
        suite.expect(switcherRow != nil
                     && switcherRow!.preferenceKeys.contains("settings.feature.switcher")
                     && switcherRow!.preferenceKeys.contains("settings.setting.switcher"),
                     "Command Bar preserves legacy page, feature, and setting IDs as aliases on one row")
        let cleanerAction = actions.first { $0.id == "action.cleaner" }
        suite.expect(cleanerAction?.alternateKeys.contains("settings.cleaner") == true
                     && cleanerAction?.alternateKeys.contains("settings.feature.cleaner") == true
                     && !entries.contains { $0.id == "settings.cleaner" || $0.id == "settings.feature.cleaner" },
                     "Work tool settings coalesce onto the existing action row without duplicating it")
    }
}
