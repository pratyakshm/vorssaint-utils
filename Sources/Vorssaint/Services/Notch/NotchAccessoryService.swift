// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine
import CoreBluetooth

/// The system monitor remains the only battery sampler. Native connection
/// notifications report an actual connection, independently of missing readings.
final class NotchAccessoryService: NSObject {
    static let shared = NotchAccessoryService()
    private var subscription: AnyCancellable?
    private let connectionMonitor = NotchAccessoryConnectionMonitor()
    private var batteryState = NotchAccessoryBatteryState()
    private var active = false
    /// Every accessory is announced, not only the OnePlus buds.
    private var announcesAll = false
    private var activationTime: TimeInterval = 0
    private var generation = UUID()
    private var pending: [(notice: NotchNotice, device: String, expiresAt: Date)] = []
    private var noticeWork: DispatchWorkItem?
    private var budsReading: AnyCancellable?
    private override init() { super.init() }

    func syncWithPreferences() {
        let all = NotchAccessorySupport.isEnabled()
        // For the buds alone this must not be what asks for Bluetooth access;
        // their tab does that.
        guard all || (NotchAccessorySupport.announcesBuds() && CBManager.authorization == .allowedAlways)
        else { stop(); return }
        if active, all != announcesAll { stop() }
        guard !active else { return }
        active = true
        announcesAll = all
        activationTime = ProcessInfo.processInfo.systemUptime
        generation = UUID()
        let currentGeneration = generation
        // The baseline is silent, including devices that were already low
        // before the user enabled this feature. Connection baselines are
        // rebuilt silently after lock/sleep; battery episodes survive both.
        connectionMonitor.start { [weak self] event in
            guard let self, self.active, self.generation == currentGeneration,
                  NotchSupport.routes(.accessory) else { return }
            self.handleConnection(event)
        }
        guard all else { return }
        subscription = SystemMonitor.shared.$snapshot.map(\.peripheralBatterySample)
            .removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] sample in
                guard let self, self.active, self.generation == currentGeneration,
                      NotchAccessorySupport.isEnabled() else { return }
                self.pending.removeAll { queued in
                    queued.notice.level != nil && sample.devices.contains { device in
                        self.batteryState.isFresh(device, in: sample, observedAfter: self.activationTime)
                            && device.name == queued.device
                            && device.percent >= NotchAccessorySupport.recoveryThreshold
                    }
                }
                let text = FeatureStrings.notchActivities(L10n.shared.language)
                for device in self.batteryState.consume(sample, observedAfter: self.activationTime) {
                    self.enqueue(NotchNotice(event: .accessory, title: device.name,
                        detail: text.lowBattery + " · \(device.percent)%",
                        symbol: NotchAccessorySupport.symbol(for: device.kind, name: device.name),
                        level: Double(device.percent) / 100), device: device.name)
                }
            }
        SystemMonitor.shared.setNotchAccessoryMonitoring(true)
    }

    func stop() {
        batteryState = NotchAccessoryBatteryState()
        suspend()
    }

    func suspend() {
        guard active else { return }
        active = false
        generation = UUID()
        subscription = nil
        connectionMonitor.stop()
        noticeWork?.cancel(); noticeWork = nil
        budsReading = nil
        pending.removeAll()
        SystemMonitor.shared.setNotchAccessoryMonitoring(false)
    }

    private func handleConnection(_ event: NotchAccessoryConnectionEvent) {
        let text = FeatureStrings.notchActivities(L10n.shared.language)
        switch event {
        case let .connected(name, majorClass, minorClass):
            let symbol = NotchAccessorySupport.symbol(name: name, majorClass: majorClass, minorClass: minorClass)
            if OnePlusBudsProtocol.isBuds(name: name) {
                showBuds(NotchNotice(event: .accessory, title: text.connected, detail: name, symbol: symbol,
                                     buds: NotchBudsContent(connected: true)), device: name)
                followBudsReading()
                return
            }
            guard NotchAccessorySupport.isEnabled() else { return }
            // The status stays short beside its icon, so the name gets a
            // whole wing to itself before it has to be shortened.
            self.enqueue(NotchNotice(event: .accessory, title: text.connected, detail: name, symbol: symbol),
                         device: name)
        case let .disconnected(name):
            guard let name else { return }
            pending.removeAll { $0.device == name }
            guard OnePlusBudsProtocol.isBuds(name: name) else { return }
            budsReading = nil
            showBuds(NotchNotice(event: .accessory, title: text.disconnected, detail: name, symbol: "earbuds",
                                 buds: NotchBudsContent(connected: false)), device: name)
        }
    }

    /// Shown at once, over the buds' own earlier card: taking them out and
    /// putting them back must not play through a queue.
    private func showBuds(_ notice: NotchNotice, device: String) {
        pending.removeAll { $0.device == device }
        pending.insert((notice, device, Date().addingTimeInterval(8)), at: 0)
        noticeWork?.cancel()
        presentNext()
    }

    private func followBudsReading() {
        budsReading = OnePlusBudsService.shared.$batteries
            .compactMap { [$0.left?.level, $0.right?.level].compactMap { $0 }.min() }
            .receive(on: DispatchQueue.main)
            .sink { NotchService.shared.updateBudsNotice(battery: $0) }
        OnePlusBudsService.shared.readOnConnection()
    }

    private func enqueue(_ notice: NotchNotice, device: String) {
        if pending.count >= 8 { pending.removeFirst() }
        pending.append((notice, device, Date().addingTimeInterval(30)))
        if noticeWork == nil { presentNext() }
    }

    private func presentNext() {
        noticeWork = nil
        pending.removeAll { $0.expiresAt <= Date() }
        guard active, NotchSupport.routes(.accessory), let first = pending.first else { return }
        let notch = NotchService.shared
        let shown = !notch.expanded && notch.captureControls == nil && notch.show(first.notice)
        if shown { pending.removeFirst() }
        let work = DispatchWorkItem { [weak self] in self?.presentNext() }
        noticeWork = work
        // Refused, it only waits for what is on screen to leave.
        DispatchQueue.main.asyncAfter(deadline: .now() + (shown ? NotchEvent.accessory.duration + 0.1 : 0.5), execute: work)
    }
}
