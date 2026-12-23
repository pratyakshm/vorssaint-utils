// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct CommandBarAppShortcutsView: View {
    let embedded: Bool
    @Environment(\.dismiss) private var dismiss

    init(embedded: Bool = false) {
        self.embedded = embedded
    }
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = CommandBarService.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @AppStorage(DefaultsKey.commandBarRowShortcuts) private var shortcutsRaw = ""
    @AppStorage(DefaultsKey.commandBarAliases) private var aliasesRaw = ""
    @AppStorage(DefaultsKey.commandBarPins) private var pinsRaw = ""
    @State private var query = ""
    @State private var filter = AppFilter.all
    @State private var message: String?
    @State private var pendingTakeOver: (entry: CommandBarEntry, shortcut: GlobalShortcut)?
    @State private var sortOrder = [AppColumnOrder(column: .name)]

    private enum AppFilter: String { case all, pinned, shortcuts }
    private var text: CommandBarFeatureStrings { FeatureStrings.commandBar(l10n.language) }

    var body: some View {
        let shortcuts = CommandBarRowShortcuts.decode(shortcutsRaw)
        let aliases = CommandBarPreferences.decodeAliases(aliasesRaw)
        let pins = Set(CommandBarPreferences.decodePins(pinsRaw))
        let apps = visibleApps(shortcuts: shortcuts, aliases: aliases, pins: pins)

        VStack(alignment: .leading, spacing: DS.Space.large) {
            if !embedded {
                Text(text.appCenterTitle)
                    .font(.title2.weight(.semibold))
            }

            HStack(spacing: DS.Space.medium) {
                HStack(spacing: DS.Space.xSmall) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(DS.Settings.ink2)
                    TextField(l10n.s.uninstallerPickerSearch, text: $query)
                        .textFieldStyle(.plain)
                        .accessibilityLabel(l10n.s.uninstallerPickerSearch)
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(text.removeButton)
                    }
                }
                .font(DS.Settings.control)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(DS.Settings.fill, in: RoundedRectangle(cornerRadius: DS.Settings.capRadius, style: .continuous))
                SettingsChoice(title: text.sourceApps, options: [
                    Choice(AppFilter.all.rawValue, text.categoryAll), Choice(AppFilter.pinned.rawValue, text.pinnedTitle),
                    Choice(AppFilter.shortcuts.rawValue, text.appShortcutsFilter)
                ], chosen: filter.rawValue, custom: "") { filter = AppFilter(rawValue: $0) ?? .all }
                .fixedSize()
            }

            Table(apps, sortOrder: $sortOrder) {
                TableColumn(text.sourceApps, sortUsing: AppColumnOrder(column: .name)) { entry in
                    HStack(spacing: DS.Space.small) {
                        if let path = entry.revealPath {
                            Image(nsImage: CommandBarIconCache.icon(forPath: path))
                                .resizable()
                                .frame(width: 24, height: 24)
                                .accessibilityHidden(true)
                        }
                        Text(entry.title)
                            .lineLimit(1)
                            .help(entry.title)
                    }
                    .padding(.vertical, DS.Space.xxSmall)
                }
                .width(min: embedded ? 110 : 150, ideal: embedded ? 150 : 210)

                TableColumn(text.appAliasLabel, sortUsing: AppColumnOrder(column: .alias)) { entry in
                    CommandBarAppAliasField(entry: entry, savedAlias: aliases[entry.stableKey] ?? "",
                                            text: text) { report($0, for: entry) }
                }
                .width(min: embedded ? 90 : 110, ideal: embedded ? 115 : 150)

                TableColumn(text.appShortcutLabel, sortUsing: AppColumnOrder(column: .shortcut)) { entry in
                    shortcutField(for: entry, shortcut: shortcuts[entry.stableKey])
                }
                .width(embedded ? 165 : 180)

                TableColumn(text.pinnedTitle, sortUsing: AppColumnOrder(column: .pinned)) { entry in
                    let pinned = pins.contains(entry.stableKey)
                    Button {
                        service.togglePin(entry)
                    } label: {
                        Image(systemName: pinned ? "pin.fill" : "pin")
                            .foregroundStyle(pinned ? DS.Settings.ink : DS.Settings.ink2)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderless)
                    .help(pinned ? text.actionUnpin : text.actionPin)
                    .accessibilityLabel("\(entry.title): \(pinned ? text.actionUnpin : text.actionPin)")
                }
                .width(min: embedded ? 48 : 60, ideal: embedded ? 58 : 80)
            }
            .tableStyle(.inset(alternatesRowBackgrounds: false))
            .scrollContentBackground(.hidden)
            .font(DS.Settings.control)
            .padding(.vertical, 6)
            .background(DS.Settings.group, in: RoundedRectangle(cornerRadius: DS.Settings.groupRadius, style: .continuous))
            .frame(minHeight: embedded ? 420 : nil)
            .overlay {
                if apps.isEmpty {
                    VStack(spacing: DS.Space.rowIconGap) {
                        if service.appsLoading {
                            ProgressView().controlSize(.small)
                            Text(text.stillLooking)
                        } else {
                            Image(systemName: "magnifyingglass")
                                .font(.largeTitle)
                            Text(text.noResultsTitle)
                        }
                    }
                    .foregroundStyle(.secondary)
                }
            }

            if let pendingTakeOver {
                SystemShortcutTakeOverOffer(
                    shortcut: pendingTakeOver.shortcut,
                    onAccept: {
                        self.pendingTakeOver = nil
                        report(service.takeOverRowShortcut(pendingTakeOver.shortcut, for: pendingTakeOver.entry),
                               for: pendingTakeOver.entry)
                    },
                    onDismiss: {
                        self.pendingTakeOver = nil
                        report(String(format: l10n.s.shortcutConflictFormat, "macOS"), for: pendingTakeOver.entry)
                    })
            }

            HStack(alignment: .center, spacing: DS.Space.large) {
                if let message {
                    Text(message)
                        .font(DS.Settings.caption)
                        .foregroundStyle(DS.Settings.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if !embedded {
                    Button(l10n.s.supportIntroDoneButton) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .padding(embedded ? 0 : 24)
        .frame(width: embedded ? nil : 780, height: embedded ? nil : 560)
        .onAppear { service.refreshApplications() }
        .onChange(of: features.revision) { _, _ in
            if !embedded, !AppFeature.commandBar.isAvailable { dismiss() }
        }
        .onChange(of: l10n.language) { _, _ in message = nil }
    }

    private func visibleApps(shortcuts: [String: GlobalShortcut], aliases: [String: String],
                             pins: Set<String>) -> [CommandBarEntry] {
        let query = CommandBarSearch.normalized(query)
        // Several installed copies share one durable binding. Show that
        // binding once, using the same last entry the service launches.
        let entries = service.appEntries.reversed()
        let unique = CommandBarSearch.firstOccurrences(of: entries.map(\.stableKey))
        let candidates = Array(entries)
        let visible = unique.map { candidates[$0] }.filter { entry in
            let included = filter == .all
                || (filter == .pinned && pins.contains(entry.stableKey))
                || (filter == .shortcuts && shortcuts[entry.stableKey] != nil)
            return included && (query.isEmpty || CommandBarSearch.normalized(
                "\(entry.title) \(entry.keywords) \(aliases[entry.stableKey] ?? "")").contains(query))
        }
        let order = sortOrder.first ?? AppColumnOrder(column: .name)
        return CommandBarAppSort.sorted(visible, by: order.column, ascending: order.order == .forward,
                                        title: \.title, key: \.stableKey,
                                        aliases: aliases, shortcuts: shortcuts, pins: pins)
    }

    private func shortcutField(for entry: CommandBarEntry, shortcut: GlobalShortcut?) -> some View {
        HStack(spacing: DS.Space.xxSmall) {
            ShortcutRecorderButton(
                shortcut: shortcut ?? .commandBarDefault,
                isEnabled: AppFeature.commandBar.isAvailable,
                waitingTitle: l10n.s.shortcutPressKeys,
                emptyTitle: shortcut == nil ? text.appShortcutRecord : nil,
                clearAction: { report(service.setRowShortcut(nil, for: entry), for: entry) },
                notCapturedAction: { report(l10n.s.shortcutNotCaptured, for: entry) },
                recordingChanged: { if $0 { message = nil; pendingTakeOver = nil } },
                drawsKeyCaps: true,
                invalidAction: { report(l10n.s.shortcutInvalid, for: entry) },
                captureAction: { record($0, for: entry) })
                .help(text.shortcutCaptureHint)
                .accessibilityLabel("\(entry.title): \(text.appShortcutLabel)")
            if service.refusedRowShortcutKeys.contains(entry.stableKey) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(DS.Settings.warn)
                    .help(l10n.s.shortcutUnavailable)
                    .accessibilityLabel(l10n.s.shortcutUnavailable)
            }
            Spacer(minLength: 0)
            if shortcut != nil {
                Button { report(service.setRowShortcut(nil, for: entry), for: entry) } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(DS.Settings.ink2)
                }
                .buttonStyle(.borderless)
                .help(text.actionShortcutRemove)
                .accessibilityLabel("\(entry.title): \(text.actionShortcutRemove)")
            }
        }
    }

    /// The offer is the last word on a combination, as in every other
    /// shortcut field: it only appears once nothing but macOS is in the way.
    private func record(_ shortcut: GlobalShortcut, for entry: CommandBarEntry) {
        pendingTakeOver = nil
        if service.rowShortcutTakeOverOffer(shortcut, for: entry) {
            message = nil
            pendingTakeOver = (entry, shortcut)
            return
        }
        report(service.setRowShortcut(shortcut, for: entry), for: entry)
    }

    private func report(_ error: String?, for entry: CommandBarEntry) {
        message = error.map { "\(entry.title): \($0)" }
    }
}

private struct AppColumnOrder: SortComparator {
    let column: CommandBarAppSort.Column
    var order: SortOrder = .forward

    func compare(_ lhs: CommandBarEntry, _ rhs: CommandBarEntry) -> ComparisonResult {
        let result = lhs.title.localizedStandardCompare(rhs.title)
        guard order == .reverse else { return result }
        switch result {
        case .orderedAscending: return .orderedDescending
        case .orderedDescending: return .orderedAscending
        case .orderedSame: return .orderedSame
        }
    }
}

private struct CommandBarAppAliasField: View {
    let entry: CommandBarEntry
    let savedAlias: String
    let text: CommandBarFeatureStrings
    let report: (String?) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(text.aliasPlaceholder, text: $draft)
            .textFieldStyle(.plain)
            .focused($focused)
            .accessibilityLabel("\(entry.title): \(text.appAliasLabel)")
            .onAppear { draft = savedAlias }
            .onChange(of: savedAlias) { _, value in if !focused { draft = value } }
            .onChange(of: focused) { _, value in if !value { save() } }
            .onSubmit(save)
            .onDisappear(perform: save)
    }

    private func save() {
        guard draft != savedAlias, AppFeature.commandBar.isAvailable else { return }
        let service = CommandBarService.shared
        let alias = String(draft.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        if let owner = service.rowAlreadyNamed(alias, excluding: entry) {
            report(String(format: text.aliasTakenFormat, owner))
            draft = savedAlias
            return
        }
        service.setAlias(alias, for: entry)
        draft = alias
        report(nil)
    }
}
