// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import SwiftUI

struct ShortcutRecorderButton: NSViewRepresentable {
    let shortcut: GlobalShortcut
    let isEnabled: Bool
    /// Shown inside the field while it is listening. Short on purpose: the
    /// sentence explaining what to do lives in the caption under the row, so
    /// the field never has to grow to fit it.
    let waitingTitle: String
    var requiresModifier = true
    /// When set, the button shows this instead of the shortcut, meaning "no
    /// shortcut assigned"; clicking still records a new one.
    var emptyTitle: String? = nil
    /// Set by rows whose shortcut may be removed. Delete on its own then takes
    /// the shortcut off instead of trying to record.
    var clearAction: (() -> Void)? = nil
    /// Fired when the combination never reached us, so the row can say why.
    var notCapturedAction: (() -> Void)? = nil
    /// Lets the row show its caption exactly while the field is listening.
    var recordingChanged: ((Bool) -> Void)? = nil
    /// For local shortcuts whose typed character also depends on Caps Lock.
    /// When supplied, this handles capture instead of the ordinary callback.
    var captureWithFlagsAction: ((GlobalShortcut, CGEventFlags) -> Void)? = nil
    /// Only hold-trigger fields opt into recording a chord without a key.
    var captureModifiersAction: ((GlobalShortcutModifiers) -> Void)? = nil
    /// Draws one key cap per key in the Settings window's look, as wide as the
    /// shortcut needs, instead of a bezel.
    var drawsKeyCaps = false
    /// Lets the window find this recorder to start it from the keyboard.
    var name: String? = nil
    let invalidAction: () -> Void
    let captureAction: (GlobalShortcut) -> Void

    func makeNSView(context: Context) -> RecorderButton {
        let button = RecorderButton()
        button.bezelStyle = .rounded
        button.setButtonType(.momentaryPushIn)
        // One font in every state. The field used to swap a monospaced cap for
        // a proportional sentence, which changed its width mid-interaction.
        button.font = .systemFont(ofSize: 13, weight: .medium)
        // A translation longer than the field trims instead of spilling over
        // the label beside it.
        button.cell?.lineBreakMode = .byTruncatingTail
        button.target = button
        button.action = #selector(RecorderButton.beginRecording)
        apply(to: button)
        return button
    }

    func updateNSView(_ nsView: RecorderButton, context: Context) {
        apply(to: nsView)
    }

    /// The SwiftUI frame decides the width, never the title. An AppKit view's
    /// intrinsic size otherwise wins over the frame, so the field grew with
    /// its own text and slid over the column beside it (issue #308). The
    /// height is the bezel's own, so the control is never drawn short.
    func sizeThatFits(_ proposal: ProposedViewSize,
                      nsView: RecorderButton,
                      context: Context) -> CGSize? {
        let intrinsic = nsView.intrinsicContentSize
        if nsView.drawsKeyCaps { return intrinsic }
        return CGSize(width: proposal.width ?? intrinsic.width, height: intrinsic.height)
    }

    static func dismantleNSView(_ nsView: RecorderButton, coordinator: ()) {
        // The view can go away mid-recording (a sheet closing, a page swap).
        // Nothing else would give the app's own shortcuts back. The row is
        // going away with it, so drop the callback first rather than touch its
        // state while SwiftUI is taking it apart.
        nsView.recordingChanged = nil
        nsView.stopRecording()
    }

    private func apply(to button: RecorderButton) {
        button.requiresModifier = requiresModifier
        button.shortcut = shortcut
        button.waitingTitle = waitingTitle
        button.emptyTitle = emptyTitle
        button.clearAction = clearAction
        button.notCapturedAction = notCapturedAction
        button.recordingChanged = recordingChanged
        button.captureWithFlagsAction = captureWithFlagsAction
        button.captureModifiersAction = captureModifiersAction
        button.invalidAction = invalidAction
        button.captureAction = captureAction
        button.drawsKeyCaps = drawsKeyCaps
        button.identifier = name.map(NSUserInterfaceItemIdentifier.init(rawValue:))
        button.isEnabled = isEnabled
        button.refreshTitle()
    }
}

final class RecorderButton: NSButton {
    var requiresModifier = true
    var shortcut = GlobalShortcut.keepAwakeDefault
    var waitingTitle = ""
    var emptyTitle: String?
    var clearAction: (() -> Void)?
    var notCapturedAction: (() -> Void)?
    var recordingChanged: ((Bool) -> Void)?
    var captureWithFlagsAction: ((GlobalShortcut, CGEventFlags) -> Void)?
    var captureModifiersAction: ((GlobalShortcutModifiers) -> Void)?
    private var modifierRecording = ModifierShortcutRecording()
    var invalidAction: (() -> Void)?
    var captureAction: ((GlobalShortcut) -> Void)?
    private(set) var isRecording = false
    var drawsKeyCaps = false {
        didSet { if drawsKeyCaps { isBordered = false } }
    }
    /// True once a Control, Option or Command combination went down while the
    /// field was listening and no key has arrived since. If the modifiers then
    /// come all the way back up with nothing in between, the key never reached
    /// us: something upstream consumed it.
    private var awaitingKeyForHeldModifiers = false
    private var observers: [NSObjectProtocol] = []

    override var acceptsFirstResponder: Bool { true }

    deinit {
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        guard isRecording else { return }
        // Last resort. Leaving the app's shortcuts suspended, or the
        // recording tap eating the keyboard, would be worse than the bug
        // this fixes, so give both back even from here.
        if Thread.isMainThread {
            ShortcutRecordingTap.end()
            ShortcutCapture.end()
        } else {
            DispatchQueue.main.async {
                ShortcutRecordingTap.end()
                ShortcutCapture.end()
            }
        }
    }

    @objc func beginRecording() {
        guard isEnabled, !isRecording else { return }
        // Take the keyboard first: a field that believes it is listening while
        // some other view holds the keys would suspend the app's shortcuts and
        // never see the press that gives them back.
        if window?.firstResponder !== self {
            guard window?.makeFirstResponder(self) == true else { return }
        }
        isRecording = true
        awaitingKeyForHeldModifiers = false
        modifierRecording = ModifierShortcutRecording()
        ShortcutCapture.begin()
        // The tap keeps the typed combination to the field: without it, a
        // combination the system or another app answers to performs that
        // action while being recorded. When the tap cannot exist (no
        // Accessibility), the view events below still record as before.
        ShortcutRecordingTap.begin { [weak self] keyCode, modifiers, flags in
            guard let self, self.isRecording else { return }
            self.handleRecordingKey(keyCode: keyCode, modifiers: modifiers, flags: flags)
        }
        observeExits()
        refreshTitle()
        recordingChanged?(true)
    }

    /// Every route out of recording lands here, and it is safe to call when
    /// nothing is being recorded.
    func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        awaitingKeyForHeldModifiers = false
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers.removeAll()
        ShortcutRecordingTap.end()
        ShortcutCapture.end()
        refreshTitle()
        recordingChanged?(false)
    }

    /// Combinations built with Control, Option or Command are offered to the
    /// view hierarchy before the app's own menu, so this is where nearly every
    /// recordable press arrives. Without it the menu answered first and the
    /// app closed its window on Command W or quit on Command Q instead of
    /// recording them (issue #308).
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isRecording, window?.firstResponder === self else {
            return super.performKeyEquivalent(with: event)
        }
        handleRecordingKey(event)
        return true
    }

    /// Keys with no Control, Option or Command never reach the key equivalent
    /// path, so Escape, Delete and plain keys land here.
    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }
        handleRecordingKey(event)
    }

    override func flagsChanged(with event: NSEvent) {
        guard isRecording else {
            super.flagsChanged(with: event)
            return
        }
        let modifiers = GlobalShortcutModifiers(eventFlags: event.modifierFlags)
        if let captureModifiersAction {
            let unsupported = event.modifierFlags.contains(.function)
            let captured = modifierRecording.flagsChanged(modifiers, hasUnsupportedModifier: unsupported)
            if unsupported {
                invalidAction?()
                return
            }
            if let captured {
                guard captured.isValidWindowDirectionalTrigger else {
                    invalidAction?()
                    return
                }
                stopRecording()
                captureModifiersAction(captured)
            }
            return
        }
        if modifiers.hasPrimaryModifier {
            awaitingKeyForHeldModifiers = true
        } else if modifiers.isEmpty, awaitingKeyForHeldModifiers {
            awaitingKeyForHeldModifiers = false
            notCapturedAction?()
        }
    }

    override func resignFirstResponder() -> Bool {
        stopRecording()
        return super.resignFirstResponder()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stopRecording() }
    }

    private func handleRecordingKey(_ event: NSEvent) {
        handleRecordingKey(keyCode: Int64(event.keyCode),
                           modifiers: GlobalShortcutModifiers(eventFlags: event.modifierFlags),
                           flags: CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue)))
    }

    /// The one recording path, fed by the swallowing tap or, without it, by
    /// the view events above.
    private func handleRecordingKey(keyCode: Int64, modifiers: GlobalShortcutModifiers,
                                    flags: CGEventFlags) {
        // A key arrived, so the modifiers being held did produce something.
        awaitingKeyForHeldModifiers = false
        modifierRecording.keyPressed()

        if keyCode == Int64(kVK_Escape), !modifiers.hasPrimaryModifier {
            stopRecording()
            return
        }
        if GlobalShortcut.clearsShortcut(keyCode: keyCode, modifiers: modifiers) {
            guard let clearAction else { return }
            stopRecording()
            clearAction()
            return
        }
        let captured = GlobalShortcut(keyCode: keyCode, modifiers: modifiers)
        // Fn on a letter cannot be represented by the saved shortcut. Do not
        // silently record N when the user pressed Fn-N. Function/navigation
        // keys carry this flag intrinsically and remain recordable.
        if !requiresModifier, flags.contains(.maskSecondaryFn),
           !captured.syntheticEventFlags.contains(.maskSecondaryFn) {
            invalidAction?()
            return
        }
        guard requiresModifier ? captured.isValid : captured.hasPrintableKey else {
            NSSound.beep()
            invalidAction?()
            return
        }
        shortcut = captured
        stopRecording()
        if let captureWithFlagsAction {
            captureWithFlagsAction(captured, flags)
        } else {
            captureAction?(captured)
        }
    }

    /// Watchers that exist only while the field is listening. Each one is a
    /// way out of recording that no key press would announce.
    private func observeExits() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification,
                                            object: nil, queue: .main) { [weak self] _ in
            self?.stopRecording()
        })
        if let window {
            observers.append(center.addObserver(forName: NSWindow.willCloseNotification,
                                                object: window, queue: .main) { [weak self] _ in
                self?.stopRecording()
            })
        }
    }

    func refreshTitle() {
        if isRecording {
            title = waitingTitle
        } else {
            title = emptyTitle ?? shortcut.displayString
        }
        guard drawsKeyCaps else { return }
        invalidateIntrinsicContentSize()
        needsDisplay = true
    }

    // MARK: Key caps

    private static let capFont = NSFont.systemFont(ofSize: 13, weight: .medium)
    private static let capGap: CGFloat = 4

    private var caps: [String] {
        if isRecording { return [waitingTitle] }
        return emptyTitle.map { [$0] } ?? shortcut.keyCaps
    }

    private func capWidth(_ cap: String) -> CGFloat {
        max(27, (cap as NSString).size(withAttributes: [.font: Self.capFont]).width.rounded(.up) + 16)
    }

    override var intrinsicContentSize: NSSize {
        guard drawsKeyCaps else { return super.intrinsicContentSize }
        let widths = caps.map(capWidth)
        return NSSize(width: widths.reduce(0, +) + Self.capGap * CGFloat(max(0, widths.count - 1)),
                      height: DS.Settings.capHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard drawsKeyCaps else {
            super.draw(dirtyRect)
            return
        }
        let ink = NSColor(DS.Settings.ink)
        let isEmpty = !isRecording && emptyTitle != nil
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        var x: CGFloat = 0
        for cap in caps {
            let frame = NSRect(x: x, y: (bounds.height - DS.Settings.capHeight) / 2,
                               width: capWidth(cap), height: DS.Settings.capHeight)
            let inset = frame.insetBy(dx: 0.5, dy: 0.5)
            // Subtle bottom lip gives each key cap physical depth with zero GPU blur.
            if !isEmpty && !isRecording {
                let lip = NSBezierPath(roundedRect: inset.offsetBy(dx: 0, dy: 1),
                                       xRadius: DS.Settings.capRadius, yRadius: DS.Settings.capRadius)
                NSColor.black.withAlphaComponent(isDark ? 0.36 : 0.10).setFill()
                lip.fill()
            }
            let shape = NSBezierPath(roundedRect: inset, xRadius: DS.Settings.capRadius, yRadius: DS.Settings.capRadius)
            if isRecording {
                ink.setFill()
            } else if isEmpty {
                NSColor.clear.setFill()
            } else {
                NSColor(DS.Settings.fill).setFill()
            }
            shape.fill()
            let text = NSAttributedString(string: cap, attributes: [
                .font: Self.capFont,
                .foregroundColor: isRecording
                    ? NSColor(DS.Settings.onInk)
                    : isEmpty ? NSColor(DS.Settings.ink2) : ink,
            ])
            let size = text.size()
            text.draw(at: NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
            x = frame.maxX + Self.capGap
        }
    }

    override var focusRingMaskBounds: NSRect { drawsKeyCaps ? bounds : super.focusRingMaskBounds }

    override func drawFocusRingMask() {
        guard drawsKeyCaps else {
            super.drawFocusRingMask()
            return
        }
        NSBezierPath(roundedRect: bounds, xRadius: DS.Settings.capRadius, yRadius: DS.Settings.capRadius).fill()
    }
}

struct ShortcutPreferenceRow: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var superKey = SuperKeyService.shared

    private let role: GlobalShortcutRole
    private let isEnabled: Bool
    private let label: String?
    private let symbolName: String?
    private let contextLabel: String?
    private let statusText: String?
    private let statusIsActive: Bool
    private let showsSuperKeyAlternative: Bool
    private let superKeyModifiers: GlobalShortcutModifiers
    private let includeInactiveConflicts: Bool
    private let reservesClearButtonSpace: Bool
    private let drawsKeyCaps: Bool
    private let isOn: Binding<Bool>?
    private let reach: EdgeInsets
    private let onChange: () -> Void
    private let additionalConflict: (GlobalShortcut) -> String?
    @AppStorage private var rawValue: String
    @State private var errorText: String?
    @State private var isRecording = false
    @State private var isHovered = false
    @State private var pendingTakeOver: GlobalShortcut?

    init(role: GlobalShortcutRole,
         isEnabled: Bool = true,
         label: String? = nil,
         symbolName: String? = nil,
         contextLabel: String? = nil,
         statusText: String? = nil,
         statusIsActive: Bool = false,
         showsSuperKeyAlternative: Bool = false,
         superKeyModifiers: GlobalShortcutModifiers = .validMask,
         includeInactiveConflicts: Bool = false,
         reservesClearButtonSpace: Bool = false,
         drawsKeyCaps: Bool = false,
         isOn: Binding<Bool>? = nil,
         reach: EdgeInsets = EdgeInsets(),
         additionalConflict: @escaping (GlobalShortcut) -> String? = { _ in nil },
         onChange: @escaping () -> Void) {
        self.role = role
        self.isEnabled = isEnabled
        self.label = label
        self.symbolName = symbolName
        self.contextLabel = contextLabel
        self.statusText = statusText
        self.statusIsActive = statusIsActive
        self.showsSuperKeyAlternative = showsSuperKeyAlternative
        self.superKeyModifiers = superKeyModifiers
        self.includeInactiveConflicts = includeInactiveConflicts
        self.reservesClearButtonSpace = reservesClearButtonSpace
        self.drawsKeyCaps = drawsKeyCaps
        self.isOn = isOn
        self.reach = reach
        self.additionalConflict = additionalConflict
        self.onChange = onChange
        _rawValue = AppStorage(wrappedValue: role.defaultShortcut.storageValue, role.storageKey)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if drawsKeyCaps { keyCapsRow } else { bezelRow }

            if let errorText {
                Text(errorText)
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if isRecording {
                Text(ShortcutRecordingCaption.text(l10n.s, canClear: role.supportsClearing))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let pendingTakeOver {
                SystemShortcutTakeOverOffer(shortcut: pendingTakeOver,
                                            onAccept: {
                                                rawValue = pendingTakeOver.storageValue
                                                SystemShortcutTakeover.setTakeOver(role.storageKey, true, shortcut: pendingTakeOver)
                                                self.pendingTakeOver = nil
                                                onChange()
                                            },
                                            onDismiss: {
                                                self.pendingTakeOver = nil
                                                errorText = String(format: l10n.s.shortcutConflictFormat, "macOS")
                                            })
            }
        }
        .onChange(of: l10n.language) { _, _ in errorText = nil }
    }

    private var bezelRow: some View {
        HStack(alignment: .top, spacing: 8) {
            ShortcutRowLabel(title: label ?? l10n.s.shelfHotkeyLabel,
                             symbolName: symbolName,
                             contextLabel: contextLabel,
                             statusText: statusText,
                             statusIsActive: statusIsActive)
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 8) {
                    ShortcutRecorderButton(shortcut: pendingTakeOver ?? shortcut,
                                           isEnabled: isEnabled,
                                           waitingTitle: l10n.s.shortcutPressKeys,
                                           emptyTitle: role.supportsClearing && assignedShortcut == nil
                                               && pendingTakeOver == nil ? l10n.s.shortcutNone : nil,
                                           clearAction: role.supportsClearing ? clear : nil,
                                           notCapturedAction: { errorText = l10n.s.shortcutNotCaptured },
                                           recordingChanged: { recording in
                                               isRecording = recording
                                               if recording {
                                                   errorText = nil
                                                   pendingTakeOver = nil
                                               }
                                           },
                                           invalidAction: {
                                               errorText = l10n.s.shortcutInvalid
                                           },
                                           captureAction: save)
                        .frame(width: 108)
                        .disabled(!isEnabled)
                    if role.supportsClearing {
                        Button(action: clear) {
                            Image(systemName: "xmark.circle.fill")
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .disabled(!isEnabled || assignedShortcut == nil)
                        .help(l10n.s.shortcutClear)
                        .accessibilityLabel(l10n.s.shortcutClear)
                    } else if reservesClearButtonSpace {
                        // Rows beside it have a clear button here; keep the
                        // recorders in one column.
                        Image(systemName: "xmark.circle.fill")
                            .hidden()
                            .accessibilityHidden(true)
                    }
                    Button(l10n.s.shortcutReset, action: reset)
                    .disabled(!isEnabled || (assignedShortcut == role.defaultShortcut))
                }
                if let alternative = superKeyAlternative {
                    Text(String(format: FeatureStrings.shortcuts(l10n.language)
                        .superKeyAlternativeFormat, alternative))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(alternative)
                }
            }
        }
    }

    /// The same recorder in the Settings window's look: the name, then the
    /// keys. Reset and clear only show when they would do something. With a
    /// switch, all of the row but its keys flips it, `reach` included.
    private var keyCapsRow: some View {
        HStack(spacing: DS.Space.small) {
            Text(label ?? l10n.s.shelfHotkeyLabel)
                .font(DS.Settings.control)
                .foregroundStyle(DS.Settings.ink)
                .fixedSize(horizontal: false, vertical: true)
                .allowsHitTesting(isOn == nil)
                .accessibilityHidden(isOn != nil)
            Spacer(minLength: DS.Space.medium)
            if isOn?.wrappedValue != false { keyCaps }
            if isOn != nil { RowSwitch.room.padding(.leading, DS.Space.xSmall) }
        }
        .frame(minHeight: DS.Settings.controlHeight)
        .padding(reach)
        .background {
            if let isOn {
                RowSwitch(title: label ?? l10n.s.shelfHotkeyLabel, isOn: isOn, trailing: reach.trailing)
                    .disabled(!isEnabled)
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .reaching(reach)
    }

    @ViewBuilder
    private var keyCaps: some View {
        // With a switch beside it, off is the switch: clearing is for the
        // Delete key alone.
        if isEnabled, assignedShortcut != role.defaultShortcut {
            keyCapsButton("arrow.counterclockwise", l10n.s.shortcutReset, action: reset)
        }
        if isEnabled, isOn == nil, role.supportsClearing, assignedShortcut != nil {
            keyCapsButton("xmark", l10n.s.shortcutClear, action: clear)
        }
        ShortcutRecorderButton(shortcut: pendingTakeOver ?? shortcut,
                                   isEnabled: isEnabled,
                                   waitingTitle: l10n.s.shortcutPressKeys,
                                   emptyTitle: role.supportsClearing && assignedShortcut == nil
                                       && pendingTakeOver == nil ? l10n.s.shortcutNone : nil,
                                   clearAction: role.supportsClearing ? clear : nil,
                                   notCapturedAction: { errorText = l10n.s.shortcutNotCaptured },
                                   recordingChanged: { recording in
                                       isRecording = recording
                                       if recording {
                                           errorText = nil
                                           pendingTakeOver = nil
                                       }
                                   },
                                   drawsKeyCaps: true,
                                   name: role.storageKey,
                                   invalidAction: {
                                       errorText = l10n.s.shortcutInvalid
                                   },
                                   captureAction: save)
            .fixedSize()
            .disabled(!isEnabled)
            .accessibilityLabel(label ?? l10n.s.shelfHotkeyLabel)
            .accessibilityValue(assignedShortcut?.displayString ?? l10n.s.shortcutNone)
    }

    private func keyCapsButton(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Settings.ink2)
                .frame(width: 22, height: DS.Settings.capHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isHovered ? 1 : 0.001) // Unseen at rest, still there for VoiceOver.
        .help(title)
        .accessibilityLabel(title)
    }

    private var shortcut: GlobalShortcut {
        GlobalShortcut(storageValue: rawValue) ?? role.defaultShortcut
    }

    private var assignedShortcut: GlobalShortcut? {
        role.assignedShortcut(storedValue: { _ in rawValue })
    }

    private func clear() {
        guard role.supportsClearing else { return }
        rawValue = GlobalShortcutRole.clearedShortcutStorageValue
        errorText = nil
        pendingTakeOver = nil
        SystemShortcutTakeover.setTakeOver(role.storageKey, false)
        onChange()
    }

    private func reset() {
        // A cleared combination may now belong to another action. Reset has
        // to pass the same conflict and macOS takeover checks as a new capture.
        pendingTakeOver = nil
        save(role.defaultShortcut)
    }

    private var superKeyAlternative: String? {
        guard showsSuperKeyAlternative, let assignedShortcut else { return nil }
        return assignedShortcut.superKeyAlternative(
            sourceLabel: FeatureStrings.superKey(l10n.language).sourceLabel(superKey.source),
            superKeyModifiers: superKeyModifiers)
    }

    private func save(_ shortcut: GlobalShortcut) {
        if let conflict = GlobalShortcutRole.conflict(for: shortcut,
                                                      excluding: role,
                                                      includeInactive: includeInactiveConflicts) {
            errorText = String(format: l10n.s.shortcutConflictFormat, conflict.title(l10n.s))
            return
        }
        if let conflict = additionalConflict(shortcut) {
            errorText = String(format: l10n.s.shortcutConflictFormat, conflict)
            return
        }
        // Nothing claims this row's key, so accepting an offer would write an
        // opt-in no feature ever resolves: refuse the combination the way the
        // row did before the take-over existed. The live table alone is the
        // right question here, and its blindness to a key already switched off
        // is what still lets the switcher's rows record the ids its own
        // take-over toggle is holding.
        if !role.supportsTakeOver, shortcut.conflictsWithSystemShortcut(for: role) {
            errorText = String(format: l10n.s.shortcutConflictFormat, "macOS")
            return
        }
        // The offer is the last word on a combination: every other check has
        // already passed, so accepting it writes exactly what a save writes.
        switch SystemShortcutTakeoverSupport.recorderDecision(
            shortcut: shortcut,
            conflictsWithMacOS: role.supportsTakeOver
                && SystemShortcutTakeover.conflictsWithMacOS(shortcut, for: role),
            takenOver: SystemShortcutTakeover.isTakenOver(role.storageKey, for: shortcut),
            current: GlobalShortcut(storageValue: rawValue)) {
        case .offer:
            pendingTakeOver = shortcut
            errorText = nil
            return
        case .save(let clearTakeOver):
            rawValue = shortcut.storageValue
            errorText = nil
            if clearTakeOver { SystemShortcutTakeover.setTakeOver(role.storageKey, false) }
        }
        onChange()
    }
}

struct ShortcutRowLabel: View {
    let title: String
    let symbolName: String?
    let contextLabel: String?
    let statusText: String?
    let statusIsActive: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            if let symbolName {
                Image(systemName: symbolName)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 18)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if contextLabel != nil || statusText != nil {
                    HStack(spacing: 5) {
                        if let contextLabel {
                            Text(contextLabel)
                        }
                        if contextLabel != nil, statusText != nil {
                            Text("•")
                        }
                        if let statusText {
                            Circle()
                                .fill(statusIsActive ? Color.green : Color.secondary)
                                .frame(width: 5, height: 5)
                            Text(statusText)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }
}
