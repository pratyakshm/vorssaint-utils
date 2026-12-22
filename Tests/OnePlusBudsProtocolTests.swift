// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum OnePlusBudsProtocolTests {
    private typealias Codec = OnePlusBudsProtocol

    static func run(_ suite: TestSuite) {
        let frame = Codec.packet(command: Codec.Command.setNoise, sequence: 0x21,
                                 payload: Codec.noisePayload(.cancellation, strength: .mid))
        suite.expect(frame == [0xAA, 0x0B, 0, 0, 0x04, 0x04, 0x21, 0x04, 0, 0x01, 0x01, 0x20, 0],
                     "a buds request keeps the captured framing")
        suite.expect(Codec.command(of: frame) == 0x0404 && Codec.sequence(of: frame) == 0x21
                        && Codec.payload(of: frame) == [0x01, 0x01, 0x20, 0],
                     "a buds frame reads back its command, sequence and payload")

        for mode in Codec.NoiseMode.allCases {
            for strength in Codec.Strength.allCases {
                let body = [0] + Codec.noisePayload(mode, strength: strength)
                let expected = Codec.NoiseState(mode: mode, strength: mode == .cancellation ? strength : nil)
                suite.expect(Codec.noiseState(body) == expected, "buds noise mode \(mode) \(strength) reads back")
            }
        }
        suite.expect(Codec.noiseState([0, 1, 1, 0, 8]) == Codec.NoiseState(),
                     "an adaptive noise mode selects none of the three choices")

        // 0xD0 is 80 with the charging bit set.
        let batteries = Codec.batteries([0, 3, 1, 85, 2, 0xD0, 3, 60] as [UInt8])
        suite.expect(batteries == Codec.Batteries(left: .init(level: 85, charging: false),
                                                  right: .init(level: 80, charging: true),
                                                  caseBattery: .init(level: 60, charging: false)),
                     "buds batteries carry a level and a charging bit")
        suite.expect(Codec.batteries([0, 1, 1, 0x7F])?.left?.level == 100, "a buds battery level stops at 100")
        suite.expect(Codec.features([0, 3, 0x11, 1, 0x06, 0, 0x04, 1]) == [.dualConnection: true, .gameMode: false],
                     "buds features skip the ones the tab does not show")

        let save = Codec.customPresetPayload(gains: [9, -9, 0, 1, 2, 3])
        suite.expect(Array(save.prefix(12)) == [0x02, 0xFA, 0x06, 4, 7] + Array("Custom1".utf8),
                     "the custom preset keeps its header and name")
        let preset: [UInt8] = [0, 1] + save
        suite.expect(Codec.presets(preset) == [.init(id: 4, name: "Custom1", gains: [6, -6, 0, 1, 2, 3])],
                     "a saved custom preset reads back with its gains held to 6 dB")

        // Every truncation of every reply must read as partial or nothing.
        let bodies: [[UInt8]] = [preset, [0, 255, 1, 85], [0, 1, 1, 0x20, 0], [0, 255], [0], [], [1, 1, 1]]
        for body in bodies {
            for length in 0...body.count {
                let cut = Array(body.prefix(length))
                _ = Codec.batteries(cut)
                _ = Codec.features(cut)
                _ = Codec.noiseState(cut)
                _ = Codec.presetID(cut)
                if length < preset.count, body == preset {
                    suite.expect(Codec.presets(cut).isEmpty, "a preset cut at \(length) bytes is dropped")
                }
            }
        }
        for length in 0..<frame.count {
            suite.expect(Codec.payload(of: Array(frame.prefix(length))) == nil, "a frame cut at \(length) bytes has no payload")
        }
        suite.expect(Codec.command(of: [0x55] + frame) == nil, "a frame without its start byte is ignored")

        suite.expect(Codec.isBuds(name: "OnePlus Buds 3") && Codec.isBuds(name: "OPPO Enco X2")
                        && !Codec.isBuds(name: "OnePlus 12") && !Codec.isBuds(name: "Galaxy Buds"),
                     "only OnePlus and OPPO buds bring up the tab")
    }
}
