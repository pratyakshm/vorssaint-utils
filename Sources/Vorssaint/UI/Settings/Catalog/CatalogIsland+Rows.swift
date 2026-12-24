// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Rows that drag into another order, with a switch each when they have one.
struct IslandOrderRows<Item: PanelOrderItem>: View {
    let symbol: (Item) -> String
    let title: (Item) -> String
    @Binding var order: [Item]
    var control: ((Item) -> AnyView)? = nil
    var note: (Item) -> String? = { _ in nil }
    @State private var dragging: Item?
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        VStack(spacing: 0) {
            ForEach(order, id: \.self) { item in
                PanelReorderableItem(item: item, order: $order, dragging: $dragging) {
                    HStack(spacing: DS.Settings.gap) {
                        SettingsGlyph(name: symbol(item), tint: DS.Settings.ink2)
                        SettingLine(title: title(item), note: note(item)) {
                            HStack(spacing: DS.Space.medium) {
                                control?(item)
                                Image(systemName: "line.3.horizontal")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(DS.Settings.ink2)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                    .opacity(dragging == item ? 0.45 : 1)
                }
                .accessibilityAction(named: FeatureStrings.clipboard(l10n.language).moveUp) { move(item, by: -1) }
                .accessibilityAction(named: FeatureStrings.clipboard(l10n.language).moveDown) { move(item, by: 1) }
                if item != order.last { IslandRule() }
            }
        }
    }

    private func move(_ item: Item, by offset: Int) {
        guard let index = order.firstIndex(of: item), order.indices.contains(index + offset) else { return }
        order.swapAt(index, index + offset)
    }
}

struct IslandRule: View {
    var body: some View { Rectangle().fill(DS.Settings.rule).frame(height: 1) }
}

/// A saved comma list of raw values, unknown ones left out.
func ordered<Item: PanelOrderItem>(_ stored: String, of all: [Item]) -> [Item] {
    var seen = Set<Item>()
    return (stored.split(separator: ",").compactMap { Item(rawValue: String($0)) } + all)
        .filter { all.contains($0) && seen.insert($0).inserted }
}

func joined<Item: PanelOrderItem>(_ items: [Item]) -> String {
    items.map(\.rawValue).joined(separator: ",")
}

/// A saved comma list of what is hidden, as a switch that shows one of them.
func shown(_ id: String, in hidden: Binding<String>) -> Binding<Bool> {
    Binding {
        !hidden.wrappedValue.split(separator: ",").contains(Substring(id))
    } set: { shown in
        var values = Set(hidden.wrappedValue.split(separator: ",").map(String.init))
        if shown { values.remove(id) } else { values.insert(id) }
        hidden.wrappedValue = values.sorted().joined(separator: ",")
        Catalog.syncIsland()
    }
}

/// The order of the island's sections.
struct IslandSectionOrder: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchModuleOrder) private var order = ""

    var body: some View {
        IslandOrderRows(symbol: \.symbol, title: { $0.title(l10n.language) },
                        order: Binding(get: { ordered(order, of: NotchModule.allCases) },
                                       set: { order = joined($0); Catalog.syncIsland() }))
            .padding(.horizontal, DS.Settings.rowInset)
            .modifier(GroupSurface())
    }
}

/// The island as it opens, with its buttons to add, move and name.
struct IslandCanvas: View {
    @AppStorage(DefaultsKey.notchQuickAccessLayout) private var accessData = Data()
    @AppStorage(DefaultsKey.notchSize) private var size = NotchSize.spacious.rawValue
    @AppStorage(DefaultsKey.notchCustomWidth) private var width = NotchSize.defaultWidth
    @AppStorage(DefaultsKey.notchCustomHeight) private var height = NotchSize.defaultHeight

    var body: some View {
        NotchLayoutEditor(configuration: Binding(get: { NotchQuickAccessConfiguration.stored() },
                                                 set: { accessData = $0.encoded }),
                          size: $size, width: $width, height: $height) {
            SettingsRouter.shared.request(FeatureSettingsDestination(notch: .module(.controls)))
        }
        .onChange(of: accessData) { _, _ in NotchService.shared.syncWithPreferences() }
        .onChange(of: [size, String(width), String(height)]) { _, _ in Catalog.syncIsland() }
    }
}

// MARK: - Controls

extension NotchControlItem: PanelOrderItem {
    /// Drawn wide in the island, apart from the shortcuts.
    fileprivate static let primary: [NotchControlItem] = [.music, .volume, .brightness, .keyboardLight]

    fileprivate var blocker: String? {
        guard !isAvailable() else { return nil }
        let language = L10n.shared.language
        let editor = FeatureStrings.notchEditor(language)
        // The keyboard light also needs a keyboard that has one.
        if self == .keyboardLight, AppFeature.brightness.isAvailable { return editor.keyboardLightUnavailable }
        switch setupRequirement {
        case .feature(let feature): return feature.enableReason(L10n.shared)
        case .page(let module, let feature):
            if let feature, !feature.isAvailable { return feature.enableReason(L10n.shared) }
            return editor.hiddenInIsland
        case .none: return FeatureStrings.notch(language).disabled
        }
    }

    /// Where its missing feature or section is turned on.
    fileprivate var fix: (() -> Void)? {
        if self == .keyboardLight, AppFeature.brightness.isAvailable { return nil }
        switch setupRequirement {
        case .feature(let feature): return { feature.showInFeatures() }
        case .page(let module, let feature):
            if let feature, !feature.isAvailable { return { feature.showInFeatures() } }
            return { SettingsRouter.shared.request(FeatureSettingsDestination(notch: .module(module))) }
        case .none: return nil
        }
    }
}

/// A control's switch, or what brings the control back.
private struct IslandControlSwitch: View {
    let item: NotchControlItem
    @Binding var hidden: String
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        if item.isAvailable() {
            Toggle(item.title(l10n), isOn: shown(item.rawValue, in: $hidden))
                .toggleStyle(SettingsToggleStyle(showsLabel: false))
        } else if let fix = item.fix {
            Button(Catalog.shared.context.t.open, action: fix).buttonStyle(SettingsQuietStyle())
        }
    }
}

struct IslandControlRows: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @AppStorage(DefaultsKey.notchHiddenControls) private var hidden = NotchControlItem.defaultHidden

    var body: some View {
        VStack(spacing: 0) {
            ForEach(NotchControlItem.primary) { item in
                if item.isAvailable() {
                    SwitchLine(isOn: shown(item.rawValue, in: $hidden)) { Text(item.title(l10n)) }
                } else {
                    SettingLine(title: item.title(l10n), note: item.blocker) {
                        IslandControlSwitch(item: item, hidden: $hidden)
                    }
                }
                if item != NotchControlItem.primary.last { IslandRule() }
            }
        }
    }
}

struct IslandShortcutRows: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @AppStorage(DefaultsKey.notchHiddenControls) private var hidden = NotchControlItem.defaultHidden
    @AppStorage(DefaultsKey.notchControlOrder) private var order = ""

    var body: some View {
        IslandOrderRows(symbol: \.symbol, title: { $0.title(l10n) },
                        order: Binding(get: { ordered(order, of: NotchControlItem.allCases.filter { !NotchControlItem.primary.contains($0) }) },
                                       set: { order = joined($0); Catalog.syncIsland() }),
                        control: { AnyView(IslandControlSwitch(item: $0, hidden: $hidden)) }, note: \.blocker)
    }
}

// MARK: - Music and downloads

/// The player the island opens, among those installed.
struct IslandPlayerRow: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchPreferredPlayer) private var player = NotchPreferredPlayer.automatic
    @State private var installed: [NotchPreferredPlayer.Choice] = []

    var body: some View {
        let music = FeatureStrings.notchMusicExtras(l10n.language)
        SettingLine(title: music.preferredPlayer) {
            SettingsChoice(title: music.preferredPlayer,
                           options: [Choice(NotchPreferredPlayer.automatic, music.automaticSource)]
                               + NotchPreferredPlayer.choices(in: installed, including: player).map { Choice($0.bundleID, $0.name) },
                           chosen: player, custom: player, isMenu: true) { player = $0 }
        }
        .task {
            guard let choices = await NotchPreferredPlayer.loadInstalled(), !Task.isCancelled else { return }
            installed = choices
        }
    }
}

/// The one folder the island watches for downloads.
struct IslandDownloadsFolder: View {
    @ObservedObject private var downloads = NotchDownloadService.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let text = FeatureStrings.notchFiles(l10n.language)
        SettingLine(title: downloads.folderName ?? text.downloadsTitle,
                    note: downloads.folderUnavailable ? text.folderUnavailable : nil) {
            HStack(spacing: DS.Space.small) {
                if downloads.folderName != nil || downloads.folderUnavailable {
                    Button(text.clearFolder, action: downloads.forgetFolder)
                }
                Button(text.chooseFolder, action: downloads.chooseFolder)
            }
            .buttonStyle(SettingsQuietStyle())
        }
    }
}

// MARK: - Companion

/// The companion drawn in each of its looks, small and still.
struct IslandCompanionLook: View {
    enum Part { case style, shape, color }
    let part: Part
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchMascotStyle) private var style = NotchMascotStyle.minimal.rawValue
    @AppStorage(DefaultsKey.notchMascotShape) private var shape = NotchMascotShape.ball.rawValue
    @AppStorage(DefaultsKey.notchMascotPalette) private var palette = NotchMascotPalette.pearl.rawValue

    static func saved(_ d: UserDefaults) -> NotchMascotLook {
        look(d.string(forKey: DefaultsKey.notchMascotStyle), d.string(forKey: DefaultsKey.notchMascotShape),
             d.string(forKey: DefaultsKey.notchMascotPalette))
    }

    private static func look(_ style: String?, _ shape: String?, _ palette: String?) -> NotchMascotLook {
        NotchMascotLook(style: NotchMascotStyle(rawValue: style ?? "") ?? .minimal,
                        shape: NotchMascotShape(rawValue: shape ?? "") ?? .ball,
                        palette: NotchMascotPalette(rawValue: palette ?? "") ?? .pearl)
    }

    var body: some View {
        let text = FeatureStrings.notchMascot(l10n.language)
        let look = Self.look(style, shape, palette)
        switch part {
        case .style:
            row(text.style, NotchMascotStyle.allCases.map { item in
                Choice(item.rawValue, text.style(item)) {
                    sample(NotchMascotLook(style: item, shape: look.shape, palette: look.palette))
                }
            }, look.style.rawValue) { style = $0 }
        case .shape:
            row(text.shape, NotchMascotShape.allCases.map { item in
                Choice(item.rawValue, text.shape(item)) {
                    sample(NotchMascotLook(style: .minimal, shape: item, palette: look.palette))
                }
            }, look.shape.rawValue) { shape = $0 }
        case .color:
            row(text.color, NotchMascotPalette.allCases.map { item in
                Choice(item.rawValue, text.palette(item)) {
                    Circle().fill(Color(cgColor: item.light.cgColor)).frame(width: 16, height: 16)
                }
            }, look.palette.rawValue) { palette = $0 }
        }
    }

    private func row(_ title: String, _ options: [Choice], _ chosen: String, _ pick: @escaping (String) -> Void) -> some View {
        SettingLine(title: title) {
            SettingsSwatches(title: title, options: options, chosen: chosen, pick: pick)
        }
    }

    private func sample(_ look: NotchMascotLook) -> some View {
        NotchMascotView(look: look, size: 16, idles: false)
            .frame(width: 16, height: 16)
            .frame(width: 26, height: 20)
            .background(.black, in: Capsule())
    }
}
