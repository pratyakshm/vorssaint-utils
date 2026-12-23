// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Catalog {
    static func islandLook(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        let editor = FeatureStrings.notchEditor(c.language)
        let appearance = FeatureStrings.appearance(c.language)
        let percent: (Double) -> String = { "\(Int(($0 * 100).rounded()))%" }
        let glass: (String, Double) -> Double = {
            NotchRestingGlass.level(UserDefaults.standard.double(forKey: $0), fallback: $1)
        }
        return [
            Setting("island.canvas", editor.layout, .editor { NotchSettings(.layout) },
                    keywords: [t.size, t.width, t.maximumHeight, editor.addButton]),
            Setting("island.background", appearance.label, islandMaterial(c), changed: syncIsland),
            islandToggle(DefaultsKey.notchRestingGlass, "\(editor.resting): \(t.restingGlass)"),
            Setting("island.transparency", t.restingGlassTransparency,
                    .slider(0...1, step: 0.05, format: percent,
                            get: { 1 - glass(DefaultsKey.notchRestingGlassTint, NotchRestingGlass.defaultTint) },
                            set: { UserDefaults.standard.set(1 - $0, forKey: DefaultsKey.notchRestingGlassTint) }),
                    visible: UserDefaults.standard.bool(forKey: DefaultsKey.notchRestingGlass)),
            Setting("island.frost", t.restingGlassFrost,
                    .slider(0...1, step: 0.05, format: percent,
                            get: { glass(DefaultsKey.notchRestingGlassFrost, NotchRestingGlass.defaultFrost) },
                            set: { UserDefaults.standard.set($0, forKey: DefaultsKey.notchRestingGlassFrost) }),
                    visible: UserDefaults.standard.bool(forKey: DefaultsKey.notchRestingGlass)),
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
                    visible: NotchSupport.hasNotchedDisplay, changed: syncIsland),
            Setting("island.commandBar", FeatureStrings.commandBar(c.language).pageTitle,
                    .editor { NotchMascotSettings(hosted: .commandBar) },
                    keywords: [FeatureStrings.notchMascot(c.language).opensAs])
        ] + islandFit(c)
    }

    /// What the open island is made of. Liquid Glass wins over translucency,
    /// so the two keys are one question.
    private static func islandMaterial(_ c: CatalogContext) -> Control {
        let d = UserDefaults.standard
        let hasLiquid = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26
        let titles = FeatureStrings.appearance(c.language)
        return .choice(options: {
            [Choice("black", SettingsOptionStrings(c.language).black),
             Choice("glass", FeatureStrings.notch(c.language).translucentBackground)]
                + (hasLiquid ? [Choice("liquid", titles.liquidGlass)] : [])
        }, get: {
            if hasLiquid, d.bool(forKey: DefaultsKey.notchLiquidGlassEnabled) { return "liquid" }
            return d.bool(forKey: DefaultsKey.notchTranslucentBackground) ? "glass" : "black"
        }, set: { id in
            AppAppearanceController.shared.notchLiquidGlassEnabled = id == "liquid"
            if id != "liquid" { d.set(id == "glass", forKey: DefaultsKey.notchTranslucentBackground) }
        })
    }

    /// Nudges for a screen where the island's edge does not sit right.
    private static func islandFit(_ c: CatalogContext) -> [Setting] {
        let t = FeatureStrings.notch(c.language)
        func fit(_ key: String, _ title: String, _ range: ClosedRange<Double>, _ step: Double, camera: Bool = false) -> Setting {
            Setting("island." + key, title, .slider(key, range, step: step, format: { "\($0.formatted()) pt" }),
                    section: camera ? t.cameraFit : t.capsuleFit,
                    visible: camera ? NotchSupport.hasNotchedDisplay :
                        NotchSupport.hasDisplayWithoutNotch && NotchSilhouette.current() == .capsule,
                    changed: syncIsland)
        }
        return [
            fit(DefaultsKey.notchCameraFitWidth, t.width, NotchCameraFit.widthRange, 1, camera: true),
            fit(DefaultsKey.notchCameraFitHeight, t.height, NotchCameraFit.heightRange, 0.5, camera: true),
            fit(DefaultsKey.notchCapsuleFitWidth, t.width, NotchCapsuleFit.widthRange, 2),
            fit(DefaultsKey.notchCapsuleFitHeight, t.height, NotchCapsuleFit.heightRange, 1),
            fit(DefaultsKey.notchCapsuleFitDrop, t.fromTop, NotchCapsuleFit.dropRange, 1)
        ]
    }
}
