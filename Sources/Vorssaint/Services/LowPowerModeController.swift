// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Reads and toggles macOS Low Power Mode. State comes from `ProcessInfo` and
/// its power-state notification; nothing polls. Writing goes through
/// `sudo -n pmset -a lowpowermode`, which needs a one-time NOPASSWD rule that
/// the first toggle installs behind a single admin prompt.
final class LowPowerModeController: ObservableObject {
    static let shared = LowPowerModeController()

    @Published private(set) var isEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
    /// True after an install or toggle failed; cleared by the next attempt.
    @Published private(set) var failed = false
    @Published private(set) var busy = false

    private var observer: NSObjectProtocol?

    private init() {
        observer = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refresh()
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    private func refresh() {
        let value = ProcessInfo.processInfo.isLowPowerModeEnabled
        if value != isEnabled { isEnabled = value }
    }

    #if VORSSAINT_DEVELOPMENT
    /// Dev snapshot probe only: shows a state without calling `pmset`.
    func applySnapshotPreview(enabled: Bool) {
        isEnabled = enabled
        failed = false
    }
    #endif

    /// Flips Low Power Mode. Call from the main thread.
    func toggle() {
        guard !busy else { return }
        busy = true
        failed = false
        let target = !isEnabled
        let prompt = FeatureStrings.lowPower(L10n.shared.language).adminPrompt
        DispatchQueue.global(qos: .userInitiated).async {
            if Sudoers.setLowPowerMode(target) {
                self.finish(ok: true)
                return
            }
            // No rule yet (or it stopped working): install once, then retry.
            Sudoers.installLowPower(prompt: prompt) { installed in
                self.finish(ok: installed && Sudoers.setLowPowerMode(target))
            }
        }
    }

    private func finish(ok: Bool) {
        DispatchQueue.main.async {
            self.busy = false
            self.failed = !ok
            self.refresh()
        }
    }
}
