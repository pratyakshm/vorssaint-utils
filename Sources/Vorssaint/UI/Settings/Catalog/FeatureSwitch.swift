// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// One on/off for what is stored as two: installed, and switched on.
extension AppFeature {
    var isOn: Bool {
        isAvailable && (enabledKeys.isEmpty || enabledKeys.contains { UserDefaults.standard.bool(forKey: $0) })
    }

    /// Off only uninstalls: the feature's own keys stay, so on brings it back
    /// as it was. A Mac that cannot run it leaves it off, as the runtime does.
    func turn(on: Bool) {
        guard on != isOn else { return }
        guard on else {
            FeatureRuntime.shared.setAvailable([self], false)
            return
        }
        FeatureRuntime.shared.setAvailable([self], true)
        // Installed all along with its own switch off: the first key is the
        // feature's main behavior, as on a first install.
        guard isAvailable else { return }
        if !isOn, let key = enabledKeys.first {
            UserDefaults.standard.set(true, forKey: key)
            FeatureRuntime.shared.syncSwitch(self)
        }
        switch self {
        case .scrollInverter, .scrollHorizontal, .scrollZoom, .focusFollowsMouse, .smoothScroll, .linearScroll, .scrollSpeed,
             .mouseNavigation, .mouseButtonShortcuts, .middleClick, .mouseClickDebounce, .textSnippets:
            if !Permissions.shared.accessibility { Permissions.shared.requestAccessibility() }
        case .radialMenu:
            let profiles = RadialMenuSupport.decodeProfiles(UserDefaults.standard.data(forKey: DefaultsKey.radialMenuProfiles))
            if RadialMenuSupport.needsAccessibility(profiles), !Permissions.shared.accessibility {
                Permissions.shared.requestAccessibility()
            }
        case .keyboardDebounce, .superKey:
            if !Permissions.shared.accessibility {
                Permissions.shared.requestAccessibility()
                Permissions.shared.openAccessibilitySettings()
            }
        case .soundOutputSwitcher:
            let switcher = SoundOutputSwitcher.shared
            let mixer = AppVolumeMixer.shared
            if switcher.selectedDeviceUIDs().isEmpty,
               let current = mixer.currentOutputDeviceUID,
               mixer.outputDevices.contains(where: { $0.canBeDefaultOutput && $0.uid == current }) {
                switcher.setSelectedDeviceUIDs([current])
            }
        default:
            break
        }
    }

    /// An unavailable switch can be offered again once it has saved behavior.
    func wasSwitchedOn(saved: [String: Any]) -> Bool {
        if isOn { return true }
        if enabledKeys.isEmpty { return saved[availabilityKey] != nil }
        return enabledKeys.contains { UserDefaults.standard.bool(forKey: $0) }
    }

    /// Whether Settings may mention it: a Mac without the hardware never
    /// hears of the feature, unless it is on already.
    var isOffered: Bool { isHardwareSupported || isAvailable }
}

extension Tool {
    var isOffered: Bool { features.isEmpty || features.contains(where: \.isOffered) }
    /// App settings and other rows without a feature count as neither.
    var isOn: Bool {
        if unavailableNote?() != nil { return false }
        if let active, active() { return true }
        return features.contains(where: \.isOn)
    }
    var featuresOn: Int { features.filter(\.isOn).count }

    func shows(_ setting: Setting) -> Bool {
        if let feature = setting.feature, feature != main, !feature.isOn { return false }
        if case .feature(let own) = setting.control, !own.isOffered { return false }
        return setting.visible()
    }

    func allows(_ setting: Setting) -> Bool {
        guard unavailableNote?() == nil else { return setting.worksWhileOff && setting.enabled() }
        return (setting.worksWhileOff || main?.isOn ?? true) && setting.enabled()
    }

    /// Deep settings inherit every enclosing page's visibility and enabled state.
    func shows(_ found: Catalog.Found) -> Bool {
        found.path.allSatisfy { shows($0) && allows($0) } && shows(found.setting)
    }

    func allows(_ found: Catalog.Found) -> Bool {
        found.path.allSatisfy { shows($0) && allows($0) } && allows(found.setting)
    }
}
