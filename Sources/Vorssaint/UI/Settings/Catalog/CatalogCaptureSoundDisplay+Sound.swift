// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension Catalog {
    // MARK: - Volume mixer

    static func mixer(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let mixerStrings = FeatureStrings.mixer(c.language)
        let headphonesDropOn = { defaults.bool(forKey: DefaultsKey.mixerLowerVolumeOnHeadphonesDisconnect) }
        let preciseOn = { defaults.bool(forKey: DefaultsKey.preciseVolumeRollerEnabled) }

        return Tool(
            "mixer", .sound, c.title(.mixer), c.line(.mixer),
            features: [.mixer],
            keywords: [
                s.mixerLowerOnHeadphonesDisconnect, s.mixerHeadphonesDisconnectVolume,
                s.preciseVolumeRollerEnable, s.mixerVisibleApps, mixerStrings.hideInactiveApps,
                "volume", "sound", "audio", "headphones",
            ],
            settings: [
                Setting("mixer.hideInactive", mixerStrings.hideInactiveApps,
                        .toggle(DefaultsKey.mixerHideInactiveApps),
                        tier: .core,
                        visible: AppVolumeMixer.isSupported),
                Setting("mixer.headphonesDisconnect", s.mixerLowerOnHeadphonesDisconnect,
                        .toggle(DefaultsKey.mixerLowerVolumeOnHeadphonesDisconnect),
                        tier: .core),
                Setting("mixer.headphonesVolume", s.mixerHeadphonesDisconnectVolume,
                        .slider(Double(Defaults.minimumMixerHeadphonesDisconnectVolumePercent)...100,
                                step: 5,
                                format: { "\(Int($0))%" },
                                get: {
                                    Double(Defaults.sanitizedMixerHeadphonesDisconnectVolumePercent(
                                        defaults.integer(forKey: DefaultsKey.mixerHeadphonesDisconnectVolumePercent)))
                                },
                                set: { value in
                                    defaults.set(
                                        Defaults.sanitizedMixerHeadphonesDisconnectVolumePercent(Int(value.rounded())),
                                        forKey: DefaultsKey.mixerHeadphonesDisconnectVolumePercent)
                                }),
                        tier: .core,
                        visible: headphonesDropOn()),
                Setting("mixer.preciseVolume", s.preciseVolumeRollerEnable,
                        .toggle(DefaultsKey.preciseVolumeRollerEnabled),
                        tier: .core,
                        warning: (AppFeature.mixer.isOn && preciseOn() && PreciseVolumeRollerService.shared.tapFailed)
                            ? s.preciseVolumeRollerTapFailed : nil,
                        changed: {
                            if preciseOn() { Permissions.shared.requestAccessibility() }
                            PreciseVolumeRollerService.shared.syncWithPreferences()
                        }),
                Setting("mixer.visibleApps", s.mixerVisibleApps,
                        .custom { MixerHiddenAppsControl() },
                        section: s.mixerVisibleApps,
                        visible: AppVolumeMixer.isSupported),
            ])
    }

    // MARK: - Output switcher

    static func soundOutputSwitcher(_ c: CatalogContext) -> Tool {
        let s = c.s
        let syncSwitcher = { SoundOutputSwitcher.shared.syncWithPreferences() }
        let switcherWarning: () -> String? = {
            guard AppFeature.soundOutputSwitcher.isOn else { return nil }
            if SoundOutputSwitcher.shared.registrationFailed { return s.shortcutUnavailable }
            if SoundOutputSwitcher.shared.lastSwitchFailed {
                return s.soundOutputSwitcherNoAvailableSelection
            }
            return nil
        }

        return Tool(
            "soundOutputSwitcher", .sound, c.title(.soundOutputSwitcher), c.line(.soundOutputSwitcher),
            features: [.soundOutputSwitcher],
            keywords: [
                s.soundOutputSwitcherDevices, s.soundOutputSwitcherEnable,
                "audio", "speakers", "headphones", "output",
            ],
            readout: { GlobalShortcutRole.soundOutputSwitcher.savedShortcut.displayString },
            settings: [
                Setting("soundOutputSwitcher.shortcut", s.shelfHotkeyLabel,
                        .shortcut(.soundOutputSwitcher),
                        tier: .core,
                        warning: switcherWarning(),
                        changed: syncSwitcher),
                Setting("soundOutputSwitcher.devices", s.soundOutputSwitcherDevices,
                        .custom { OutputSwitcherDevicesControl() },
                        tier: .core),
            ])
    }

    // MARK: - Audio priority

    static func audioPriority(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let outputOn = {
            AppFeature.audioPriority.isAvailable
                ? AudioPriorityService.shared.outputPriorityEnabled
                : defaults.bool(forKey: DefaultsKey.audioPriorityOutputEnabled)
        }
        let inputOn = {
            AppFeature.audioPriority.isAvailable
                ? AudioPriorityService.shared.inputPriorityEnabled
                : defaults.bool(forKey: DefaultsKey.audioPriorityInputEnabled)
        }

        return Tool(
            "audioPriority", .sound, c.title(.audioPriority), c.line(.audioPriority),
            features: [.audioPriority],
            keywords: [
                s.audioPriorityOutputList, s.audioPriorityInputList,
                s.audioPriorityOutputEnable, s.audioPriorityInputEnable,
                "output", "input", "microphone", "speaker", "headphones",
            ],
            settings: [
                Setting("audioPriority.outputEnabled", s.audioPriorityOutputEnable,
                        .toggle(get: outputOn,
                                set: { AudioPriorityService.shared.setOutputPriorityEnabled($0) }),
                        tier: .core),
                Setting("audioPriority.outputOrder", s.audioPriorityOutputList,
                        .editor { AudioPriorityOutputListHost() },
                        tier: .core,
                        visible: outputOn()),
                Setting("audioPriority.inputEnabled", s.audioPriorityInputEnable,
                        .toggle(get: inputOn,
                                set: { AudioPriorityService.shared.setInputPriorityEnabled($0) }),
                        tier: .core),
                Setting("audioPriority.inputOrder", s.audioPriorityInputList,
                        .editor { AudioPriorityInputListHost() },
                        tier: .core,
                        visible: inputOn()),
            ])
    }

    // MARK: - Mute microphone

    static func micMute(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let syncMic = { MicMuteService.shared.syncWithPreferences() }
        let shortcutOn = { defaults.bool(forKey: DefaultsKey.micMuteShortcutEnabled) }

        return Tool(
            "micMute", .sound, c.title(.micMute), c.line(.micMute),
            features: [.micMute],
            keywords: [s.micMuteFollowCallAppsToggle, s.micMuteMenuBarToggle, "microphone", "mute", "call"],
            readout: {
                shortcutOn() ? GlobalShortcutRole.micMute.savedShortcut.displayString : nil
            },
            need: {
                guard AppFeature.micMute.isOn, MicMuteService.shared.warning == .manualRestore else { return nil }
                return ToolNeed(text: s.micManualRestore, button: s.micManualRestoreChecked) {
                    MicMuteService.shared.acknowledgeManualRestore()
                }
            },
            settings: [
                Setting("micMute.status", s.micMuteName,
                        .custom { MicMuteWarningNotice() },
                        tier: .core),
                Setting("micMute.shortcutEnabled", s.quickToolShortcutToggle,
                        .toggle(DefaultsKey.micMuteShortcutEnabled),
                        tier: .core,
                        warning: (AppFeature.micMute.isOn && shortcutOn()
                                  && MicMuteService.shared.shortcutRegistrationFailed)
                            ? s.shortcutUnavailable : nil,
                        changed: syncMic),
                Setting("micMute.shortcut", s.shelfHotkeyLabel, .shortcut(.micMute),
                        tier: .core,
                        visible: shortcutOn(),
                        changed: syncMic),
                Setting("micMute.menuBarIndicator", s.micMuteMenuBarToggle,
                        .toggle(DefaultsKey.micMuteMenuBarIndicator),
                        tier: .core),
                Setting("micMute.followCallApps", s.micMuteFollowCallAppsToggle,
                        .toggle(DefaultsKey.micMuteFollowCallApps),
                        tier: .core,
                        changed: syncMic),
            ])
    }

    // MARK: - Music app blocker

    static func musicBlock(_ c: CatalogContext) -> Tool {
        let s = c.s
        let defaults = UserDefaults.standard
        let replacementPath = { defaults.string(forKey: DefaultsKey.musicBlockReplacementPath) ?? "" }

        return Tool(
            "musicBlock", .sound, c.title(.musicBlock), c.line(.musicBlock),
            features: [.musicBlock],
            keywords: [
                s.musicBlockTitle, s.musicBlockReplacementLabel, s.musicBlockPlayReplacement,
                "music", "media keys", "spotify", "itunes",
            ],
            readout: {
                let path = replacementPath()
                guard !path.isEmpty else { return nil }
                let name = FileManager.default.displayName(atPath: path)
                return (name as NSString).deletingPathExtension
            },
            settings: [
                Setting("musicBlock.replacement", s.musicBlockReplacementLabel,
                        .custom { MusicBlockReplacementControl() },
                        tier: .core),
                Setting("musicBlock.playReplacement", s.musicBlockPlayReplacement,
                        .toggle(DefaultsKey.musicBlockPlayReplacement),
                        tier: .core,
                        visible: !replacementPath().isEmpty),
            ])
    }
}

// MARK: - Hosted sound views

private struct MixerHiddenAppsControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var mixer = AppVolumeMixer.shared

    private struct ChoiceItem: Identifiable {
        let id: String
        let name: String
        let isListed: Bool
        let canToggle: Bool
    }

    private var items: [ChoiceItem] {
        var seen = Set<String>()
        var result = mixer.hiddenApps.map { hidden -> ChoiceItem in
            seen.insert(hidden.id)
            return ChoiceItem(id: hidden.id,
                              name: hidden.displayName(otherAudioName: l10n.s.mixerOtherAudioName),
                              isListed: false, canToggle: true)
        }
        for app in mixer.apps {
            let id = app.persistenceID ?? app.id
            guard seen.insert(id).inserted else { continue }
            result.append(ChoiceItem(id: id, name: app.name, isListed: true,
                                     canToggle: app.persistenceID != nil))
        }
        result.sort {
            MixerRoutingSupport.displayOrderedBefore(name: $0.name, id: $0.id,
                                                     otherName: $1.name, otherID: $1.id)
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            if items.isEmpty {
                Text(l10n.s.mixerAllShown)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(items) { item in
                    HStack {
                        Text(item.name)
                            .font(DS.Font.body)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Toggle(item.name, isOn: binding(for: item))
                            .labelsHidden()
                            .disabled(!item.canToggle)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { mixer.refreshApps() }
    }

    private func binding(for item: ChoiceItem) -> Binding<Bool> {
        Binding(
            get: { item.isListed },
            set: { listed in
                if listed {
                    mixer.showInList(id: item.id)
                } else if let app = mixer.apps.first(where: { ($0.persistenceID ?? $0.id) == item.id }) {
                    mixer.hideFromList(app)
                }
            }
        )
    }
}

private struct OutputSwitcherDevicesControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var outputSwitcher = SoundOutputSwitcher.shared
    @State private var selectedUIDs: [String] = []

    private var universalOutputDevices: [MixerOutputDevice] {
        mixer.outputDevices.filter(\.canBeDefaultOutput)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            Text(l10n.s.soundOutputSwitcherDevices)
                .font(DS.Font.sectionHeader)
                .foregroundStyle(.secondary)

            if universalOutputDevices.isEmpty {
                Text(l10n.s.mixerSystemOutputNoDevices)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(universalOutputDevices) { device in
                    HStack {
                        Text(deviceTitle(device))
                            .font(DS.Font.body)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Toggle(deviceTitle(device), isOn: selectionBinding(for: device.uid))
                            .labelsHidden()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            selectedUIDs = outputSwitcher.selectedDeviceUIDs()
            if AppFeature.soundOutputSwitcher.isOn, selectedUIDs.isEmpty,
               let current = mixer.currentOutputDeviceUID,
               universalOutputDevices.contains(where: { $0.uid == current }) {
                setSelectedUIDs([current])
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)) { _ in
            selectedUIDs = outputSwitcher.selectedDeviceUIDs()
        }
    }

    private func deviceTitle(_ device: MixerOutputDevice) -> String {
        device.isDefault ? "\(device.name) (\(l10n.s.mixerOutputCurrent))" : device.name
    }

    private func selectionBinding(for uid: String) -> Binding<Bool> {
        Binding(
            get: { selectedUIDs.contains(uid) },
            set: { selected in
                var next = selectedUIDs
                if selected {
                    if !next.contains(uid) { next.append(uid) }
                } else {
                    next.removeAll { $0 == uid }
                }
                let visibleOrder = universalOutputDevices.map(\.uid)
                let visible = visibleOrder.filter { next.contains($0) }
                let unavailable = next.filter { !visibleOrder.contains($0) }
                setSelectedUIDs(visible + unavailable)
            }
        )
    }

    private func setSelectedUIDs(_ uids: [String]) {
        let sanitized = Defaults.sanitizedSoundOutputSwitcherDeviceUIDs(uids)
        selectedUIDs = sanitized
        outputSwitcher.setSelectedDeviceUIDs(sanitized)
    }
}

private struct AudioPriorityOutputListHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var priority = AudioPriorityService.shared
    @ObservedObject private var mixer = AppVolumeMixer.shared

    var body: some View {
        PriorityDeviceList(
            priorityUIDs: priority.outputPriorityUIDs,
            isAvailable: priority.isOutputAvailable,
            displayName: { priority.displayName(for: $0) },
            currentUID: mixer.currentOutputDeviceUID,
            emptyText: l10n.s.mixerSystemOutputNoDevices,
            onMove: { priority.setOutputPriorityUIDs($0) },
            onRemove: { priority.removeOutputPriorityUID($0) })
    }
}

private struct AudioPriorityInputListHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var priority = AudioPriorityService.shared
    @ObservedObject private var inputManager = AudioInputDeviceManager.shared

    var body: some View {
        PriorityDeviceList(
            priorityUIDs: priority.inputPriorityUIDs,
            isAvailable: priority.isInputAvailable,
            displayName: { priority.displayName(for: $0) },
            currentUID: inputManager.currentInputDeviceUID,
            emptyText: l10n.s.mixerInputNoDevices,
            onMove: { priority.setInputPriorityUIDs($0) },
            onRemove: { priority.removeInputPriorityUID($0) })
    }
}

private struct MicMuteWarningNotice: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var micMute = MicMuteService.shared

    var body: some View {
        if let warning = micMute.warning {
            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                Text(warning.message)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                if warning == .manualRestore {
                    Button(l10n.s.micManualRestoreChecked) {
                        micMute.acknowledgeManualRestore()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct MusicBlockReplacementControl: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var musicBlocker = MusicLaunchBlocker.shared
    @AppStorage(DefaultsKey.musicBlockReplacementPath) private var replacementPath = ""
    @State private var replacementRejected = false

    private var replacementName: String {
        guard !replacementPath.isEmpty else { return l10n.s.musicBlockReplacementNone }
        let name = FileManager.default.displayName(atPath: replacementPath)
        return (name as NSString).deletingPathExtension
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            if AppFeature.musicBlock.isOn, permissions.accessibility, !musicBlocker.isMonitoring {
                Text(l10n.s.musicBlockUnavailable)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: DS.Space.small) {
                Text(l10n.s.musicBlockReplacementLabel)
                    .font(DS.Font.rowTitle)
                Spacer()
                Text(replacementName)
                    .font(DS.Font.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button(l10n.s.musicBlockChooseApp) { chooseReplacement() }
                if !replacementPath.isEmpty {
                    Button(l10n.s.shortcutReset) {
                        replacementPath = ""
                        replacementRejected = false
                    }
                }
            }
            if replacementRejected {
                Text(l10n.s.musicBlockReplacementBlocked)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chooseReplacement() {
        replacementRejected = false
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let bundleID = Bundle(url: url)?.bundleIdentifier,
           MusicLaunchBlocker.blockedBundleIDs.contains(bundleID) {
            replacementRejected = true
            return
        }
        replacementPath = url.path
    }
}
