// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

extension Catalog {
    // MARK: - Screenshot

    static func screenshot(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let ss = FeatureStrings.screenshot(c.language)
        let recent = FeatureStrings.recentCaptures(c.language)
        let cap = FeatureStrings.captureCatalog(c.language)
        let syncCapture = { ScreenCaptureService.shared.syncWithPreferences() }
        let syncScreenshot = { ScreenshotService.shared.syncWithPreferences() }
        let syncRecent = { RecentCaptureService.shared.syncWithPreferences() }

        let shortcutOn = { defaults.bool(forKey: DefaultsKey.screenshotShortcutEnabled) }
        let scrollingShortcutOn = { defaults.bool(forKey: DefaultsKey.screenshotScrollingShortcutEnabled) }
        let fullScreenShortcutOn = { defaults.bool(forKey: DefaultsKey.screenshotFullScreenShortcutEnabled) }
        let lastCaptureShortcutOn = { defaults.bool(forKey: DefaultsKey.screenshotLastCaptureShortcutEnabled) }
        let clipboardShortcutOn = { defaults.bool(forKey: DefaultsKey.screenshotClipboardShortcutEnabled) }
        let recentShortcutOn = { defaults.bool(forKey: DefaultsKey.recentCapturesShortcutEnabled) }
        let sharingOn = { defaults.bool(forKey: DefaultsKey.screenshotSharingEnabled) }
        let uploadShortcutOn = { defaults.bool(forKey: DefaultsKey.screenshotUploadShortcutEnabled) }
        let usesConfirmationPreview = {
            switch ScreenshotDefaultAction.current {
            case .save, .saveAndCopy, .copy: return true
            case .none, .edit: return false
            }
        }
        let patternUsesNumber = {
            ScreenshotSupport.fileNamePatternUsesNumber(
                defaults.string(forKey: DefaultsKey.screenshotFileNamePattern) ?? "")
        }
        let subfolderNote: () -> String? = {
            let pattern = defaults.string(forKey: DefaultsKey.screenshotSaveSubfolder) ?? ""
            return pattern.isEmpty
                ? nil
                : ScreenshotSupport.expandSaveSubfolder(pattern, date: Date())
        }
        let fileNameNote: () -> String? = {
            let pattern = (defaults.string(forKey: DefaultsKey.screenshotFileNamePattern) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !pattern.isEmpty else {
                return ScreenshotSupport.fileName(prefix: ss.fileNamePrefix, date: Date())
            }
            let next = defaults.integer(forKey: DefaultsKey.screenshotFileNumberNext)
            return ScreenshotSupport.expandFileNamePattern(pattern, date: Date(), number: next) + ".png"
        }

        return Tool(
            "screenshot", .capture, c.title(.screenshot), c.line(.screenshot),
            features: [.screenshot],
            keywords: [
                ss.screenCaptureTitle, ss.scrollingCaptureTitle, s.qrScanName, recent.title,
                ss.folderLabel, ss.shareSectionTitle, cap.magnifier, cap.afterCapture,
                "capture", "loupe", "qrcode",
            ],
            readout: {
                shortcutOn() ? GlobalShortcutRole.screenshot.savedShortcut.displayString : nil
            },
            settings: [
                // Core (5)
                Setting("screenshot.afterCapture", cap.afterCapture,
                        .choice(options: { [
                            Choice(ScreenshotDefaultAction.none.rawValue, ss.defaultActionNone),
                            Choice(ScreenshotDefaultAction.save.rawValue, ss.saveButton),
                            Choice(ScreenshotDefaultAction.saveAndCopy.rawValue, ss.defaultActionSaveAndCopy),
                            Choice(ScreenshotDefaultAction.copy.rawValue, ss.copyButton),
                            Choice(ScreenshotDefaultAction.edit.rawValue, ss.editButton),
                        ] }, get: {
                            let action = ScreenshotDefaultAction.current
                            let autoCopy = defaults.bool(forKey: DefaultsKey.screenshotCopyToClipboard)
                            switch (action, autoCopy) {
                            case (.none, false): return ScreenshotDefaultAction.none.rawValue
                            case (.save, false): return ScreenshotDefaultAction.save.rawValue
                            case (.save, true), (.saveAndCopy, _):
                                return ScreenshotDefaultAction.saveAndCopy.rawValue
                            case (.copy, _): return ScreenshotDefaultAction.copy.rawValue
                            case (.edit, false): return ScreenshotDefaultAction.edit.rawValue
                            default: return nil
                            }
                        }, set: { value in
                            defaults.set(value, forKey: DefaultsKey.screenshotDefaultAction)
                            defaults.set(false, forKey: DefaultsKey.screenshotCopyToClipboard)
                        }),
                        tier: .core,
                        keywords: [ss.defaultActionLabel, ss.autoCopyToggle]),
                Setting("screenshot.folder", ss.folderLabel,
                        .button(ss.folderChoose,
                                value: { captureFolderDisplayName(forKey: DefaultsKey.screenshotSaveFolder) },
                                action: { chooseCaptureFolder(forKey: DefaultsKey.screenshotSaveFolder) }),
                        tier: .core),
                Setting("screenshot.delay", ss.delayLabel,
                        .choice(int: DefaultsKey.screenshotDelay, ScreenshotSupport.allowedDelays.map { seconds in
                            Choice("\(seconds)",
                                   seconds == 0 ? ss.delayOff : String(format: ss.delaySecondsFormat, seconds))
                        }),
                        tier: .core),
                Setting("screenshot.shortcutEnabled", s.quickToolShortcutToggle,
                        .toggle(DefaultsKey.screenshotShortcutEnabled),
                        tier: .core,
                        warning: (AppFeature.screenshot.isOn && shortcutOn()
                                  && ScreenCaptureService.shared.toolShortcutRegistrationFailures.contains(.screenshot))
                            ? s.shortcutUnavailable : nil,
                        changed: syncCapture),
                Setting("screenshot.shortcut", s.shelfHotkeyLabel, .shortcut(.screenshot),
                        tier: .core,
                        visible: shortcutOn(),
                        changed: syncCapture),

                // More — Capture behavior
                Setting("screenshot.showCaptureMenu", ss.showCaptureMenuOnShortcut,
                        .toggle(DefaultsKey.screenshotShowCaptureMenuOnShortcut),
                        section: ss.pageTitle,
                        enabled: shortcutOn()),
                Setting("screenshot.freeze", ss.freezeToggle, .toggle(DefaultsKey.screenshotFreeze),
                        section: ss.pageTitle),
                Setting("screenshot.hideWindows", ss.hideVorssaintWindowsToggle,
                        .toggle(DefaultsKey.screenshotHideVorssaintWindows),
                        section: ss.pageTitle),
                Setting("screenshot.pointer", ss.pointerToggle, .toggle(DefaultsKey.screenshotIncludePointer),
                        section: ss.pageTitle),
                Setting("screenshot.lastRegion", ss.lastRegionToggle, .toggle(DefaultsKey.screenshotShowLastRegion),
                        section: ss.pageTitle),
                Setting("screenshot.highlightWindows", ss.highlightWindowsToggle,
                        .toggle(DefaultsKey.screenshotHighlightWindows),
                        section: ss.pageTitle),

                // More — Magnifier
                Setting("screenshot.loupeStartsOn", ss.loupeStartsOnToggle,
                        .toggle(DefaultsKey.screenshotLoupeStartsOn),
                        section: cap.magnifier),
                Setting("screenshot.loupeRememberZoom", ss.loupeRememberZoomToggle,
                        .toggle(DefaultsKey.screenshotLoupeRememberZoom),
                        section: cap.magnifier),
                Setting("screenshot.loupeDefaultZoom", ss.loupeDefaultZoomLabel,
                        .choice(options: {
                            ScreenshotSupport.captureLoupeDefaultZooms.map { zoom in
                                Choice("\(zoom)",
                                       zoom.formatted(.number.precision(.fractionLength(0...1))) + "×")
                            }
                        }, get: {
                            let current = defaults.double(forKey: DefaultsKey.screenshotLoupeDefaultZoom)
                            return ScreenshotSupport.captureLoupeDefaultZooms
                                .first { abs($0 - current) < 0.001 }
                                .map { "\($0)" }
                        }, set: { raw in
                            if let value = Double(raw) {
                                defaults.set(value, forKey: DefaultsKey.screenshotLoupeDefaultZoom)
                            }
                        }),
                        section: cap.magnifier,
                        visible: !defaults.bool(forKey: DefaultsKey.screenshotLoupeRememberZoom)),
                Setting("screenshot.loupeWheelZoom", ss.loupeWheelZoomLabel,
                        .choice(options: { [
                            Choice("fast", ss.loupeZoomFast),
                            Choice("stepped", ss.loupeZoomStepped),
                        ] }, get: {
                            defaults.bool(forKey: DefaultsKey.screenshotLoupeSteppedZoomByDefault)
                                ? "stepped" : "fast"
                        }, set: { value in
                            defaults.set(value == "stepped",
                                         forKey: DefaultsKey.screenshotLoupeSteppedZoomByDefault)
                        }),
                        section: cap.magnifier),

                // More — After capture
                Setting("screenshot.autoCopy", ss.autoCopyToggle,
                        .toggle(get: {
                            defaults.bool(forKey: DefaultsKey.screenshotCopyToClipboard)
                                || ScreenshotDefaultAction.current.copiesToClipboard
                        }, set: { isOn in
                            defaults.set(isOn, forKey: DefaultsKey.screenshotCopyToClipboard)
                            if !isOn {
                                defaults.set(ScreenshotDefaultAction.current.withoutCopy.rawValue,
                                             forKey: DefaultsKey.screenshotDefaultAction)
                            }
                        }),
                        section: cap.afterCapture),
                Setting("screenshot.copyImageOnly", ss.copyImageOnlyToggle,
                        .toggle(DefaultsKey.screenshotCopyImageOnly),
                        section: cap.afterCapture),
                Setting("screenshot.addToShelf", ss.addToShelfToggle,
                        .toggle(get: {
                            defaults.bool(forKey: DefaultsKey.screenshotAddToShelf) && AppFeature.shelf.isOn
                        }, set: { isOn in
                            defaults.set(isOn, forKey: DefaultsKey.screenshotAddToShelf)
                        }),
                        section: cap.afterCapture,
                        visible: AppFeature.shelf.isAvailable,
                        enabled: AppFeature.shelf.isOn),
                Setting("screenshot.previewEnabled", ss.confirmationPreviewToggle,
                        .toggle(DefaultsKey.screenshotPreviewEnabled),
                        section: cap.afterCapture,
                        visible: usesConfirmationPreview()),
                Setting("screenshot.previewDuration", ss.confirmationPreviewDurationLabel,
                        .choice(int: DefaultsKey.screenshotPreviewDuration,
                                ScreenshotSupport.confirmationPreviewDurations.map { seconds in
                                    Choice("\(seconds)",
                                           seconds == 0
                                               ? ss.confirmationPreviewUntilDismissed
                                               : String(format: ss.delaySecondsFormat, seconds))
                                }),
                        section: cap.afterCapture,
                        visible: usesConfirmationPreview()
                            && defaults.bool(forKey: DefaultsKey.screenshotPreviewEnabled)),
                Setting("screenshot.previewFocus", ss.previewFocusToggle,
                        .toggle(DefaultsKey.screenshotPreviewTakesFocus),
                        section: cap.afterCapture),
                Setting("screenshot.previewPosition", ss.previewPositionLabel,
                        .choice(DefaultsKey.screenshotPreviewPosition, [
                            Choice(ScreenshotSupport.QuickPreviewPosition.automatic.rawValue,
                                   ss.previewPositionAutomatic),
                            Choice(ScreenshotSupport.QuickPreviewPosition.topLeft.rawValue,
                                   ss.previewPositionTopLeft),
                            Choice(ScreenshotSupport.QuickPreviewPosition.topRight.rawValue,
                                   ss.previewPositionTopRight),
                            Choice(ScreenshotSupport.QuickPreviewPosition.bottomLeft.rawValue,
                                   ss.previewPositionBottomLeft),
                            Choice(ScreenshotSupport.QuickPreviewPosition.bottomRight.rawValue,
                                   ss.previewPositionBottomRight),
                        ]),
                        section: cap.afterCapture),

                // More — Files
                Setting("screenshot.folderReset", s.shortcutReset,
                        .button(s.shortcutReset) {
                            defaults.set("", forKey: DefaultsKey.screenshotSaveFolder)
                        },
                        section: cap.files,
                        visible: !(defaults.string(forKey: DefaultsKey.screenshotSaveFolder) ?? "").isEmpty),
                Setting("screenshot.subfolder", ss.subfolderLabel,
                        .text(DefaultsKey.screenshotSaveSubfolder),
                        section: cap.files,
                        note: subfolderNote()),
                Setting("screenshot.fileName", ss.fileNamePatternLabel,
                        .text(DefaultsKey.screenshotFileNamePattern),
                        section: cap.files,
                        note: fileNameNote()),
                Setting("screenshot.fileNumberStart", ss.fileNumberStartLabel,
                        .text(prompt: "1", get: {
                            String(defaults.integer(forKey: DefaultsKey.screenshotFileNumberStart))
                        }, set: { raw in
                            guard let parsed = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
                            let clamped = min(max(parsed, 0), 999_999)
                            defaults.set(clamped, forKey: DefaultsKey.screenshotFileNumberStart)
                            defaults.set(clamped, forKey: DefaultsKey.screenshotFileNumberNext)
                        }),
                        section: cap.files,
                        note: String(format: ss.fileNumberNextFormat,
                                     defaults.integer(forKey: DefaultsKey.screenshotFileNumberNext)),
                        visible: patternUsesNumber()),
                Setting("screenshot.fileNumberReset", ss.fileNumberResetButton,
                        .button(ss.fileNumberResetButton) {
                            let start = defaults.integer(forKey: DefaultsKey.screenshotFileNumberStart)
                            defaults.set(start, forKey: DefaultsKey.screenshotFileNumberNext)
                        },
                        section: cap.files,
                        visible: patternUsesNumber()),
                Setting("screenshot.downscale", ss.downscaleToggle,
                        .toggle(DefaultsKey.screenshotDownscale),
                        section: cap.files),

                // More — Editor
                Setting("screenshot.toolOrder", ss.toolShortcutsTitle,
                        .editor { ScreenshotToolOrderEditorHost() },
                        section: ss.toolShortcutsTitle,
                        keywords: [ss.toolShortcutsToggle, ss.editorTitle]),

                // More — Scrolling capture
                Setting("screenshot.scrollingAutoScroll", ss.scrollingAutoScrollToggle,
                        .toggle(DefaultsKey.screenshotScrollingAutoScroll),
                        section: ss.scrollingCaptureTitle,
                        links: [FeatureSettingsDestination(.screenshot, sectionAnchor: .screenshotScrolling)]),
                Setting("screenshot.scrollingAccessibility", c.hub.permAccessibility,
                        .permission(.accessibility),
                        section: ss.scrollingCaptureTitle,
                        visible: defaults.bool(forKey: DefaultsKey.screenshotScrollingAutoScroll)
                            && !Permissions.shared.accessibility),
                Setting("screenshot.scrollingShortcutEnabled", ss.scrollingCaptureTitle,
                        .toggle(DefaultsKey.screenshotScrollingShortcutEnabled),
                        section: ss.scrollingCaptureTitle,
                        warning: (AppFeature.screenshot.isOn && scrollingShortcutOn()
                                  && ScreenCaptureService.shared.toolShortcutRegistrationFailures.contains(.scrolling))
                            ? s.shortcutUnavailable : nil,
                        changed: syncCapture),
                Setting("screenshot.scrollingShortcut", s.shelfHotkeyLabel, .shortcut(.screenshotScrolling),
                        section: ss.scrollingCaptureTitle,
                        visible: scrollingShortcutOn(),
                        changed: syncCapture),
                Setting("screenshot.scrollingCaptureMenu", ss.showCaptureMenuOnShortcut,
                        .toggle(DefaultsKey.screenshotScrollingShowCaptureMenuOnShortcut),
                        section: ss.scrollingCaptureTitle,
                        visible: scrollingShortcutOn()),

                // More — Extra shortcuts
                Setting("screenshot.fullScreenShortcutEnabled", ss.fullScreenShortcutTitle,
                        .toggle(DefaultsKey.screenshotFullScreenShortcutEnabled),
                        section: s.shortcutsPageTitle,
                        warning: (AppFeature.screenshot.isOn && fullScreenShortcutOn()
                                  && ScreenshotService.shared.fullScreenShortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        changed: syncScreenshot),
                Setting("screenshot.fullScreenShortcut", s.shelfHotkeyLabel, .shortcut(.screenshotFullScreen),
                        section: s.shortcutsPageTitle,
                        visible: fullScreenShortcutOn(),
                        changed: syncScreenshot),
                Setting("screenshot.lastCaptureShortcutEnabled", ss.editLastCapture,
                        .toggle(DefaultsKey.screenshotLastCaptureShortcutEnabled),
                        section: s.shortcutsPageTitle,
                        warning: (AppFeature.screenshot.isOn && lastCaptureShortcutOn()
                                  && ScreenshotService.shared.lastCaptureShortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        changed: syncScreenshot),
                Setting("screenshot.lastCaptureShortcut", s.shelfHotkeyLabel, .shortcut(.screenshotLastCapture),
                        section: s.shortcutsPageTitle,
                        visible: lastCaptureShortcutOn(),
                        changed: syncScreenshot),
                Setting("screenshot.clipboardShortcutEnabled", ss.editClipboardImage,
                        .toggle(DefaultsKey.screenshotClipboardShortcutEnabled),
                        section: s.shortcutsPageTitle,
                        warning: (AppFeature.screenshot.isOn && clipboardShortcutOn()
                                  && ScreenshotService.shared.clipboardShortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        changed: syncScreenshot),
                Setting("screenshot.clipboardShortcut", s.shelfHotkeyLabel, .shortcut(.screenshotClipboard),
                        section: s.shortcutsPageTitle,
                        visible: clipboardShortcutOn(),
                        changed: syncScreenshot),
                Setting("screenshot.recentCapturesShortcutEnabled", recent.title,
                        .toggle(DefaultsKey.recentCapturesShortcutEnabled),
                        section: s.shortcutsPageTitle,
                        warning: ((AppFeature.screenshot.isOn || AppFeature.screenRecorder.isOn)
                                  && recentShortcutOn()
                                  && RecentCaptureService.shared.shortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        changed: syncRecent),
                Setting("screenshot.recentCapturesShortcut", s.shelfHotkeyLabel, .shortcut(.recentCaptures),
                        section: s.shortcutsPageTitle,
                        visible: recentShortcutOn(),
                        changed: syncRecent),

                // More — Temporary links
                Setting("screenshot.sharingEnabled", ss.shareEnabledToggle,
                        .toggle(DefaultsKey.screenshotSharingEnabled),
                        section: ss.shareSectionTitle,
                        changed: syncScreenshot),
                Setting("screenshot.uploadExpiry", ss.uploadExpiry,
                        .choice(int: DefaultsKey.screenshotUploadDuration,
                                ScreenshotShareDuration.allCases.map {
                                    Choice("\($0.rawValue)", $0.title(ss))
                                }),
                        section: ss.shareSectionTitle,
                        visible: sharingOn()),
                Setting("screenshot.uploadShortcutEnabled", ss.uploadLastCapture,
                        .toggle(DefaultsKey.screenshotUploadShortcutEnabled),
                        section: ss.shareSectionTitle,
                        warning: (AppFeature.screenshot.isOn && sharingOn() && uploadShortcutOn()
                                  && ScreenshotService.shared.uploadShortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        visible: sharingOn(),
                        changed: syncScreenshot),
                Setting("screenshot.uploadShortcut", s.shelfHotkeyLabel, .shortcut(.screenshotUpload),
                        section: ss.shareSectionTitle,
                        visible: sharingOn() && uploadShortcutOn(),
                        changed: syncScreenshot),
                Setting("screenshot.sharePrivacy", ss.sharePrivacyButton,
                        .editor { ScreenshotSharePrivacyPage() },
                        section: ss.shareSectionTitle),
                Setting("screenshot.sharedLinks", ss.sharedLinksTitle,
                        .editor { ScreenshotSharedLinksPage() },
                        section: ss.shareSectionTitle),
            ])
    }

    // MARK: - Screen recording

    static func screenRecorder(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let rec = FeatureStrings.recorder(c.language)
        let ss = FeatureStrings.screenshot(c.language)
        let cap = FeatureStrings.captureCatalog(c.language)
        let syncCapture = { ScreenCaptureService.shared.syncWithPreferences() }
        let shortcutOn = { defaults.bool(forKey: DefaultsKey.recorderShortcutEnabled) }
        let micOn = { defaults.bool(forKey: DefaultsKey.recorderMicrophone) }

        return Tool(
            "screenRecorder", .capture, c.title(.screenRecorder), c.line(.screenRecorder),
            features: [.screenRecorder],
            keywords: [
                rec.audioRecordButton, rec.systemAudioToggle, rec.microphoneToggle,
                rec.folderLabel, rec.qualityLabel, rec.frameRateLabel, rec.gifFrameRateLabel,
                ss.shareSectionTitle, "video", "gif", "record",
            ],
            readout: {
                shortcutOn() ? GlobalShortcutRole.screenRecorder.savedShortcut.displayString : nil
            },
            settings: [
                // Core (5 + conditional recovered-audio custom notice)
                Setting("screenRecorder.unsavedAudio", rec.unsavedAudioTitle,
                        .custom { RecorderUnsavedAudioNotice() },
                        tier: .core,
                        visible: AppFeature.screenRecorder.isAvailable
                            && !ScreenRecorderService.shared.recoverableAudio.isEmpty),
                Setting("screenRecorder.systemAudio", rec.systemAudioToggle,
                        .toggle(DefaultsKey.recorderSystemAudio),
                        tier: .core),
                Setting("screenRecorder.microphone", rec.microphoneToggle,
                        .toggle(DefaultsKey.recorderMicrophone),
                        tier: .core,
                        changed: {
                            if micOn(), Permissions.shared.microphone == .undetermined {
                                Permissions.shared.requestMicrophone()
                            }
                        }),
                Setting("screenRecorder.microphonePermission", rec.microphonePermissionName,
                        .permission(.microphone),
                        tier: .core,
                        visible: micOn() && Permissions.shared.microphone != .granted),
                Setting("screenRecorder.countdown", rec.countdownLabel,
                        .choice(int: DefaultsKey.recorderCountdown, ScreenshotSupport.allowedDelays.map { seconds in
                            Choice("\(seconds)",
                                   seconds == 0 ? rec.countdownOff : String(format: rec.countdownSecondsFormat, seconds))
                        }),
                        tier: .core),
                Setting("screenRecorder.folder", rec.folderLabel,
                        .button(rec.folderChoose,
                                value: { captureFolderDisplayName(forKey: DefaultsKey.recorderSaveFolder) },
                                action: { chooseCaptureFolder(forKey: DefaultsKey.recorderSaveFolder) }),
                        tier: .core),

                // More — Shortcut
                Setting("screenRecorder.shortcutEnabled", rec.pageTitle,
                        .toggle(DefaultsKey.recorderShortcutEnabled),
                        section: s.shortcutsPageTitle,
                        warning: (AppFeature.screenRecorder.isOn && shortcutOn()
                                  && ScreenCaptureService.shared.toolShortcutRegistrationFailures.contains(.recording))
                            ? s.shortcutUnavailable : nil,
                        changed: syncCapture),
                Setting("screenRecorder.shortcut", s.shelfHotkeyLabel, .shortcut(.screenRecorder),
                        section: s.shortcutsPageTitle,
                        visible: shortcutOn(),
                        changed: syncCapture),
                Setting("screenRecorder.captureMenu", ss.showCaptureMenuOnShortcut,
                        .toggle(DefaultsKey.recorderShowCaptureMenuOnShortcut),
                        section: s.shortcutsPageTitle,
                        visible: shortcutOn()),

                // More — Options
                Setting("screenRecorder.openEditor", rec.openEditorToggle,
                        .toggle(DefaultsKey.recorderOpenEditor),
                        section: s.keepAwakeOptions),
                Setting("screenRecorder.automaticZoom", rec.automaticZoomToggle,
                        .toggle(DefaultsKey.recorderAutomaticZoom),
                        section: s.keepAwakeOptions),
                Setting("screenRecorder.folderReset", s.shortcutReset,
                        .button(s.shortcutReset) {
                            defaults.set("", forKey: DefaultsKey.recorderSaveFolder)
                        },
                        section: s.keepAwakeOptions,
                        visible: !(defaults.string(forKey: DefaultsKey.recorderSaveFolder) ?? "").isEmpty),

                // More — Video and GIF
                Setting("screenRecorder.quality", rec.qualityLabel,
                        .choice(options: {
                            RecorderSupport.Quality.allCases.map { Choice($0.rawValue, rec.qualityChoice($0)) }
                        }, get: {
                            RecorderSupport.sanitizedQuality(
                                defaults.string(forKey: DefaultsKey.recorderQuality)).rawValue
                        }, set: { value in
                            defaults.set(value, forKey: DefaultsKey.recorderQuality)
                        }),
                        section: cap.videoAndGIF),
                Setting("screenRecorder.frameRate", rec.frameRateLabel,
                        .choice(int: DefaultsKey.recorderFrameRate, RecorderSupport.frameRates.map { rate in
                            Choice("\(rate)", String(format: rec.frameRateFormat, rate))
                        }),
                        section: cap.videoAndGIF),
                Setting("screenRecorder.gifFrameRate", rec.gifFrameRateLabel,
                        .choice(int: DefaultsKey.recorderGIFFrameRate, RecorderSupport.gifFrameRates.map { rate in
                            Choice("\(rate)", String(format: rec.frameRateFormat, rate))
                        }),
                        section: cap.videoAndGIF),

                // More — Temporary links
                Setting("screenRecorder.sharingEnabled", ss.shareEnabledToggle,
                        .toggle(DefaultsKey.recorderSharingEnabled),
                        section: ss.shareSectionTitle),
                Setting("screenRecorder.sharePrivacy", ss.sharePrivacyButton,
                        .editor { RecorderSharePrivacyPage() },
                        section: ss.shareSectionTitle),
                Setting("screenRecorder.sharedLinks", ss.sharedLinksTitle,
                        .editor { RecorderSharedLinksPage() },
                        section: ss.shareSectionTitle),
            ])
    }

    // MARK: - Copy text

    static func screenOCR(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let ss = FeatureStrings.screenshot(c.language)
        let syncCapture = { ScreenCaptureService.shared.syncWithPreferences() }
        let shortcutOn = { defaults.bool(forKey: DefaultsKey.screenOCRShortcutEnabled) }
        let qrShortcutOn = { defaults.bool(forKey: DefaultsKey.screenQRShortcutEnabled) }

        return Tool(
            "screenOCR", .capture, c.title(.screenOCR), c.line(.screenOCR),
            features: [.screenOCR],
            keywords: [
                s.ocrRemoveLineBreaksToggle, s.ocrShowCopyConfirmationToggle, s.ocrQRToggle,
                s.qrScanName, "ocr", "text", "qr",
            ],
            readout: {
                shortcutOn() ? GlobalShortcutRole.screenOCR.savedShortcut.displayString : nil
            },
            settings: [
                Setting("screenOCR.shortcutEnabled", s.quickToolShortcutToggle,
                        .toggle(DefaultsKey.screenOCRShortcutEnabled),
                        tier: .core,
                        warning: (AppFeature.screenOCR.isOn && shortcutOn()
                                  && ScreenCaptureService.shared.toolShortcutRegistrationFailures.contains(.text))
                            ? s.shortcutUnavailable : nil,
                        changed: syncCapture),
                Setting("screenOCR.shortcut", s.shelfHotkeyLabel, .shortcut(.screenOCR),
                        tier: .core,
                        visible: shortcutOn(),
                        changed: syncCapture),
                Setting("screenOCR.removeLineBreaks", s.ocrRemoveLineBreaksToggle,
                        .toggle(DefaultsKey.screenOCRRemoveLineBreaks),
                        tier: .core),
                Setting("screenOCR.showCopyConfirmation", s.ocrShowCopyConfirmationToggle,
                        .toggle(DefaultsKey.screenOCRShowCopyConfirmation),
                        tier: .core),
                Setting("screenOCR.detectQRCodes", s.ocrQRToggle,
                        .toggle(DefaultsKey.screenOCRDetectQRCodes),
                        tier: .core),
                Setting("screenOCR.captureMenu", ss.showCaptureMenuOnShortcut,
                        .toggle(DefaultsKey.screenOCRShowCaptureMenuOnShortcut),
                        section: s.shortcutsPageTitle,
                        enabled: shortcutOn()),

                Setting("screenOCR.qrShortcutEnabled", s.qrScanName,
                        .toggle(DefaultsKey.screenQRShortcutEnabled),
                        section: s.qrScanName,
                        warning: (AppFeature.screenOCR.isOn && qrShortcutOn()
                                  && ScreenCaptureService.shared.toolShortcutRegistrationFailures.contains(.qr))
                            ? s.shortcutUnavailable : nil,
                        links: [FeatureSettingsDestination(.screenshot, sectionAnchor: .screenQR)],
                        changed: syncCapture),
                Setting("screenOCR.qrShortcut", s.shelfHotkeyLabel, .shortcut(.screenQR),
                        section: s.qrScanName,
                        visible: qrShortcutOn(),
                        changed: syncCapture),
                Setting("screenOCR.qrCaptureMenu", ss.showCaptureMenuOnShortcut,
                        .toggle(DefaultsKey.screenQRShowCaptureMenuOnShortcut),
                        section: s.qrScanName,
                        visible: qrShortcutOn()),
            ])
    }

    // MARK: - Color picker

    static func colorPicker(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let ss = FeatureStrings.screenshot(c.language)
        let syncCapture = { ScreenCaptureService.shared.syncWithPreferences() }
        let shortcutOn = { defaults.bool(forKey: DefaultsKey.colorPickerShortcutEnabled) }
        let currentFormat = {
            ColorCopyFormat.sanitized(defaults.string(forKey: DefaultsKey.colorPickerFormat) ?? "hex")
        }

        return Tool(
            "colorPicker", .capture, c.title(.colorPicker), c.line(.colorPicker),
            features: [.colorPicker],
            keywords: [s.colorPickerFormatLabel, s.colorPickerBareHexToggle, "hex", "rgb", "hsl", "eyedropper"],
            readout: { currentFormat().label },
            settings: [
                // The # is part of the same question, so its key is a format too.
                Setting("colorPicker.format", s.colorPickerFormatLabel,
                        .choice(options: {
                            [Choice("hex", "HEX  #FF8800"), Choice("bareHex", "HEX  FF8800")]
                                + ColorCopyFormat.allCases.filter { $0 != .hex }.map { Choice($0.rawValue, $0.label) }
                        }, get: {
                            let format = currentFormat()
                            return format == .hex && defaults.bool(forKey: DefaultsKey.colorPickerBareHex)
                                ? "bareHex" : format.rawValue
                        }, set: { picked in
                            let isHex = picked == "hex" || picked == "bareHex"
                            if isHex { defaults.set(picked == "bareHex", forKey: DefaultsKey.colorPickerBareHex) }
                            defaults.set(isHex ? ColorCopyFormat.hex.rawValue : picked,
                                         forKey: DefaultsKey.colorPickerFormat)
                        }),
                        tier: .core, keywords: [s.colorPickerBareHexToggle]),
                Setting("colorPicker.shortcut", s.shelfHotkeyLabel,
                        .toggle(DefaultsKey.colorPickerShortcutEnabled), beside: .shortcut(.colorPicker),
                        tier: .core,
                        warning: (AppFeature.colorPicker.isOn && shortcutOn()
                                  && ScreenCaptureService.shared.toolShortcutRegistrationFailures.contains(.color))
                            ? s.shortcutUnavailable : nil,
                        keywords: [s.quickToolShortcutToggle],
                        changed: syncCapture),
                Setting("colorPicker.captureMenu", ss.showCaptureMenuOnShortcut,
                        .toggle(DefaultsKey.colorPickerShowCaptureMenuOnShortcut),
                        tier: .core,
                        visible: shortcutOn()),
            ])
    }

    // MARK: - Camera preview

    static func cameraPreview(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let cam = FeatureStrings.cameraPreview(c.language)
        let syncCamera = { CameraPreviewService.shared.syncWithPreferences() }
        let shortcutOn = { defaults.bool(forKey: DefaultsKey.cameraPreviewShortcutEnabled) }

        return Tool(
            "cameraPreview", .capture, c.title(.cameraPreview), c.line(.cameraPreview),
            features: [.cameraPreview],
            keywords: [cam.cameraMenuLabel, cam.permName, "mirror", "webcam", "video"],
            readout: {
                shortcutOn() ? GlobalShortcutRole.cameraPreview.savedShortcut.displayString : nil
            },
            settings: [
                Setting("cameraPreview.shortcutEnabled", s.quickToolShortcutToggle,
                        .toggle(DefaultsKey.cameraPreviewShortcutEnabled),
                        tier: .core,
                        warning: (AppFeature.cameraPreview.isOn && shortcutOn()
                                  && CameraPreviewService.shared.shortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        changed: syncCamera),
                Setting("cameraPreview.shortcut", s.shelfHotkeyLabel, .shortcut(.cameraPreview),
                        tier: .core,
                        visible: shortcutOn(),
                        changed: syncCamera),
                Setting("cameraPreview.permission", cam.permName, .permission(.camera),
                        tier: .core),
            ])
    }
}

// MARK: - Hosted capture views

private struct ScreenshotToolOrderEditorHost: View {
    @AppStorage(DefaultsKey.screenshotToolOrder) private var toolOrderRaw =
        ScreenshotSupport.Tool.defaultOrderStorage
    @AppStorage(DefaultsKey.screenshotToolShortcutsEnabled) private var toolShortcutsEnabled = true

    var body: some View {
        ScreenshotToolOrderControls(orderRaw: $toolOrderRaw,
                                    shortcutsEnabled: $toolShortcutsEnabled,
                                    showsTitle: false)
    }
}

private struct ScreenshotSharePrivacyPage: View {
    @ObservedObject private var l10n = L10n.shared

    private var strings: ScreenshotFeatureStrings {
        FeatureStrings.screenshot(l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.large) {
            Text(strings.sharePrivacyData)
            Text(strings.sharePrivacyStorage)
            Text(strings.sharePrivacyAccess)
        }
        .font(DS.Font.body)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ScreenshotSharedLinksPage: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var sharing = ScreenshotShareService.shared
    @State private var deletingID: String?
    @State private var showingDeleteError = false

    private var strings: ScreenshotFeatureStrings {
        FeatureStrings.screenshot(l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            if sharing.records.isEmpty {
                Text(strings.sharedLinksEmpty)
                    .font(DS.Font.body)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sharing.records) { record in
                    HStack(spacing: DS.Space.medium) {
                        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
                            Text(record.url.absoluteString)
                                .font(DS.Font.body)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                            HStack(spacing: DS.Space.xxSmall) {
                                Text(strings.expiresLabel)
                                Text(record.expiresAt, style: .relative)
                            }
                            .font(DS.Font.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: DS.Space.small)
                        Button(strings.copyLink) { _ = sharing.copy(record.url) }
                        Button(strings.openLink) { NSWorkspace.shared.open(record.url) }
                        Button(strings.deleteLink, role: .destructive) { delete(record) }
                            .disabled(deletingID != nil)
                    }
                    if record.id != sharing.records.last?.id { Divider() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { sharing.refresh() }
        .alert(strings.deleteFailedHUD, isPresented: $showingDeleteError) {
            Button(strings.done, role: .cancel) {}
        }
    }

    private func delete(_ record: ScreenshotShareRecord) {
        deletingID = record.id
        Task { @MainActor in
            do {
                try await sharing.delete(record)
                QuickToolHUD.show(icon: "link", message: strings.linkDeletedHUD)
            } catch {
                showingDeleteError = true
            }
            deletingID = nil
        }
    }
}

private struct RecorderSharePrivacyPage: View {
    @ObservedObject private var l10n = L10n.shared

    private var shareStrings: RecorderShareStrings {
        FeatureStrings.recorderShare(l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.large) {
            Text(shareStrings.privacyData)
            Text(shareStrings.privacyStorage)
            Text(shareStrings.privacyAccess)
        }
        .font(DS.Font.body)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RecorderSharedLinksPage: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var sharing = RecordingShareService.shared
    @State private var deletingID: String?
    @State private var showingDeleteError = false

    private var strings: ScreenshotFeatureStrings {
        FeatureStrings.screenshot(l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            if sharing.records.isEmpty {
                Text(strings.sharedLinksEmpty)
                    .font(DS.Font.body)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sharing.records) { record in
                    HStack(spacing: DS.Space.medium) {
                        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
                            Text(record.url.absoluteString)
                                .font(DS.Font.body)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                            HStack(spacing: DS.Space.xxSmall) {
                                Text(strings.expiresLabel)
                                Text(record.expiresAt, style: .relative)
                            }
                            .font(DS.Font.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: DS.Space.small)
                        Button(strings.copyLink) { _ = sharing.copy(record.url) }
                        Button(strings.openLink) { NSWorkspace.shared.open(record.url) }
                        Button(strings.deleteLink, role: .destructive) { delete(record) }
                            .disabled(deletingID != nil)
                    }
                    if record.id != sharing.records.last?.id { Divider() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { sharing.refresh() }
        .alert(strings.deleteFailedHUD, isPresented: $showingDeleteError) {
            Button(strings.done, role: .cancel) {}
        }
    }

    private func delete(_ record: RecordingShareRecord) {
        deletingID = record.id
        Task { @MainActor in
            do {
                try await sharing.delete(record)
                QuickToolHUD.show(icon: "link", message: strings.linkDeletedHUD)
            } catch {
                showingDeleteError = true
            }
            deletingID = nil
        }
    }
}

/// Shows recovered audio recordings only when there is an unsaved take waiting.
private struct RecorderUnsavedAudioNotice: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = ScreenRecorderService.shared
    @State private var pendingDiscard: RecorderTakeStore.Take?

    private var strings: RecorderFeatureStrings {
        FeatureStrings.recorder(l10n.language)
    }

    var body: some View {
        Group {
            if !service.recoverableAudio.isEmpty {
                VStack(alignment: .leading, spacing: DS.Space.small) {
                    Text(strings.unsavedAudioTitle)
                        .font(DS.Font.sectionHeader)
                        .foregroundStyle(.secondary)
                    ForEach(service.recoverableAudio, id: \.id) { take in
                        HStack(spacing: DS.Space.small) {
                            if let date = RecorderTakeStore.shared.finishedAt(take) {
                                Text(date, format: .dateTime.year().month().day().hour().minute().second())
                                    .font(DS.Font.body)
                            } else {
                                Text(take.videoURL.lastPathComponent)
                                    .font(DS.Font.body)
                            }
                            Spacer()
                            Button(strings.saveButton) { service.saveAudio(take) }
                            Button(strings.discardButton, role: .destructive) { pendingDiscard = take }
                        }
                    }
                }
            }
        }
        .onAppear { service.refreshRecoverableAudio() }
        .confirmationDialog(strings.discardTitle, isPresented: Binding(
            get: { pendingDiscard != nil },
            set: { if !$0 { pendingDiscard = nil } }
        ), titleVisibility: .visible, presenting: pendingDiscard) { take in
            Button(strings.discardButton, role: .destructive) { service.discardAudio(take) }
            Button(strings.cancelButton, role: .cancel) {}
        }
    }
}
