// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// A setting's name with its line under it. Wraps, never cuts.
struct SettingLabel: View {
    let title: String
    let note: String?
    let warning: String?
    var match = ""
    var font = DS.Settings.control

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            SearchedText(text: title, match: match).font(font).foregroundStyle(DS.Settings.ink)
            if let note, !note.isEmpty {
                Text(note).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2)
            }
            if let warning {
                Text(warning).font(DS.Settings.caption).foregroundStyle(DS.Settings.warn)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Text with the searched part in a heavier weight.
struct SearchedText: View {
    let text: String
    let match: String

    var body: some View {
        if !match.isEmpty,
           let range = text.range(of: match, options: [.caseInsensitive, .diacriticInsensitive]) {
            Text(text[..<range.lowerBound]) + Text(text[range]).fontWeight(.semibold) + Text(text[range.upperBound...])
        } else {
            Text(text)
        }
    }
}

/// Everything a setting's row draws, read once per tick. A row whose state is
/// the same as before is not drawn again.
struct SettingState: Equatable {
    enum Value: Equatable {
        case on(Bool)
        case chosen(String?, [String])
        case number(Double)
        case text(String)
        case apps([String], [String?])
        case access(AppPermission.Access)
        case none
    }

    let title: String
    let note: String?
    let warning: String?
    let isEnabled: Bool
    let value: Value

    init(_ setting: Setting, of tool: Tool, parentEnabled: Bool = true) {
        title = setting.title
        note = setting.note()
        warning = setting.warning()
        isEnabled = parentEnabled && tool.allows(setting)
        switch setting.control {
        case .toggle(let get, _): value = .on(get())
        case .feature(let feature): value = .on(feature.isOn)
        case .choice(let options, let get, _), .tiles(let options, let get, _):
            value = .chosen(get(), options().map(\.title))
        case .slider(let spec): value = .number(spec.get())
        case .text(_, let get, _): value = .text(get())
        case .value(let get): value = .text(get())
        case .button(_, let get, _): value = .text(get() ?? "")
        case .permission(let permission): value = .access(permission.access)
        case .apps(let spec):
            let apps = spec.get()
            value = .apps(apps, spec.options.isEmpty ? [] : apps.map(spec.option))
        case .shortcut, .page, .editorView, .customView: value = .none
        }
    }
}

/// One setting. The same row stands in a sheet, on a page and among results.
struct SettingRow: View, Equatable {
    enum Style: Equatable {
        case sheet
        /// Among results: larger, with the name of its tool.
        case found(match: String)
    }

    let tool: Tool
    let setting: Setting
    let state: SettingState
    var style = Style.sheet
    var isSelected = false
    var isHighlighted = false
    let model: SettingsModel

    static func == (lhs: SettingRow, rhs: SettingRow) -> Bool {
        lhs.setting.id == rhs.setting.id && lhs.state == rhs.state && lhs.style == rhs.style
            && lhs.isSelected == rhs.isSelected && lhs.isHighlighted == rhs.isHighlighted
    }

    private var isFound: Bool { style != .sheet }
    private var match: String { if case .found(let match) = style { return match } else { return "" } }
    private var t: SettingsCatalogStrings { model.catalog.context.t }

    var body: some View {
        content
            .disabled(!state.isEnabled)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .modifier(RowPlate(isFilled: isSelected || isHighlighted, isRinged: isSelected || isHighlighted,
                               inset: isFound ? DS.Settings.rowInset : 10))
            .id(setting.id)
    }

    private var minHeight: CGFloat? {
        if isFound { return DS.Settings.foundHeight }
        // A notice that is empty most of the time must take no room.
        if case .customView = setting.control { return nil }
        return DS.Settings.controlHeight
    }

    /// Text starts at the same place whether or not a switch leads it.
    @ViewBuilder
    private var content: some View {
        switch setting.control {
        case .toggle(_, let set):
            toggle { on in model.change(setting, of: tool) { set(on) } }
        case .feature(let feature):
            toggle { on in model.change(setting, of: tool) { feature.turn(on: on) } }
        case .choice(let options, let get, let set):
            guttered { choice(options(), get(), set) }
        case .tiles(let options, let get, let set):
            if isFound {
                guttered { choice(options(), get(), set) }
            } else {
                SettingsTiles(title: setting.title, options: options(), chosen: get(), pick: { picked in
                    model.change(setting, of: tool) { set(picked) }
                })
                .padding(.leading, DS.Settings.gutter)
                .padding(.bottom, 8)
            }
        case .slider(let spec):
            guttered {
                sided {
                    SettingsSlider(title: setting.title, spec: spec, value: spec.get()) { value in
                        model.change(setting, of: tool) { spec.set(value) }
                    }
                }
            }
        case .shortcut(let role):
            guttered {
                VStack(alignment: .leading, spacing: 0) {
                    // The brightness keys are held for as long as they are saved,
                    // so they may not meet a shortcut that is only resting.
                    ShortcutPreferenceRow(role: role, isEnabled: state.isEnabled, label: setting.title,
                                          includeInactiveConflicts: [.displayBrightnessDecrease, .displayBrightnessIncrease,
                                                                     .keyboardBrightnessDecrease, .keyboardBrightnessIncrease]
                                              .contains(role),
                                          drawsKeyCaps: true,
                                          additionalConflict: { shortcut in
                                              guard AppFeature.windowLayout.isAvailable else { return nil }
                                              return WindowLayoutService.shared.shortcutConflictTitle(shortcut)
                                          }) {
                        model.change(setting, of: tool) {}
                    }
                    if let line = isFound ? inTool : state.note {
                        Text(line).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2).padding(.bottom, 6)
                    }
                    if let warning = state.warning {
                        Text(warning).font(DS.Settings.caption).foregroundStyle(DS.Settings.warn).padding(.bottom, 6)
                    }
                }
            }
        case .text(let prompt, let get, let set):
            guttered {
                sided {
                    SettingsTextLine(title: setting.title, prompt: prompt, value: get()) { text in
                        model.change(setting, of: tool) { set(text) }
                    }
                }
            }
        case .value(let get):
            guttered { sided { readout(get()) } }
        case .button(let title, let get, let action):
            guttered {
                sided {
                    HStack(spacing: DS.Space.medium) {
                        if let value = get() { readout(value) }
                        Button(title) { model.change(setting, of: tool, action) }.buttonStyle(SettingsQuietStyle())
                    }
                }
            }
        case .permission(let permission):
            guttered { sided { access(permission) } }
        case .apps(let spec):
            if isFound {
                guttered { leading }
            } else {
                guttered {
                    SettingsAppList(title: setting.title, note: state.note, spec: spec, apps: spec.get()) { write in
                        model.change(setting, of: tool, write)
                    }
                }
            }
        case .page, .editorView:
            guttered { leading }
        case .customView(let view):
            if isFound {
                guttered { leading }
            } else {
                view()
                    .toggleStyle(SettingsToggleStyle())
                    .font(DS.Settings.control)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, DS.Settings.gutter)
            }
        }
    }

    private func toggle(_ set: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { state.value == .on(true) }, set: set)) { label }
            .toggleStyle(SettingsToggleStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inTool: String { String(format: t.inToolFormat, tool.title) }

    private var label: some View {
        SettingLabel(title: setting.title, note: isFound ? inTool : state.note, warning: state.warning,
                     match: match, font: isFound ? DS.Settings.found : DS.Settings.control)
            .opacity(state.isEnabled ? 1 : 0.52)
    }

    private func guttered<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content().padding(.leading, DS.Settings.gutter)
    }

    /// Name, then control. A long translation wraps beside the control.
    private func sided<Content: View>(@ViewBuilder _ control: () -> Content) -> some View {
        HStack(spacing: DS.Space.medium) {
            label
            Spacer(minLength: 0)
            control().layoutPriority(1)
        }
    }

    /// Chips move under the title when they do not fit beside it; a compact
    /// menu always stays on the right while a multi-line note wraps on the left.
    @ViewBuilder
    private func choice(_ options: [Choice], _ chosen: String?, _ set: @escaping (String) -> Void) -> some View {
        let control = SettingsChoice(title: setting.title, options: options, chosen: chosen, custom: t.custom) { picked in
            model.change(setting, of: tool) { set(picked) }
        }
        if SettingsChoice.fitsAsChips(options) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Space.medium) {
                    label.frame(minWidth: 180, alignment: .leading)
                    Spacer(minLength: 0)
                    control.fixedSize()
                }
                VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                    label
                    control
                }
                .padding(.vertical, DS.Space.xSmall)
            }
        } else {
            HStack(alignment: .top, spacing: DS.Space.medium) {
                label
                Spacer(minLength: 0)
                control.layoutPriority(1)
            }
            .padding(.vertical, state.note == nil ? 0 : DS.Space.xSmall)
        }
    }

    /// Opens something: a page, or the tool this result belongs to.
    private var leading: some View {
        Button {
            if isFound {
                model.show(tool, setting: model.catalog.settings.first { $0.setting.id == setting.id })
            } else {
                model.push(.page(tool: tool.id, setting: setting.id))
            }
        } label: {
            HStack(spacing: DS.Space.medium) {
                SettingLabel(title: setting.title, note: isFound ? inTool : state.note, warning: state.warning,
                             match: match, font: isFound ? DS.Settings.found : DS.Settings.control)
                Spacer(minLength: 0)
                Image(systemName: isFound ? "chevron.down" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: DS.Settings.controlHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(state.isEnabled ? 1 : 0.52)
    }

    private func readout(_ text: String) -> some View {
        Text(text).font(DS.Settings.readout.monospacedDigit()).foregroundStyle(DS.Settings.ink2)
            .multilineTextAlignment(.trailing)
    }

    @ViewBuilder
    private func access(_ permission: AppPermission) -> some View {
        let hub = model.catalog.context.hub
        switch permission.access {
        case .granted: readout(hub.statusGranted)
        case .missing: Button(t.allow, action: permission.ask).buttonStyle(SettingsPillStyle())
        case .unknown: Button(hub.openSystemSettings, action: permission.openSystemSettings)
            .buttonStyle(SettingsQuietStyle())
        }
    }
}

/// The soft plate behind a row under the pointer or the arrow keys. It reaches
/// past the text without moving it.
struct RowPlate: ViewModifier {
    let isFilled: Bool
    let isRinged: Bool
    let inset: CGFloat

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                if isFilled {
                    RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous).fill(DS.Settings.hover)
                }
                if isRinged {
                    RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous)
                        .strokeBorder(DS.Settings.ink, lineWidth: 2)
                }
            }
            .padding(.horizontal, -inset)
        }
    }
}

/// Settings one under the other, with a heading where the section changes.
struct SettingList: View {
    let tool: Tool
    let settings: [Setting]
    var parentEnabled = true
    let model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(settings.enumerated()), id: \.element.id) { index, setting in
                if let section = setting.section, index == 0 || settings[index - 1].section != section {
                    Text(section)
                        .font(DS.Settings.captionEmphasis)
                        .foregroundStyle(DS.Settings.ink2)
                        .padding(.leading, DS.Settings.gutter)
                        .padding(.top, index == 0 ? 10 : 20)
                        .padding(.bottom, 4)
                        .accessibilityAddTraits(.isHeader)
                }
                SettingRow(tool: tool, setting: setting,
                           state: SettingState(setting, of: tool, parentEnabled: parentEnabled),
                           isSelected: model.selection?.id == setting.id,
                           isHighlighted: model.highlight == setting.id, model: model)
                    .equatable()
            }
        }
    }
}
