// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct ShelfSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var shelf = ShelfService.shared
    @AppStorage(DefaultsKey.shelfEnabled) private var enabled = false
    @AppStorage(DefaultsKey.shelfShortcutEnabled) private var shortcutEnabled = true
    @AppStorage(DefaultsKey.shelfShortcutAddsFinderSelection) private var shortcutAddsFinderSelection = false
    @AppStorage(DefaultsKey.shelfShakeToOpen) private var shake = true
    @AppStorage(DefaultsKey.shelfShiftToOpen) private var shiftToOpen = false
    @AppStorage(DefaultsKey.shelfDropZoneEnabled) private var dropZone = true
    @AppStorage(DefaultsKey.shelfDockPlacement) private var dockPlacement = ShelfDockPlacement.menuBar.rawValue
    @AppStorage(DefaultsKey.notchEnabled) private var islandEnabled = false
    @AppStorage(DefaultsKey.shelfEdgeDragEnabled) private var edgeDrag = false
    @AppStorage(DefaultsKey.shelfCloseAfterDrop) private var closeAfterDrop = false
    @AppStorage(DefaultsKey.shelfRemoveAfterDrop) private var removeAfterDrop = true
    @AppStorage(DefaultsKey.shelfClearOnClose) private var clearOnClose = false
    @AppStorage(DefaultsKey.notchShelf) private var opensInIsland = true
    @State private var showingAppPicker = false
    @State private var islandShowsFiles = NotchSupport.showsFiles()

    var body: some View {
        Form {
            Section {
                Toggle(l10n.s.shelfEnable, isOn: $enabled)
                    .onChange(of: enabled) { _, _ in
                        ShelfService.shared.syncWithPreferences()
                    }
                // Adding the Finder selection asks to control Finder, so the
                // promise only holds while that option is off.
                if !(shortcutEnabled && shortcutAddsFinderSelection) {
                    Label(l10n.s.shelfNoPermission, systemImage: "checkmark.shield")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if enabled {
                // Mirrors the island page's Files choice, which only matters while the island shows Files.
                if islandShowsFiles {
                    Section {
                        Picker(FeatureStrings.notchEditor(l10n.language).destinations, selection: $opensInIsland) {
                            Text(FeatureStrings.notch(l10n.language).title).tag(true)
                            Text(FeatureStrings.notchEditor(l10n.language).separate).tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section {
                    Toggle(l10n.s.shelfShortcutToggle, isOn: $shortcutEnabled)
                        .onChange(of: shortcutEnabled) { _, _ in
                            ShelfService.shared.syncHotkey()
                        }
                    ShortcutPreferenceRow(role: .shelf, isEnabled: shortcutEnabled) {
                        ShelfService.shared.syncHotkey()
                    }
                    if shortcutEnabled, shelf.hotkeyRegistrationFailed {
                        Text(l10n.s.shortcutUnavailable)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    if shortcutEnabled {
                        VStack(alignment: .leading, spacing: 3) {
                            Toggle(l10n.s.shelfShortcutFinderSelection, isOn: $shortcutAddsFinderSelection)
                            if shortcutAddsFinderSelection {
                                Text(l10n.s.cutPasteAutomationNote)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Toggle(l10n.s.shelfShakeToggle, isOn: $shake)
                        .onChange(of: shake) { _, _ in
                            ShelfService.shared.syncDragMonitor()
                        }
                    Toggle(l10n.s.shelfShiftToggle, isOn: $shiftToOpen)
                        .onChange(of: shiftToOpen) { _, _ in
                            ShelfService.shared.syncDragMonitor()
                        }
                    Toggle(l10n.s.shelfDropZoneToggle, isOn: $dropZone)
                        .onChange(of: dropZone) { _, _ in
                            ShelfService.shared.syncDragMonitor()
                        }
                    if dropZone {
                        Picker(l10n.s.shelfDockPlacement, selection: $dockPlacement) {
                            Text(l10n.s.shelfDockMenuBar).tag(ShelfDockPlacement.menuBar.rawValue)
                            Text(l10n.s.shelfDockTopCenter).tag(ShelfDockPlacement.topCenter.rawValue)
                        }
                        .disabled(islandOn)
                        .onChange(of: dockPlacement) { _, _ in
                            ShelfService.shared.syncDockedShelf()
                        }
                    }
                    Toggle(l10n.s.shelfEdgeToggle, isOn: $edgeDrag)
                        .onChange(of: edgeDrag) { _, _ in
                            ShelfService.shared.syncDragMonitor()
                        }
                    Button {
                        ShelfService.shared.summon()
                    } label: {
                        Label(l10n.s.shelfOpenNow, systemImage: "tray.and.arrow.down")
                    }
                }

                Section(l10n.s.shelfBehaviorTitle) {
                    Toggle(l10n.s.shelfCloseAfterDrop, isOn: $closeAfterDrop)
                    Toggle(l10n.s.shelfRemoveAfterDrop, isOn: $removeAfterDrop)
                    Toggle(l10n.s.shelfClearOnClose, isOn: $clearOnClose)
                }

                Section(l10n.s.shelfExclusionsTitle) {
                    if sortedExclusions.isEmpty {
                        Text(l10n.s.shelfExclusionsEmpty)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(sortedExclusions, id: \.self) { bundleID in
                            HStack(spacing: 9) {
                                Image(nsImage: InstalledApps.icon(for: bundleID))
                                    .resizable()
                                    .frame(width: 20, height: 20)
                                Text(InstalledApps.name(for: bundleID))
                                Spacer()
                                Button {
                                    shelf.removeAutomaticExclusion(bundleID)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Button {
                        showingAppPicker = true
                    } label: {
                        Label(l10n.s.autoQuitAddApp, systemImage: "plus")
                    }
                }
            }
        }
        .formStyle(.grouped)
        // The island can be switched on or its modules changed elsewhere while this page is open.
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)) { _ in
            islandShowsFiles = NotchSupport.showsFiles()
        }
        .sheet(isPresented: $showingAppPicker) {
            appPickerSheet
        }
    }

    private var islandOn: Bool {
        islandEnabled && NotchSupport.isEnabled()
    }

    private var sortedExclusions: [String] {
        shelf.automaticExclusions.sorted {
            InstalledApps.name(for: $0)
                .localizedCaseInsensitiveCompare(InstalledApps.name(for: $1)) == .orderedAscending
        }
    }

    private var appPickerSheet: some View {
        let excluded = Set(shelf.automaticExclusions)
        return AppPickerView {
            showingAppPicker = false
        } onSelect: { url in
            showingAppPicker = false
            guard let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
            shelf.addAutomaticExclusion(bundleID)
        } loadApps: {
            InstalledApps.installedBundleApplications(excluding: excluded)
        }
    }
}
