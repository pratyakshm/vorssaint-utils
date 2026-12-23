// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

// MARK: - Mouse button shortcuts and Spaces drag

/// Hosted button-to-shortcut mapping list with live press capture. Stops
/// capture on disappear so side buttons never stay trapped.
struct MouseButtonMappingsHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var service = MouseButtonShortcutService.shared
    @AppStorage(DefaultsKey.mouseSpacesGestureEnabled) private var spacesEnabled = false
    @AppStorage(DefaultsKey.mouseSpacesGestureButton) private var spacesButton = 0

    @State private var mappings = MouseButtonShortcutSupport.decode(
        UserDefaults.standard.dictionary(forKey: DefaultsKey.mouseButtonShortcuts) as? [String: String])
    @State private var pendingButton: Int64?
    @State private var capturing = false
    @State private var captureFeedback: String?
    @State private var recordingButton: Int64?
    @State private var recordError: String?
    @State private var recordErrorButton: Int64?

    private var text: MouseButtonFeatureStrings { FeatureStrings.mouseButtons(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            if mappings.isEmpty, pendingButton == nil {
                Text(text.emptyCaption)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(MouseButtonShortcutSupport.sortedButtons(mappings), id: \.self) { button in
                mappingRow(button, shortcut: mappings[button])
            }
            if let pendingButton {
                mappingRow(pendingButton, shortcut: nil)
            }
            captureRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            mappings = MouseButtonShortcutSupport.decode(
                UserDefaults.standard.dictionary(forKey: DefaultsKey.mouseButtonShortcuts) as? [String: String])
        }
        .onDisappear { stopCapture() }
    }

    private func mappingRow(_ button: Int64, shortcut: GlobalShortcut?) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            HStack(spacing: DS.Space.small) {
                Text(MouseButtonShortcutSupport.buttonName(for: button, strings: text))
                    .font(DS.Font.rowTitle)
                Spacer()
                ShortcutRecorderButton(
                    shortcut: shortcut ?? GlobalShortcut.keepAwakeDefault,
                    isEnabled: true,
                    waitingTitle: l10n.s.shortcutPressKeys,
                    emptyTitle: shortcut == nil ? text.setShortcutButton : nil,
                    notCapturedAction: { setRecordError(l10n.s.shortcutNotCaptured, button) },
                    recordingChanged: { recording in
                        recordingButton = recording ? button : nil
                        if recording { setRecordError(nil, button) }
                    },
                    invalidAction: { setRecordError(l10n.s.shortcutInvalid, button) },
                    captureAction: { save(button: button, shortcut: $0) }
                )
                .frame(width: 108)
                Button {
                    remove(button)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .help(text.removeButton)
                .accessibilityLabel(text.removeButton)
            }
            if let recordError, recordErrorButton == button {
                Text(recordError)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
            } else if recordingButton == button {
                Text(ShortcutRecordingCaption.text(l10n.s, canClear: false))
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            }
            if shortcut != nil, RadialMenuSupport.claimsMouseButton(button) {
                Text(text.rowWheelNote)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder
    private var captureRow: some View {
        if capturing {
            VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
                HStack(spacing: DS.Space.small) {
                    Text(service.isRunning ? text.captureWaiting : text.captureBlind)
                        .font(DS.Font.caption)
                        .foregroundStyle(service.isRunning ? Color.secondary : Color.orange)
                    Spacer()
                    Button(text.captureCancel) { stopCapture() }
                        .controlSize(.small)
                }
                if let captureFeedback {
                    Text(captureFeedback)
                        .font(DS.Font.caption)
                        .foregroundStyle(.orange)
                }
            }
            .onReceive(service.$lastInputSeen) { handleCapture($0) }
        } else {
            Button {
                startCapture()
            } label: {
                Label(text.addButton, systemImage: "plus")
            }
            .controlSize(.small)
        }
    }

    private func startCapture() {
        captureFeedback = nil
        capturing = true
        MouseButtonShortcutService.shared.setCapturing(true)
        if !permissions.accessibility {
            permissions.requestAccessibility()
        }
    }

    private func stopCapture() {
        guard capturing else { return }
        capturing = false
        captureFeedback = nil
        MouseButtonShortcutService.shared.setCapturing(false)
    }

    private func handleCapture(_ seen: Int64?) {
        guard capturing, let seen else { return }
        if !MouseButtonShortcutSupport.canMap(seen) {
            captureFeedback = text.captureUnsupported
        } else if RadialMenuSupport.claimsMouseButton(seen) {
            captureFeedback = text.captureWheel
        } else if mappings[seen] != nil || pendingButton == seen
                    || (spacesEnabled && Int64(spacesButton) == seen) {
            captureFeedback = text.captureExists
        } else {
            pendingButton = seen
            recordError = nil
            stopCapture()
        }
    }

    private func setRecordError(_ message: String?, _ button: Int64) {
        recordError = message
        recordErrorButton = message == nil ? nil : button
    }

    private func save(button: Int64, shortcut: GlobalShortcut) {
        mappings[button] = shortcut
        if pendingButton == button { pendingButton = nil }
        setRecordError(nil, button)
        persist()
    }

    private func remove(_ button: Int64) {
        if recordErrorButton == button { setRecordError(nil, button) }
        if pendingButton == button {
            pendingButton = nil
            return
        }
        mappings.removeValue(forKey: button)
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(MouseButtonShortcutSupport.encode(mappings),
                                  forKey: DefaultsKey.mouseButtonShortcuts)
        MouseButtonShortcutService.shared.syncWithPreferences()
    }
}

/// Hosted button capture for the Spaces / Mission Control drag gesture.
struct MouseSpacesButtonHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var service = MouseButtonShortcutService.shared
    @AppStorage(DefaultsKey.mouseSpacesGestureButton) private var spacesButton = 0
    @State private var capturing = false
    @State private var feedback: String?

    private var text: MouseButtonFeatureStrings { FeatureStrings.mouseButtons(l10n.language) }

    private var spacesCommandsAreReachable: Bool {
        SpaceWindowBridge.spaceShortcut(.left) != nil
            || SpaceWindowBridge.spaceShortcut(.right) != nil
            || SpaceWindowBridge.overviewShortcut(.missionControl) != nil
            || SpaceWindowBridge.overviewShortcut(.appExpose) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            if capturing {
                HStack(spacing: DS.Space.small) {
                    Text(service.isRunning ? text.spacesCaptureWaiting : text.captureBlind)
                        .font(DS.Font.caption)
                        .foregroundStyle(service.isRunning ? Color.secondary : Color.orange)
                    Spacer()
                    Button(text.captureCancel) { stopCapture() }
                        .controlSize(.small)
                }
                .onReceive(service.$lastInputSeen) { handleCapture($0) }
                if let feedback {
                    Text(feedback)
                        .font(DS.Font.caption)
                        .foregroundStyle(.orange)
                }
            } else if spacesButton != 0 {
                HStack(spacing: DS.Space.small) {
                    Text(MouseButtonShortcutSupport.buttonName(for: Int64(spacesButton), strings: text))
                        .font(DS.Font.rowTitle)
                    Spacer()
                    Button {
                        spacesButton = 0
                        MouseButtonShortcutService.shared.syncWithPreferences()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                    .help(text.removeButton)
                    .accessibilityLabel(text.removeButton)
                }
            } else {
                Button {
                    startCapture()
                } label: {
                    Label(text.spacesPickButton, systemImage: "plus")
                }
                .controlSize(.small)
            }
            if !spacesCommandsAreReachable {
                Text(text.spacesShortcutsOffNote)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            mappings = MouseButtonShortcutSupport.decode(
                UserDefaults.standard.dictionary(forKey: DefaultsKey.mouseButtonShortcuts) as? [String: String])
        }
        .onDisappear { stopCapture() }
    }

    private func startCapture() {
        feedback = nil
        capturing = true
        MouseButtonShortcutService.shared.setCapturing(true, forSpacesGesture: true)
        if !permissions.accessibility {
            permissions.requestAccessibility()
        }
    }

    private func stopCapture() {
        guard capturing else { return }
        capturing = false
        feedback = nil
        MouseButtonShortcutService.shared.setCapturing(false)
    }

    private func handleCapture(_ seen: Int64?) {
        guard capturing, let seen else { return }
        let mappings = MouseButtonShortcutSupport.decode(
            UserDefaults.standard.dictionary(forKey: DefaultsKey.mouseButtonShortcuts) as? [String: String])
        if !MouseSpacesGestureSupport.canBind(seen) {
            feedback = text.spacesCaptureUnsupported
        } else if RadialMenuSupport.claimsMouseButton(seen) {
            feedback = text.captureWheel
        } else if mappings[seen] != nil {
            feedback = text.spacesCaptureExists
        } else {
            spacesButton = Int(seen)
            stopCapture()
        }
    }
}

/// Refreshes macOS three-finger drag conflict only when the Mouse buttons
/// sheet is open and middle click is on.
struct MiddleClickNoticesHost: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var middleClick = MiddleClickService.shared

    var body: some View {
        Group {
            if middleClick.systemDragGestureConflict || middleClick.touchDeviceMissing {
                VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
                    if middleClick.systemDragGestureConflict {
                        Text(l10n.s.middleClickDragConflict)
                            .font(DS.Font.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if middleClick.touchDeviceMissing {
                        Text(l10n.s.middleClickNoTrackpad)
                            .font(DS.Font.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear {
            MiddleClickService.shared.refreshDragGestureConflict()
        }
    }
}

// MARK: - Super key modifiers diagram

struct SuperKeyModifiersHost: View {
    private struct ModifierChoice: Identifiable {
        let modifier: GlobalShortcutModifiers
        let symbol: String
        let name: String
        var id: String { name }
    }

    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var superKey = SuperKeyService.shared
    @AppStorage(DefaultsKey.superKeySource) private var sourceRaw = SuperKeySource.capsLock.rawValue
    @AppStorage(DefaultsKey.superKeyModifiers) private var modifierStorage =
        SuperKeySupport.defaultModifierStorageValue

    private let choices = [
        ModifierChoice(modifier: .shift, symbol: "⇧", name: "Shift"),
        ModifierChoice(modifier: .control, symbol: "⌃", name: "Control"),
        ModifierChoice(modifier: .option, symbol: "⌥", name: "Option"),
        ModifierChoice(modifier: .command, symbol: "⌘", name: "Command"),
    ]

    private var text: SuperKeyStrings { FeatureStrings.superKey(l10n.language) }
    private var source: SuperKeySource { SuperKeySource.sanitized(sourceRaw) }
    private var selectedModifiers: GlobalShortcutModifiers {
        SuperKeySupport.modifiers(from: modifierStorage)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            HStack(spacing: DS.Space.small) {
                Text(FeatureStrings.windowsInput(l10n.language).superKeyModifiers)
                    .font(DS.Font.rowTitle)
                Spacer()
                HStack(spacing: 6) {
                    Text(text.sourceLabel(source))
                        .font(DS.Font.captionEmphasis)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                    Text("→")
                        .font(DS.Font.caption)
                        .foregroundStyle(.tertiary)
                    ForEach(choices) { choice in
                        modifierButton(choice)
                    }
                }
            }
            if AppFeature.superKey.isOn, superKey.isPausedForApplication {
                Text(FeatureStrings.mouseExceptions(l10n.language).pausedSuperKey)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func modifierButton(_ choice: ModifierChoice) -> some View {
        let selected = selectedModifiers.contains(choice.modifier)
        return Button {
            toggle(choice.modifier)
        } label: {
            Text(choice.symbol)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .frame(width: 28, height: 28)
                .foregroundStyle(selected ? AnyShapeStyle(BackgroundStyle.background) : AnyShapeStyle(Color.secondary))
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(selected ? Color.primary : Color.primary.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
        .disabled(selected && !canRemove(choice.modifier))
        .help(choice.name)
        .accessibilityLabel(choice.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func toggle(_ modifier: GlobalShortcutModifiers) {
        var next = selectedModifiers
        if next.contains(modifier) {
            next.remove(modifier)
        } else {
            next.insert(modifier)
        }
        guard next.hasPrimaryModifier else { return }
        modifierStorage = SuperKeySupport.storageValue(for: next)
        SuperKeyService.shared.syncWithPreferences()
    }

    private func canRemove(_ modifier: GlobalShortcutModifiers) -> Bool {
        var remaining = selectedModifiers
        remaining.remove(modifier)
        return remaining.hasPrimaryModifier
    }
}

// MARK: - Key debounce per-key overrides

struct KeyboardDebouncePerKeyHost: View {
    private struct KeyWindowRow: Identifiable {
        let keyCode: Int64
        let window: Int
        var id: Int64 { keyCode }
    }

    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.keyboardDebounceWindowMs) private var globalWindow =
        Defaults.defaultKeyboardDebounceWindowMs
    @AppStorage(DefaultsKey.keyboardDebounceKeyWindows) private var keyWindowsRaw = ""
    @State private var selectedKeyCode: Int64?
    @State private var selectedWindow = Defaults.defaultKeyboardDebounceWindowMs

    private var keyWindows: [KeyWindowRow] {
        KeyboardDebounceConfig.decodeKeyWindows(keyWindowsRaw)
            .map { KeyWindowRow(keyCode: $0.key, window: $0.value) }
            .sorted {
                KeyboardDebounceKeyCatalog.label(for: $0.keyCode)
                    < KeyboardDebounceKeyCatalog.label(for: $1.keyCode)
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            HStack(spacing: DS.Space.small) {
                Picker(l10n.s.keyDebounceKeyLabel, selection: $selectedKeyCode) {
                    Text(l10n.s.keyDebounceKeyLabel).tag(Int64?.none)
                    ForEach(KeyboardDebounceKeyCatalog.common) { key in
                        Text(key.label).tag(Optional(key.code))
                    }
                }
                .labelsHidden()
                .frame(minWidth: 140)
                Stepper(value: $selectedWindow,
                        in: Defaults.allowedKeyboardDebounceWindowRange,
                        step: Defaults.keyboardDebounceWindowStep) {
                    Text("\(selectedWindow) ms")
                        .font(DS.Font.caption.monospacedDigit())
                }
                Button(l10n.s.keyDebounceAddKey) {
                    if let selectedKeyCode {
                        setWindow(selectedWindow, for: selectedKeyCode)
                    }
                }
                .controlSize(.small)
                .disabled(selectedKeyCode == nil)
            }

            if keyWindows.isEmpty {
                Text(l10n.s.keyDebounceNoOverrides)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(keyWindows) { row in
                    HStack(spacing: DS.Space.small) {
                        Text(KeyboardDebounceKeyCatalog.label(for: row.keyCode))
                            .font(DS.Font.captionEmphasis)
                            .frame(width: 64, alignment: .leading)
                        Stepper(value: binding(for: row.keyCode),
                                in: Defaults.allowedKeyboardDebounceWindowRange,
                                step: Defaults.keyboardDebounceWindowStep) {
                            Text("\(row.window) ms")
                                .font(DS.Font.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            removeWindow(for: row.keyCode)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(l10n.s.keyDebounceRemoveKey)
                        .accessibilityLabel(l10n.s.keyDebounceRemoveKey)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            globalWindow = Defaults.sanitizedKeyboardDebounceWindow(globalWindow)
            selectedWindow = Defaults.sanitizedKeyboardDebounceWindow(selectedWindow)
        }
    }

    private func binding(for keyCode: Int64) -> Binding<Int> {
        Binding {
            KeyboardDebounceConfig.decodeKeyWindows(keyWindowsRaw)[keyCode]
                ?? Defaults.defaultKeyboardDebounceWindowMs
        } set: { value in
            setWindow(value, for: keyCode)
        }
    }

    private func setWindow(_ value: Int, for keyCode: Int64) {
        var windows = KeyboardDebounceConfig.decodeKeyWindows(keyWindowsRaw)
        windows[keyCode] = Defaults.sanitizedKeyboardDebounceWindow(value)
        keyWindowsRaw = KeyboardDebounceConfig.encodeKeyWindows(windows)
        KeyboardDebounceService.shared.syncWithPreferences()
    }

    private func removeWindow(for keyCode: Int64) {
        var windows = KeyboardDebounceConfig.decodeKeyWindows(keyWindowsRaw)
        windows.removeValue(forKey: keyCode)
        keyWindowsRaw = KeyboardDebounceConfig.encodeKeyWindows(windows)
        KeyboardDebounceService.shared.syncWithPreferences()
    }
}

// MARK: - Text snippets secure input notice

struct TextSnippetsSecureInputNotice: View {
    @ObservedObject private var secureInput = SecureInputMonitor.shared

    var body: some View {
        Group {
            if secureInput.holder != .off {
                SecureInputRow()
            }
        }
        .observesSecureInput()
    }
}
