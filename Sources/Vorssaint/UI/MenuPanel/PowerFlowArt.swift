// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import QuartzCore
import SwiftUI

/// Shared measures of the popover's power flow row. The art and the conduits
/// use the same height, so the tubes run through the middle of the artwork.
enum PowerFlowMetrics {
    /// The artwork is drawn on a 60 by 46 grid and shown at this scale.
    static let artScale: CGFloat = 0.8
    static let artSize = CGSize(width: 60 * artScale, height: 46 * artScale)
    /// Glass tube outside and inside diameters.
    static let tube: CGFloat = 9
    static let bore: CGFloat = 6.5
    static let coupling = CGSize(width: 5, height: 12.5)
    /// Metal pin between a coupling and the artwork it plugs into.
    static let pin: CGFloat = 3
    /// Where the visible glass starts and ends, measured from the view's sides.
    static var glassInset: CGFloat { pin + coupling.width - 1 }
}

/// Material tones for one color scheme. The light always comes from the top.
private struct PowerArtTones {
    let dark: Bool

    private static func hex(_ value: Int, _ opacity: Double = 1) -> Color {
        Color(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255, opacity: opacity)
    }

    /// Porcelain plastic, top to bottom.
    var plastic: Gradient {
        dark ? Gradient(colors: [Self.hex(0xE3E6EB), Self.hex(0xC2C7CF), Self.hex(0x8D939E)])
             : Gradient(colors: [Self.hex(0xFFFFFF), Self.hex(0xF1F3F6), Self.hex(0xC9CED6)])
    }
    var plasticOutline: Color { dark ? Self.hex(0x000000, 0.45) : Self.hex(0x5B6472, 0.55) }

    var aluminium: Gradient {
        dark ? Gradient(colors: [Self.hex(0xD5D9DF), Self.hex(0xA1A7B1), Self.hex(0x5F6570)])
             : Gradient(colors: [Self.hex(0xE9ECF0), Self.hex(0xBCC2CA), Self.hex(0x838A95)])
    }

    /// Polished metal seen on a cylinder lying on its side.
    var barrel: Gradient {
        let colors: [Int] = dark
            ? [0x6B717C, 0xD9DDE3, 0xF6F8FA, 0x9CA3AE, 0x4A505A, 0x6A707B]
            : [0x8D95A1, 0xE6E9ED, 0xFFFFFF, 0xB4BBC5, 0x737B87, 0x959DA8]
        let stops: [CGFloat] = [0, 0.14, 0.26, 0.52, 0.86, 1]
        return Gradient(stops: zip(colors, stops).map { .init(color: Self.hex($0), location: $1) })
    }
    var metalOutline: Color { dark ? Self.hex(0x000000, 0.5) : Self.hex(0x4B5361, 0.6) }

    /// Empty glass, top to bottom.
    var glass: Gradient {
        dark ? Gradient(colors: [Self.hex(0x2C323C), Self.hex(0x10141A), Self.hex(0x1D222A)])
             : Gradient(colors: [Self.hex(0xF3F6F9), Self.hex(0xCBD2DB), Self.hex(0xE0E5EB)])
    }
    var glassOutline: Color { dark ? Self.hex(0xFFFFFF, 0.2) : Self.hex(0x4B5361, 0.42) }
    var specular: Color { Color.white.opacity(dark ? 0.55 : 0.95) }

    var bezel: Color { dark ? Self.hex(0x050608) : Self.hex(0x14171C) }
    var sleepingScreen: Gradient {
        Gradient(colors: [Self.hex(0x2B3039), Self.hex(0x14171C)])
    }
    var groundShadow: Color { Color.black.opacity(dark ? 0.55 : 0.24) }
    /// Stored charge that is neither filling nor draining.
    var restingCharge: Color { dark ? Self.hex(0x9FA9B8) : Self.hex(0x8794A6) }
}

private func verticalShade(_ gradient: Gradient, _ rect: CGRect) -> GraphicsContext.Shading {
    .linearGradient(gradient, startPoint: CGPoint(x: rect.midX, y: rect.minY),
                    endPoint: CGPoint(x: rect.midX, y: rect.maxY))
}

/// A canvas for one piece of art, in the coordinates it is drawn in.
private func artCanvas(_ draw: @escaping (GraphicsContext) -> Void) -> some View {
    Canvas { context, _ in
        var context = context
        context.scaleBy(x: PowerFlowMetrics.artScale, y: PowerFlowMetrics.artScale)
        draw(context)
    }
    .frame(width: PowerFlowMetrics.artSize.width, height: PowerFlowMetrics.artSize.height)
}

private func rounded(_ rect: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
}

// MARK: - Adapter

/// A USB-C wall adapter: folding prongs, porcelain brick, plugged-in cable.
struct PowerAdapterArt: View {
    let tint: Color
    let lit: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let tones = PowerArtTones(dark: colorScheme == .dark)
        artCanvas { context in
            Self.drawProngs(in: context, tones: tones)
            Self.drawCable(in: context, tones: tones)
            Self.drawBrick(in: context, tones: tones)
            Self.drawStatusLight(in: context, tones: tones, tint: tint, lit: lit)
        }
    }

    private static let brick = CGRect(x: 10, y: 5, width: 35, height: 35)

    private static func drawProngs(in context: GraphicsContext, tones: PowerArtTones) {
        for y in [13.5, 28.0] as [CGFloat] {
            let blade = CGRect(x: 0.5, y: y, width: 12, height: 4)
            context.fill(rounded(blade, 1.2), with: verticalShade(tones.barrel, blade))
            context.stroke(rounded(blade.insetBy(dx: 0.25, dy: 0.25), 1), with: .color(tones.metalOutline), lineWidth: 0.5)
            context.fill(Path(ellipseIn: CGRect(x: 2.6, y: y + 1.2, width: 1.6, height: 1.6)),
                         with: .color(.black.opacity(0.6)))
        }
    }

    private static func drawCable(in context: GraphicsContext, tones: PowerArtTones) {
        let cable = CGRect(x: 50, y: 21, width: 10, height: 4)
        context.fill(Path(cable), with: verticalShade(tones.plastic, cable))
        let edge = CGRect(x: 50, y: 24.5, width: 10, height: 0.5)
        context.fill(Path(edge), with: .color(tones.plasticOutline))
        let shell = CGRect(x: 44, y: 19.5, width: 3, height: 7)
        context.fill(Path(shell), with: verticalShade(tones.barrel, shell))
        let plug = CGRect(x: 46, y: 18.5, width: 7.5, height: 9)
        context.fill(rounded(plug, 2), with: verticalShade(tones.plastic, plug))
        context.stroke(rounded(plug.insetBy(dx: 0.25, dy: 0.25), 1.8), with: .color(tones.plasticOutline), lineWidth: 0.5)
    }

    private static func drawBrick(in context: GraphicsContext, tones: PowerArtTones) {
        let shape = rounded(brick, 8)
        var shadowed = context
        shadowed.addFilter(.shadow(color: tones.groundShadow, radius: 2, x: 0, y: 1.5))
        shadowed.fill(shape, with: verticalShade(tones.plastic, brick))

        // Rounded sides turn away from the light.
        let sides = Gradient(stops: [.init(color: .black.opacity(0.16), location: 0),
                                     .init(color: .clear, location: 0.2),
                                     .init(color: .clear, location: 0.78),
                                     .init(color: .black.opacity(0.2), location: 1)])
        context.fill(shape, with: .linearGradient(sides, startPoint: CGPoint(x: brick.minX, y: 0),
                                                  endPoint: CGPoint(x: brick.maxX, y: 0)))

        // The joint between the plug head and the body.
        var seam = Path()
        seam.move(to: CGPoint(x: 18.5, y: brick.minY + 0.5))
        seam.addLine(to: CGPoint(x: 18.5, y: brick.maxY - 0.5))
        context.stroke(seam, with: .color(.black.opacity(0.28)), lineWidth: 0.5)
        context.stroke(seam.offsetBy(dx: 0.6, dy: 0), with: .color(.white.opacity(0.55)), lineWidth: 0.5)

        // Flat face with a softly pressed edge.
        let face = CGRect(x: 21.5, y: 9, width: 19.5, height: 27)
        context.fill(rounded(face, 4.5), with: .linearGradient(
            Gradient(colors: [.white.opacity(0.42), .white.opacity(0.04)]),
            startPoint: CGPoint(x: face.minX, y: face.minY), endPoint: CGPoint(x: face.maxX, y: face.maxY)))

        context.stroke(shape, with: .color(tones.plasticOutline), lineWidth: 0.5)
        let rim = Gradient(stops: [.init(color: .white, location: 0), .init(color: .white.opacity(0), location: 0.4)])
        context.stroke(rounded(brick.insetBy(dx: 0.8, dy: 0.8), 7.2), with: verticalShade(rim, brick), lineWidth: 0.9)
    }

    private static func drawStatusLight(in context: GraphicsContext, tones: PowerArtTones, tint: Color, lit: Bool) {
        let center = CGPoint(x: 36.5, y: 13.5)
        func dot(_ radius: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }
        guard lit else {
            context.fill(dot(1.5), with: .color(.black.opacity(0.32)))
            return
        }
        context.fill(dot(6), with: .radialGradient(Gradient(colors: [tint.opacity(0.75), tint.opacity(0)]),
                                                   center: center, startRadius: 0.5, endRadius: 6))
        context.fill(dot(1.9), with: .color(tint))
        context.fill(dot(0.9), with: .color(.white.opacity(0.92)))
    }
}

// MARK: - Mac

/// A MacBook from the front. The screen and its spill brighten with `level`.
struct PowerMacArt: View {
    let tint: Color
    /// 0 is asleep, 1 is the brightest screen.
    let level: Double
    @Environment(\.colorScheme) private var colorScheme

    private static let lid = CGRect(x: 6, y: 3.5, width: 48, height: 32.5)
    private static let base = CGRect(x: 2, y: 36.5, width: 56, height: 4)

    var body: some View {
        let tones = PowerArtTones(dark: colorScheme == .dark)
        artCanvas { context in
            if level > 0 { Self.drawGlow(in: context, tint: tint, level: level, dark: tones.dark) }
            Self.drawLid(in: context, tones: tones)
            Self.drawScreen(in: context, tones: tones, tint: tint, level: level)
            Self.drawBase(in: context, tones: tones, tint: tint, level: level)
        }
    }

    private static func drawGlow(in context: GraphicsContext, tint: Color, level: Double, dark: Bool) {
        var glow = context
        glow.addFilter(.blur(radius: 2.6))
        glow.fill(rounded(lid.insetBy(dx: -0.4, dy: 0.4), 4),
                  with: .color(tint.opacity((dark ? 0.65 : 0.4) * level)))
    }

    private static func drawLid(in context: GraphicsContext, tones: PowerArtTones) {
        context.fill(rounded(lid, 3.8), with: verticalShade(tones.aluminium, lid))
        context.stroke(rounded(lid, 3.8), with: .color(tones.metalOutline), lineWidth: 0.5)
        context.fill(rounded(lid.insetBy(dx: 0.9, dy: 0.9), 3), with: .color(tones.bezel))
    }

    private static func drawScreen(in outer: GraphicsContext, tones: PowerArtTones, tint: Color, level: Double) {
        let screen = CGRect(x: lid.minX + 2.4, y: lid.minY + 2.4, width: lid.width - 4.8, height: lid.height - 5.2)
        var context = outer
        context.clip(to: rounded(screen, 1.8))
        context.fill(Path(screen), with: verticalShade(tones.sleepingScreen, screen))

        if level > 0 {
            var lit = context
            lit.opacity = 0.45 + 0.55 * level
            lit.fill(Path(screen), with: .linearGradient(
                Gradient(colors: [tint.opacity(0.35), tint.opacity(0.9)]),
                startPoint: CGPoint(x: screen.minX, y: screen.minY),
                endPoint: CGPoint(x: screen.maxX, y: screen.maxY)))
            // Two soft wallpaper swells.
            var far = Path()
            far.move(to: CGPoint(x: screen.minX, y: screen.minY + 19))
            far.addCurve(to: CGPoint(x: screen.maxX, y: screen.minY + 9),
                         control1: CGPoint(x: screen.minX + 16, y: screen.minY + 5),
                         control2: CGPoint(x: screen.minX + 25, y: screen.minY + 23))
            far.addLine(to: CGPoint(x: screen.maxX, y: screen.maxY))
            far.addLine(to: CGPoint(x: screen.minX, y: screen.maxY))
            far.closeSubpath()
            lit.fill(far, with: verticalShade(Gradient(colors: [.white.opacity(0.42), tint.opacity(0.25)]), screen))
            var near = Path()
            near.move(to: CGPoint(x: screen.minX, y: screen.minY + 25))
            near.addCurve(to: CGPoint(x: screen.maxX, y: screen.minY + 18),
                          control1: CGPoint(x: screen.minX + 15, y: screen.minY + 14),
                          control2: CGPoint(x: screen.minX + 27, y: screen.minY + 30))
            near.addLine(to: CGPoint(x: screen.maxX, y: screen.maxY))
            near.addLine(to: CGPoint(x: screen.minX, y: screen.maxY))
            near.closeSubpath()
            lit.fill(near, with: verticalShade(Gradient(colors: [.white.opacity(0.5), tint]), screen))
            let sun = CGPoint(x: screen.minX + screen.width * 0.7, y: screen.minY + 7)
            lit.fill(Path(screen), with: .radialGradient(
                Gradient(colors: [.white.opacity(0.55), .white.opacity(0)]),
                center: sun, startRadius: 0, endRadius: 15))
        }

        // Cover glass catching the room light.
        var sheen = Path()
        sheen.move(to: CGPoint(x: screen.minX, y: screen.minY))
        sheen.addLine(to: CGPoint(x: screen.minX + 19, y: screen.minY))
        sheen.addLine(to: CGPoint(x: screen.minX + 6, y: screen.maxY))
        sheen.addLine(to: CGPoint(x: screen.minX, y: screen.maxY))
        sheen.closeSubpath()
        context.fill(sheen, with: verticalShade(Gradient(colors: [.white.opacity(0.17), .white.opacity(0.02)]), screen))

        // Drawn past the top edge so only the notch's lower corners round.
        let notch = CGRect(x: screen.midX - 4, y: screen.minY - 2, width: 8, height: 4)
        context.fill(rounded(notch, 1.1), with: .color(tones.bezel))
    }

    private static func drawBase(in context: GraphicsContext, tones: PowerArtTones, tint: Color, level: Double) {
        let hinge = CGRect(x: 10, y: 35.8, width: 40, height: 1.2)
        context.fill(Path(hinge), with: .color(.black.opacity(0.75)))

        let body = Path { path in
            path.move(to: CGPoint(x: base.minX, y: base.minY))
            path.addLine(to: CGPoint(x: base.maxX, y: base.minY))
            path.addLine(to: CGPoint(x: base.maxX, y: base.minY + 1.4))
            path.addQuadCurve(to: CGPoint(x: base.maxX - 6, y: base.maxY), control: CGPoint(x: base.maxX - 0.6, y: base.maxY))
            path.addLine(to: CGPoint(x: base.minX + 6, y: base.maxY))
            path.addQuadCurve(to: CGPoint(x: base.minX, y: base.minY + 1.4), control: CGPoint(x: base.minX + 0.6, y: base.maxY))
            path.closeSubpath()
        }
        var shadowed = context
        shadowed.addFilter(.shadow(color: tones.groundShadow, radius: 1.5, x: 0, y: 1))
        shadowed.fill(body, with: verticalShade(tones.aluminium, base))
        context.stroke(body, with: .color(tones.metalOutline), lineWidth: 0.4)
        context.fill(Path(CGRect(x: base.minX + 0.4, y: base.minY + 0.2, width: base.width - 0.8, height: 0.6)),
                     with: .color(.white.opacity(0.75)))

        let scoop = CGRect(x: 25, y: base.minY - 1.5, width: 10, height: 3)
        var clipped = context
        clipped.clip(to: body)
        clipped.fill(rounded(scoop, 1.3), with: .color(.black.opacity(0.42)))

        // Reflection on the surface below, tinted by the screen.
        let floor = CGRect(x: 6, y: 41.8, width: 48, height: 3.6)
        let fade = Gradient(colors: [.white.opacity(tones.dark ? 0.16 : 0.5), .white.opacity(0)])
        var soft = context
        soft.addFilter(.blur(radius: 0.8))
        soft.fill(Path(ellipseIn: floor), with: verticalShade(fade, floor))
        if level > 0 {
            soft.fill(Path(ellipseIn: floor), with: verticalShade(
                Gradient(colors: [tint.opacity(0.55 * level), tint.opacity(0)]), floor))
        }
    }
}

// MARK: - Battery

/// A glass cell with metal ends, filled to the real charge.
struct PowerBatteryArt: View {
    /// 0...1, or nil when the level is unknown (the cell shows no fill).
    let charge: Double?
    /// Flow tint while charging or draining; nil draws the resting tone.
    let tint: Color?
    let charging: Bool
    @Environment(\.colorScheme) private var colorScheme

    private static let shell = CGRect(x: 1, y: 9, width: 54, height: 28)
    private static let glass = CGRect(x: 8, y: 10, width: 40, height: 26)

    var body: some View {
        let tones = PowerArtTones(dark: colorScheme == .dark)
        let level = charge.map { min(1, max(0, $0.isFinite ? $0 : 0)) } ?? 0
        artCanvas { context in
            Self.drawShell(in: context, tones: tones)
            Self.drawCharge(in: context, tones: tones, level: level, tint: tint)
            Self.drawGlass(in: context, tones: tones)
            if charging { Self.drawBolt(in: context, tones: tones) }
        }
    }

    private static func drawShell(in context: GraphicsContext, tones: PowerArtTones) {
        let cap = CGRect(x: 54, y: 17, width: 5, height: 12)
        context.fill(rounded(cap, 1.8), with: verticalShade(tones.barrel, cap))
        context.stroke(rounded(cap.insetBy(dx: 0.25, dy: 0.25), 1.6), with: .color(tones.metalOutline), lineWidth: 0.5)

        var shadowed = context
        shadowed.addFilter(.shadow(color: tones.groundShadow, radius: 2, x: 0, y: 1.5))
        shadowed.fill(rounded(shell, 5), with: verticalShade(tones.barrel, shell))
        context.stroke(rounded(shell.insetBy(dx: 0.25, dy: 0.25), 4.8), with: .color(tones.metalOutline), lineWidth: 0.5)

        // A pressed ridge around each metal end.
        for x in [4.4, 51.2] as [CGFloat] {
            let groove = CGRect(x: x, y: shell.minY + 0.5, width: 0.7, height: shell.height - 1)
            context.fill(Path(groove), with: .color(.black.opacity(0.42)))
            context.fill(Path(groove.offsetBy(dx: 0.8, dy: 0)), with: .color(.white.opacity(0.4)))
        }
        context.fill(Path(glass), with: verticalShade(tones.glass, glass))
    }

    private static func drawCharge(in context: GraphicsContext, tones: PowerArtTones, level: Double, tint: Color?) {
        guard level > 0 else { return }
        let color = tint ?? tones.restingCharge
        let bulge: CGFloat = 2.6
        // A full cell has no surface left to show.
        let full = level >= 0.995
        let edge = full ? glass.maxX : glass.minX + max(2, (glass.width - bulge) * level)
        let surface = CGRect(x: edge - bulge, y: glass.minY, width: bulge * 2, height: glass.height)

        var inside = context
        inside.clip(to: Path(glass))
        if tint != nil {
            // Light from the charge reaching the empty glass.
            let reach = CGRect(x: edge, y: glass.minY, width: 13, height: glass.height)
            inside.fill(Path(reach), with: .linearGradient(
                Gradient(colors: [color.opacity(0.5), color.opacity(0)]),
                startPoint: CGPoint(x: reach.minX, y: 0), endPoint: CGPoint(x: reach.maxX, y: 0)))
        }
        var liquid = Path(CGRect(x: glass.minX, y: glass.minY, width: edge - glass.minX, height: glass.height))
        liquid.addEllipse(in: surface)
        inside.fill(liquid, with: .color(color))
        let volume = Gradient(stops: [.init(color: .black.opacity(0.22), location: 0),
                                      .init(color: .white.opacity(0.34), location: 0.22),
                                      .init(color: .white.opacity(0.06), location: 0.5),
                                      .init(color: .black.opacity(0.42), location: 0.93),
                                      .init(color: .black.opacity(0.2), location: 1)])
        inside.fill(liquid, with: verticalShade(volume, glass))
        if tint != nil {
            inside.fill(liquid, with: .radialGradient(
                Gradient(colors: [.white.opacity(tones.dark ? 0.36 : 0.24), .white.opacity(0)]),
                center: CGPoint(x: edge - 4, y: glass.midY), startRadius: 0, endRadius: 17))
        }
        guard !full else { return }
        // The meniscus: the far wall of the liquid seen through the glass.
        inside.fill(Path(ellipseIn: surface), with: .color(.white.opacity(0.26)))
        inside.stroke(Path(ellipseIn: surface.insetBy(dx: 0.3, dy: 0.3)), with: .color(.white.opacity(0.6)), lineWidth: 0.6)
    }

    private static func drawGlass(in context: GraphicsContext, tones: PowerArtTones) {
        let ends = Gradient(stops: [.init(color: .black.opacity(0.4), location: 0),
                                    .init(color: .clear, location: 0.09),
                                    .init(color: .clear, location: 0.91),
                                    .init(color: .black.opacity(0.4), location: 1)])
        context.fill(Path(glass), with: .linearGradient(ends, startPoint: CGPoint(x: glass.minX, y: 0),
                                                        endPoint: CGPoint(x: glass.maxX, y: 0)))
        for y in [glass.minY, glass.maxY] {
            var line = Path()
            line.move(to: CGPoint(x: glass.minX, y: y))
            line.addLine(to: CGPoint(x: glass.maxX, y: y))
            context.stroke(line, with: .color(tones.glassOutline), lineWidth: 0.6)
        }
        let streak = CGRect(x: glass.minX + 2.5, y: glass.minY + 3.4, width: glass.width - 5, height: 3)
        context.fill(rounded(streak, 1.5), with: .linearGradient(
            Gradient(stops: [.init(color: tones.specular, location: 0),
                             .init(color: tones.specular.opacity(0.55), location: 0.6),
                             .init(color: tones.specular.opacity(0.12), location: 1)]),
            startPoint: CGPoint(x: streak.minX, y: 0), endPoint: CGPoint(x: streak.maxX, y: 0)))
        let bounce = CGRect(x: glass.minX + 3, y: glass.maxY - 3, width: glass.width - 6, height: 0.9)
        context.fill(rounded(bounce, 0.45), with: .color(.white.opacity(0.22)))
    }

    private static func drawBolt(in context: GraphicsContext, tones: PowerArtTones) {
        let points: [(CGFloat, CGFloat)] = [(1.8, -8), (-5, 1.4), (-0.7, 1.4), (-1.8, 8), (5, -1.6), (0.7, -1.6)]
        var bolt = Path()
        bolt.addLines(points.map { CGPoint(x: glass.midX + $0.0, y: glass.midY + 0.6 + $0.1) })
        bolt.closeSubpath()
        var shadowed = context
        shadowed.addFilter(.shadow(color: .black.opacity(0.55), radius: 1.5, x: 0, y: 0.5))
        shadowed.stroke(bolt, with: .color(.black.opacity(tones.dark ? 0.35 : 0.5)),
                        style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
        context.fill(bolt, with: .color(.white))
    }
}

// MARK: - Conduit

/// A glass tube between two pieces of art. Glass and metal are static Canvas
/// drawing; the light inside is Core Animation, so a lit tube costs the app no
/// work per frame.
struct PowerFlowConduit: View {
    let active: Bool
    /// Energy travels right to left.
    let reversed: Bool
    let tint: Color
    /// 0...1, grows with the watts carried.
    let intensity: Double
    /// Below 1 runs the flow slower (Low Power Mode).
    let speed: Double

    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let tones = PowerArtTones(dark: colorScheme == .dark)
        ZStack {
            Canvas { context, size in Self.drawBore(in: context, size: size, tones: tones) }
            PlasmaHost(active: active,
                       animates: active && !reduceMotion && panelFocus.popoverIsVisible,
                       reversed: reversed,
                       tint: NSColor(tint),
                       intensity: intensity,
                       speed: speed)
            Canvas { context, size in
                Self.drawGlass(in: context, size: size, tones: tones)
                Self.drawCouplings(in: context, size: size, tones: tones, tint: active ? tint : nil)
            }
        }
        .frame(height: PowerFlowMetrics.artSize.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func tube(_ size: CGSize, diameter: CGFloat) -> CGRect {
        let inset = PowerFlowMetrics.glassInset
        return CGRect(x: inset, y: (size.height - diameter) / 2,
                      width: max(0, size.width - inset * 2), height: diameter)
    }

    private static func drawBore(in context: GraphicsContext, size: CGSize, tones: PowerArtTones) {
        let outside = tube(size, diameter: PowerFlowMetrics.tube)
        var shadowed = context
        shadowed.addFilter(.shadow(color: tones.groundShadow, radius: 1.5, x: 0, y: 1.2))
        shadowed.fill(Path(outside), with: verticalShade(tones.glass, outside))
        // The unlit filament hangs in the middle of the tube.
        let wire = CGRect(x: outside.minX, y: outside.midY - 0.5, width: outside.width, height: 1)
        context.fill(Path(wire), with: verticalShade(tones.barrel, wire))
    }

    private static func drawGlass(in context: GraphicsContext, size: CGSize, tones: PowerArtTones) {
        let outside = tube(size, diameter: PowerFlowMetrics.tube)
        let wall = Gradient(stops: [.init(color: .white.opacity(tones.dark ? 0.2 : 0.55), location: 0),
                                    .init(color: .clear, location: 0.3),
                                    .init(color: .clear, location: 0.72),
                                    .init(color: .black.opacity(tones.dark ? 0.32 : 0.14), location: 1)])
        context.fill(Path(outside), with: verticalShade(wall, outside))
        for y in [outside.minY + 0.25, outside.maxY - 0.25] {
            let line = CGRect(x: outside.minX, y: y - 0.25, width: outside.width, height: 0.5)
            context.fill(Path(line), with: .color(tones.glassOutline))
        }
        let streak = CGRect(x: outside.minX + 3, y: outside.minY + 1.7, width: max(0, outside.width - 6), height: 1.2)
        context.fill(rounded(streak, 0.6), with: .linearGradient(
            Gradient(stops: [.init(color: tones.specular.opacity(0.2), location: 0),
                             .init(color: tones.specular, location: 0.22),
                             .init(color: tones.specular.opacity(0.7), location: 0.62),
                             .init(color: tones.specular.opacity(0.1), location: 1)]),
            startPoint: CGPoint(x: streak.minX, y: 0), endPoint: CGPoint(x: streak.maxX, y: 0)))
    }

    private static func drawCouplings(in context: GraphicsContext, size: CGSize, tones: PowerArtTones, tint: Color?) {
        let ring = PowerFlowMetrics.coupling
        let pinLength = PowerFlowMetrics.pin
        for leading in [true, false] {
            let pin = CGRect(x: leading ? 0 : size.width - pinLength - 1, y: size.height / 2 - 2.5,
                             width: pinLength + 1, height: 5)
            context.fill(Path(pin), with: verticalShade(tones.barrel, pin))

            let body = CGRect(x: leading ? pinLength : size.width - pinLength - ring.width,
                              y: (size.height - ring.height) / 2, width: ring.width, height: ring.height)
            context.fill(rounded(body, 1.8), with: verticalShade(tones.barrel, body))
            let groove = CGRect(x: body.midX - 0.35, y: body.minY + 0.5, width: 0.7, height: body.height - 1)
            context.fill(Path(groove), with: .color(.black.opacity(0.4)))
            context.fill(Path(groove.offsetBy(dx: 0.7, dy: 0)), with: .color(.white.opacity(0.35)))
            if let tint {
                // Metal next to the glass picks up the light.
                let lip = CGRect(x: leading ? body.maxX - 2.4 : body.minX, y: body.minY + 1, width: 2.4, height: body.height - 2)
                context.fill(Path(lip), with: .linearGradient(
                    Gradient(colors: [tint.opacity(0.75), tint.opacity(0)]),
                    startPoint: CGPoint(x: leading ? lip.maxX : lip.minX, y: 0),
                    endPoint: CGPoint(x: leading ? lip.minX : lip.maxX, y: 0)))
            }
            context.stroke(rounded(body.insetBy(dx: 0.25, dy: 0.25), 1.6), with: .color(tones.metalOutline), lineWidth: 0.5)
        }
    }
}

private struct PlasmaHost: NSViewRepresentable {
    let active: Bool
    let animates: Bool
    let reversed: Bool
    let tint: NSColor
    let intensity: Double
    let speed: Double

    func makeNSView(context: Context) -> PlasmaNSView { PlasmaNSView() }

    func updateNSView(_ view: PlasmaNSView, context: Context) {
        view.configure(active: active, animates: animates, reversed: reversed, tint: tint,
                       intensity: intensity, speed: speed)
    }

    static func dismantleNSView(_ view: PlasmaNSView, coordinator: ()) { view.stop() }
}

/// The light in a tube. Every glow is a small image painted once per tint and
/// width; motion only slides, fades and retimes those layers, so nothing is
/// blurred or redrawn while it runs. Animations exist only while the popover
/// is on screen and power flows.
private final class PlasmaNSView: NSView {
    /// Everything the painted images depend on.
    private struct Look: Equatable {
        var red: Double, green: Double, blue: Double
        var dark: Bool
        var glass: CGFloat
        var height: CGFloat
        var scale: CGFloat
    }

    private static let maxComets = 4
    private static let haloSize = CGSize(width: 44, height: 34)
    private static let flashSize = CGSize(width: 30, height: 34)
    /// Comet pace in points a second when the layer clock runs at 1.
    private static let basePace: CGFloat = 60

    /// Mirrored as a whole when energy runs right to left.
    private let stage = CALayer()
    private let spill = CALayer()
    /// Holds the halos and the flash, which reach outside the glass.
    private let air = CALayer()
    private let bore = CALayer()
    private let plasma = CALayer()
    private let comets = (0..<PlasmaNSView.maxComets).map { _ in CALayer() }
    private let halos = (0..<PlasmaNSView.maxComets).map { _ in CALayer() }
    private let flash = CALayer()

    private var active = false
    private var animates = false
    private var reversed = false
    private var tint: NSColor = .controlAccentColor
    private var intensity = 0.0
    private var speed = 1.0
    private var look: Look?
    private var visibilityObserver: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setAccessibilityElement(false)
        bore.masksToBounds = true
        layer?.addSublayer(stage)
        stage.addSublayer(spill)
        stage.addSublayer(air)
        stage.addSublayer(bore)
        bore.addSublayer(plasma)
        for halo in halos { air.addSublayer(halo) }
        for comet in comets { bore.addSublayer(comet) }
        air.addSublayer(flash)
    }

    required init?(coder: NSCoder) { nil }

    deinit {
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(active: Bool, animates: Bool, reversed: Bool, tint: NSColor, intensity: Double, speed: Double) {
        self.active = active
        self.animates = animates
        self.reversed = reversed
        self.tint = tint
        self.intensity = min(1, max(0, intensity))
        self.speed = min(2, max(0.1, speed))
        updateLayers()
    }

    func stop() {
        animates = false
        updateLayers()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let visibilityObserver { NotificationCenter.default.removeObserver(visibilityObserver) }
        visibilityObserver = window.map { window in
            NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification,
                                                   object: window, queue: .main) { [weak self] _ in
                self?.updateLayers()
            }
        }
        updateLayers()
    }

    override func viewDidHide() { super.viewDidHide(); updateLayers() }
    override func viewDidUnhide() { super.viewDidUnhide(); updateLayers() }
    override func layout() { super.layout(); updateLayers() }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); updateLayers() }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); updateLayers() }

    /// Asked of the layer itself: Core Animation drops animations when a layer
    /// leaves its window, and a stored flag would then keep the tube frozen.
    private var isMoving: Bool { plasma.animation(forKey: "flow") != nil }

    private var cometLength: CGFloat { min(30, max(14, (look?.glass ?? 0) * 0.55)) }

    private func updateLayers() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let glass = bounds.width - PowerFlowMetrics.glassInset * 2
        let lit = active && glass > 8 && bounds.height > 0
        stage.isHidden = !lit
        guard lit else {
            stopMotion()
            return
        }

        var next = Look(red: 0, green: 0, blue: 0, dark: true, glass: glass, height: bounds.height,
                        scale: window?.backingScaleFactor ?? 2)
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let color = tint.usingColorSpace(.sRGB) ?? .systemBlue
            next.red = Double(color.redComponent)
            next.green = Double(color.greenComponent)
            next.blue = Double(color.blueComponent)
        }
        next.dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        if next != look {
            let resized = next.glass != look?.glass || next.height != look?.height
            look = next
            if resized {
                stopMotion()
                place(next)
            }
            paint(next)
        }

        stage.transform = reversed ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity
        spill.opacity = Float(0.35 + 0.65 * intensity)
        plasma.opacity = Float(0.6 + 0.4 * intensity)
        air.opacity = Float(0.45 + 0.55 * intensity)

        let moving = animates && !isHiddenOrHasHiddenAncestor
            && window?.isVisible == true && window?.occlusionState.contains(.visible) == true
        if moving {
            startMotion(next)
            retime()
        } else {
            stopMotion()
        }
    }

    // MARK: Layout and paint

    private func place(_ look: Look) {
        let middle = look.height / 2
        stage.bounds = CGRect(origin: .zero, size: bounds.size)
        stage.position = CGPoint(x: bounds.midX, y: bounds.midY)
        let inset = PowerFlowMetrics.glassInset
        spill.frame = CGRect(x: inset - 10, y: 0, width: look.glass + 20, height: look.height)
        air.frame = CGRect(x: inset, y: 0, width: look.glass, height: look.height)
        bore.frame = CGRect(x: inset, y: middle - PowerFlowMetrics.bore / 2,
                            width: look.glass, height: PowerFlowMetrics.bore)
        // Two identical halves: sliding by one of them loops without a seam.
        plasma.frame = CGRect(x: -look.glass, y: 0, width: look.glass * 2, height: PowerFlowMetrics.bore)
        for comet in comets {
            comet.bounds = CGRect(x: 0, y: 0, width: cometLength, height: PowerFlowMetrics.bore)
            comet.position = CGPoint(x: -cometLength, y: PowerFlowMetrics.bore / 2)
            comet.isHidden = true
        }
        for halo in halos {
            halo.bounds = CGRect(origin: .zero, size: Self.haloSize)
            halo.position = CGPoint(x: 0, y: middle)
            halo.opacity = 0
        }
        flash.bounds = CGRect(origin: .zero, size: Self.flashSize)
        flash.position = CGPoint(x: look.glass, y: middle)
        flash.opacity = 0
    }

    private func paint(_ look: Look) {
        let color = SIMD3(look.red, look.green, look.blue)
        let white = SIMD3(1.0, 1.0, 1.0)
        let bore = Double(PowerFlowMetrics.bore)
        let glass = Double(look.glass)
        // A pale panel shows no added light, so there the hue carries the glow.
        let bloom = look.dark ? 0.62 : 0.42

        plasma.contents = Self.image(CGSize(width: look.glass * 2, height: PowerFlowMetrics.bore), look.scale) { x, y in
            let turn = 2 * Double.pi * x / glass
            let wander = 0.55 * sin(2 * turn) + 0.35 * sin(5 * turn + 1.3)
            let brightness = 0.72 + 0.17 * sin(turn + 0.6) + 0.11 * sin(4 * turn + 2.1)
            let d = y - wander
            let core = exp(-d * d / 0.8) * brightness
            let sheath = exp(-d * d / 9) * brightness
            let wall = 0.32 * max(0, 1 - abs(y) / (bore * 0.75))
            return (color + (white - color) * min(1, core * 0.95), min(1, wall + 0.45 * sheath + 0.5 * core))
        }

        let length = Double(cometLength)
        let comet = Self.image(CGSize(width: cometLength, height: PowerFlowMetrics.bore), look.scale) { x, y in
            // x runs from the tail to the head; the last points close into a
            // rounded, soft nose.
            let along = x / length
            let front = min(1, max(0, (length - x) / 6))
            let nose = front * front * (3 - 2 * front)
            let strength = pow(along, 1.6) * nose
            let width = (0.7 + 2.5 * along) * (0.35 + 0.65 * front.squareRoot())
            let body = exp(-y * y / (width * width))
            let hot = exp(-y * y / (0.4 + 1.9 * along)) * pow(along, 2.4)
            return (color + (white - color) * min(1, hot * 1.15), min(1, 1.9 * strength * body))
        }
        for layer in comets { layer.contents = comet }

        let halo = Self.image(Self.haloSize, look.scale) { x, y in
            let dx = (x - Double(Self.haloSize.width) / 2) / 9.5, dy = y / 7
            return (color, bloom * Self.falloff(dx * dx + dy * dy))
        }
        for layer in halos { layer.contents = halo }

        flash.contents = Self.image(Self.flashSize, look.scale) { x, y in
            let dx = (x - Double(Self.flashSize.width) / 2) / 6, dy = y / 7.4
            let distance = dx * dx + dy * dy
            return (color + (white - color) * 0.55 * exp(-distance * 1.6), 0.95 * Self.falloff(distance))
        }

        let spillWidth = glass + 20
        spill.contents = Self.image(CGSize(width: look.glass + 20, height: look.height), look.scale) { x, y in
            let end = min(1, min(x, spillWidth - x) / 16)
            let ease = end * end * (3 - 2 * end)
            return (color, bloom * ease * (0.6 * Self.falloff(y * y / 40) + 0.3 * Self.falloff(y * y / 110)))
        }
    }

    /// A Gaussian cut so it reaches exactly zero before the image's edge.
    private static func falloff(_ squared: Double) -> Double {
        max(0, (exp(-squared) - 0.02) / 0.98)
    }

    /// Paints premultiplied pixels. `shade` gets points: x from the left edge,
    /// y from the middle.
    private static func image(_ size: CGSize, _ scale: CGFloat,
                              shade: (Double, Double) -> (color: SIMD3<Double>, alpha: Double)) -> CGImage? {
        let width = max(1, Int((size.width * scale).rounded()))
        let height = max(1, Int((size.height * scale).rounded()))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for row in 0..<height {
            let y = (Double(row) + 0.5) / Double(scale) - Double(size.height) / 2
            for column in 0..<width {
                let x = (Double(column) + 0.5) / Double(scale)
                let result = shade(x, y)
                let alpha = min(1, max(0, result.alpha))
                let index = (row * width + column) * 4
                for channel in 0..<3 {
                    let value = min(1, max(0, result.color[channel])) * alpha
                    pixels[index + channel] = UInt8((value * 255).rounded())
                }
                pixels[index + 3] = UInt8((alpha * 255).rounded())
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    // MARK: Motion

    private func startMotion(_ look: Look) {
        guard !isMoving else { return }
        let length = cometLength
        let distance = look.glass + length
        let count = min(Self.maxComets, max(2, Int((distance / 50).rounded())))
        let trip = Double(distance / Self.basePace)
        let start = stage.convertTime(CACurrentMediaTime(), from: nil)
        /// Share of a trip after which the head reaches the far coupling.
        let arrival = Double(look.glass / distance)

        let drift = CABasicAnimation(keyPath: "position.x")
        drift.fromValue = 0
        drift.toValue = look.glass
        drift.duration = trip * 2.4
        drift.repeatCount = .infinity
        plasma.add(drift, forKey: "flow")

        for index in 0..<count {
            // Begins in the past, so the tube is full from the first frame.
            let begin = start - trip * Double(index) / Double(count)
            let travel = CABasicAnimation(keyPath: "position.x")
            travel.fromValue = -length / 2
            travel.toValue = look.glass + length / 2
            travel.duration = trip
            travel.beginTime = begin
            travel.repeatCount = .infinity
            comets[index].isHidden = false
            comets[index].add(travel, forKey: "flow")

            // The halo sits on the comet's head.
            let follow = CABasicAnimation(keyPath: "position.x")
            follow.fromValue = -3
            follow.toValue = look.glass + length - 3
            let glow = CAKeyframeAnimation(keyPath: "opacity")
            glow.values = [0, 1, 1, 0, 0]
            glow.keyTimes = [0, 0.18, NSNumber(value: arrival * 0.86), NSNumber(value: arrival), 1]
            let group = CAAnimationGroup()
            group.animations = [follow, glow]
            group.duration = trip
            group.beginTime = begin
            group.repeatCount = .infinity
            halos[index].add(group, forKey: "flow")
        }

        // One flash per arriving comet, rising just before the head lands.
        let gap = trip / Double(count)
        let burst = CAKeyframeAnimation(keyPath: "opacity")
        burst.values = [0, 1, 0.35, 0, 0]
        burst.keyTimes = [0, 0.14, 0.38, 0.75, 1]
        burst.duration = gap
        burst.beginTime = start + (arrival * trip - 0.14 * gap) - trip
        burst.repeatCount = .infinity
        flash.add(burst, forKey: "flow")
    }

    private func stopMotion() {
        for layer in [plasma, flash] + comets + halos { layer.removeAnimation(forKey: "flow") }
        for comet in comets { comet.isHidden = true }
    }

    /// Changes the pace of the running animations without a jump: the stage's
    /// clock continues from the moment it shows now.
    private func retime() {
        let pace = Float((0.55 + 1.05 * intensity) * speed)
        guard abs(stage.speed - pace) > 0.01, let parent = stage.superlayer else { return }
        let now = CACurrentMediaTime()
        let local = stage.convertTime(now, from: nil)
        stage.speed = pace
        stage.timeOffset = local
        stage.beginTime = parent.convertTime(now, from: nil)
    }
}
