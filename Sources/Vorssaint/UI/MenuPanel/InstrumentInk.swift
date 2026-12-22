// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// How numbers and glyphs sit on the popover, under the same light from above
/// as the gauge. The dark panel takes glow and soft shadow. On the pale one
/// both read as smudges, so there depth is only a fine sheen and a hard white
/// lower edge, like type pressed into paper.
///
/// It is a fill with fixed shadows: drawn when a value changes, free while
/// nothing does. Fills are always gradients, because `Text` drops the color
/// of a plain one once it carries a shadow.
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

    func style(_ scheme: ColorScheme) -> AnyShapeStyle {
        scheme == .dark ? dark : light
    }

    private var dark: AnyShapeStyle {
        switch self {
        case .raised:
            return AnyShapeStyle(Self.fill(0xFFFFFF, 0xF0F0F0, 0xA8A8A8)
                .shadow(.drop(color: .black.opacity(0.7), radius: 1.2, y: 1.4)))
        case .lit(let tint), .mark(let tint):
            return AnyShapeStyle(tint.gradient.shadow(.drop(color: tint.opacity(0.5), radius: 5)))
        case .engraved:
            // The upper lip shades the cut and the lower one catches the light.
            return AnyShapeStyle(Self.fill(0x595959, 0x828282)
                .shadow(.drop(color: .black.opacity(0.75), radius: 0, y: -0.7))
                .shadow(.drop(color: .white.opacity(0.17), radius: 0, y: 0.8)))
        }
    }

    private var light: AnyShapeStyle {
        let edge = ShadowStyle.drop(color: .white, radius: 0, y: 1)
        switch self {
        case .raised:
            return AnyShapeStyle(Self.fill(0x3A424D, 0x12161C, 0x0A0D11).shadow(edge))
        case .lit(let tint):
            return AnyShapeStyle(LinearGradient(colors: [tint.opacity(0.8), tint], startPoint: .top, endPoint: .bottom)
                .shadow(edge))
        case .engraved:
            return AnyShapeStyle(Self.fill(0x8C929B, 0x9BA1A9)
                .shadow(.drop(color: .black.opacity(0.16), radius: 0, y: -0.6))
                .shadow(edge))
        case .mark:
            return AnyShapeStyle(Self.fill(0x6A727C, 0x545C66).shadow(edge))
        }
    }

    private static func fill(_ stops: Int...) -> LinearGradient {
        LinearGradient(colors: stops.map { hex in
            Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
        }, startPoint: .top, endPoint: .bottom)
    }
}

private struct InstrumentInkModifier: ViewModifier {
    let ink: InstrumentInk
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.foregroundStyle(ink.style(colorScheme))
    }
}

extension View {
    func instrumentInk(_ ink: InstrumentInk) -> some View { modifier(InstrumentInkModifier(ink: ink)) }
}
