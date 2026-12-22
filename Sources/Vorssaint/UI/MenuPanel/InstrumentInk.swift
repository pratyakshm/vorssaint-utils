// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// How numbers and glyphs sit on the popover, under the same light from above
/// as the gauge. The dark panel takes glow and soft shadow. On the pale one
/// both read as smudges, so there depth is only a fine sheen and a hard white
/// lower edge, like type pressed into paper.
///
/// It is a gradient fill and up to two layer shadows. A shadow inside the
/// fill (`ShapeStyle.shadow`) looks the same, but each redraw of it then holds
/// the main thread until the GPU has room, some 50 ms per tab switch.
enum InstrumentInk {
    /// A reading: a raised, polished figure.
    case raised
    /// Something switched on: a lamp behind the figure.
    case lit(Color)
    /// Something switched off: the same figure cut into the panel, unlit.
    case engraved
    /// A glyph beside a reading: lit in the dark, plain on the pale panel.
    case mark(Color)

    /// A reading in its usual ink, or in a warning color.
    static func reading(_ warning: Color?) -> InstrumentInk { warning.map { .lit($0) } ?? .raised }

    fileprivate struct Shadow {
        var color = Color.clear
        var radius: CGFloat = 0
        var y: CGFloat = 0
    }

    fileprivate func fill(_ scheme: ColorScheme) -> LinearGradient {
        let isDark = scheme == .dark
        switch self {
        case .raised:
            return isDark ? Self.fill(0xFFFFFF, 0xF0F0F0, 0xA8A8A8) : Self.fill(0x3A424D, 0x12161C, 0x0A0D11)
        case .lit(let tint):
            return isDark ? Self.lamp(tint) : Self.fill([tint.opacity(0.8), tint])
        case .engraved:
            return isDark ? Self.fill(0x595959, 0x828282) : Self.fill(0x8C929B, 0x9BA1A9)
        case .mark(let tint):
            return isDark ? Self.lamp(tint) : Self.fill(0x6A727C, 0x545C66)
        }
    }

    fileprivate func shadows(_ scheme: ColorScheme) -> (Shadow, Shadow) {
        guard scheme == .dark else {
            let edge = Shadow(color: .white, y: 1)
            guard case .engraved = self else { return (edge, Shadow()) }
            return (Shadow(color: .black.opacity(0.16), y: -0.6), edge)
        }
        switch self {
        case .raised: return (Shadow(color: .black.opacity(0.7), radius: 1.2, y: 1.4), Shadow())
        case .lit(let tint), .mark(let tint): return (Shadow(color: tint.opacity(0.5), radius: 5), Shadow())
        // The upper lip shades the cut and the lower one catches the light.
        case .engraved: return (Shadow(color: .black.opacity(0.75), y: -0.7), Shadow(color: .white.opacity(0.17), y: 0.8))
        }
    }

    /// Brightest at the top, like the gauge's own lamps.
    private static func lamp(_ tint: Color) -> LinearGradient { fill([tint, tint.opacity(0.86)]) }

    private static func fill(_ stops: Int...) -> LinearGradient {
        fill(stops.map { hex in
            Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
        })
    }

    private static func fill(_ colors: [Color]) -> LinearGradient {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }
}

private struct InstrumentInkModifier: ViewModifier {
    let ink: InstrumentInk
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let (near, far) = ink.shadows(colorScheme)
        content
            .foregroundStyle(ink.fill(colorScheme))
            .shadow(color: near.color, radius: near.radius, y: near.y)
            .shadow(color: far.color, radius: far.radius, y: far.y)
    }
}

extension View {
    func instrumentInk(_ ink: InstrumentInk) -> some View { modifier(InstrumentInkModifier(ink: ink)) }
}
