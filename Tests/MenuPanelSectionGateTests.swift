// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// A tab leaves the panel and the Dynamic Island once none of its gate
/// features is installed, so a row whose feature the gate leaves out is
/// unreachable when that feature is the only one installed. The sections and
/// rows are the production enums, generated from source.
enum MenuPanelSectionGateContract {
    static func run(_ suite: TestSuite) {
        suite.expect(ControlPanelItem.allCases.contains { $0.feature == .smoothScroll },
                     "installed smooth scrolling has a menu bar control")
        suite.expect(PanelSectionID.controls.featureGate.contains(.smoothScroll),
                     "smooth scrolling alone keeps the Controls tab available")
        suite.expect(ControlCategory.category(for: .smoothScroll) == .inputDevices,
                     "smooth scrolling appears in Mouse & keyboard")
        let savedOrder = ControlPanelItem.allCases.filter { $0 != .smoothScroll }.map(\.rawValue)
        let restoredOrder = Defaults.sanitizedPanelItemOrder(savedOrder.joined(separator: ","),
                                                           defaultOrder: ControlPanelItem.allCases.map(\.rawValue))
        suite.expect(restoredOrder == savedOrder + [ControlPanelItem.smoothScroll.rawValue],
                     "existing custom control orders gain smooth scrolling without losing their order")
        func expectGate(_ section: PanelSectionID, keeps features: [AppFeature], _ rows: String) {
            let missing = features.filter { !section.featureGate.contains($0) }.map(\.rawValue)
            suite.expect(missing.isEmpty,
                         "every \(rows) row keeps the \(section.rawValue) tab available, missing \(missing)")
        }
        expectGate(.controls, keeps: ControlPanelItem.allCases.map(\.feature), "control")
        expectGate(.utilities, keeps: UtilityPanelItem.allCases.map(\.feature), "utility")
        expectGate(.toggles, keeps: QuickToggleAction.allCases.map(\.feature), "quick toggle")
        expectGate(.system, keeps: [.connectedDevices], "connected devices")
        suite.expect(PanelSectionID.allCases.filter { !$0.showsInIsland } == [.buds],
                     "only the OnePlus Buds tab stays out of the Dynamic Island")
        suite.expect(PanelSectionID.buds.isAvailable && !PanelSectionID.buds.shownByDefault,
                     "the OnePlus Buds tab needs no hub feature and waits for its hardware")
        suite.expect(SettingsBackupSupport.exportKeys().contains(DefaultsKey.panelShowBuds)
                        && Defaults.registeredDefaults[DefaultsKey.panelShowBuds] == nil,
                     "the OnePlus Buds choice travels with backups and stays unset until made")
        checkSwitchedOffInPanel(suite)
    }

    /// The panel's switch uninstalls a feature and leaves its own key saved.
    private static func checkSwitchedOffInPanel(_ suite: TestSuite) {
        let name = "com.vorssaint.tests.panel-gates.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: name) else {
            suite.expect(false, "the panel gate preferences can be created")
            return
        }
        defer { defaults.removePersistentDomain(forName: name) }
        for feature in AppFeature.allCases {
            defaults.set(false, forKey: feature.availabilityKey)
            feature.enabledKeys.forEach { defaults.set(false, forKey: $0) }
        }
        suite.expect(!PanelSectionID.controls.isAvailable(in: defaults),
                     "Controls leaves the panel with nothing installed and nothing to restore")
        // Dock click and cut/paste keep their install when switched off here.
        let lost = Set(ControlPanelItem.allCases.map(\.feature)).subtracting([.dockClick, .finderCutPaste]).filter { feature in
            guard let key = feature.enabledKeys.first else { return true }
            defaults.set(true, forKey: key)
            defer { defaults.set(false, forKey: key) }
            return !feature.staysInPanel(in: defaults) || !PanelSectionID.controls.isAvailable(in: defaults)
        }
        suite.expect(lost.isEmpty,
                     "Controls and its row stay once the last installed feature is switched off there, lost \(lost.map(\.rawValue))")

        defaults.set(true, forKey: DefaultsKey.clipboardHistoryEnabled)
        defaults.set(true, forKey: DefaultsKey.soundOutputSwitcherEnabled)
        let folder = "Sources/Vorssaint/UI/MenuPanel/"
        let panel = (try? String(contentsOfFile: folder + "MenuPanelView.swift", encoding: .utf8)) ?? ""
        let mixer = (try? String(contentsOfFile: folder + "MixerSection.swift", encoding: .utf8)) ?? ""
        suite.expect(AppFeature.clipboardHistory.staysInPanel(in: defaults)
                        && AppFeature.soundOutputSwitcher.staysInPanel(in: defaults)
                        && PanelSectionID.utilities.isAvailable(in: defaults)
                        && panel.components(separatedBy:
                            "orderedItems.filter { $0.feature.staysInPanel && (editing || isVisible($0)) }").count == 3
                        && mixer.contains("AppFeature.soundOutputSwitcher.staysInPanel {"),
                     "Clipboard and the output switcher stay in the panel once switched off there")
    }
}
