// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Dedicated Layout shortcuts page: master switch and cycle toggle on top,
/// grouped raised surfaces with drawn layout glyphs, hover-only clear/reset,
/// and uncommon grid layouts folded under More.
struct LayoutShortcutsPageView: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @AppStorage(DefaultsKey.windowLayoutShortcutsEnabled) private var shortcutsEnabled = false
    @AppStorage(DefaultsKey.windowLayoutSideRepeatCyclesThirds) private var sideRepeat = false
    @State private var showMore = false

    private var wl: WindowLayoutFeatureStrings { FeatureStrings.windowLayout(l10n.language) }
    private var t: SettingsCatalogStrings { FeatureStrings.settingsCatalog(l10n.language) }
    private var isActive: Bool { AppFeature.windowLayout.isAvailable && shortcutsEnabled }

    private var masterBinding: Binding<Bool> {
        Binding(
            get: { isActive },
            set: { on in
                if on, !AppFeature.windowLayout.isAvailable {
                    FeatureRuntime.shared.setAvailable([.windowLayout], true, enablingFirstInstalls: false)
                }
                shortcutsEnabled = on
                WindowLayoutService.shared.syncWithPreferences()
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerCard
            groupCard(title: "\(wl.halves) & \(wl.corners.lowercased())",
                      actions: [.leftHalf, .rightHalf, .topHalf, .bottomHalf,
                                .topLeft, .topRight, .bottomLeft, .bottomRight])
            groupCard(title: "\(wl.maximize) & \(wl.center.lowercased())",
                      actions: [.maximize, .center, .restore, .marginMaximize])
            groupCard(title: FeatureStrings.brightness(l10n.language).pageTitle,
                      actions: [.nextDisplay, .previousDisplay])
            groupCard(title: wl.thirds,
                      actions: [.leftThird, .centerThird, .rightThird,
                                .leftTwoThirds, .rightTwoThirds, .centerTwoThirds])
            moreSection
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Edge to edge, so the whole row is the switch.
    private static let wholeRow = SettingsToggleStyle(
        insets: EdgeInsets(top: 0, leading: DS.Settings.rowInset, bottom: 0, trailing: DS.Settings.rowInset),
        minHeight: DS.Settings.rowHeight)

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: masterBinding) {
                SettingLabel(title: wl.shortcuts, note: nil, warning: nil,
                             icon: "rectangle.split.2x2", iconTint: DS.Settings.tint(for: .windows))
            }
            .toggleStyle(Self.wholeRow)

            if isActive, !permissions.accessibility {
                Rectangle().fill(DS.Settings.rule).frame(height: 1)
                    .padding(.horizontal, DS.Settings.rowInset)
                HStack(spacing: DS.Space.medium) {
                    Text(String(format: t.waitingFormat,
                                AppPermission.accessibility.name(FeatureStrings.hub(l10n.language))))
                        .font(DS.Settings.readout)
                        .foregroundStyle(DS.Settings.warn)
                    Spacer(minLength: 0)
                    Button(t.allow) { Permissions.shared.requestAccessibility() }
                        .buttonStyle(SettingsPillStyle())
                }
                .padding(.horizontal, DS.Settings.rowInset)
                .frame(minHeight: DS.Settings.rowHeight)
            }

            Rectangle().fill(DS.Settings.rule).frame(height: 1)
                .padding(.horizontal, DS.Settings.rowInset)

            Toggle(isOn: $sideRepeat) {
                Text(wl.sideRepeatCycle)
                    .font(DS.Settings.control)
                    .foregroundStyle(DS.Settings.ink)
            }
            .toggleStyle(Self.wholeRow)
            .disabled(!isActive)
            .opacity(isActive ? 1 : 0.46)
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous))
        .modifier(GroupSurface())
    }

    private func groupCard(title: String, actions: [WindowLayoutAction]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(DS.Settings.captionEmphasis)
                .foregroundStyle(DS.Settings.ink2)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                    LayoutActionShortcutRow(action: action, title: action.title(wl), enabled: isActive && permissions.accessibility)
                    if index < actions.count - 1 {
                        Rectangle()
                            .fill(DS.Settings.rule)
                            .frame(height: 1)
                            .padding(.leading, DS.Settings.rowInset + 34)
                            .padding(.trailing, DS.Settings.rowInset)
                    }
                }
            }
            .modifier(GroupSurface())
            .opacity(isActive ? 1 : 0.5)
        }
    }

    private var moreSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { showMore.toggle() } label: {
                HStack(spacing: 10) {
                    Text(t.more)
                        .font(DS.Settings.controlEmphasis)
                        .foregroundStyle(DS.Settings.ink)
                    Text([wl.quarterColumns, wl.quarterRows, wl.sixths, wl.other].joined(separator: ", "))
                        .font(DS.Settings.caption)
                        .foregroundStyle(DS.Settings.ink2)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: showMore ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DS.Settings.ink2)
                }
                .padding(.horizontal, DS.Settings.rowInset)
                .frame(height: DS.Settings.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(GroupSurface())

            if showMore {
                groupCard(title: wl.thirds, actions: [.topThird, .middleThird, .bottomThird, .topTwoThirds, .bottomTwoThirds])
                groupCard(title: wl.quarterColumns, actions: [.leftQuarter, .leftMiddleQuarter, .rightMiddleQuarter, .rightQuarter])
                groupCard(title: wl.quarterRows, actions: [.topQuarter, .upperMiddleQuarter, .lowerMiddleQuarter, .bottomQuarter])
                groupCard(title: wl.sixths, actions: [.topLeftSixth, .topCenterSixth, .topRightSixth,
                                                      .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth])
                groupCard(title: wl.other, actions: [.centerHalf, .fullScreen])
            }
        }
    }
}

/// One window-layout shortcut row: drawn layout glyph on the left, key caps on
/// the right, clear and reset revealed only on hover or recording.
private struct LayoutActionShortcutRow: View {
    @ObservedObject private var l10n = L10n.shared
    let action: WindowLayoutAction
    let title: String
    let enabled: Bool

    @AppStorage private var rawValue: String
    @State private var isHovered = false
    @State private var errorText: String?
    @State private var isRecording = false
    @State private var pendingTakeOver: GlobalShortcut?

    init(action: WindowLayoutAction, title: String, enabled: Bool) {
        self.action = action
        self.title = title
        self.enabled = enabled
        _rawValue = AppStorage(
            wrappedValue: action.defaultShortcut?.storageValue
                ?? WindowLayoutAction.clearedShortcutStorageValue,
            action.shortcutKey
        )
    }

    private var shortcut: GlobalShortcut? {
        WindowLayoutAction.resolvedShortcut(storedValue: rawValue, defaultShortcut: action.defaultShortcut)
    }

    private var addLabel: String {
        FeatureStrings.windowPreviewExclusions(l10n.language).addButton
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            HStack(spacing: DS.Settings.gap) {
                LayoutActionGlyph(action: action, active: enabled)
                Text(title)
                    .font(DS.Settings.control)
                    .foregroundStyle(DS.Settings.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isHovered || isRecording {
                    if shortcut != nil, enabled {
                        actionButton("xmark", l10n.s.shortcutClear, action: clear)
                    }
                    if shortcut != action.defaultShortcut, enabled {
                        actionButton("arrow.counterclockwise", l10n.s.shortcutReset) {
                            rawValue = action.defaultShortcut?.storageValue
                                ?? WindowLayoutAction.clearedShortcutStorageValue
                            errorText = nil
                            pendingTakeOver = nil
                            SystemShortcutTakeover.setTakeOver(action.shortcutKey, false)
                            WindowLayoutService.shared.syncWithPreferences()
                        }
                    }
                }
                ShortcutRecorderButton(
                    shortcut: pendingTakeOver ?? shortcut ?? action.defaultShortcut ?? .windowLayoutLeftDefault,
                    isEnabled: enabled,
                    waitingTitle: l10n.s.shortcutPressKeys,
                    emptyTitle: pendingTakeOver == nil && shortcut == nil ? addLabel : nil,
                    clearAction: clear,
                    notCapturedAction: { errorText = l10n.s.shortcutNotCaptured },
                    recordingChanged: { recording in
                        isRecording = recording
                        if recording { errorText = nil; pendingTakeOver = nil }
                    },
                    drawsKeyCaps: true,
                    invalidAction: { errorText = l10n.s.shortcutInvalid },
                    captureAction: save
                )
                .fixedSize()
                .disabled(!enabled)
            }
            .padding(.horizontal, DS.Settings.rowInset)
            .frame(minHeight: 42)
            .background(isHovered ? DS.Settings.hover : Color.clear)
            .onHover { inside in withAnimation(DS.Motion.hover) { isHovered = inside } }

            if let errorText {
                Text(errorText)
                    .font(DS.Settings.caption)
                    .foregroundStyle(DS.Settings.warn)
                    .padding(.horizontal, DS.Settings.rowInset)
                    .padding(.bottom, 6)
            } else if isRecording {
                Text(ShortcutRecordingCaption.text(l10n.s, canClear: true))
                    .font(DS.Settings.caption)
                    .foregroundStyle(DS.Settings.ink2)
                    .padding(.horizontal, DS.Settings.rowInset)
                    .padding(.bottom, 6)
            }
            if let pendingTakeOver {
                SystemShortcutTakeOverOffer(
                    shortcut: pendingTakeOver,
                    onAccept: {
                        rawValue = pendingTakeOver.storageValue
                        SystemShortcutTakeover.setTakeOver(action.shortcutKey, true)
                        self.pendingTakeOver = nil
                        WindowLayoutService.shared.syncWithPreferences()
                    },
                    onDismiss: {
                        self.pendingTakeOver = nil
                        errorText = String(format: l10n.s.shortcutConflictFormat, "macOS")
                    }
                )
                .padding(.horizontal, DS.Settings.rowInset)
                .padding(.bottom, 6)
            }
        }
        .onChange(of: l10n.language) { _, _ in errorText = nil }
    }

    private func actionButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Settings.ink2)
                .frame(width: 22, height: DS.Settings.capHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private func clear() {
        rawValue = WindowLayoutAction.clearedShortcutStorageValue
        errorText = nil
        pendingTakeOver = nil
        SystemShortcutTakeover.setTakeOver(action.shortcutKey, false)
        WindowLayoutService.shared.syncWithPreferences()
    }

    private func save(_ shortcut: GlobalShortcut) {
        if let conflict = GlobalShortcutRole.conflict(for: shortcut, excluding: nil) {
            errorText = String(format: l10n.s.shortcutConflictFormat, conflict.title(l10n.s))
            return
        }
        if let conflict = WindowLayoutService.shared.shortcutConflictTitle(shortcut, excluding: action) {
            errorText = String(format: l10n.s.shortcutConflictFormat, conflict)
            return
        }
        switch SystemShortcutTakeoverSupport.recorderDecision(
            shortcut: shortcut,
            conflictsWithMacOS: SystemShortcutTakeover.conflictsWithMacOS(shortcut),
            takenOver: SystemShortcutTakeover.isTakenOver(action.shortcutKey),
            current: GlobalShortcut(storageValue: rawValue)) {
        case .offer:
            pendingTakeOver = shortcut
            errorText = nil
            return
        case .save(let clearTakeOver):
            rawValue = shortcut.storageValue
            errorText = nil
            if clearTakeOver { SystemShortcutTakeover.setTakeOver(action.shortcutKey, false) }
        }
        WindowLayoutService.shared.syncWithPreferences()
    }
}

/// Crisp 22x15 drawn screen outline showing the target region of each layout action.
private struct LayoutActionGlyph: View {
    let action: WindowLayoutAction
    let active: Bool

    var body: some View {
        let tint = active ? DS.Settings.tint(for: .windows) : DS.Settings.ink2
        Group {
            switch action {
            case .nextDisplay:
                Image(systemName: "arrow.right.to.line.compact")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
            case .previousDisplay:
                Image(systemName: "arrow.left.to.line.compact")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
            case .restore:
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(tint)
            default:
                let unit = unitRect
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(DS.Settings.ink2.opacity(0.55), lineWidth: 1)
                    GeometryReader { geo in
                        let pad: CGFloat = 2
                        let w = max(1, geo.size.width - pad * 2)
                        let h = max(1, geo.size.height - pad * 2)
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(tint)
                            .frame(width: w * unit.width, height: h * unit.height)
                            .offset(x: pad + w * unit.minX, y: pad + h * unit.minY)
                    }
                }
            }
        }
        .frame(width: 22, height: 15)
        .accessibilityHidden(true)
    }

    private var unitRect: CGRect {
        switch action {
        case .leftHalf: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .rightHalf: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .topHalf: return CGRect(x: 0, y: 0, width: 1, height: 0.5)
        case .bottomHalf: return CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .centerHalf: return CGRect(x: 0.25, y: 0, width: 0.5, height: 1)
        case .topLeft: return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRight: return CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeft: return CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .maximize, .fullScreen: return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .marginMaximize: return CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8)
        case .center: return CGRect(x: 0.22, y: 0.18, width: 0.56, height: 0.64)
        case .leftThird: return CGRect(x: 0, y: 0, width: 1.0 / 3, height: 1)
        case .centerThird: return CGRect(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 1)
        case .rightThird: return CGRect(x: 2.0 / 3, y: 0, width: 1.0 / 3, height: 1)
        case .leftTwoThirds: return CGRect(x: 0, y: 0, width: 2.0 / 3, height: 1)
        case .rightTwoThirds: return CGRect(x: 1.0 / 3, y: 0, width: 2.0 / 3, height: 1)
        case .centerTwoThirds: return CGRect(x: 1.0 / 6, y: 0, width: 2.0 / 3, height: 1)
        case .topThird: return CGRect(x: 0, y: 0, width: 1, height: 1.0 / 3)
        case .middleThird: return CGRect(x: 0, y: 1.0 / 3, width: 1, height: 1.0 / 3)
        case .bottomThird: return CGRect(x: 0, y: 2.0 / 3, width: 1, height: 1.0 / 3)
        case .topTwoThirds: return CGRect(x: 0, y: 0, width: 1, height: 2.0 / 3)
        case .bottomTwoThirds: return CGRect(x: 0, y: 1.0 / 3, width: 1, height: 2.0 / 3)
        case .leftQuarter: return CGRect(x: 0, y: 0, width: 0.25, height: 1)
        case .leftMiddleQuarter: return CGRect(x: 0.25, y: 0, width: 0.25, height: 1)
        case .rightMiddleQuarter: return CGRect(x: 0.5, y: 0, width: 0.25, height: 1)
        case .rightQuarter: return CGRect(x: 0.75, y: 0, width: 0.25, height: 1)
        case .topQuarter: return CGRect(x: 0, y: 0, width: 1, height: 0.25)
        case .upperMiddleQuarter: return CGRect(x: 0, y: 0.25, width: 1, height: 0.25)
        case .lowerMiddleQuarter: return CGRect(x: 0, y: 0.5, width: 1, height: 0.25)
        case .bottomQuarter: return CGRect(x: 0, y: 0.75, width: 1, height: 0.25)
        case .topLeftSixth: return CGRect(x: 0, y: 0, width: 1.0 / 3, height: 0.5)
        case .topCenterSixth: return CGRect(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 0.5)
        case .topRightSixth: return CGRect(x: 2.0 / 3, y: 0, width: 1.0 / 3, height: 0.5)
        case .bottomLeftSixth: return CGRect(x: 0, y: 0.5, width: 1.0 / 3, height: 0.5)
        case .bottomCenterSixth: return CGRect(x: 1.0 / 3, y: 0.5, width: 1.0 / 3, height: 0.5)
        case .bottomRightSixth: return CGRect(x: 2.0 / 3, y: 0.5, width: 1.0 / 3, height: 0.5)
        case .nextDisplay, .previousDisplay, .restore: return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
    }
}
