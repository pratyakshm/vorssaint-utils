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

    enum Part { case transfer, maintenance }
    let part: Part

    var body: some View {
        Group {
            switch part {
            case .transfer:
                VStack(alignment: .leading, spacing: DS.Space.small) { transferContent() }
                    .padding(.vertical, DS.Space.xSmall)
            case .maintenance:
                VStack(alignment: .leading, spacing: DS.Space.medium) { maintenanceContent() }
                    .padding(.vertical, DS.Space.xSmall)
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

    @ViewBuilder private func transferContent() -> some View {
        FlowLayoutLite(spacing: DS.Space.small) {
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
        }
        if exported == true {
            Text(backup.exported)
                .font(DS.Settings.caption)
                .foregroundStyle(DS.Settings.ink2)
        } else if exported == false {
            Text(backup.exportFailed)
                .font(DS.Settings.caption)
                .foregroundStyle(DS.Settings.warn)
        }
        if importFailed {
            Text(backup.invalidFile)
                .font(DS.Settings.caption)
                .foregroundStyle(DS.Settings.warn)
        }
    }

    @ViewBuilder private func maintenanceContent() -> some View {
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
