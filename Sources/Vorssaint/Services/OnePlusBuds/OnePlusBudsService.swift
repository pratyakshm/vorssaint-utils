// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Combine
import CoreBluetooth
import Foundation
import IOBluetooth
import IOKit

/// The buds' settings session behind the OnePlus Buds tab. Main thread only:
/// the panel calls in on it and CoreBluetooth calls back on it.
///
/// Nothing Bluetooth exists before the tab is first on screen, and nothing
/// polls: the state is read when the tab appears and after each change.
///
/// The connection is let go one minute after the tab leaves the screen. That is
/// safe with this protocol: it is a settings link apart from the audio one, the
/// buds keep what was set, and the next connection starts over with HELLO and
/// the first sequence number. The minute keeps a quick reopen instant.
final class OnePlusBudsService: NSObject, ObservableObject {
    typealias Codec = OnePlusBudsProtocol

    static let shared = OnePlusBudsService()

    enum Phase {
        case idle, bluetoothOff, denied, notConnected, connecting, connected
    }

    @Published private(set) var phase = Phase.idle
    @Published private(set) var batteries = Codec.Batteries()
    @Published private(set) var noise = Codec.NoiseState()
    /// The strength cancellation starts with, kept while another mode is on.
    @Published private(set) var strength = Codec.Strength.high
    /// The buds refused a mode because one of them is not being worn.
    @Published private(set) var needsBothInEar = false
    @Published private(set) var presetID: UInt8?
    @Published private(set) var presets: [Codec.Preset] = []
    /// Every preset these buds have reported as theirs. They do not list their
    /// built-in ones, so without this a preset could be left but not chosen again.
    @Published private(set) var seenPresetIDs: Set<UInt8> = Set(
        (UserDefaults.standard.array(forKey: DefaultsKey.budsSeenPresets) as? [Int] ?? [])
            .compactMap { UInt8(exactly: $0) })
    @Published private(set) var customGains = Codec.defaultCustomGains
    @Published private(set) var dualConnection = false
    @Published private(set) var gameMode = false

    private enum Request {
        case battery, noise, features, preset, presets
        case setNoise(Codec.NoiseState)
        case setFeature(Codec.Feature, Bool)
        case setPreset(UInt8)
        case savePreset([Int])
    }

    private struct Frame {
        let request: Request
        let sequence: UInt8
        let bytes: [UInt8]
    }

    /// What the buds last reported or accepted: where a refused change goes back to.
    private struct Confirmed {
        var noise = Codec.NoiseState()
        var strength = Codec.Strength.high
        var presetID: UInt8?
        var gains = Codec.defaultCustomGains
        var features: [Codec.Feature: Bool] = [:]
    }

    private static let replyTimeout: TimeInterval = 2
    private static let connectTimeout: TimeInterval = 12
    private static let releaseDelay: TimeInterval = 60

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var sawHello = false
    private var sequence = Codec.firstSequence
    private var queue: [Frame] = []
    private var waiting: Frame?
    private var confirmed = Confirmed()
    /// The tab's pages on screen: during a page change two can overlap.
    private var viewers: Set<UUID> = []
    private var visible: Bool { !viewers.isEmpty }
    private var openingDevice = false
    /// Takes the first charge the buds report after joining this Mac, never
    /// one kept from an earlier session.
    private var onFirstCharge: ((Int) -> Void)?
    private var replyTimer: DispatchWorkItem?
    private var connectTimer: DispatchWorkItem?
    private var releaseTimer: DispatchWorkItem?
    /// Set by the snapshot preview, which never touches Bluetooth.
    private var isPreview = false

    private override init() { super.init() }

    /// Whether there is a reading to keep on screen while reconnecting.
    var hasReading: Bool { batteries.left != nil || batteries.right != nil }

    // MARK: Lifecycle

    /// One page of the tab came on screen or left it.
    func setVisible(_ shown: Bool, viewer: UUID) {
        guard !isPreview else { return }
        let wasVisible = visible
        if shown { viewers.insert(viewer) } else { viewers.remove(viewer) }
        guard visible != wasVisible else { return }
        releaseTimer?.cancel()
        releaseTimer = nil
        if visible {
            needsBothInEar = false
            resume()
        } else if peripheral != nil {
            releaseTimer = after(Self.releaseDelay) { [weak self] in self?.release() }
        }
    }

    /// The Connect action. Buds that are paired but not on this Mac are asked
    /// to connect first, as the Bluetooth menu would.
    func connect() {
        guard !isPreview, let central, central.state == .poweredOn else { return }
        openSession()
        guard phase == .notConnected, !openingDevice else { return }
        openingDevice = true
        phase = .connecting
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let opened = OnePlusBudsPresence.pairedBuds()?.openConnection() == kIOReturnSuccess
            // The settings service shows up a moment after the connection.
            DispatchQueue.main.asyncAfter(deadline: .now() + (opened ? 2 : 0)) {
                guard let self else { return }
                self.openingDevice = false
                guard self.phase == .connecting, self.peripheral == nil else { return }
                self.phase = .notConnected
                if opened, self.visible { self.openSession() }
            }
        }
    }

    /// Reads the buds as they join this Mac, for the island's card, and hands
    /// over the charge of the bud that runs out first. Their settings service
    /// shows up a moment after the audio one, so this keeps asking for a
    /// while. False, and no prompt, without Bluetooth access.
    func readOnConnection(onCharge: @escaping (Int) -> Void) -> Bool {
        guard !isPreview, CBManager.authorization == .allowedAlways else { return false }
        onFirstCharge = onCharge
        let viewer = UUID()
        setVisible(true, viewer: viewer)
        for delay in [0.3, 0.7, 1.2, 1.8, 2.5, 3.3, 4.2, 5.2] {
            _ = after(delay) { [weak self] in
                guard let self, self.visible, self.onFirstCharge != nil else { return }
                if self.sawHello {
                    self.refresh()
                } else if self.phase == .notConnected || self.phase == .idle {
                    self.openSession()
                }
            }
        }
        _ = after(8) { [weak self] in self?.setVisible(false, viewer: viewer) }
        return true
    }

    /// The buds left again before they answered.
    func stopReadingOnConnection() { onFirstCharge = nil }

    private func resume() {
        guard let central else {
            // The first time, this is where macOS asks for Bluetooth access.
            phase = .connecting
            self.central = CBCentralManager(delegate: self, queue: .main,
                                            options: [CBCentralManagerOptionShowPowerAlertKey: false])
            return
        }
        guard central.state == .poweredOn else {
            showUnavailable(central.state)
            return
        }
        if sawHello, peripheral?.state == .connected {
            refresh()
        } else if phase != .connecting {
            openSession()
        }
    }

    private func openSession() {
        guard let central, central.state == .poweredOn, peripheral == nil else { return }
        guard let found = central.retrieveConnectedPeripherals(withServices: [CBUUID(string: Codec.serviceUUID)]).first else {
            markNotConnected()
            return
        }
        resetSession()
        peripheral = found
        found.delegate = self
        phase = .connecting
        // CoreBluetooth never gives up on its own.
        connectTimer = after(Self.connectTimeout) { [weak self] in self?.dropConnection() }
        central.connect(found, options: nil)
    }

    private func release() {
        dropConnection()
        if phase == .notConnected { phase = .idle }
    }

    private func dropConnection() {
        let dropped = peripheral
        let readings = batteries
        markNotConnected()
        // Kept for the next open, which shows it dimmed until the refresh lands.
        batteries = visible ? Codec.Batteries() : readings
        if let dropped, central?.state == .poweredOn { central?.cancelPeripheralConnection(dropped) }
    }

    private func markNotConnected() {
        resetSession()
        peripheral?.delegate = nil
        peripheral = nil
        batteries = Codec.Batteries()
        phase = .notConnected
    }

    private func resetSession() {
        for timer in [replyTimer, connectTimer, releaseTimer] { timer?.cancel() }
        replyTimer = nil
        connectTimer = nil
        releaseTimer = nil
        writeCharacteristic = nil
        sawHello = false
        sequence = Codec.firstSequence
        queue.removeAll()
        waiting = nil
        // A change that never got its answer was not made as far as we know.
        revertNoise()
        presetID = confirmed.presetID
        customGains = confirmed.gains
        revert(.dualConnection)
        revert(.gameMode)
    }

    private func showUnavailable(_ state: CBManagerState) {
        switch state {
        case .poweredOff, .unsupported:
            markNotConnected()
            phase = .bluetoothOff
        case .unauthorized:
            markNotConnected()
            phase = .denied
        default:
            markNotConnected()
            phase = .connecting
        }
    }

    // MARK: Changes

    /// Each shows at once; the reply, or the read that follows, settles it.
    func setNoiseMode(_ mode: Codec.NoiseMode) {
        noise = Codec.NoiseState(mode: mode, strength: mode == .cancellation ? strength : nil)
        sendNoise()
    }

    func setStrength(_ level: Codec.Strength) {
        guard level != strength, noise.mode == .cancellation else { return }
        strength = level
        noise.strength = level
        sendNoise()
    }

    private func sendNoise() {
        needsBothInEar = false
        guard canSend, let mode = noise.mode else { return }
        enqueue(.setNoise(noise), Codec.Command.setNoise, Codec.noisePayload(mode, strength: strength))
        enqueue(.noise, Codec.Command.noise, Codec.noiseQuery)
        sendNext()
    }

    func selectPreset(_ id: UInt8) {
        guard id != presetID else { return }
        presetID = id
        guard canSend else { return }
        enqueue(.setPreset(id), Codec.Command.setPreset, [id])
        enqueue(.preset, Codec.Command.preset)
        sendNext()
    }

    /// Writes the custom preset and switches to it.
    func saveCustomGains(_ gains: [Int]) {
        customGains = gains.map(Codec.clamped)
        presetID = Codec.customPresetID
        guard canSend else { return }
        enqueue(.savePreset(customGains), Codec.Command.savePreset, Codec.customPresetPayload(gains: customGains))
        enqueue(.setPreset(Codec.customPresetID), Codec.Command.setPreset, [Codec.customPresetID])
        enqueue(.presets, Codec.Command.presets, Codec.presetsQuery)
        sendNext()
    }

    func setFeature(_ feature: Codec.Feature, on: Bool) {
        show(feature, on)
        guard canSend else { return }
        enqueue(.setFeature(feature, on), Codec.Command.setFeature, [feature.rawValue, on ? 0x01 : 0x00])
        enqueue(.features, Codec.Command.features, [0x01, feature.rawValue])
        sendNext()
    }

    // MARK: Queue

    private var canSend: Bool { !isPreview && sawHello }

    private func refresh() {
        // A read already on its way answers this one too.
        guard waiting == nil, queue.isEmpty else { return }
        enqueue(.battery, Codec.Command.battery)
        enqueue(.noise, Codec.Command.noise, Codec.noiseQuery)
        enqueue(.preset, Codec.Command.preset)
        enqueue(.presets, Codec.Command.presets, Codec.presetsQuery)
        enqueue(.features, Codec.Command.features, Codec.featuresQuery)
        sendNext()
    }

    private func enqueue(_ request: Request, _ command: UInt16, _ payload: [UInt8] = []) {
        queue.append(Frame(request: request, sequence: sequence,
                           bytes: Codec.packet(command: command, sequence: sequence, payload: payload)))
        sequence &+= 1
    }

    /// One request at a time. A reply can be lost, so each wait has an end.
    private func sendNext() {
        guard sawHello, waiting == nil, !queue.isEmpty, let writeCharacteristic, let peripheral else { return }
        let frame = queue.removeFirst()
        waiting = frame
        replyTimer = after(Self.replyTimeout) { [weak self] in
            guard let self, let frame = self.waiting else { return }
            self.waiting = nil
            self.settle(frame.request, body: nil)
            self.sendNext()
        }
        peripheral.writeValue(Data(frame.bytes), for: writeCharacteristic, type: .withoutResponse)
    }

    private func after(_ delay: TimeInterval, _ work: @escaping () -> Void) -> DispatchWorkItem {
        let item = DispatchWorkItem(block: work)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        return item
    }

    private func receive(_ bytes: [UInt8]) {
        guard let command = Codec.command(of: bytes) else { return }
        if command == Codec.Command.helloReply, !sawHello {
            sawHello = true
            connectTimer?.cancel()
            connectTimer = nil
            phase = .connected
            refresh()
            return
        }
        // HELLO has a sequence number of its own, so a repeated answer to it
        // can match a request's; the command tells them apart.
        guard let frame = waiting, Codec.sequence(of: bytes) == frame.sequence,
              let sent = Codec.command(of: frame.bytes), command == Codec.Command.reply(to: sent) else { return }
        replyTimer?.cancel()
        replyTimer = nil
        waiting = nil
        settle(frame.request, body: Codec.payload(of: bytes))
        sendNext()
    }

    /// `body` is nil when the request got no usable reply. While a newer change
    /// of the same kind waits in the queue, an older answer stays off screen.
    private func settle(_ request: Request, body: [UInt8]?) {
        switch request {
        case .battery:
            guard let reading = body.flatMap(Codec.batteries) else { return }
            if reading != batteries { batteries = reading }
            if let onFirstCharge, let level = [reading.left?.level, reading.right?.level].compactMap({ $0 }).min() {
                self.onFirstCharge = nil
                onFirstCharge(level)
            }
        case .noise:
            if let state = body.flatMap(Codec.noiseState) {
                confirm(state)
            }
            if !queuesNoise { revertNoise() }
        case .setNoise(let state):
            // Silence is not a refusal; the read that follows decides.
            guard let body else { return }
            if Codec.accepted(body) {
                confirm(state)
            } else if !queuesNoise {
                needsBothInEar = true
                revertNoise()
            }
        case .preset:
            if let id = body.flatMap(Codec.presetID) {
                confirmed.presetID = id
                remember(id)
            }
            if !queuesPreset { presetID = confirmed.presetID }
        case .setPreset(let id):
            if let body, Codec.accepted(body) { confirmed.presetID = id }
            if !queuesPreset { presetID = confirmed.presetID }
        case .savePreset(let gains):
            if let body, Codec.accepted(body) { confirmed.gains = gains }
            if !queuesSave { customGains = confirmed.gains }
        case .presets:
            guard let body else { return }
            let list = Codec.presets(body)
            if !list.isEmpty { presets = list }
            guard let custom = list.first(where: { $0.id == Codec.customPresetID }),
                  custom.gains.count == Codec.eqBands.count else { return }
            confirmed.gains = custom.gains.map(Codec.clamped)
            if !queuesSave { customGains = confirmed.gains }
        case .features:
            let values = body.map(Codec.features) ?? [:]
            confirmed.features.merge(values) { $1 }
            for feature in values.keys where !queuesChange(of: feature) { revert(feature) }
        case .setFeature(let feature, let on):
            if let body, Codec.accepted(body) { confirmed.features[feature] = on }
            if !queuesChange(of: feature) { revert(feature) }
        }
    }

    private var queuesNoise: Bool {
        queue.contains { if case .setNoise = $0.request { return true } else { return false } }
    }

    private var queuesPreset: Bool {
        queue.contains { if case .setPreset = $0.request { return true } else { return false } }
    }

    private var queuesSave: Bool {
        queue.contains { if case .savePreset = $0.request { return true } else { return false } }
    }

    private func queuesChange(of feature: Codec.Feature) -> Bool {
        queue.contains { if case .setFeature(feature, _) = $0.request { return true } else { return false } }
    }

    private func confirm(_ state: Codec.NoiseState) {
        confirmed.noise = state
        if let level = state.strength { confirmed.strength = level }
    }

    private func remember(_ id: UInt8) {
        guard seenPresetIDs.insert(id).inserted else { return }
        UserDefaults.standard.set(seenPresetIDs.map { Int($0) }.sorted(), forKey: DefaultsKey.budsSeenPresets)
    }

    private func revertNoise() {
        if noise != confirmed.noise { noise = confirmed.noise }
        if strength != confirmed.strength { strength = confirmed.strength }
    }

    private func revert(_ feature: Codec.Feature) {
        show(feature, confirmed.features[feature] ?? false)
    }

    private func show(_ feature: Codec.Feature, _ on: Bool) {
        switch feature {
        case .dualConnection: if dualConnection != on { dualConnection = on }
        case .gameMode: if gameMode != on { gameMode = on }
        }
    }

    #if VORSSAINT_DEVELOPMENT
    /// Dev snapshot probe only: believable values with no Bluetooth at all.
    func applySnapshotPreview() {
        isPreview = true
        phase = .connected
        batteries = Codec.Batteries(left: Codec.Battery(level: 85, charging: false),
                                    right: Codec.Battery(level: 80, charging: true),
                                    caseBattery: Codec.Battery(level: 60, charging: false))
        noise = Codec.NoiseState(mode: .cancellation, strength: .mid)
        strength = .mid
        needsBothInEar = false
        presets = [Codec.Preset(id: Codec.customPresetID, name: Codec.customPresetName, gains: Codec.defaultCustomGains)]
        presetID = Codec.customPresetID
        customGains = Codec.defaultCustomGains
        dualConnection = true
        gameMode = false
    }
    #endif
}

extension OnePlusBudsService: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state == .poweredOn else {
            showUnavailable(central.state)
            return
        }
        if peripheral == nil { phase = .idle }
        if visible { resume() }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === self.peripheral else { return }
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard peripheral === self.peripheral else { return }
        markNotConnected()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard peripheral === self.peripheral else { return }
        markNotConnected()
    }
}

extension OnePlusBudsService: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard peripheral === self.peripheral else { return }
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    /// Replies can arrive on more than one service, so every notifying
    /// characteristic is subscribed. HELLO repeats per service until answered.
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard peripheral === self.peripheral else { return }
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid.uuidString == Codec.writeUUID { writeCharacteristic = characteristic }
            if characteristic.properties.contains(.notify) || characteristic.properties.contains(.indicate) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        guard let writeCharacteristic, !sawHello else { return }
        peripheral.writeValue(Data(Codec.hello), for: writeCharacteristic, type: .withoutResponse)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === self.peripheral, let value = characteristic.value else { return }
        receive([UInt8](value))
    }
}
