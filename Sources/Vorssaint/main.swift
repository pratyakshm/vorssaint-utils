// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

// Select backup mode before cleanup and diagnostic arguments can act. Invalid
// backup commands must leave files, input mappings and recovery journals alone.
if let command = SettingsBackupSupport.command(in: CommandLine.arguments) {
    SettingsBackup.runCommandAndExit(command)
}

SuperKeyMappingGuard.runIfRequestedAndExit()
#if VORSSAINT_DEVELOPMENT
// Ahead of the launch steps below: they may write preferences or restore input
// settings that belong to the installed Developer app running beside the probe.
SettingsSnapshotProbe.runIfRequestedAndExit()
#endif
Defaults.register()
let configuredFeatureKeys = SettingsBackup.applyConfigFileAtLaunch()
NotchControlItem.keyboardLightIsSupported = { BrightnessService.keyboardLightIsSupported }
MouseAccelerationGuard.runIfRequestedAndExit()
MouseAccelerationService.recoverPendingAtLaunch()

if CommandLine.arguments.contains("--selftest") {
    SelfTest.runAndExit()
}
if CommandLine.arguments.contains("--sensors") {
    SensorDump.runAndExit()
}
if CommandLine.arguments.contains("--uninstall") {
    Uninstaller.runAndExit()
}

#if VORSSAINT_DEVELOPMENT
// A probe mode on its own would otherwise launch the whole app, and TCC kills
// that from a shell whose host app lacks a Bluetooth usage description. The
// commands above come first, so `--selftest` beside a probe mode runs the
// selftest, not the probe.
let panelProbeModes: [(option: String, mode: PanelSnapshotProbe.Mode)] = [
    ("--panel-snapshot", .live), ("--panel-snapshot-active", .active), ("--panel-switch-frames", .switchFrames),
    ("--panel-switch-stalls", .switchStalls)
]
for (option, mode) in panelProbeModes {
    guard let flag = CommandLine.arguments.firstIndex(of: option) else { continue }
    guard CommandLine.arguments.indices.contains(flag + 1) else {
        print("PANEL SNAPSHOT FAILED: \(option) needs an output directory"); exit(1)
    }
    var look = PanelSnapshotProbe.Look.dark
    if let appearanceFlag = CommandLine.arguments.firstIndex(of: "--appearance") {
        let value = CommandLine.arguments.dropFirst(appearanceFlag + 1).first ?? ""
        guard let requested = PanelSnapshotProbe.Look(rawValue: value) else {
            print("PANEL SNAPSHOT FAILED: --appearance needs light or dark"); exit(1)
        }
        look = requested
    }
    PanelSnapshotProbe.runAndExit(outputDir: CommandLine.arguments[flag + 1], mode: mode, look: look)
}
if NotchPresentationProbe.isRequested(by: CommandLine.arguments) {
    NotchPresentationProbe.runAndExit()
}
#endif

let app = NSApplication.shared
let delegate = AppDelegate()
delegate.configuredFeatureKeys = configuredFeatureKeys
app.delegate = delegate
app.run()
