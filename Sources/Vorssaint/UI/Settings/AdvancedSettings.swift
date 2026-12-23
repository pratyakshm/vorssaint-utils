// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Advanced page: a clean way to reset every permission the app holds, and a
/// full self-uninstall. Both actions are confirmation-gated and scoped entirely
/// to this app (see `SelfUninstall`).
struct AdvancedSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @State private var showClearConfirm = false
    @State private var showUninstallConfirm = false
    @State private var uninstallFailed = false
    @State private var uninstallFailedBody = ""
    @State private var working = false
    @State private var cleared: Bool?
    @State private var exported: Bool?
    @State private var importFailed = false
    @State private var pendingImport: [String: Any]?
    @State private var showImportConfirm = false
    @State private var showConfigFileConfirm = false

    private var backup: BackupFeatureStrings {
        FeatureStrings.backup(l10n.language)
    }

    enum Part { case all, transfer, maintenance }
    var part: Part = .all

    var body: some View {
        Group {
            switch part {
            case .transfer:
                VStack(alignment: .leading, spacing: DS.Space.small) { transferContent(plain: true) }
                    .padding(.vertical, DS.Space.xSmall)
            case .maintenance:
                VStack(alignment: .leading, spacing: DS.Space.medium) { maintenanceContent(plain: true) }
                    .padding(.vertical, DS.Space.xSmall)
            case .all:
                Form {
                    transfer
                    maintenance
                }.formStyle(.grouped)
            }
        }
        .alert(l10n.s.advancedClearConfirmTitle, isPresented: $showClearConfirm) {
            Button(l10n.s.uninstallerCancel, role: .cancel) {}
            Button(l10n.s.advancedClearButton, role: .destructive) {
                working = true
                cleared = nil
                SelfUninstall.clearPermissions { succeeded in
                    working = false
                    cleared = succeeded
                }
            }
        } message: {
            Text(l10n.s.advancedClearConfirmBody)
        }
        .alert(l10n.s.advancedUninstallConfirmTitle, isPresented: $showUninstallConfirm) {
            Button(l10n.s.uninstallerCancel, role: .cancel) {}
            Button(l10n.s.advancedUninstallButton, role: .destructive) {
                working = true
                SelfUninstall.uninstallCompletely { body in
                    working = false
                    uninstallFailedBody = body
                    // Stopping leaves the Mac exactly as it was, so the only
                    // thing left to do is say so: the button going quiet on
                    // its own reads as the app ignoring the request.
                    uninstallFailed = true
                }
            }
        } message: {
            Text(l10n.s.advancedUninstallConfirmBody)
        }
        .alert(l10n.s.advancedUninstallFailedTitle, isPresented: $uninstallFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(uninstallFailedBody)
        }
        .alert(backup.importConfirmTitle, isPresented: $showImportConfirm) {
            Button(l10n.s.uninstallerCancel, role: .cancel) { pendingImport = nil }
            Button(backup.importAction) {
                if let pendingImport {
                    SettingsBackup.applyAndRelaunch(settings: pendingImport)
                }
            }
        } message: {
            let body = SettingsBackupSupport.omitsDynamicIslandSettings(pendingImport ?? [:])
                ? backup.importMissingIslandBody : backup.importConfirmBody
            if FileManager.default.fileExists(atPath: SettingsBackup.configFileURL.path) {
                Text(body + "\n\n" + backup.importConfigFileNotice)
            } else {
                Text(body)
            }
        }
        .alert(backup.configFileConfirmTitle, isPresented: $showConfigFileConfirm) {
            Button(l10n.s.uninstallerCancel, role: .cancel) {}
            Button(backup.configFileAction) {
                exported = SettingsBackup.writeConfigFile()
            }
        } message: {
            // The path names the folder XDG_CONFIG_HOME selected, so a user
            // can tell which file a dotfiles manager will see change.
            Text(String(format: backup.configFileConfirmFormat,
                        (SettingsBackup.configFileURL.path as NSString).abbreviatingWithTildeInPath))
        }
    }

    private var transfer: some View {
        Section(backup.title) {
            transferContent(plain: false)
        }
    }

    @ViewBuilder private func transferContent(plain: Bool) -> some View {
        FlowLayoutLite(spacing: DS.Space.small) {
            if plain {
                Button(backup.exportButton) {
                    importFailed = false
                    exported = SettingsBackup.runExportPanel()
                }
                .buttonStyle(SettingsQuietStyle())
                Button(backup.importButton) {
                    exported = nil
                    importFailed = false
                    guard let url = SettingsBackup.runImportPanel() else { return }
                    if let settings = SettingsBackup.readSettings(at: url) {
                        pendingImport = settings
                        showImportConfirm = true
                    } else {
                        importFailed = true
                    }
                }
                .buttonStyle(SettingsQuietStyle())
                Button(backup.configFileButton) {
                    exported = nil
                    importFailed = false
                    showConfigFileConfirm = true
                }
                .buttonStyle(SettingsQuietStyle())
            } else {
                Button {
                    importFailed = false
                    exported = SettingsBackup.runExportPanel()
                } label: {
                    Label(backup.exportButton, systemImage: "square.and.arrow.up")
                }
                Button {
                    exported = nil
                    importFailed = false
                    guard let url = SettingsBackup.runImportPanel() else { return }
                    if let settings = SettingsBackup.readSettings(at: url) {
                        pendingImport = settings
                        showImportConfirm = true
                    } else {
                        importFailed = true
                    }
                } label: {
                    Label(backup.importButton, systemImage: "square.and.arrow.down")
                }
                Button {
                    exported = nil
                    importFailed = false
                    showConfigFileConfirm = true
                } label: {
                    Label(backup.configFileButton, systemImage: "doc.badge.gearshape")
                }
            }
        }
        if exported == true {
            Text(backup.exported)
                .font(plain ? DS.Settings.caption : DS.Font.caption)
                .foregroundStyle(plain ? DS.Settings.ink2 : Color.green)
        } else if exported == false {
            Text(backup.exportFailed)
                .font(plain ? DS.Settings.caption : DS.Font.caption)
                .foregroundStyle(plain ? DS.Settings.warn : Color.orange)
        }
        if importFailed {
            Text(backup.invalidFile)
                .font(plain ? DS.Settings.caption : DS.Font.caption)
                .foregroundStyle(plain ? DS.Settings.warn : Color.orange)
        }
    }

    @ViewBuilder private var maintenance: some View {
        Section(l10n.s.advancedResetSection) {
            Button(role: .destructive) {
                showClearConfirm = true
            } label: {
                Label(l10n.s.advancedClearButton, systemImage: "lock.slash")
            }
            .disabled(working)
            if cleared == true {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text(l10n.s.advancedCleared).font(DS.Font.caption).foregroundStyle(.green)
                }
            } else if cleared == false {
                Text(l10n.s.advancedClearFailed)
                    .font(DS.Font.caption)
                    .foregroundStyle(.orange)
            }
        }

        Section(l10n.s.advancedUninstallSection) {
            Button(role: .destructive) {
                showUninstallConfirm = true
            } label: {
                Label(l10n.s.advancedUninstallButton, systemImage: "trash")
            }
            .disabled(working)
        }
    }

    @ViewBuilder private func maintenanceContent(plain: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            HStack(spacing: DS.Space.medium) {
                Text(l10n.s.advancedResetSection)
                    .font(DS.Settings.control)
                    .foregroundStyle(DS.Settings.ink)
                Spacer(minLength: 0)
                Button(l10n.s.advancedClearButton) { showClearConfirm = true }
                    .buttonStyle(SettingsQuietStyle())
                    .disabled(working)
            }
            if cleared == true {
                Text(l10n.s.advancedCleared).font(DS.Settings.caption).foregroundStyle(DS.Settings.ink2)
            } else if cleared == false {
                Text(l10n.s.advancedClearFailed).font(DS.Settings.caption).foregroundStyle(DS.Settings.warn)
            }
            HStack(spacing: DS.Space.medium) {
                Text(l10n.s.advancedUninstallSection)
                    .font(DS.Settings.control)
                    .foregroundStyle(DS.Settings.ink)
                Spacer(minLength: 0)
                Button(l10n.s.advancedUninstallButton) { showUninstallConfirm = true }
                    .buttonStyle(SettingsQuietStyle())
                    .disabled(working)
            }
        }
    }
}
