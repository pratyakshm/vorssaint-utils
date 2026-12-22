// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreBluetooth
import Foundation
import IOBluetooth

/// Decides once whether the OnePlus Buds tab belongs in this Mac's panel.
///
/// The visibility key starts unset, which hides the tab. Finding paired buds
/// sets it, so the tab stays from then on; the switch in Settings writes the
/// same key, so either explicit choice ends the search for good.
enum OnePlusBudsPresence {
    private static var checking = false

    /// Main thread; called as the panel opens. Never prompts: it reads the
    /// audio devices the mixer already lists, and the paired devices only when
    /// Bluetooth access was granted earlier.
    static func check() {
        #if VORSSAINT_DEVELOPMENT
        // The snapshot probe writes nothing to preferences.
        guard PanelLayout.snapshotForcedSection == nil else { return }
        #endif
        guard !checking, UserDefaults.standard.object(forKey: DefaultsKey.panelShowBuds) == nil else { return }
        if AppVolumeMixer.shared.outputDevices.contains(where: { OnePlusBudsProtocol.isBuds(name: $0.name) }) {
            remember()
            return
        }
        guard CBManager.authorization == .allowedAlways else { return }
        checking = true
        // Reading paired devices is a synchronous Bluetooth request.
        DispatchQueue.global(qos: .utility).async {
            let found = pairedBuds() != nil
            DispatchQueue.main.async {
                checking = false
                if found { remember() }
            }
        }
    }

    /// Off the main thread, and only with Bluetooth access granted.
    static func pairedBuds() -> IOBluetoothDevice? {
        let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        return devices.first { OnePlusBudsProtocol.isBuds(name: $0.name ?? "") }
    }

    /// A choice made in Settings while the search ran wins.
    private static func remember() {
        guard UserDefaults.standard.object(forKey: DefaultsKey.panelShowBuds) == nil else { return }
        UserDefaults.standard.set(true, forKey: DefaultsKey.panelShowBuds)
    }
}
