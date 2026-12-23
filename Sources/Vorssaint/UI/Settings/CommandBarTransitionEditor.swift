// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Edits how the command bar invokes: a stack of transition layers for
/// opening and another for closing, each with its own kind, timing and
/// curve. Copy writes the whole setup as JSON, which Paste reads back.
struct CommandBarTransitionEditor: View {
    private typealias Layer = CommandBarAppearTransition.Layer
    @AppStorage(DefaultsKey.commandBarAppearTransition) private var stored = ""
    @ObservedObject private var l10n = L10n.shared
    @State private var draft = CommandBarAppearTransition.default
    @State private var importError: String?
    @State private var copied = false

    private var locale: Locale { Locale(identifier: l10n.language.rawValue) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            layerGroup("Open", empty: "The bar appears at once", $draft.openLayers, isOpen: true)
            layerGroup("Close", empty: "The bar leaves at once", $draft.closeLayers, isOpen: false)
            group("Island drop") {
                slider("Pace", value: draft.droplet.durationScale, in: 0.25...2, step: 0.05,
                       { String(format: "%.2fx", locale: locale, $0) }) { draft.droplet.durationScale = $0 }
                IslandRule()
                slider("Fade off", value: draft.droplet.fadeDuration, in: 0...0.5, step: 0.01, milliseconds) {
                    draft.droplet.fadeDuration = $0
                }
            }
            group(nil) {
                SettingLine(title: "Window follows the scale") {
                    Toggle("Window follows the scale", isOn: Binding(get: { draft.followWindow }, set: {
                        draft.followWindow = $0
                        save()
                    }))
                    .toggleStyle(SettingsToggleStyle(showsLabel: false))
                }
                IslandRule()
                SettingLine(title: "Config", note: importError) {
                    HStack(spacing: DS.Space.small) {
                        Button("Paste") { importConfig() }
                        Button(copied ? "Copied" : "Copy") { copyConfig() }
                    }
                }
                IslandRule()
                SettingLine(title: "Command Bar") {
                    HStack(spacing: DS.Space.small) {
                        Button("Reset") {
                            draft = .default
                            save()
                        }
                        .disabled(draft == .default)
                        Button("Preview") { CommandBarService.shared.show() }
                    }
                }
            }
        }
        .buttonStyle(SettingsQuietStyle())
        .onAppear { draft = CommandBarAppearTransition.decode(stored) }
    }

    private func group<Content: View>(_ title: String?, @ViewBuilder _ rows: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title).font(DS.Settings.captionEmphasis).foregroundStyle(DS.Settings.ink2)
                    .padding(.leading, 4).accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) { rows() }
                .padding(.horizontal, DS.Settings.rowInset)
                .modifier(GroupSurface())
        }
    }

    // MARK: - Layer stacks

    private func layerGroup(_ title: String, empty: String, _ layers: Binding<[CommandBarAppearTransition.Layer]>,
                            isOpen: Bool) -> some View {
        group(title) {
            ForEach(layers) { $layer in
                layerRows($layer, in: layers)
                IslandRule()
            }
            SettingLine(title: layers.wrappedValue.isEmpty ? empty : "") {
                Menu("Add motion") {
                    ForEach(Layer.Kind.allCases, id: \.self) { kind in
                        Button(kindTitle(kind)) { addLayer(kind: kind, to: layers, isOpen: isOpen) }
                    }
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .disabled(layers.wrappedValue.count >= CommandBarAppearTransition.maxLayers)
            }
        }
    }

    @ViewBuilder
    private func layerRows(_ layer: Binding<CommandBarAppearTransition.Layer>,
                           in layers: Binding<[CommandBarAppearTransition.Layer]>) -> some View {
        let value = layer.wrappedValue
        let set = { (change: (inout CommandBarAppearTransition.Layer) -> Void) in
            change(&layer.wrappedValue)
            save()
        }
        HStack(spacing: DS.Space.small) {
            SettingsChoice(title: kindTitle(value.kind),
                           options: Layer.Kind.allCases.map { Choice(kindTitle($0), kindTitle($0)) },
                           chosen: kindTitle(value.kind), custom: "", isMenu: true) { picked in
                guard let kind = Layer.Kind.allCases.first(where: { kindTitle($0) == picked }) else { return }
                set { $0.kind = kind }
            }
            Spacer(minLength: 0)
            icon("arrow.up", "Move up") { move(value, in: layers, by: -1) }
                .disabled(layers.wrappedValue.first?.id == value.id)
            icon("arrow.down", "Move down") { move(value, in: layers, by: 1) }
                .disabled(layers.wrappedValue.last?.id == value.id)
            icon("xmark", "Remove") { delete(value, from: layers) }
        }
        .frame(minHeight: DS.Settings.controlHeight)
        slider("From", value: value.from, in: value.valueRange(), step: layerStep(value.kind),
               { layerValue($0, kind: value.kind) }) { new in set { $0.from = new } }
        slider("To", value: value.to, in: value.valueRange(), step: layerStep(value.kind),
               { layerValue($0, kind: value.kind) }) { new in set { $0.to = new } }
        SettingLine(title: "Curve") {
            SettingsChoice(title: "Curve", options: Layer.Curve.allCases.map { Choice(curveTitle($0), curveTitle($0)) },
                           chosen: curveTitle(value.curve), custom: "", isMenu: true) { picked in
                guard let curve = Layer.Curve.allCases.first(where: { curveTitle($0) == picked }) else { return }
                set { $0.curve = curve }
            }
        }
        if value.curve == .spring {
            slider("Mass", value: value.mass, in: 0.1...4, step: 0.1, decimal) { new in set { $0.mass = new } }
            slider("Stiffness", value: value.stiffness, in: 10...400, step: 1, { "\(Int($0))" }) { new in set { $0.stiffness = new } }
            slider("Damping", value: value.damping, in: 1...40, step: 0.5, decimal) { new in set { $0.damping = new } }
        } else {
            slider("Duration", value: value.duration, in: 0...1, step: 0.01, milliseconds) { new in set { $0.duration = new } }
        }
        slider("Delay", value: value.delay, in: 0...0.5, step: 0.01, milliseconds) { new in set { $0.delay = new } }
    }

    private func icon(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Settings.ink2)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }

    private func slider(_ title: String, value: Double, in range: ClosedRange<Double>, step: Double,
                        _ format: @escaping (Double) -> String, _ write: @escaping (Double) -> Void) -> some View {
        let commit = { (new: Double) in
            write(new)
            save()
        }
        return SettingLine(title: title) {
            SettingsSlider(title: title, spec: SliderSpec(range: range, step: step, commit: .live, format: format,
                                                          get: { value }, set: commit), value: value, commit: commit)
        }
    }

    private func milliseconds(_ value: Double) -> String { "\(Int((value * 1000).rounded())) ms" }
    private func decimal(_ value: Double) -> String { String(format: "%.1f", locale: locale, value) }

    // MARK: - Mutations

    private func save() {
        draft = draft.sanitized()
        stored = draft.encode()
    }

    private func addLayer(kind: CommandBarAppearTransition.Layer.Kind,
                          to layers: Binding<[CommandBarAppearTransition.Layer]>,
                          isOpen: Bool) {
        let layer = CommandBarAppearTransition.Layer(
            kind: kind,
            from: defaultFrom(kind: kind, isOpen: isOpen),
            to: defaultTo(kind: kind, isOpen: isOpen),
            duration: 0.15, curve: .gentle)
        layers.wrappedValue.append(layer)
        save()
    }

    private func defaultFrom(kind: CommandBarAppearTransition.Layer.Kind, isOpen: Bool) -> Double {
        switch kind {
        case .fade: return isOpen ? 0 : 1
        case .scale, .stretchX, .stretchY: return isOpen ? 1.05 : 1
        case .slideX: return isOpen ? -12 : 0
        case .slideY: return isOpen ? 8 : 0
        case .blur: return isOpen ? 6 : 0
        }
    }

    private func defaultTo(kind: CommandBarAppearTransition.Layer.Kind, isOpen: Bool) -> Double {
        switch kind {
        case .fade: return isOpen ? 1 : 0
        case .scale, .stretchX, .stretchY: return isOpen ? 1 : 1.05
        case .slideX: return isOpen ? 0 : -12
        case .slideY: return isOpen ? 0 : 8
        case .blur: return isOpen ? 0 : 6
        }
    }

    private func move(_ layer: CommandBarAppearTransition.Layer,
                      in layers: Binding<[CommandBarAppearTransition.Layer]>, by offset: Int) {
        guard let index = layers.wrappedValue.firstIndex(where: { $0.id == layer.id }) else { return }
        let next = index + offset
        guard layers.wrappedValue.indices.contains(next) else { return }
        layers.wrappedValue.move(fromOffsets: IndexSet(integer: index), toOffset: next > index ? next + 1 : next)
        save()
    }

    private func delete(_ layer: CommandBarAppearTransition.Layer,
                        from layers: Binding<[CommandBarAppearTransition.Layer]>) {
        layers.wrappedValue.removeAll { $0.id == layer.id }
        save()
    }

    private func copyConfig() {
        let json = draft.sanitized().encodedPretty()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(json, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
    }

    private func importConfig() {
        guard let data = NSPasteboard.general.string(forType: .string)?.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(CommandBarAppearTransition.self, from: data) else {
            importError = "What you copied is not a config."
            return
        }
        importError = nil
        draft = decoded.sanitized()
        save()
    }

    // MARK: - Labels

    private func kindTitle(_ kind: CommandBarAppearTransition.Layer.Kind) -> String {
        switch kind {
        case .fade: return "Fade"
        case .scale: return "Scale"
        case .stretchX: return "Stretch X"
        case .stretchY: return "Stretch Y"
        case .slideX: return "Slide X"
        case .slideY: return "Slide Y"
        case .blur: return "Blur"
        }
    }

    private func curveTitle(_ curve: CommandBarAppearTransition.Layer.Curve) -> String {
        switch curve {
        case .linear: return "Linear"
        case .gentle: return "Gentle"
        case .quick: return "Quick"
        case .spring: return "Spring"
        }
    }

    private func layerStep(_ kind: CommandBarAppearTransition.Layer.Kind) -> Double {
        switch kind {
        case .fade: return 0.05
        case .scale, .stretchX, .stretchY: return 0.01
        case .slideX, .slideY: return 1
        case .blur: return 0.5
        }
    }

    private func layerValue(_ value: Double, kind: CommandBarAppearTransition.Layer.Kind) -> String {
        switch kind {
        case .fade: return String(format: "%.2f", locale: locale, value)
        case .scale, .stretchX, .stretchY: return String(format: "%.2fx", locale: locale, value)
        case .slideX, .slideY: return "\(Int(value))pt"
        case .blur: return String(format: "%.1f", locale: locale, value)
        }
    }
}
