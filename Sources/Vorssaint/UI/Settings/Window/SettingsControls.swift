// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The switch: filled track with a sliding knob, so its state
/// reads without color. Trailing on the right so every control aligns.
struct SettingsToggleStyle: ToggleStyle {
    /// Off where the label is a row of its own with an independent tap target.
    var showsLabel = true
    /// The room around the label and the switch. It takes the click too.
    var insets = EdgeInsets()
    var minHeight: CGFloat?
    /// Fills the row it lies behind, with nothing but the switch drawn at the
    /// right. See `RowSwitch`.
    var fillsRow = false

    func makeBody(configuration: Configuration) -> some View {
        Switch(configuration: configuration, style: self)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
            }
    }

    private struct Switch: View {
        let configuration: Configuration
        let style: SettingsToggleStyle
        @State private var clicked = false

        var body: some View {
            Button {
                clicked = DS.Motion.isClick
                configuration.isOn.toggle()
            } label: {
                configuration.label
            }
            .buttonStyle(Look(isOn: configuration.isOn, style: style))
            .modifier(ClickMotion(value: configuration.isOn, clicked: $clicked))
        }
    }

    private struct Look: ButtonStyle {
        let isOn: Bool
        let style: SettingsToggleStyle

        func makeBody(configuration: Configuration) -> some View {
            if style.showsLabel || style.fillsRow {
                HStack(spacing: DS.Space.medium) {
                    if style.showsLabel {
                        configuration.label
                            .font(DS.Settings.control)
                            .foregroundStyle(DS.Settings.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    SwitchArt(isOn: isOn, isPressed: configuration.isPressed)
                }
                .padding(style.insets)
                .frame(minHeight: style.minHeight, maxHeight: style.fillsRow ? .infinity : nil)
                // The knob can be far from the pointer, so a held row lights up
                // as well. Without room around it the light would cut the text.
                .background(DS.Settings.hover
                    .opacity(configuration.isPressed && style.insets.trailing > 0 ? 1 : 0)
                    .animation(DS.Motion.press, value: configuration.isPressed))
                .contentShape(Rectangle())
            } else {
                SwitchArt(isOn: isOn, isPressed: configuration.isPressed)
            }
        }
    }
}

/// The one switch of a row that also holds a button, a menu or a recorder. It
/// lies behind the whole row, so a click on any free spot flips it; words in
/// front let the click through and controls there keep their own. The row
/// leaves `room` for the switch.
struct RowSwitch: View {
    let title: String
    @Binding var isOn: Bool
    /// From the switch to the end of the row.
    var trailing: CGFloat = 0

    static var room: some View { Color.clear.frame(width: 38, height: 24).allowsHitTesting(false) }

    var body: some View {
        Toggle(isOn: $isOn) { Text(title) }
            .toggleStyle(SettingsToggleStyle(showsLabel: false, insets: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: trailing),
                                             fillsRow: true))
    }
}

/// A row that is nothing but a label and its switch, for views that draw their
/// own rows. It reaches over the inset of the card around it.
struct SwitchLine<Label: View>: View {
    @Binding var isOn: Bool
    var vertical: CGFloat = 2
    var minHeight = DS.Settings.controlHeight
    @ViewBuilder let label: Label

    var body: some View {
        Toggle(isOn: $isOn) { label }
            .toggleStyle(SettingsToggleStyle(insets: EdgeInsets(top: vertical, leading: DS.Settings.rowInset,
                                                                bottom: vertical, trailing: DS.Settings.rowInset),
                                             minHeight: minHeight))
            .padding(.horizontal, -DS.Settings.rowInset)
    }
}

extension View {
    /// Lets a row reach into the room its card keeps around it, and moves
    /// nothing.
    func reaching(_ reach: EdgeInsets) -> some View {
        padding(EdgeInsets(top: -reach.top, leading: -reach.leading, bottom: -reach.bottom, trailing: -reach.trailing))
    }
}

/// Moves a control to its new value after a click on it, also where the value
/// comes back later than the click. Without one the change that is under way
/// decides, so a key stays instant.
struct ClickMotion<Value: Equatable>: ViewModifier {
    let value: Value
    @Binding var clicked: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .transaction(value: value) { if clicked, !reduceMotion { $0.animation = DS.Motion.change } }
            .onChange(of: value) { _, _ in clicked = false }
    }
}

/// Gives way a little while it is held. The one press of every button here.
struct PressMotion: ViewModifier {
    let isPressed: Bool
    var scale: CGFloat = 0.97
    var anchor = UnitPoint.center
    var dim = 0.8
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        // Only these two: a button that its own click moves must not drift there.
        content.animation(DS.Motion.press) {
            $0.scaleEffect(isPressed && !reduceMotion ? scale : 1, anchor: anchor)
                .opacity(isPressed ? dim : 1)
        }
    }
}

/// For a button that draws its own look.
struct SettingsPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    var anchor = UnitPoint.center
    var dim = 0.8

    /// A whole line keeps its size and only dims.
    static let row = SettingsPressStyle(scale: 1, dim: 0.6)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(PressMotion(isPressed: configuration.isPressed, scale: scale, anchor: anchor, dim: dim))
    }
}

private struct SwitchArt: View {
    let isOn: Bool
    /// The knob reaches for the other side while it is held.
    var isPressed = false
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let knob: CGFloat = isPressed && !reduceMotion ? 20 : 16
        ZStack {
            Capsule()
                .fill(isOn ? DS.Settings.accent : (contrast == .increased ? DS.Settings.ink2 : DS.Settings.off))
                .frame(width: 36, height: 22)
            Capsule()
                .fill(DS.Settings.onAccent)
                .frame(width: knob, height: 16)
                .shadow(color: .black.opacity(0.22), radius: 1.5, y: 1)
                .offset(x: (15 - knob / 2) * (isOn ? 1 : -1))
                .animation(DS.Motion.press, value: isPressed)
        }
        .frame(width: 38, height: 24)
        .contentShape(Rectangle())
        .opacity(isEnabled ? 1 : 0.42)
    }
}

/// The one loud button: something needs the user, or opens a window.
struct SettingsPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.Settings.captionEmphasis)
            .foregroundStyle(DS.Settings.onAccent)
            .padding(.horizontal, 13)
            .frame(minHeight: 27)
            .background(DS.Settings.accent, in: Capsule())
            .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
            .modifier(PressMotion(isPressed: configuration.isPressed))
            .contentShape(Capsule())
    }
}

/// Every other button, with a raised fill.
struct SettingsQuietStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.Settings.cap)
            .foregroundStyle(DS.Settings.ink)
            .padding(.horizontal, 10)
            .frame(minHeight: DS.Settings.capHeight)
            .background(DS.Settings.fill, in: RoundedRectangle(cornerRadius: DS.Settings.capRadius, style: .continuous))
            .shadow(color: .black.opacity(0.10), radius: 1.5, y: 1)
            .modifier(PressMotion(isPressed: configuration.isPressed))
            .opacity(isEnabled ? 1 : 0.42)
            .contentShape(Rectangle())
    }
}

/// A thin line with an ink knob, and its number at the right.
struct SettingsSlider: View {
    let title: String
    let spec: SliderSpec
    let value: Double
    let commit: (Double) -> Void

    /// Where the knob is while it is held, so a value written only on release
    /// still follows the pointer.
    @State private var held: Double?
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let width: CGFloat = 170
    private static let knob: CGFloat = 16
    private static let gap: CGFloat = 3

    private var shown: Double { min(max(held ?? value, spec.range.lowerBound), spec.range.upperBound) }

    private var center: CGFloat {
        let span = spec.range.upperBound - spec.range.lowerBound
        let share = span > 0 ? (shown - spec.range.lowerBound) / span : 0
        return Self.knob / 2 + CGFloat(share) * (Self.width - Self.knob)
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack(alignment: .leading) {
                Capsule().fill(DS.Settings.track)
                    .frame(width: max(0, Self.width - center - Self.knob / 2 - Self.gap), height: 3)
                    .offset(x: center + Self.knob / 2 + Self.gap)
                Capsule().fill(DS.Settings.accent)
                    .frame(width: max(0, center), height: 3)
                Circle().fill(DS.Settings.ink)
                    .frame(width: Self.knob, height: Self.knob)
                    .scaleEffect(held != nil && !reduceMotion ? 1.12 : 1)
                    .animation(DS.Motion.press, value: held != nil)
                    .shadow(color: .black.opacity(0.28), radius: 2.5, y: 1)
                    .offset(x: center - Self.knob / 2)
            }
            .frame(width: Self.width, height: 20, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged(drag).onEnded { _ in letGo() })
            .overlay {
                if focused {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(DS.Settings.accent, lineWidth: 2)
                        .padding(-3)
                }
            }
            .focusable(isEnabled, interactions: .activate)
            .focusEffectDisabled()
            .focused($focused)
            .onMoveCommand { direction in
                switch direction {
                case .left, .down: commit(spec.moved(value, by: -1))
                case .right, .up: commit(spec.moved(value, by: 1))
                @unknown default: break
                }
            }
            Text(spec.format(shown))
                .font(DS.Settings.value)
                .foregroundStyle(DS.Settings.ink)
                .frame(minWidth: 56, alignment: .trailing)
        }
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityRepresentation {
            Slider(value: Binding(get: { value }, set: commit), in: spec.range, step: spec.step) { Text(title) }
                .accessibilityValue(spec.format(value))
        }
    }

    private func drag(_ gesture: DragGesture.Value) {
        let share = (gesture.location.x - Self.knob / 2) / (Self.width - Self.knob)
        let raw = spec.range.lowerBound + Double(min(max(share, 0), 1)) * (spec.range.upperBound - spec.range.lowerBound)
        let next = spec.stepped(raw)
        guard next != held else { return }
        held = next
        if spec.commit == .live, next != value { commit(next) }
    }

    private func letGo() {
        if spec.commit == .onRelease, let held, held != value { commit(held) }
        // The rows read the new value a moment later; the knob waits for it
        // instead of going back to the old one and moving again.
        DispatchQueue.main.async { held = nil }
    }
}

extension SliderSpec {
    func stepped(_ raw: Double) -> Double {
        guard step > 0 else { return raw }
        let snapped = range.lowerBound + ((raw - range.lowerBound) / step).rounded() * step
        return min(max(snapped, range.lowerBound), range.upperBound)
    }

    func moved(_ value: Double, by steps: Double) -> Double { stepped(value + steps * step) }
}

/// Up to three short options side by side, else a menu. A saved state that is
/// none of them says "Custom" until one is picked.
struct SettingsChoice: View {
    let title: String
    let options: [Choice]
    let chosen: String?
    let custom: String
    var isMenu = false
    let pick: (String) -> Void
    @State private var clicked = false
    @Environment(\.isEnabled) private var isEnabled

    static func fitsAsChips(_ options: [Choice], chosen: String? = "any") -> Bool {
        chosen != nil && options.count <= 3 && options.reduce(0) { $0 + $1.title.count } <= 26
    }

    private var fitsAsChips: Bool { !isMenu && Self.fitsAsChips(options, chosen: chosen) }

    var body: some View {
        Group {
            if fitsAsChips { chips } else { menu }
        }
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var chips: some View {
        HStack(spacing: 4) {
            if chosen == nil {
                Text(custom).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2).padding(.trailing, 4)
            }
            ForEach(options, id: \.id) { option in
                let isChosen = option.id == chosen
                Button {
                    clicked = DS.Motion.isClick
                    pick(option.id)
                } label: {
                    Text(option.title)
                        .font(DS.Settings.cap)
                        .foregroundStyle(isChosen ? DS.Settings.onAccent : DS.Settings.ink)
                        .fixedSize()
                        .padding(.horizontal, 9)
                        .frame(height: DS.Settings.capHeight)
                        .background(isChosen ? DS.Settings.accent : DS.Settings.fill,
                                    in: RoundedRectangle(cornerRadius: DS.Settings.capRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(SettingsPressStyle())
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .modifier(ClickMotion(value: chosen, clicked: $clicked))
    }

    private var menu: some View {
        Menu {
            Picker(title, selection: Binding(get: { chosen ?? "" }, set: pick)) {
                ForEach(options, id: \.id) { Text($0.title).tag($0.id) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 6) {
                Text(options.first { $0.id == chosen }?.title ?? custom)
                    .multilineTextAlignment(.leading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
            }
        }
        .menuStyle(.button)
        .buttonStyle(SettingsQuietStyle())
        .menuIndicator(.hidden)
        .accessibilityValue(options.first { $0.id == chosen }?.title ?? custom)
    }
}

/// A menu where several options can be on at once. Its label names them while
/// they fit, else says how many.
struct SettingsChecks: View {
    let title: String
    let options: [Choice]
    let chosen: Set<String>
    let none: String
    var all: String? = nil
    var locked: Set<String> = []
    let set: (String, Bool) -> Void
    @Environment(\.isEnabled) private var isEnabled

    private var summary: String {
        let on = options.filter { chosen.contains($0.id) }
        if on.isEmpty { return none }
        if on.count == options.count, let all { return all }
        let names = on.map(\.title).joined(separator: ", ")
        return on.count == 1 || names.count <= 34 ? names : "\(on.count)/\(options.count)"
    }

    var body: some View {
        Menu {
            ForEach(options, id: \.id) { option in
                Toggle(option.title, isOn: Binding(get: { chosen.contains(option.id) }, set: { set(option.id, $0) }))
                    .disabled(locked.contains(option.id))
            }
        } label: {
            HStack(spacing: 6) {
                Text(summary).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
            }
        }
        .menuStyle(.button)
        .buttonStyle(SettingsQuietStyle())
        .menuIndicator(.hidden)
        .accessibilityLabel(title)
        .accessibilityValue(summary)
    }
}

/// A few small pictures or colors side by side; the chosen one has a plate.
struct SettingsSwatches: View {
    let title: String
    let options: [Choice]
    let chosen: String
    let pick: (String) -> Void
    @State private var clicked = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.id) { option in
                Button {
                    clicked = DS.Motion.isClick
                    pick(option.id)
                } label: {
                    (option.art ?? AnyView(EmptyView()))
                        .foregroundStyle(option.id == chosen ? DS.Settings.ink : DS.Settings.ink2)
                        .frame(width: 34, height: 28)
                        .background(option.id == chosen ? DS.Settings.track : .clear,
                                    in: RoundedRectangle(cornerRadius: DS.Settings.capRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(SettingsPressStyle())
                .help(option.title)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(option.id == chosen ? .isSelected : [])
            }
        }
        .modifier(ClickMotion(value: chosen, clicked: $clicked))
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Drawn options across the sheet; the chosen one is inverted.
struct SettingsTiles: View {
    let title: String
    let options: [Choice]
    let chosen: String?
    let pick: (String) -> Void
    @State private var clicked = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(options, id: \.id) { option in
                let isChosen = option.id == chosen
                Button {
                    clicked = DS.Motion.isClick
                    pick(option.id)
                } label: {
                    VStack(spacing: 7) {
                        (option.art ?? AnyView(EmptyView()))
                            .foregroundStyle(isChosen ? DS.Settings.onAccent : DS.Settings.ghost)
                            .frame(maxWidth: .infinity)
                            .frame(height: 70)
                            .background(isChosen ? DS.Settings.accent : DS.Settings.fill,
                                        in: RoundedRectangle(cornerRadius: DS.Settings.rowRadius, style: .continuous))
                            .shadow(color: .black.opacity(isChosen ? 0.22 : 0), radius: 6, y: 3)
                            .accessibilityHidden(true)
                        Text(option.title)
                            .font(isChosen ? DS.Settings.captionEmphasis : DS.Settings.caption)
                            .foregroundStyle(isChosen ? DS.Settings.ink : DS.Settings.ink2)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(SettingsPressStyle(scale: 0.98))
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .modifier(ClickMotion(value: chosen, clicked: $clicked))
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// A line of text that saves on Return and when it is left, so no half-typed
/// value reaches a service.
struct SettingsTextLine: View {
    let title: String
    let prompt: String
    let value: String
    let commit: (String) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(title, text: $draft, prompt: Text(prompt))
            .labelsHidden()
            .textFieldStyle(.plain)
            .font(DS.Settings.control)
            .focused($focused)
            .padding(.horizontal, 10)
            .frame(width: 220, height: 28)
            .background(DS.Settings.fill, in: RoundedRectangle(cornerRadius: DS.Settings.capRadius, style: .continuous))
            .overlay {
                if focused {
                    RoundedRectangle(cornerRadius: DS.Settings.capRadius, style: .continuous)
                        .strokeBorder(DS.Settings.ink, lineWidth: 2)
                }
            }
            .onAppear { draft = value }
            .onChange(of: value) { _, value in if !focused { draft = value } }
            .onSubmit(save)
            .onChange(of: focused) { _, focused in if !focused { save() } }
            .onDisappear(perform: save)
    }

    private func save() {
        if draft != value { commit(draft) }
    }
}

/// The apps a tool treats differently: one line each, then the button that
/// adds one.
struct SettingsAppList: View {
    let title: String
    let note: String?
    let spec: AppListSpec
    let apps: [String]
    let change: (() -> Void) -> Void
    @ObservedObject private var l10n = L10n.shared
    @State private var isPicking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: DS.Space.medium) {
                SettingLabel(title: title, note: note, warning: nil)
                Spacer(minLength: DS.Space.medium)
                Button(FeatureStrings.windowPreviewExclusions(l10n.language).addButton) { isPicking = true }
                    .buttonStyle(SettingsQuietStyle())
            }
            .frame(minHeight: DS.Settings.controlHeight)
            ForEach(sorted, id: \.self, content: line)
        }
        .sheet(isPresented: $isPicking) { picker }
    }

    private var sorted: [String] {
        apps.sorted {
            let order = InstalledApps.name(for: $0).localizedCaseInsensitiveCompare(InstalledApps.name(for: $1))
            return order == .orderedSame ? $0 < $1 : order == .orderedAscending
        }
    }

    private func line(_ app: String) -> some View {
        HStack(spacing: DS.Space.rowIconGap) {
            Image(nsImage: InstalledApps.icon(for: app)).resizable().frame(width: 20, height: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(InstalledApps.name(for: app)).font(DS.Settings.control)
                // Programs without a bundle share names; the folder tells them apart.
                if let location = InstalledApps.location(for: app) {
                    Text(location).font(DS.Font.footnote).foregroundStyle(DS.Settings.ink2)
                        .lineLimit(1).truncationMode(.head)
                }
            }
            Spacer(minLength: DS.Space.medium)
            if !spec.options.isEmpty {
                SettingsChoice(title: InstalledApps.name(for: app), options: spec.options, chosen: spec.option(app),
                               custom: FeatureStrings.settingsCatalog(l10n.language).custom) { option in
                    change { spec.setOption(app, option) }
                }
            }
            Button {
                change { spec.set(spec.get().filter { $0 != app }) }
            } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.Settings.ink2)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SettingsPressStyle(scale: 0.92))
            .accessibilityLabel("\(FeatureStrings.windowPreviewExclusions(l10n.language).removeButton) \(InstalledApps.name(for: app))")
        }
        .frame(minHeight: 34)
    }

    private var picker: some View {
        AppPickerView(canBrowseApplications: spec.reachesEveryApp, acceptsExecutables: spec.acceptsExecutables) {
            isPicking = false
        } onSelect: { url in
            isPicking = false
            add(MouseAppExceptionSupport.pickedIdentity(for: url))
        } onSelectApp: { app in
            isPicking = false
            add(app.explicitIdentity ?? MouseAppExceptionSupport.pickedIdentity(for: app.url))
        } loadApps: {
            InstalledApps.installedBundleApplications(excluding: Set(apps),
                                                      includeRunningApplications: spec.reachesEveryApp,
                                                      acceptsExecutables: spec.acceptsExecutables)
        }
    }

    /// A list that takes only apps drops a program's path rather than storing
    /// an entry its own matcher would ignore.
    private func add(_ identity: String?) {
        guard let identity, !apps.contains(identity),
              spec.acceptsExecutables || !MouseAppExceptionSupport.isExecutablePathIdentity(identity) else { return }
        change { spec.set(spec.get() + [identity]) }
    }
}
