// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// A setting's name with its optional one-line note under it. Wraps, never cuts.
struct SettingLabel: View {
    let title: String
    let note: String?
    let warning: String?
    var icon: String? = nil
    var iconTint: Color = DS.Settings.ink2
    var match = ""
    var font = DS.Settings.control

    var body: some View {
        HStack(spacing: DS.Settings.gap) {
            if let icon {
                SettingsGlyph(name: icon, tint: iconTint)
            }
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
}

/// The row every setting uses, for views that draw their own control.
struct SettingLine<Content: View>: View {
    let title: String
    var note: String? = nil
    @ViewBuilder let control: Content

    var body: some View {
        HStack(spacing: DS.Space.medium) {
            SettingLabel(title: title, note: note, warning: nil)
            Spacer(minLength: 0)
            control.layoutPriority(1)
        }
        .padding(.vertical, note == nil ? 2 : 6)
        .frame(maxWidth: .infinity, minHeight: DS.Settings.controlHeight, alignment: .leading)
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
        case togglePage(Bool, Bool)
        case chosen(String?, [String])
        case number(Double)
        case text(String)
        case apps([String], [String?])
        case access(AppPermission.Access)
        case none
    }

    let title: String
    let help: String?
    let note: String?
    let warning: String?
    let isEnabled: Bool
    let value: Value
    let beside: Value

    init(_ setting: Setting, of tool: Tool, parentEnabled: Bool = true) {
        title = setting.title
        help = setting.help
        note = setting.note()
        warning = setting.warning()
        isEnabled = parentEnabled && tool.allows(setting)
        value = Self.value(of: setting.control)
        beside = setting.beside.map(Self.value) ?? Value.none
    }

    private static func value(of control: Control) -> Value {
        switch control {
        case .toggle(let get, _): return .on(get())
        case .feature(let feature): return .on(feature.isOn)
        case .togglePage(let get, _, let canOpen, _): return .togglePage(get(), canOpen())
        case .choice(let options, let get, _), .tiles(let options, let get, _):
            return .chosen(get(), options().map(\.title))
        case .slider(let spec): return .number(spec.get())
        case .text(_, let get, _): return .text(get())
        case .value(let get): return .text(get())
        case .button(_, let get, _): return .text(get() ?? "")
        case .permission(let permission): return .access(permission.access)
        case .apps(let spec):
            let apps = spec.get()
            return .apps(apps, spec.options.isEmpty ? [] : apps.map(spec.option))
        case .shortcut, .page, .editorView, .customView: return .none
        }
    }
}

/// One setting. The same row stands in a sheet, on a page and among results.
/// Labels and optional monochrome icons lead on the left; every control aligns
/// on the right.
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
    /// The room its card keeps beside it, which a switch takes clicks in too.
    var reach = EdgeInsets()
    let model: SettingsModel

    @State private var isHovered = false

    static func == (lhs: SettingRow, rhs: SettingRow) -> Bool {
        lhs.setting.id == rhs.setting.id && lhs.state == rhs.state && lhs.style == rhs.style
            && lhs.isSelected == rhs.isSelected && lhs.isHighlighted == rhs.isHighlighted
    }

    private var isFound: Bool { style != .sheet }
    private var match: String { if case .found(let match) = style { return match } else { return "" } }
    private var t: SettingsCatalogStrings { model.catalog.context.t }
    private var isInteractiveNavigation: Bool {
        switch setting.control {
        case .page, .editorView, .togglePage: return true
        default: return isFound
        }
    }

    var body: some View {
        Group {
            if let help = state.help {
                content.help(help).accessibilityHint(Text(help))
            } else {
                content
            }
        }
            .disabled(!state.isEnabled)
            .opacity(state.isEnabled ? 1 : 0.46)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .modifier(RowPlate(isFilled: isSelected || isHighlighted || (isHovered && isInteractiveNavigation),
                               isRinged: isSelected || isHighlighted,
                               inset: isFound ? DS.Settings.rowInset : 8))
            .onHover { inside in
                guard isInteractiveNavigation else { return }
                withAnimation(DS.Motion.hover) { isHovered = inside }
            }
            .opensInTab(state.isEnabled ? model.page(of: .setting(tool: tool.id, id: setting.id)) : nil, model,
                        sometimes: isInteractiveNavigation)
            .id(setting.id)
    }

    private var minHeight: CGFloat? {
        if isFound { return DS.Settings.foundHeight }
        // A notice that is empty most of the time must take no room.
        if case .customView = setting.control { return nil }
        return DS.Settings.controlHeight
    }

    @ViewBuilder
    private var content: some View {
        switch setting.control {
        case .toggle(_, let set):
            toggle { on in model.change(setting, of: tool) { set(on) } }
        case .feature(let feature):
            toggle { on in model.change(setting, of: tool) { feature.turn(on: on) } }
        case .togglePage(_, let set, _, _):
            togglePageRow { on in model.change(setting, of: tool) { set(on) } }
        case .choice(let options, let get, let set):
            choice(options(), get(), set)
        case .tiles(let options, let get, let set):
            if isFound {
                choice(options(), get(), set)
            } else {
                SettingsTiles(title: setting.title, options: options(), chosen: get(), pick: { picked in
                    model.change(setting, of: tool) { set(picked) }
                })
                .padding(.vertical, 10)
            }
        case .slider(let spec):
            sided {
                SettingsSlider(title: setting.title, spec: spec, value: spec.get()) { value in
                    model.change(setting, of: tool) { spec.set(value) }
                }
            }
        case .shortcut(let role):
            recorder(role)
        case .text(let prompt, let get, let set):
            sided {
                SettingsTextLine(title: setting.title, prompt: prompt, value: get()) { text in
                    model.change(setting, of: tool) { set(text) }
                }
            }
        case .value(let get):
            sided { readout(get()) }
        case .button(let title, let get, let action):
            sided {
                HStack(spacing: DS.Space.medium) {
                    if let value = get() { readout(value) }
                    Button(title) { model.change(setting, of: tool, action) }.buttonStyle(SettingsQuietStyle())
                }
            }
        case .permission(let permission):
            sided { access(permission) }
        case .apps(let spec):
            if isFound {
                leading
            } else {
                SettingsAppList(title: setting.title, note: state.note, spec: spec, apps: spec.get()) { write in
                    model.change(setting, of: tool, write)
                }
            }
        case .page, .editorView:
            leading
        case .customView(let view):
            if isFound {
                leading
            } else {
                view()
                    .toggleStyle(SettingsToggleStyle())
                    .font(DS.Settings.control)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Results stand in a card with an inset of its own.
    private var room: EdgeInsets {
        isFound ? EdgeInsets(top: 0, leading: DS.Settings.bigInset, bottom: 0, trailing: DS.Settings.bigInset) : reach
    }

    @ViewBuilder
    private func toggle(_ set: @escaping (Bool) -> Void) -> some View {
        let isOn = Binding(get: { state.value == .on(true) }, set: set)
        let vertical: CGFloat = state.note != nil || state.warning != nil || isFound ? 6 : 2
        if case .shortcut(let role)? = setting.beside {
            recorder(role, isOn: isOn)
        } else if case .choice(let options, let get, let pick)? = setting.beside {
            // One layout for on and off: the switch stays the same view, so its
            // knob can slide.
            HStack(spacing: DS.Space.medium) {
                HStack(spacing: 0) {
                    label
                    Spacer(minLength: 0)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                if isOn.wrappedValue {
                    SettingsChoice(title: setting.title, options: options(), chosen: get(), custom: t.custom,
                                   isMenu: true) { picked in
                        model.change(setting, of: tool) { pick(picked) }
                    }
                    .layoutPriority(1)
                }
                RowSwitch.room.layoutPriority(1)
            }
            .padding(.vertical, vertical)
            .frame(minHeight: minHeight)
            .padding(room)
            .background { RowSwitch(title: setting.title, isOn: isOn, trailing: room.trailing) }
            .reaching(room)
        } else {
            Toggle(isOn: isOn) { label }
                .toggleStyle(SettingsToggleStyle(insets: EdgeInsets(top: vertical, leading: room.leading,
                                                                    bottom: vertical, trailing: room.trailing),
                                                 minHeight: minHeight))
                .reaching(room)
        }
    }

    /// A shortcut, with the switch that puts it to work when it has one.
    private func recorder(_ role: GlobalShortcutRole, isOn: Binding<Bool>? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // The brightness keys are held for as long as they are saved,
            // so they may not meet a shortcut that is only resting.
            ShortcutPreferenceRow(role: role, isEnabled: state.isEnabled, label: setting.title,
                                  includeInactiveConflicts: [.displayBrightnessDecrease, .displayBrightnessIncrease,
                                                             .keyboardBrightnessDecrease, .keyboardBrightnessIncrease]
                                      .contains(role),
                                  drawsKeyCaps: true, isOn: isOn, reach: room,
                                  additionalConflict: { shortcut in
                                      guard AppFeature.windowLayout.isAvailable else { return nil }
                                      return WindowLayoutService.shared.shortcutConflictTitle(shortcut)
                                  }) {
                model.change(setting, of: tool) {}
            }
            if let line = isFound ? inTool : state.note {
                under(Text(line).foregroundStyle(DS.Settings.ink2), isOn)
            }
            if let warning = state.warning {
                under(Text(warning).foregroundStyle(DS.Settings.warn), isOn)
            }
        }
    }

    /// A line under a shortcut. It belongs to the row, so it flips its switch.
    @ViewBuilder
    private func under(_ text: Text, _ isOn: Binding<Bool>?) -> some View {
        let line = text.font(DS.Settings.caption).padding(.bottom, 6)
        if let isOn {
            Button { isOn.wrappedValue.toggle() } label: {
                line.multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(room)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SettingsPressStyle.row)
            .accessibilityRemoveTraits(.isButton)
            .reaching(room)
        } else {
            line
        }
    }

    private func togglePageRow(_ set: @escaping (Bool) -> Void) -> some View {
        let isOn: Bool
        let canOpen: Bool
        if case .togglePage(let on, let openable) = state.value {
            isOn = on; canOpen = openable
        } else {
            isOn = false; canOpen = false
        }
        let opens = canOpen || isFound
        let height = minHeight ?? DS.Settings.controlHeight
        let chevron: CGFloat = 16
        // The switch lies behind it all. While the row opens its page, the name
        // and the arrow stand in front with a click of their own.
        return HStack(spacing: DS.Space.medium) {
            Button(action: open) {
                HStack(spacing: DS.Space.medium) {
                    label
                    Spacer(minLength: 0)
                }
                .padding(.vertical, state.note != nil || state.warning != nil ? 6 : 0)
                .padding(.leading, room.leading)
                .frame(minHeight: height)
                .contentShape(Rectangle())
            }
            .buttonStyle(SettingsPressStyle.row)
            .allowsHitTesting(opens)
            .accessibilityHidden(!opens)

            RowSwitch.room

            if opens {
                Button(action: open) {
                    Image(systemName: isFound ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DS.Settings.ink2)
                        .frame(width: chevron, height: height)
                        .padding(.trailing, room.trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
        }
        .padding(.trailing, opens ? 0 : room.trailing)
        .background {
            RowSwitch(title: setting.title, isOn: Binding(get: { isOn }, set: set),
                      trailing: room.trailing + (opens ? chevron + DS.Space.medium : 0))
        }
        .reaching(room)
    }

    /// Opens its page, or the tool this result belongs to.
    private func open() {
        if isFound {
            model.show(tool, setting: model.catalog.settings.first { $0.setting.id == setting.id })
        } else {
            model.push(.page(tool: tool.id, setting: setting.id))
        }
    }

    private var inTool: String { String(format: t.inToolFormat, tool.title) }

    private var label: some View {
        SettingLabel(title: setting.title, note: isFound ? inTool : state.note, warning: state.warning,
                     icon: isFound ? nil : setting.icon,
                     iconTint: DS.Settings.tint(for: tool.group),
                     match: match, font: isFound ? DS.Settings.found : DS.Settings.control)
    }

    /// Name, then control. A long translation wraps beside the control.
    private func sided<Content: View>(@ViewBuilder _ control: () -> Content) -> some View {
        HStack(spacing: DS.Space.medium) {
            label
            Spacer(minLength: 0)
            control().layoutPriority(1)
        }
        .padding(.vertical, state.note != nil || state.warning != nil || isFound ? 6 : 2)
    }

    /// Chips move under the title when they do not fit beside it; a compact
    /// menu always stays on the right while a note wraps on the left.
    @ViewBuilder
    private func choice(_ options: [Choice], _ chosen: String?, _ set: @escaping (String) -> Void) -> some View {
        let control = SettingsChoice(title: setting.title, options: options, chosen: chosen, custom: t.custom) { picked in
            model.change(setting, of: tool) { set(picked) }
        }
        if SettingsChoice.fitsAsChips(options, chosen: chosen) {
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
            .padding(.vertical, state.note != nil || isFound ? 6 : 2)
        } else {
            HStack(alignment: .center, spacing: DS.Space.medium) {
                label
                Spacer(minLength: 0)
                control.layoutPriority(1)
            }
            .padding(.vertical, state.note != nil || isFound ? 6 : 2)
        }
    }

    /// Opens something: a page, or the tool this result belongs to.
    private var leading: some View {
        Button(action: open) {
            HStack(spacing: DS.Space.medium) {
                label
                Spacer(minLength: 0)
                Image(systemName: isFound ? "chevron.down" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: DS.Settings.controlHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsPressStyle.row)
    }

    private func readout(_ text: String) -> some View {
        Text(text).font(DS.Settings.readout.monospacedDigit()).foregroundStyle(DS.Settings.ink2)
            .multilineTextAlignment(.trailing)
    }

    @ViewBuilder
    private func access(_ permission: AppPermission) -> some View {
        let hub = model.catalog.context.hub
        switch permission.access {
        case .granted:
            Text(hub.statusGranted).font(DS.Settings.readout).foregroundStyle(DS.Settings.ok)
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
                        .strokeBorder(DS.Settings.accent, lineWidth: 2)
                }
            }
            .padding(.horizontal, -inset)
        }
    }
}

/// Settings one under the other, with hairlines between rows and raised group
/// surfaces on pushed pages.
struct SettingList: View {
    let tool: Tool
    let settings: [Setting]
    var parentEnabled = true
    var grouped = false
    let model: SettingsModel

    private static let cardInset = EdgeInsets(top: 0, leading: DS.Settings.rowInset, bottom: 0, trailing: DS.Settings.rowInset)

    private struct SectionGroup: Identifiable {
        let id: String
        let title: String?
        let items: [Setting]
    }

    private var groups: [SectionGroup] {
        var result: [SectionGroup] = []
        for setting in settings {
            if let last = result.last, last.title == setting.section {
                result[result.count - 1] = SectionGroup(id: last.id, title: last.title, items: last.items + [setting])
            } else {
                result.append(SectionGroup(id: "\(result.count)-\(setting.section ?? "")", title: setting.section, items: [setting]))
            }
        }
        return result
    }

    var body: some View {
        if grouped {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        if let title = group.title {
                            Text(title)
                                .font(DS.Settings.captionEmphasis)
                                .foregroundStyle(DS.Settings.ink2)
                                .padding(.leading, 4)
                                .accessibilityAddTraits(.isHeader)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(group.items.enumerated()), id: \.element.id) { index, setting in
                                SettingRow(tool: tool, setting: setting,
                                           state: SettingState(setting, of: tool, parentEnabled: parentEnabled),
                                           isSelected: model.selection?.id == setting.id,
                                           isHighlighted: model.highlight == setting.id, reach: Self.cardInset, model: model)
                                    .equatable()
                                    .padding(Self.cardInset)
                                if index < group.items.count - 1 {
                                    Rectangle()
                                        .fill(DS.Settings.rule)
                                        .frame(height: 1)
                                        .padding(.leading, DS.Settings.rowInset + (setting.icon != nil ? DS.Settings.iconSlot + DS.Settings.gap : 0))
                                        .padding(.trailing, DS.Settings.rowInset)
                                }
                            }
                        }
                        // A row that comes or goes stays inside the card while it grows.
                        .clipShape(RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous))
                        .modifier(GroupSurface())
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(settings.enumerated()), id: \.element.id) { index, setting in
                    let startsSection = setting.section != nil && (index == 0 || settings[index - 1].section != setting.section)
                    if startsSection, let section = setting.section {
                        Text(section)
                            .font(DS.Settings.captionEmphasis)
                            .foregroundStyle(DS.Settings.ink2)
                            .padding(.top, index == 0 ? 10 : 18)
                            .padding(.bottom, 4)
                            .accessibilityAddTraits(.isHeader)
                    }
                    SettingRow(tool: tool, setting: setting,
                               state: SettingState(setting, of: tool, parentEnabled: parentEnabled),
                               isSelected: model.selection?.id == setting.id,
                               isHighlighted: model.highlight == setting.id, model: model)
                        .equatable()
                    let nextStartsSection = index + 1 < settings.count
                        && settings[index + 1].section != nil
                        && settings[index + 1].section != setting.section
                    if index < settings.count - 1, !nextStartsSection, !isTiles(setting) {
                        Rectangle()
                            .fill(DS.Settings.rule)
                            .frame(height: 1)
                    }
                }
            }
        }
    }

    private func isTiles(_ setting: Setting) -> Bool {
        if case .tiles = setting.control { return true }
        return false
    }
}
