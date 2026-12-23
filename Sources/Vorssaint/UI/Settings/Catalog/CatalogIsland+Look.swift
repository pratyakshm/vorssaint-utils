// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    static func islandLook(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let editor = FeatureStrings.notchEditor(c.language)
        let appearance = FeatureStrings.appearance(c.language)
        let keys = [DefaultsKey.notchLiquidGlassEnabled, DefaultsKey.notchTranslucentBackground,
                    DefaultsKey.notchRestingGlass]
        var styles = [(Choice("black", IslandStrings(c.language).black), [false, false, false]),
                      (Choice("glass", t.translucentBackground), [false, true, true])]
        if #available(macOS 26, *) {
            styles.append((Choice("liquid", appearance.liquidGlass), [true, true, true]))
        }
        let details = [
            islandToggle(DefaultsKey.notchTranslucentBackground, t.translucentBackground),
            islandToggle(DefaultsKey.notchRestingGlass, t.restingGlass),
            Setting("island.liquid", appearance.liquidGlass,
                    .toggle(get: { UserDefaults.standard.bool(forKey: DefaultsKey.notchLiquidGlassEnabled) },
                            set: { AppAppearanceController.shared.notchLiquidGlassEnabled = $0 }),
                    visible: ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26, changed: syncIsland)
        ]
        return [
            Setting("island.canvas", editor.layout, .editor { NotchSettings(.layout) },
                    keywords: [t.size, t.width, t.maximumHeight, editor.addButton]),
            Setting("island.background", appearance.label, islandChoice(keys, styles), changed: syncIsland),
            Setting("island.material", c.t.custom, .page(details)),
            islandToggle(DefaultsKey.notchOutlineEnabled, t.showOutline),
            Setting("island.display", t.display, .choice(DefaultsKey.notchDisplay, [
                Choice(NotchDisplay.automatic.rawValue, t.automatic), Choice(NotchDisplay.builtIn.rawValue, t.builtIn),
                Choice(NotchDisplay.main.rawValue, t.mainDisplay), Choice(NotchDisplay.pointer.rawValue, t.followPointer),
                Choice(NotchDisplay.all.rawValue, t.allDisplays)
            ]), changed: syncIsland),
            Setting("island.shape", t.withoutNotch, .choice(DefaultsKey.notchSilhouette, [
                Choice(NotchSilhouette.capsule.rawValue, t.capsuleShape), Choice(NotchSilhouette.notch.rawValue, t.notchShape)
            ]), visible: NotchSupport.hasDisplayWithoutNotch, changed: syncIsland),
            Setting("island.gap", t.hideMenuBarGap, .toggle(DefaultsKey.notchHideMenuBarGap),
                    visible: NotchSupport.hasNotchedDisplay, changed: syncIsland)
        ]
    }

    static func islandTuning(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let e = FeatureStrings.notchEditor(c.language)
        let ms: (Double) -> String = { "\(Int(($0 * 1000).rounded())) ms" }
        func fit(_ key: String, _ title: String, _ range: ClosedRange<Double>, _ step: Double, camera: Bool = false) -> Setting {
            Setting("island." + key, title, .slider(key, range, step: step, format: { "\($0.formatted()) pt" }),
                    section: camera ? t.cameraFit : t.capsuleFit,
                    visible: camera ? NotchSupport.hasNotchedDisplay :
                        NotchSupport.hasDisplayWithoutNotch && NotchSilhouette.current() == .capsule,
                    changed: syncIsland)
        }
        return [
            Setting("island.hoverDelay", e.activationTime,
                    .slider(DefaultsKey.notchHoverDelay, NotchSupport.hoverDelayRange, step: 0.05, format: ms),
                    changed: syncIsland),
            Setting("island.closeDelay", e.closeTime,
                    .slider(DefaultsKey.notchCloseDelay, NotchSupport.closeDelayRange, step: 0.05, format: ms),
                    changed: syncIsland),
            Setting("island.spring", e.openingAnimation, .editor { NotchSpringTunerPopover() },
                    keywords: ["spring", "mass", "stiffness", "damping"]),
            Setting("island.frost", t.restingGlassFrost, .custom { NotchSettings(.frost) },
                    keywords: [t.restingGlassTransparency],
                    visible: UserDefaults.standard.bool(forKey: DefaultsKey.notchRestingGlass)),
            fit(DefaultsKey.notchCameraFitWidth, t.width, NotchCameraFit.widthRange, 1, camera: true),
            fit(DefaultsKey.notchCameraFitHeight, t.height, NotchCameraFit.heightRange, 0.5, camera: true),
            fit(DefaultsKey.notchCapsuleFitWidth, t.width, NotchCapsuleFit.widthRange, 2),
            fit(DefaultsKey.notchCapsuleFitHeight, t.height, NotchCapsuleFit.heightRange, 1),
            fit(DefaultsKey.notchCapsuleFitDrop, t.fromTop, NotchCapsuleFit.dropRange, 1)
        ]
    }
}
