// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// How numbers and glyphs sit on the popover, under the same light from above
/// as the gauge. It is only a fill with fixed shadows: drawn when a value
/// changes, and free while nothing does.
enum InstrumentInk {
    /// A reading: a raised, polished figure with a small shadow under it.
    case raised
    /// Something switched on: a lamp behind the figure, spilling a little light.
    case lit(Color)
    /// Something switched off: the same figure cut into the panel, unlit.
    case engraved

    /// A reading in its usual ink, or in a warning color that glows.
    static func reading(_ warning: Color?) -> InstrumentInk { warning.map { .lit($0) } ?? .raised }

    func style(_ scheme: ColorScheme) -> AnyShapeStyle {
        let dark = scheme == .dark
        switch self {
        case .raised:
            let metal = LinearGradient(colors: dark ? [Self.gray(1), Self.gray(0.94), Self.gray(0.66)]
                                           : [Self.gray(0.30), Self.gray(0.14), Self.gray(0.04)],
                                       startPoint: .top, endPoint: .bottom)
            return AnyShapeStyle(metal
                .shadow(.inner(color: .white.opacity(dark ? 0.9 : 0.35), radius: 0.4, y: 0.6))
                .shadow(.drop(color: .black.opacity(dark ? 0.7 : 0.2), radius: 1.2, y: dark ? 1.4 : 1)))
        case .lit(let tint):
            return AnyShapeStyle(tint.gradient
                .shadow(.drop(color: .white.opacity(dark ? 0 : 0.8), radius: 0, y: 0.8))
                .shadow(.drop(color: tint.opacity(dark ? 0.5 : 0.35), radius: dark ? 5 : 3)))
        case .engraved:
            // The upper lip shades the cut and the lower one catches the light.
            // Hard one-point edges: an inner shadow fills strokes this thin.
            let cut = LinearGradient(colors: dark ? [Self.gray(0.35), Self.gray(0.51)] : [Self.gray(0.50), Self.gray(0.62)],
                                     startPoint: .top, endPoint: .bottom)
            return AnyShapeStyle(cut
                .shadow(.drop(color: .black.opacity(dark ? 0.75 : 0.22), radius: 0, y: -0.7))
                .shadow(.drop(color: .white.opacity(dark ? 0.17 : 0.95), radius: 0, y: 0.8)))
        }
    }

    private static func gray(_ white: Double) -> Color { Color(white: white) }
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
