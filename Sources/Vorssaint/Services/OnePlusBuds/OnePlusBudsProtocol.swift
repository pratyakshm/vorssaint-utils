// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
//
// OPOv1 protocol work (service, framing, HELLO, commands and payloads) ported
// from "Cracking OPOv1", https://github.com/pratyakshm/earpods, by Aasheesh and
// pratyakshm, used under the MIT License. Its notice is in LICENSE-earpods.txt
// beside this file and ships in the app's resources.

import Foundation

/// Bytes only: builds and reads the buds' frames, with no Bluetooth and no
/// state. Every reader checks its bounds, so a short or damaged frame gives a
/// partial or empty reading and never traps.
///
/// Frame: AA, length, 00 00, command (LE), sequence, payload length (LE), payload.
/// A reply carries the request's command with the high bit set.
enum OnePlusBudsProtocol {
    static let serviceUUID = "0000079A-D102-11E1-9B23-00025B00A5A5"
    static let writeUUID = "0100079A-D102-11E1-9B23-00025B00A5A5"
    static let hello: [UInt8] = [0xAA, 0x07, 0x00, 0x00, 0x00, 0x01, 0x23, 0x00, 0x00, 0x12]
    static let firstSequence: UInt8 = 0x20

    enum Command {
        static let helloReply: UInt16 = 0x8100
        static let battery: UInt16 = 0x0106
        static let noise: UInt16 = 0x010C
        static let features: UInt16 = 0x010D
        static let preset: UInt16 = 0x010F
        static let presets: UInt16 = 0x0122
        static let setFeature: UInt16 = 0x0403
        static let setNoise: UInt16 = 0x0404
        static let setPreset: UInt16 = 0x0406
        static let savePreset: UInt16 = 0x0418

        static func reply(to command: UInt16) -> UInt16 { command | 0x8000 }
    }

    enum Feature: UInt8 {
        case dualConnection = 0x11
        case gameMode = 0x06
    }

    enum NoiseMode: CaseIterable {
        case cancellation, off, transparency
    }

    enum Strength: Int, CaseIterable {
        case auto, low, mid, high
    }

    /// `mode` is nil for a value the three choices cannot show (adaptive, or
    /// one this app does not know). `strength` comes with cancellation only.
    struct NoiseState: Equatable {
        var mode: NoiseMode?
        var strength: Strength?
    }

    struct Battery: Equatable {
        var level: Int
        var charging: Bool
    }

    struct Batteries: Equatable {
        var left: Battery?
        var right: Battery?
        var caseBattery: Battery?
    }

    struct Preset: Equatable, Identifiable {
        var id: UInt8
        var name: String
        var gains: [Int]
    }

    static let eqBands = [62, 250, 1000, 4000, 8000, 16000]
    static let gainRange = -6...6
    static let customPresetID: UInt8 = 4
    static let customPresetName = "Custom1"
    static let defaultCustomGains = [3, 4, 4, 2, 2, 4]

    // MARK: Requests

    static let noiseQuery: [UInt8] = [0x01, 0x01]
    static let presetsQuery: [UInt8] = [0x01, 0x05]
    static let featuresQuery: [UInt8] = [0x03, 0x11, 0x06, 0x04]

    static func packet(command: UInt16, sequence: UInt8, payload: [UInt8]) -> [UInt8] {
        var inner: [UInt8] = [
            UInt8(command & 0xFF), UInt8(command >> 8),
            sequence,
            UInt8(payload.count & 0xFF), UInt8((payload.count >> 8) & 0xFF),
        ]
        inner.append(contentsOf: payload)
        return [0xAA, UInt8(truncatingIfNeeded: inner.count + 2), 0x00, 0x00] + inner
    }

    static func noisePayload(_ mode: NoiseMode, strength: Strength) -> [UInt8] {
        switch mode {
        case .off: return [0x01, 0x01, 0x08, 0x00]
        case .transparency: return [0x01, 0x01, 0x00, 0x01]
        case .cancellation:
            switch strength {
            case .auto: return [0x01, 0x01, 0x80, 0x00]
            case .low: return [0x01, 0x01, 0x40, 0x00]
            case .mid: return [0x01, 0x01, 0x20, 0x00]
            case .high: return [0x01, 0x01, 0x10, 0x00]
            }
        }
    }

    static func customPresetPayload(gains: [Int]) -> [UInt8] {
        let bands = Array(zip(eqBands, gains))
        let name = Array(customPresetName.utf8)
        var payload: [UInt8] = [0x02, UInt8(bitPattern: Int8(gainRange.lowerBound)), UInt8(gainRange.upperBound),
                                customPresetID, UInt8(name.count)]
        payload.append(contentsOf: name)
        payload.append(UInt8(bands.count))
        for (frequency, gain) in bands {
            payload.append(UInt8(frequency & 0xFF))
            payload.append(UInt8((frequency >> 8) & 0xFF))
            payload.append(UInt8(bitPattern: Int8(clamped(gain))))
        }
        return payload
    }

    static func clamped(_ gain: Int) -> Int {
        min(gainRange.upperBound, max(gainRange.lowerBound, gain))
    }

    // MARK: Replies

    static func command(of bytes: [UInt8]) -> UInt16? {
        guard bytes.count >= 6, bytes[0] == 0xAA else { return nil }
        return UInt16(bytes[4]) | (UInt16(bytes[5]) << 8)
    }

    static func sequence(of bytes: [UInt8]) -> UInt8? {
        guard bytes.count >= 7, bytes[0] == 0xAA else { return nil }
        return bytes[6]
    }

    static func payload(of bytes: [UInt8]) -> [UInt8]? {
        guard bytes.count >= 9, bytes[0] == 0xAA else { return nil }
        let length = Int(bytes[7]) | (Int(bytes[8]) << 8)
        guard bytes.count >= 9 + length else { return nil }
        return Array(bytes[9..<(9 + length)])
    }

    /// Set commands answer with one status byte, zero for done.
    static func accepted(_ body: [UInt8]) -> Bool { body.first == 0 }

    /// Nil when the reply holds no noise entry at all.
    static func noiseState(_ body: [UInt8]) -> NoiseState? {
        guard let start = body.firstIndex(of: 0x01), start + 3 < body.count, body[start + 1] == 0x01 else { return nil }
        switch (body[start + 2], body[start + 3]) {
        case (0x08, 0x00): return NoiseState(mode: .off)
        case (0x00, 0x01): return NoiseState(mode: .transparency)
        case (0x80, 0x00): return NoiseState(mode: .cancellation, strength: .auto)
        case (0x40, 0x00): return NoiseState(mode: .cancellation, strength: .low)
        case (0x20, 0x00): return NoiseState(mode: .cancellation, strength: .mid)
        case (0x10, 0x00): return NoiseState(mode: .cancellation, strength: .high)
        default: return NoiseState()
        }
    }

    static func batteries(_ body: [UInt8]) -> Batteries? {
        guard let entries = pairs(body) else { return nil }
        var result = Batteries()
        for (index, raw) in entries {
            let battery = Battery(level: min(100, Int(raw & 0x7F)), charging: raw & 0x80 != 0)
            switch index {
            case 1: result.left = battery
            case 2: result.right = battery
            case 3: result.caseBattery = battery
            default: break
            }
        }
        return result
    }

    static func features(_ body: [UInt8]) -> [Feature: Bool] {
        var result: [Feature: Bool] = [:]
        for (id, value) in pairs(body) ?? [] {
            if let feature = Feature(rawValue: id) { result[feature] = value == 1 }
        }
        return result
    }

    static func presetID(_ body: [UInt8]) -> UInt8? {
        body.count >= 2 && body[0] == 0 ? body[1] : nil
    }

    /// The presets read before the first damaged entry, if any.
    static func presets(_ body: [UInt8]) -> [Preset] {
        guard body.count >= 2, body[0] == 0 else { return [] }
        var result: [Preset] = []
        var position = 2
        for _ in 0..<Int(body[1]) {
            // Lowest gain, highest gain, id and name length follow one lead byte.
            guard position + 5 <= body.count else { return result }
            let id = body[position + 3]
            let nameLength = Int(body[position + 4])
            position += 5
            guard position + nameLength < body.count else { return result }
            let name = String(bytes: body[position..<(position + nameLength)], encoding: .utf8) ?? ""
            position += nameLength
            let bandCount = Int(body[position])
            position += 1
            guard position + bandCount * 3 <= body.count else { return result }
            let gains = (0..<bandCount).map { Int(Int8(bitPattern: body[position + $0 * 3 + 2])) }
            position += bandCount * 3
            result.append(Preset(id: id, name: name, gains: gains))
        }
        return result
    }

    /// Status byte, count, then two bytes per entry.
    private static func pairs(_ body: [UInt8]) -> [(UInt8, UInt8)]? {
        guard body.count >= 2, body[0] == 0 else { return nil }
        let count = min(Int(body[1]), (body.count - 2) / 2)
        return (0..<count).map { (body[2 + $0 * 2], body[3 + $0 * 2]) }
    }

    // MARK: Device names

    /// Whether a Bluetooth or audio device name is a pair of OnePlus or OPPO
    /// buds, and not one of their phones, watches or TVs.
    static func isBuds(name: String) -> Bool {
        let name = name.lowercased()
        return ["oneplus", "oppo"].contains(where: name.contains)
            && ["buds", "enco", "bullets"].contains(where: name.contains)
    }
}
