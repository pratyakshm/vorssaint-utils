// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Scrolling, Zoom, Mouse buttons, Pointer, Super key, Key debounce, Text snippets.
extension Catalog {
    static func input(_ c: CatalogContext) -> [Tool] {
        [scrolling(c), zoom(c), mouseButtons(c), pointer(c),
         superKey(c), keyDebounce(c), textSnippets(c)]
    }

    // MARK: - Scrolling

    private static func scrolling(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let w = FeatureStrings.windowsInput(c.language)
        let qp = FeatureStrings.quitProtection(c.language)
        let ex = FeatureStrings.mouseExceptions(c.language)
        let syncScroll = { ScrollInverter.shared.syncWithPreferences() }
        let reloadExceptions = { MouseAppExceptions.shared.reload() }
        let modifiers = scrollModifierChoices(qp: qp, s: s)

        return Tool(
            "scrolling", .input, s.scrollSection, w.scrollingLine,
            features: [.scrollInverter, .smoothScroll, .scrollHorizontal, .linearScroll, .scrollSpeed],
            keywords: [s.tabMouse, s.invertVerticalScroll, s.invertHorizontalScroll,
                       s.smoothScrollName, s.scrollHorizontalName, s.linearScrollName,
                       s.scrollSpeedName, "wheel", "trackpad"],
            settings: [
                Setting("scrolling.invertVertical", s.invertVerticalScroll,
                        .toggle(get: {
                            AppFeature.scrollInverter.isAvailable
                                && defaults.bool(forKey: DefaultsKey.scrollInverterEnabled)
                        }, set: { on in
                            if on, !AppFeature.scrollInverter.isAvailable {
                                FeatureRuntime.shared.setAvailable([.scrollInverter], true, enablingFirstInstalls: false)
                            }
                            defaults.set(on, forKey: DefaultsKey.scrollInverterEnabled)
                            if on, !Permissions.shared.accessibility { Permissions.shared.requestAccessibility() }
                        }),
                        tier: .core,
                        links: [FeatureSettingsDestination(.mouse, sectionAnchor: .scrollDirection)],
                        changed: syncScroll),
                Setting("scrolling.smooth", s.smoothScrollName,
                        .feature(.smoothScroll), tier: .core),
                Setting("scrolling.smoothStep", s.smoothScrollStepLabel,
                        .slider(Double(SmoothScrollSupport.stepRange.lowerBound)
                                    ... Double(SmoothScrollSupport.stepRange.upperBound),
                                step: 10,
                                format: { "\(SmoothScrollSupport.sanitizedStep(Int($0.rounded())))" },
                                get: { Double(SmoothScrollSupport.sanitizedStep(
                                    defaults.integer(forKey: DefaultsKey.smoothScrollStep))) },
                                set: { defaults.set(SmoothScrollSupport.sanitizedStep(Int($0.rounded())),
                                                    forKey: DefaultsKey.smoothScrollStep) }),
                        tier: .core, feature: .smoothScroll),
                Setting("scrolling.horizontal", s.scrollHorizontalName,
                        .feature(.scrollHorizontal), tier: .core),
                Setting("scrolling.invertHorizontal", s.invertHorizontalScroll,
                        .toggle(get: {
                            AppFeature.scrollInverter.isAvailable
                                && defaults.bool(forKey: DefaultsKey.scrollInverterHorizontalEnabled)
                        }, set: { on in
                            if on, !AppFeature.scrollInverter.isAvailable {
                                FeatureRuntime.shared.setAvailable([.scrollInverter], true, enablingFirstInstalls: false)
                            }
                            defaults.set(on, forKey: DefaultsKey.scrollInverterHorizontalEnabled)
                            if on, !Permissions.shared.accessibility { Permissions.shared.requestAccessibility() }
                        }),
                        tier: .core, changed: syncScroll),

                Setting("scrolling.smoothResponse", s.smoothScrollResponseLabel,
                        .slider(Double(SmoothScrollSupport.responseRange.lowerBound)
                                    ... Double(SmoothScrollSupport.responseRange.upperBound),
                                step: 5,
                                format: { "\(SmoothScrollSupport.sanitizedResponse(Int($0.rounded())))%" },
                                get: { Double(SmoothScrollSupport.sanitizedResponse(
                                    defaults.integer(forKey: DefaultsKey.smoothScrollResponse))) },
                                set: { defaults.set(SmoothScrollSupport.sanitizedResponse(Int($0.rounded())),
                                                    forKey: DefaultsKey.smoothScrollResponse) }),
                        section: s.smoothScrollName, feature: .smoothScroll),
                Setting("scrolling.smoothCoast", s.smoothScrollCoastLabel,
                        .slider(Double(SmoothScrollSupport.coastRange.lowerBound)
                                    ... Double(SmoothScrollSupport.coastRange.upperBound),
                                step: 5,
                                format: { "\(SmoothScrollSupport.sanitizedCoast(Int($0.rounded())))%" },
                                get: { Double(SmoothScrollSupport.sanitizedCoast(
                                    defaults.integer(forKey: DefaultsKey.smoothScrollCoast))) },
                                set: { defaults.set(SmoothScrollSupport.sanitizedCoast(Int($0.rounded())),
                                                    forKey: DefaultsKey.smoothScrollCoast) }),
                        section: s.smoothScrollName, feature: .smoothScroll),
                Setting("scrolling.smoothExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.smoothScroll.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: s.smoothScrollName, note: ex.captionSmoothScroll,
                        feature: .smoothScroll, changed: reloadExceptions),

                Setting("scrolling.horizontalModifier", s.scrollHorizontalModifierLabel,
                        .choice(DefaultsKey.scrollHorizontalModifier, modifiers),
                        section: s.scrollHorizontalName, feature: .scrollHorizontal, changed: syncScroll),

                Setting("scrolling.linear", s.linearScrollName,
                        .feature(.linearScroll), section: s.linearScrollName, note: s.linearScrollCaption),
                Setting("scrolling.linearLines", s.linearScrollLinesLabel,
                        .slider(Double(ScrollWheelSupport.linesPerNotchRange.lowerBound)
                                    ... Double(ScrollWheelSupport.linesPerNotchRange.upperBound),
                                step: 1,
                                format: { "\(ScrollWheelSupport.sanitizedLinesPerNotch(Int($0.rounded())))" },
                                get: { Double(ScrollWheelSupport.sanitizedLinesPerNotch(
                                    defaults.integer(forKey: DefaultsKey.linearScrollLines))) },
                                set: { defaults.set(ScrollWheelSupport.sanitizedLinesPerNotch(Int($0.rounded())),
                                                    forKey: DefaultsKey.linearScrollLines) }),
                        section: s.linearScrollName, feature: .linearScroll),
                Setting("scrolling.linearExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.linearScroll.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: s.linearScrollName, note: ex.captionLinearScroll,
                        feature: .linearScroll, changed: reloadExceptions),

                Setting("scrolling.speed", s.scrollSpeedName,
                        .feature(.scrollSpeed), section: s.scrollSpeedName, note: s.scrollSpeedCaption),
                Setting("scrolling.speedModifier", s.scrollHorizontalModifierLabel,
                        .choice(DefaultsKey.scrollSpeedModifier, modifiers),
                        section: s.scrollSpeedName, feature: .scrollSpeed, changed: syncScroll),
                Setting("scrolling.speedMultiplier", s.scrollSpeedMultiplierLabel,
                        .slider(Double(ScrollWheelSupport.speedMultiplierRange.lowerBound)
                                    ... Double(ScrollWheelSupport.speedMultiplierRange.upperBound),
                                step: 1,
                                format: { "\(ScrollWheelSupport.sanitizedSpeedMultiplier(Int($0.rounded())))×" },
                                get: { Double(ScrollWheelSupport.sanitizedSpeedMultiplier(
                                    defaults.integer(forKey: DefaultsKey.scrollSpeedMultiplier))) },
                                set: { defaults.set(ScrollWheelSupport.sanitizedSpeedMultiplier(Int($0.rounded())),
                                                    forKey: DefaultsKey.scrollSpeedMultiplier) }),
                        section: s.scrollSpeedName, feature: .scrollSpeed),
                Setting("scrolling.speedExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.scrollSpeed.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: s.scrollSpeedName, note: ex.captionScrollSpeed,
                        feature: .scrollSpeed, changed: reloadExceptions),

                Setting("scrolling.directionExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.scrollDirection.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: s.scrollSection, note: ex.captionScrollDirection,
                        visible: AppFeature.scrollInverter.isOn
                            || AppFeature.scrollHorizontal.isOn
                            || AppFeature.scrollZoom.isOn,
                        changed: reloadExceptions),
            ])
    }

    private static func scrollModifierChoices(qp: QuitProtectionStrings, s: Strings) -> [Choice] {
        [
            Choice(ScrollHorizontalModifier.shift.rawValue, "⇧ \(qp.shiftKey)"),
            Choice(ScrollHorizontalModifier.option.rawValue, "⌥ \(qp.optionKey)"),
            Choice(ScrollHorizontalModifier.control.rawValue, "⌃ \(qp.controlKey)"),
            Choice(ScrollHorizontalModifier.command.rawValue, "⌘ \(s.scrollHorizontalCommandKey)"),
        ]
    }

    // MARK: - Zoom

    private static func zoom(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let qp = FeatureStrings.quitProtection(c.language)

        return Tool(
            "zoom", .input, c.title(.scrollZoom), c.line(.scrollZoom),
            features: [.scrollZoom],
            keywords: [s.pinchZoom, s.zoomSection, "magnify", "scroll zoom"],
            readout: {
                guard AppFeature.scrollZoom.isOn else { return nil }
                switch ScrollZoomModifier(storageValue: defaults.string(forKey: DefaultsKey.pinchZoomModifier)) {
                case .none: return nil
                case .option: return "⌥"
                case .control: return "⌃"
                case .command: return "⌘"
                }
            },
            settings: [
                Setting("zoom.modifier", s.scrollHorizontalModifierLabel,
                        .choice(options: { [
                            Choice(ScrollZoomModifier.none.rawValue, s.shortcutNone),
                            Choice(ScrollZoomModifier.option.rawValue, "⌥ \(qp.optionKey)"),
                            Choice(ScrollZoomModifier.control.rawValue, "⌃ \(qp.controlKey)"),
                            Choice(ScrollZoomModifier.command.rawValue, "⌘ \(s.scrollHorizontalCommandKey)"),
                        ] }, get: {
                            ScrollZoomModifier(storageValue: defaults.string(forKey: DefaultsKey.pinchZoomModifier)).rawValue
                        }, set: { defaults.set($0, forKey: DefaultsKey.pinchZoomModifier) }),
                        tier: .core,
                        links: [FeatureSettingsDestination(.mouse, sectionAnchor: .scrollZoom)],
                        changed: { ScrollInverter.shared.syncWithPreferences() }),
            ])
    }

    // MARK: - Mouse buttons

    private static func mouseButtons(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let w = FeatureStrings.windowsInput(c.language)
        let mb = FeatureStrings.mouseButtons(c.language)
        let mcd = FeatureStrings.mouseClickDebounce(c.language)
        let ex = FeatureStrings.mouseExceptions(c.language)
        let reloadExceptions = { MouseAppExceptions.shared.reload() }
        let syncButtons = { MouseButtonShortcutService.shared.syncWithPreferences() }
        let buttonsOn = {
            AppFeature.mouseButtonShortcuts.isAvailable
                && defaults.bool(forKey: DefaultsKey.mouseButtonShortcutsEnabled)
        }
        let spacesOn = {
            AppFeature.mouseButtonShortcuts.isAvailable
                && defaults.bool(forKey: DefaultsKey.mouseSpacesGestureEnabled)
        }

        return Tool(
            "mouseButtons", .input, w.mouseButtonsTitle, w.mouseButtonsLine,
            features: [.mouseNavigation, .mouseButtonShortcuts, .middleClick, .mouseClickDebounce],
            keywords: [s.tabMouse, s.mouseNavigationSection, s.mouseNavigationEnable,
                       mb.pageTitle, mb.enableLabel, mb.spacesEnableLabel,
                       s.middleClickSection, s.middleClickEnable, mcd.title,
                       "back", "forward", "trackpad", "debounce"],
            settings: [
                Setting("mouseButtons.navigation", s.mouseNavigationEnable,
                        .feature(.mouseNavigation), tier: .core),
                Setting("mouseButtons.shortcuts", mb.enableLabel,
                        .toggle(get: buttonsOn, set: { on in
                            if on, !AppFeature.mouseButtonShortcuts.isAvailable {
                                FeatureRuntime.shared.setAvailable([.mouseButtonShortcuts], true, enablingFirstInstalls: false)
                            }
                            defaults.set(on, forKey: DefaultsKey.mouseButtonShortcutsEnabled)
                            if on, !Permissions.shared.accessibility { Permissions.shared.requestAccessibility() }
                        }),
                        tier: .core,
                        links: [FeatureSettingsDestination(.mouse, sectionAnchor: .mouseButtonShortcuts)],
                        changed: syncButtons),
                Setting("mouseButtons.mappings", mb.pageTitle,
                        .custom { MouseButtonMappingsHost() }, tier: .core,
                        visible: buttonsOn()),
                Setting("mouseButtons.middleClick", s.middleClickEnable,
                        .feature(.middleClick), tier: .core),
                Setting("mouseButtons.clickDebounce", mcd.title,
                        .feature(.mouseClickDebounce), tier: .core),

                Setting("mouseButtons.spacesDrag", mb.spacesEnableLabel,
                        .toggle(get: spacesOn, set: { on in
                            if on, !AppFeature.mouseButtonShortcuts.isAvailable {
                                FeatureRuntime.shared.setAvailable([.mouseButtonShortcuts], true, enablingFirstInstalls: false)
                            }
                            if !on {
                                defaults.set(0, forKey: DefaultsKey.mouseSpacesGestureButton)
                            }
                            defaults.set(on, forKey: DefaultsKey.mouseSpacesGestureEnabled)
                            if on, !Permissions.shared.accessibility { Permissions.shared.requestAccessibility() }
                        }),
                        section: mb.spacesEnableLabel, note: mb.spacesEnableCaption,
                        changed: syncButtons),
                Setting("mouseButtons.spacesButton", mb.spacesPickButton,
                        .custom { MouseSpacesButtonHost() },
                        section: mb.spacesEnableLabel, visible: spacesOn()),
                Setting("mouseButtons.spacesFollowsDrag", mb.spacesFollowsDragLabel,
                        .toggle(DefaultsKey.mouseSpacesGestureFollowsDrag),
                        section: mb.spacesEnableLabel, note: mb.spacesFollowsDragCaption,
                        visible: spacesOn()),
                Setting("mouseButtons.shortcutsExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.buttonShortcuts.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: mb.spacesEnableLabel, note: ex.captionButtonShortcuts,
                        visible: buttonsOn() || spacesOn(), changed: reloadExceptions),

                Setting("mouseButtons.middleClickTap", s.middleClickTapPicker,
                        .choice(int: DefaultsKey.middleClickTapFingers, [
                            Choice("0", s.middleClickTapOff),
                            Choice("3", s.middleClickTapThreeFingers),
                            Choice("4", s.middleClickTapFourFingers),
                        ]),
                        section: s.middleClickSection, feature: .middleClick,
                        changed: { MiddleClickService.shared.syncWithPreferences() }),
                Setting("mouseButtons.middleClickNotices", s.middleClickSection,
                        .custom { MiddleClickNoticesHost() },
                        section: s.middleClickSection, feature: .middleClick,
                        visible: AppFeature.middleClick.isOn
                            && (MiddleClickService.shared.systemDragGestureConflict
                                || MiddleClickService.shared.touchDeviceMissing)),
                Setting("mouseButtons.middleClickExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.middleClick.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: s.middleClickSection, note: ex.captionMiddleClick,
                        feature: .middleClick, changed: reloadExceptions),

                Setting("mouseButtons.clickDebounceWindow", mcd.windowLabel,
                        .slider(Double(Defaults.allowedMouseClickDebounceWindowRange.lowerBound)
                                    ... Double(Defaults.allowedMouseClickDebounceWindowRange.upperBound),
                                step: 1,
                                format: { "\(Defaults.sanitizedMouseClickDebounceWindow(Int($0.rounded()))) ms" },
                                get: { Double(Defaults.sanitizedMouseClickDebounceWindow(
                                    defaults.integer(forKey: DefaultsKey.mouseClickDebounceWindowMs))) },
                                set: { defaults.set(Defaults.sanitizedMouseClickDebounceWindow(Int($0.rounded())),
                                                    forKey: DefaultsKey.mouseClickDebounceWindowMs) }),
                        section: mcd.title, note: mcd.windowCaption,
                        feature: .mouseClickDebounce,
                        changed: { MouseClickDebounceService.shared.syncWithPreferences() }),

                Setting("mouseButtons.navigationExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.navigation.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: s.mouseNavigationSection, note: ex.captionNavigation,
                        feature: .mouseNavigation, changed: reloadExceptions),
            ])
    }

    // MARK: - Pointer

    private static func pointer(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let w = FeatureStrings.windowsInput(c.language)
        let pd = PointerDisplayStrings.localized(c.language)
        let ex = FeatureStrings.mouseExceptions(c.language)
        let pointerDisplayOn = { defaults.bool(forKey: DefaultsKey.pointerDisplayEnabled) }

        return Tool(
            "pointer", .input, w.pointerTitle, w.pointerLine,
            features: [.mouseAcceleration, .focusFollowsMouse],
            keywords: [s.tabMouse, s.mouseAccelerationName, s.focusFollowsMouseName,
                       pd.title, "cursor", "hover", "raise", "display"],
            readout: {
                let count = [AppFeature.mouseAcceleration.isOn, AppFeature.focusFollowsMouse.isOn, pointerDisplayOn()]
                    .filter { $0 }.count
                return String(format: c.t.onCountFormat, count)
            },
            active: pointerDisplayOn,
            settings: [
                Setting("pointer.acceleration", s.mouseAccelerationName,
                        .feature(.mouseAcceleration), tier: .core, note: s.mouseAccelerationCaption),
                Setting("pointer.focusFollowsMouse", s.focusFollowsMouseName,
                        .feature(.focusFollowsMouse), tier: .core),
                Setting("pointer.nextDisplay", pd.title,
                        .toggle(DefaultsKey.pointerDisplayEnabled),
                        tier: .core, note: pd.caption,
                        changed: { PointerDisplayService.shared.syncWithPreferences() }),
                Setting("pointer.nextDisplayShortcut", s.shelfHotkeyLabel,
                        .shortcut(.pointerNextDisplay), tier: .core,
                        warning: pointerDisplayOn() && PointerDisplayService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        visible: pointerDisplayOn(),
                        changed: { PointerDisplayService.shared.syncWithPreferences() }),

                Setting("pointer.focusDelay", s.focusFollowsMouseDelay,
                        .slider(Double(FocusFollowsMouseSupport.delayRange.lowerBound)
                                    ... Double(FocusFollowsMouseSupport.delayRange.upperBound),
                                step: 50,
                                format: { "\(FocusFollowsMouseSupport.sanitizedDelay(Int($0.rounded()))) ms" },
                                get: { Double(FocusFollowsMouseSupport.sanitizedDelay(
                                    defaults.integer(forKey: DefaultsKey.focusFollowsMouseDelay))) },
                                set: { defaults.set(FocusFollowsMouseSupport.sanitizedDelay(Int($0.rounded())),
                                                    forKey: DefaultsKey.focusFollowsMouseDelay) }),
                        section: s.focusFollowsMouseName, feature: .focusFollowsMouse,
                        changed: { FocusFollowsMouseService.shared.preferencesDidChange() }),
                Setting("pointer.focusBehavior", w.focusBehavior,
                        .choice(options: { [
                            Choice("raise", w.focusRaise),
                            Choice("waitForStop", w.focusAfterStop),
                            Choice("focusImmediately", w.focusImmediately),
                        ] }, get: {
                            if defaults.bool(forKey: DefaultsKey.focusFollowsMouseRaise) {
                                return "raise"
                            }
                            return defaults.bool(forKey: DefaultsKey.focusFollowsMouseWaitForStop)
                                ? "waitForStop" : "focusImmediately"
                        }, set: { value in
                            switch value {
                            case "raise":
                                defaults.set(true, forKey: DefaultsKey.focusFollowsMouseRaise)
                            case "waitForStop":
                                defaults.set(false, forKey: DefaultsKey.focusFollowsMouseRaise)
                                defaults.set(true, forKey: DefaultsKey.focusFollowsMouseWaitForStop)
                            case "focusImmediately":
                                defaults.set(false, forKey: DefaultsKey.focusFollowsMouseRaise)
                                defaults.set(false, forKey: DefaultsKey.focusFollowsMouseWaitForStop)
                            default: break
                            }
                        }),
                        section: s.focusFollowsMouseName,
                        keywords: [s.focusFollowsMouseRaise, s.focusFollowsMouseWaitForStop],
                        feature: .focusFollowsMouse,
                        changed: { FocusFollowsMouseService.shared.preferencesDidChange() }),
                Setting("pointer.focusExceptions", ex.listTitle,
                        .apps(MouseExceptionScope.focusFollowsMouse.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        section: s.focusFollowsMouseName, note: ex.captionFocusFollowsMouse,
                        feature: .focusFollowsMouse,
                        changed: { MouseAppExceptions.shared.reload() }),
            ])
    }

    // MARK: - Super key

    private static func superKey(_ c: CatalogContext) -> Tool {
        let defaults = UserDefaults.standard
        let sk = FeatureStrings.superKey(c.language)
        let w = FeatureStrings.windowsInput(c.language)
        let ex = FeatureStrings.mouseExceptions(c.language)
        let sync = { SuperKeyService.shared.syncWithPreferences() }

        return Tool(
            "superKey", .input, c.title(.superKey), c.line(.superKey),
            features: [.superKey],
            keywords: [sk.sourceKey, sk.capsLockKey, sk.soloSection, "hyper", "caps lock", "modifier"],
            readout: {
                guard AppFeature.superKey.isOn else { return nil }
                let source = SuperKeySource.sanitized(defaults.string(forKey: DefaultsKey.superKeySource))
                let mods = SuperKeySupport.modifiers(from: defaults.string(forKey: DefaultsKey.superKeyModifiers))
                return "\(sk.sourceLabel(source)) → \(mods.keyCaps.joined())"
            },
            settings: [
                Setting("superKey.source", sk.sourceKey,
                        .choice(DefaultsKey.superKeySource,
                                SuperKeySource.allCases.map { Choice($0.rawValue, sk.sourceLabel($0)) }),
                        tier: .core, note: sk.modifierKeysNote,
                        warning: AppFeature.superKey.isOn
                            ? SuperKeyService.shared.mappingFailure.map(sk.mappingFailure) : nil,
                        changed: sync),
                Setting("superKey.modifiers", w.superKeyModifiers,
                        .custom { SuperKeyModifiersHost() }, tier: .core),
                Setting("superKey.soloAction", sk.soloSection,
                        .choice(DefaultsKey.superKeySoloAction, [
                            Choice(SuperKeySoloAction.none.rawValue, sk.soloNothing),
                            Choice(SuperKeySoloAction.capsLock.rawValue, sk.soloCapsLock),
                            Choice(SuperKeySoloAction.inputSource.rawValue, sk.soloInputSource),
                            Choice(SuperKeySoloAction.escape.rawValue, sk.soloEscape),
                        ]),
                        tier: .core, changed: sync),

                Setting("superKey.exceptions", ex.listTitle,
                        .apps(MouseExceptionScope.superKey.defaultsKey,
                              reachesEveryApp: true, acceptsExecutables: true),
                        note: ex.captionSuperKey,
                        changed: { MouseAppExceptions.shared.reload() }),
            ])
    }

    // MARK: - Key debounce

    private static func keyDebounce(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let sync = { KeyboardDebounceService.shared.syncWithPreferences() }

        return Tool(
            "keyDebounce", .input, c.title(.keyboardDebounce), c.line(.keyboardDebounce),
            features: [.keyboardDebounce],
            keywords: [s.keyDebounceEnable, s.keyDebounceGlobalWindow, s.keyDebouncePerKeySection,
                       "chatter", "duplicate", "keyboard"],
            readout: {
                guard AppFeature.keyboardDebounce.isOn else { return nil }
                let ms = Defaults.sanitizedKeyboardDebounceWindow(
                    defaults.integer(forKey: DefaultsKey.keyboardDebounceWindowMs))
                return "\(ms) ms"
            },
            settings: [
                Setting("keyDebounce.globalWindow", s.keyDebounceGlobalWindow,
                        .slider(Double(Defaults.allowedKeyboardDebounceWindowRange.lowerBound)
                                    ... Double(Defaults.allowedKeyboardDebounceWindowRange.upperBound),
                                step: Double(Defaults.keyboardDebounceWindowStep),
                                format: { "\(Defaults.sanitizedKeyboardDebounceWindow(Int($0.rounded()))) ms" },
                                get: { Double(Defaults.sanitizedKeyboardDebounceWindow(
                                    defaults.integer(forKey: DefaultsKey.keyboardDebounceWindowMs))) },
                                set: { defaults.set(Defaults.sanitizedKeyboardDebounceWindow(Int($0.rounded())),
                                                    forKey: DefaultsKey.keyboardDebounceWindowMs) }),
                        tier: .core, changed: sync),

                Setting("keyDebounce.perKey", s.keyDebouncePerKeySection,
                        .custom { KeyboardDebouncePerKeyHost() },
                        section: s.keyDebouncePerKeySection),
            ])
    }

    // MARK: - Text snippets

    private static func textSnippets(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let sn = FeatureStrings.snippets(c.language)
        let w = FeatureStrings.windowsInput(c.language)
        let typingOn = { defaults.bool(forKey: DefaultsKey.textSnippetsEnabled) }
        let libraryOn = { defaults.bool(forKey: DefaultsKey.snippetLibraryEnabled) }

        return Tool(
            "textSnippets", .input, c.title(.textSnippets), c.line(.textSnippets),
            features: [.textSnippets],
            keywords: [sn.enable, sn.libraryTitle, sn.libraryToggle, sn.addButton,
                       "expansion", "trigger", "template"],
            readout: {
                let count = TextSnippetSupport.decode(defaults.data(forKey: DefaultsKey.textSnippets)).count
                return count > 0 ? String(format: w.snippetCountFormat, count) : nil
            },
            settings: [
                Setting("textSnippets.manage", w.manageSnippets,
                        .editor { TextSnippetsLibraryEditor() },
                        tier: .core, worksWhileOff: true),
                Setting("textSnippets.expandTyping", sn.enable,
                        .toggle(DefaultsKey.textSnippetsEnabled), tier: .core, worksWhileOff: true,
                        enabled: AppFeature.textSnippets.isAvailable, changed: { TextSnippetService.shared.syncWithPreferences() }),
                Setting("textSnippets.libraryEnabled", sn.libraryToggle,
                        .toggle(DefaultsKey.snippetLibraryEnabled), tier: .core, worksWhileOff: true,
                        enabled: AppFeature.textSnippets.isAvailable, changed: { SnippetLibraryService.shared.syncWithPreferences() }),
                Setting("textSnippets.libraryShortcut", s.shelfHotkeyLabel,
                        .shortcut(.snippetLibrary), tier: .core,
                        warning: AppFeature.textSnippets.isOn && libraryOn()
                            && SnippetLibraryService.shared.shortcutRegistrationFailed
                            ? s.shortcutUnavailable : nil,
                        visible: libraryOn(),
                        changed: { SnippetLibraryService.shared.syncWithPreferences() }),
                Setting("textSnippets.secureInput", s.secureInputTitle,
                        .custom { TextSnippetsSecureInputNotice() }, tier: .core,
                        visible: (typingOn() || libraryOn()) && SecureInputMonitor.shared.holder != .off),

                Setting("textSnippets.sound", sn.soundPickerLabel,
                        .choice(options: {
                            var choices = [Choice("none", s.shortcutNone)]
                            choices += AlertSoundStrings.sortedNames(
                                TextSnippetSupport.alertSoundNames, language: c.language
                            ).map { Choice($0, AlertSoundStrings.displayName(for: $0, language: c.language)) }
                            if defaults.bool(forKey: DefaultsKey.snippetSoundEnabled),
                               let stored = defaults.string(forKey: DefaultsKey.snippetSoundName),
                               TextSnippetSupport.resolvedSoundName(stored: stored) != stored {
                                choices.append(Choice(stored, sn.soundUnavailable))
                            }
                            return choices
                        }, get: {
                            guard defaults.bool(forKey: DefaultsKey.snippetSoundEnabled) else { return "none" }
                            return defaults.string(forKey: DefaultsKey.snippetSoundName)
                                ?? Defaults.defaultSnippetSoundName
                        }, set: { value in
                            if value == "none" {
                                defaults.set(false, forKey: DefaultsKey.snippetSoundEnabled)
                                TextSnippetService.shared.syncExpansionSound()
                            } else {
                                defaults.set(true, forKey: DefaultsKey.snippetSoundEnabled)
                                defaults.set(value, forKey: DefaultsKey.snippetSoundName)
                                TextSnippetService.shared.syncExpansionSound()
                                TextSnippetService.shared.previewExpansionSound()
                            }
                        }),
                        keywords: [sn.soundToggle], visible: typingOn()),
            ])
    }
}
