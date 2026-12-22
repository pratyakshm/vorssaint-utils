// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The dial's measures, all from its center. From the rim inward: metal
/// bezel, lit arc, ticks, numerals, readout. The needle crosses the ticks and
/// numerals like the hand of a real instrument and stops short of the readout.
private enum GaugeMetrics {
    static let size: CGFloat = 198
    /// Room around the dial for its shadow.
    static let margin: CGFloat = 18
    static let full: CGFloat = size + margin * 2
    static let center: CGFloat = full / 2
    static let rim: CGFloat = size / 2
    static let face: CGFloat = 87.5
    static let arc: CGFloat = 80.5
    static let arcWidth: CGFloat = 4
    static let tickOuter: CGFloat = 74.5
    static let majorTick: CGFloat = 8
    static let minorTick: CGFloat = 4.5
    static let markRadius: CGFloat = 59.5
    static let scaleRadius: CGFloat = 68
    static let needleInner: CGFloat = 50
    static let needleOuter: CGFloat = 78.5
    static let readoutWidth: CGFloat = 93
    static let readoutHeight: CGFloat = 35
    static let captionWidth: CGFloat = 82
    static let captionOffset: CGFloat = 29

    /// The sweep runs clockwise from the lower left to the lower right, in
    /// top-down coordinates.
    static func angle(_ fraction: Double) -> CGFloat {
        CGFloat((135 + 270 * fraction) * .pi / 180)
    }

    static func point(_ angle: CGFloat, _ radius: CGFloat) -> CGPoint {
        CGPoint(x: center + cos(angle) * radius, y: center + sin(angle) * radius)
    }
}

// MARK: - Dial art

/// Draws the parts of the dial that never change while it is on screen, once
/// per look, display scale and set of ticks, and keeps the bitmaps. Showing a
/// dial again, sliding it or moving its needle then draws nothing.
/// The lit parts are drawn as plain coverage and take their color from the
/// layer they mask, so a new tint needs no new bitmap either.
private enum GaugeArt {
    struct Key: Hashable {
        var pale: Bool
        var scale: CGFloat
        var marks: [HeroGauge.Mark]
        var start: String?
        var end: String?
    }

    struct Set {
        /// Bezel, face, channel, unlit ticks and numerals.
        let base: CGImage?
        /// Arc and ticks, with and without the light they spill.
        let lit: CGImage?
        let litPlain: CGImage?
        /// The arc's white-hot center.
        let core: CGImage?
        let wash: CGImage?
        let glass: CGImage?
        /// Needle parts, all pointing along +x.
        let needle: CGImage?
        let idleNeedle: CGImage?
        let needleShadow: CGImage?
        let hotSpot: CGImage?
        let hotCore: CGImage?
    }

    private typealias M = GaugeMetrics
    @MainActor private static var cache: [Key: Set] = [:]

    @MainActor static func set(for key: Key) -> Set {
        if let known = cache[key] { return known }
        // A few dials in two looks and two scales; more means stale keys.
        if cache.count >= 12 { cache.removeAll() }
        let pale = key.pale
        func full(_ draw: (CGContext) -> Void) -> CGImage? {
            image(CGSize(width: M.full, height: M.full), scale: key.scale, draw)
        }
        let set = Set(base: full { base($0, key) },
                      lit: full { lit($0, key, glows: true) },
                      litPlain: full { lit($0, key, glows: false) },
                      core: full { core($0, pale: pale) },
                      wash: full { radial($0, [(0, white(1, pale ? 0.1 : 0.13)), (1, white(1, 0))], to: M.face * 0.85) },
                      glass: full { glass($0, pale: pale) },
                      needle: full { needle($0, pale ? ink(0.98) : white(1, 0.95)) },
                      idleNeedle: full { needle($0, pale ? ink(0.7) : white(0.42)) },
                      needleShadow: full { context in
                          context.setShadow(offset: .zero, blur: 2.4 * key.scale, color: white(0, pale ? 0.4 : 0.9))
                          needle(context, white(0, pale ? 0.3 : 0.6))
                      },
                      hotSpot: full { hotSpot($0, pale: pale) },
                      hotCore: full { context in
                          context.setFillColor(white(1))
                          context.fillEllipse(in: circle(1.9, x: M.center + M.arc))
                      })
        cache[key] = set
        return set
    }

    // MARK: Canvas

    /// A bitmap drawn in points with the origin at the top left. Shadows keep
    /// Core Graphics' own space: pixels, with y up.
    static func image(_ size: CGSize, scale: CGFloat, _ draw: (CGContext) -> Void) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: Int((size.width * scale).rounded(.up)),
                                      height: Int((size.height * scale).rounded(.up)),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.translateBy(x: 0, y: size.height * scale)
        context.scaleBy(x: scale, y: -scale)
        draw(context)
        return context.makeImage()
    }

    static func white(_ level: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: level, green: level, blue: level, alpha: alpha)
    }

    /// The panel's dark ink, `HUDInk.primary` on a light surface.
    static func ink(_ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: 0x12 / 255, green: 0x16 / 255, blue: 0x1C / 255, alpha: alpha)
    }

    private static func color(_ hex: Int) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    private static func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient? {
        CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                   colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))
    }

    private static func circle(_ radius: CGFloat, x: CGFloat = M.center) -> CGRect {
        CGRect(x: x - radius, y: M.center - radius, width: radius * 2, height: radius * 2)
    }

    private static func saved(_ context: CGContext, _ draw: () -> Void) {
        context.saveGState()
        draw()
        context.restoreGState()
    }

    private static func ring(_ context: CGContext, _ outer: CGFloat, _ inner: CGFloat, _ draw: () -> Void) {
        saved(context) {
            context.addEllipse(in: circle(outer))
            context.addEllipse(in: circle(inner))
            context.clip(using: .evenOdd)
            draw()
        }
    }

    private static func vertical(_ context: CGContext, _ stops: [(CGFloat, CGColor)], radius: CGFloat) {
        guard let gradient = gradient(stops) else { return }
        context.drawLinearGradient(gradient, start: CGPoint(x: M.center, y: M.center - radius),
                                   end: CGPoint(x: M.center, y: M.center + radius),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func radial(_ context: CGContext, _ stops: [(CGFloat, CGColor)], from inner: CGFloat = 0,
                               to outer: CGFloat, center: CGPoint = CGPoint(x: M.center, y: M.center)) {
        guard let gradient = gradient(stops) else { return }
        context.drawRadialGradient(gradient, startCenter: center, startRadius: inner,
                                   endCenter: center, endRadius: outer, options: .drawsAfterEndLocation)
    }

    private static func strokeArc(_ context: CGContext, radius: CGFloat = M.arc, width: CGFloat, _ color: CGColor) {
        context.beginPath()
        context.addArc(center: CGPoint(x: M.center, y: M.center), radius: radius,
                       startAngle: M.angle(0), endAngle: M.angle(1), clockwise: false)
        context.setLineWidth(width)
        context.setStrokeColor(color)
        context.strokePath()
    }

    /// One line of text with its cap height centered on `center`.
    static func text(_ context: CGContext, _ string: String, center: CGPoint, font: NSFont,
                     tracking: CGFloat = 0, color: CGColor) {
        let (line, width) = line(string, font: font, tracking: tracking, color: color)
        saved(context) {
            context.translateBy(x: center.x - width / 2, y: center.y + font.capHeight / 2)
            context.scaleBy(x: 1, y: -1)
            context.textMatrix = .identity
            context.textPosition = .zero
            CTLineDraw(line, context)
        }
    }

    static func line(_ string: String, font: NSFont, tracking: CGFloat = 0,
                     color: CGColor = white(1)) -> (line: CTLine, width: CGFloat) {
        let text = NSAttributedString(string: string, attributes: [
            .font: font, .kern: tracking,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ])
        let line = CTLineCreateWithAttributedString(text)
        return (line, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) - tracking)
    }

    // MARK: Parts

    private static func base(_ context: CGContext, _ key: Key) {
        let pale = key.pale
        saved(context) {
            context.setShadow(offset: CGSize(width: 0, height: -5 * key.scale), blur: 8 * key.scale,
                              color: white(0, pale ? 0.26 : 0.6))
            context.setFillColor(white(pale ? 0.8 : 0.1))
            context.fillEllipse(in: circle(M.rim - 0.5))
        }
        bezel(context, pale: pale)
        face(context, pale: pale, scale: key.scale)
        channel(context, pale: pale)
        ticks(context, key.marks, minor: pale ? ink(0.34) : white(1, 0.24), major: pale ? ink(0.78) : white(1, 0.62))
        let numerals = NSFont.systemFont(ofSize: 9, weight: .semibold, width: .condensed)
        for mark in key.marks {
            guard let label = mark.label else { continue }
            text(context, label, center: M.point(M.angle(mark.fraction), M.markRadius), font: numerals,
                 tracking: 0.2, color: pale ? ink(0.74) : white(1, 0.62))
        }
        // In the gap at the bottom, under the ends of the sweep.
        for (label, degrees) in [(key.start, 119.0), (key.end, 61.0)] {
            guard let label else { continue }
            text(context, label, center: M.point(CGFloat(degrees * .pi / 180), M.scaleRadius),
                 font: .monospacedDigitSystemFont(ofSize: 11, weight: .medium), tracking: 0.3,
                 color: pale ? ink(0.62) : white(1, 0.5))
        }
    }

    /// Turned metal: gunmetal in dark, aluminium in light. Reflections run
    /// around the ring, the section is domed, and the rim is coin-edged.
    private static func bezel(_ context: CGContext, pale: Bool) {
        let metal: [CGFloat] = pale
            ? [0.97, 0.80, 0.93, 0.99, 0.86, 0.76, 0.88, 0.98, 0.90, 0.79, 0.92, 0.97]
            : [0.36, 0.13, 0.20, 0.33, 0.15, 0.09, 0.17, 0.30, 0.16, 0.10, 0.21, 0.36]
        ring(context, M.rim, M.face - 1) {
            let stops = metal.enumerated().map { (CGFloat($0.offset) / CGFloat(metal.count - 1), white($0.element)) }
            if let gradient = gradient(stops) {
                CGContextDrawConicGradient(context, gradient, CGPoint(x: M.center, y: M.center), -128 * .pi / 180)
            }
            radial(context, [(0, white(0, pale ? 0.3 : 0.55)), (0.18, white(0, 0)), (0.45, white(1, pale ? 0.35 : 0.1)),
                             (0.7, white(0, 0)), (1, white(0, pale ? 0.28 : 0.55))],
                   from: M.face - 1, to: M.rim)
        }
        context.setLineWidth(0.3)
        for step in 0..<9 {
            let bright = step.isMultiple(of: 2)
            context.setStrokeColor(bright ? white(1, pale ? 0.45 : 0.055) : white(0, pale ? 0.07 : 0.25))
            context.strokeEllipse(in: circle(M.rim - 4.2 - CGFloat(step) * 0.72))
        }
        // Each notch of the coin edge is a dark cut with a lit flank.
        let notches = 180
        context.setLineWidth(0.7)
        for (shift, color) in [(0, white(0, pale ? 0.22 : 0.5)), (0.42, white(1, pale ? 0.5 : 0.1))] {
            context.beginPath()
            for index in 0..<notches {
                let angle = (CGFloat(index) + shift) / CGFloat(notches) * 2 * .pi
                context.move(to: M.point(angle, M.rim - 0.6))
                context.addLine(to: M.point(angle, M.rim - 3.2))
            }
            context.setStrokeColor(color)
            context.strokePath()
        }
        ring(context, M.rim, M.rim - 0.8) {
            vertical(context, [(0, white(1, pale ? 0.95 : 0.62)), (0.45, white(1, pale ? 0.25 : 0.1)),
                               (1, white(0, pale ? 0.34 : 0.5))], radius: M.rim)
        }
        if pale {
            // Pale metal on a pale panel needs its own outline.
            context.setLineWidth(0.6)
            context.setStrokeColor(white(0, 0.2))
            context.strokeEllipse(in: circle(M.rim - 0.1))
        }
        // The step down to the face: shaded at the top, lit at the bottom.
        ring(context, M.face + 2.2, M.face - 1) {
            vertical(context, [(0, white(0, pale ? 0.5 : 0.85)), (0.4, white(0, pale ? 0.18 : 0.5)),
                               (0.62, white(1, 0.05)), (1, white(1, pale ? 0.95 : 0.42))], radius: M.face)
        }
    }

    /// Satin black, or porcelain in light, in the shadow of the bezel.
    private static func face(_ context: CGContext, pale: Bool, scale: CGFloat) {
        saved(context) {
            context.addEllipse(in: circle(M.face))
            context.clip()
            if pale {
                radial(context, [(0, color(0xFEFEFC)), (0.62, color(0xF8F9F9)), (1, color(0xE6E9ED))], to: M.face)
            } else {
                radial(context, [(0, white(0.105)), (0.55, white(0.062)), (1, white(0.022))], to: M.face,
                       center: CGPoint(x: M.center, y: M.center - 14))
            }
            context.setShadow(offset: CGSize(width: 0, height: (pale ? -3.5 : -4) * scale),
                              blur: (pale ? 8 : 9) * scale, color: white(0, pale ? 0.42 : 0.95))
            context.addEllipse(in: circle(M.face + 30))
            context.addEllipse(in: circle(M.face + 0.5))
            context.setFillColor(white(0))
            context.fillPath(using: .evenOdd)
        }
    }

    /// Recessed channel the lit arc sits in.
    private static func channel(_ context: CGContext, pale: Bool) {
        context.setLineCap(.round)
        strokeArc(context, width: M.arcWidth + 1.8, white(0, pale ? 0.13 : 0.75))
        strokeArc(context, width: M.arcWidth + 0.4, pale ? color(0xEDEFF2) : white(0.085))
        strokeArc(context, radius: M.arc - M.arcWidth / 2 - 0.6, width: 0.6, white(1, pale ? 0.9 : 0.1))
        context.setLineCap(.butt)
    }

    private static func ticks(_ context: CGContext, _ marks: [HeroGauge.Mark], minor: CGColor, major: CGColor) {
        for (isMajor, color, width) in [(false, minor, CGFloat(0.8)), (true, major, 1.6)] {
            context.beginPath()
            for mark in marks where mark.major == isMajor {
                let angle = M.angle(mark.fraction)
                context.move(to: M.point(angle, M.tickOuter))
                context.addLine(to: M.point(angle, M.tickOuter - (isMajor ? M.majorTick : M.minorTick)))
            }
            context.setLineWidth(width)
            context.setStrokeColor(color)
            context.strokePath()
        }
    }

    private static func lit(_ context: CGContext, _ key: Key, glows: Bool) {
        context.setLineCap(.round)
        if glows {
            // Light falling on the bezel and the face around the arc.
            let spill: [(CGFloat, CGFloat)] = key.pale
                ? [(16, 0.05), (12, 0.06), (9, 0.09), (6.6, 0.14)]
                : [(28, 0.025), (24, 0.03), (20, 0.045), (16.5, 0.05), (13.5, 0.07), (10.5, 0.11), (7.5, 0.2)]
            for (width, alpha) in spill { strokeArc(context, width: width, white(1, alpha)) }
        }
        strokeArc(context, width: M.arcWidth, white(1))
        context.setLineCap(.butt)
        saved(context) {
            if glows, !key.pale {
                context.setShadow(offset: .zero, blur: 3 * key.scale, color: white(1, 0.8))
            }
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            ticks(context, key.marks, minor: white(1, 0.9), major: white(1))
            context.endTransparencyLayer()
        }
    }

    private static func core(_ context: CGContext, pale: Bool) {
        context.setLineCap(.round)
        if pale {
            strokeArc(context, radius: M.arc - 0.7, width: 1.1, white(1, 0.3))
        } else {
            for (width, alpha) in [(CGFloat(2.6), CGFloat(0.25)), (1.7, 0.4), (0.9, 0.75)] {
                strokeArc(context, width: width, white(1, alpha))
            }
        }
    }

    /// Cover glass: one soft reflection across the upper face.
    private static func glass(_ context: CGContext, pale: Bool) {
        context.addEllipse(in: circle(M.face - 1))
        context.clip()
        context.addEllipse(in: CGRect(x: M.center - M.face * 0.8, y: M.center - M.face * 0.96,
                                      width: M.face * 1.6, height: M.face))
        context.clip()
        guard let gradient = gradient([(0, white(1, pale ? 0.3 : 0.11)), (0.7, white(1, pale ? 0.03 : 0.012)),
                                       (1, white(1, 0))]) else { return }
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: M.center - M.face),
                                   end: CGPoint(x: 0, y: M.center + M.face * 0.04), options: [])
    }

    private static func needle(_ context: CGContext, _ color: CGColor) {
        let y = M.center
        context.beginPath()
        context.addLines(between: [CGPoint(x: M.center + M.needleInner, y: y - 1.7),
                                   CGPoint(x: M.center + M.needleOuter, y: y - 0.55),
                                   CGPoint(x: M.center + M.needleOuter, y: y + 0.55),
                                   CGPoint(x: M.center + M.needleInner, y: y + 1.7)])
        context.closePath()
        context.setFillColor(color)
        context.fillPath()
    }

    /// The one hot spot on the dial: the needle tip, where the lit sweep ends.
    private static func hotSpot(_ context: CGContext, pale: Bool) {
        let tip = CGPoint(x: M.center + M.arc, y: M.center)
        let radius: CGFloat = pale ? 9 : 12
        saved(context) {
            context.addEllipse(in: circle(radius, x: tip.x))
            context.clip()
            radial(context, [(0, white(1, pale ? 0.42 : 0.75)), (0.35, white(1, pale ? 0.26 : 0.42)),
                             (0.65, white(1, pale ? 0.08 : 0.12)), (1, white(1, 0))], to: radius, center: tip)
        }
        context.setFillColor(white(1))
        context.fillEllipse(in: circle(3.4, x: tip.x))
    }
}

// MARK: - Segmented readout

/// An instrument display: seven segments for digits, fourteen for Latin
/// letters, the unlit segments showing faintly behind the lit ones. Every
/// digit takes the same width, so nothing moves as a countdown runs. A string
/// the segments cannot spell is set in condensed type under the same light.
private struct GaugeReadout: Equatable {
    /// Nil shows the whole display unlit.
    var text: String?
    var unit: String?
    var ink: CGColor
    /// Light around the lit segments; nil for none.
    var glow: CGColor?
    var pale: Bool
    var scale: CGFloat

    static let size = CGSize(width: GaugeMetrics.readoutWidth + 32, height: GaugeMetrics.readoutHeight + 26)

    private enum Glyph {
        case digit(Character), letter(Character), colon, point
    }

    private struct Cell {
        let glyph: Glyph
        /// Left edge and height, in display heights.
        let x: CGFloat
        let height: CGFloat
    }

    private static let digitWidth: CGFloat = 0.56
    private static let letterWidth: CGFloat = 0.66
    private static let spacing: CGFloat = 0.17
    /// Letters after a number ("7H 30M") are units and stay small.
    private static let unitHeight: CGFloat = 0.6
    private static let slant: CGFloat = 0.105
    private static let unlit = "8:88:88"
    /// Below this the segments blur together and type reads better.
    private static let smallestCell: CGFloat = 15
    private static let unitFont = NSFont.systemFont(ofSize: 11, weight: .medium)

    /// Segments clockwise from the top (a to f), the middle bar in one piece
    /// (g) or two (g, h), diagonals i, k, l, n and the center post j, m.
    private static let digits: [Character: String] = [
        "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc",
        "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g"
    ]
    private static let letters: [Character: String] = [
        "A": "abcefgh", "B": "abcdhjm", "C": "adef", "D": "abcdjm", "E": "adefgh", "F": "aefg", "G": "acdefh",
        "H": "bcefgh", "I": "adjm", "J": "bcde", "K": "efgkn", "L": "def", "M": "bcefik", "N": "bcefin",
        "O": "abcdef", "P": "abefgh", "Q": "abcdefn", "R": "abefghn", "S": "acdfgh", "T": "ajm", "U": "bcdef",
        "V": "efkl", "W": "bcefln", "X": "ikln", "Y": "ikm", "Z": "adkl"
    ]

    func image() -> CGImage? {
        GaugeArt.image(Self.size, scale: scale, draw)
    }

    private func draw(_ context: CGContext) {
        let unitWidth = unit.map { GaugeArt.line($0, font: Self.unitFont, tracking: 0.6).width + 4 } ?? 0
        let room = GaugeMetrics.readoutWidth - unitWidth
        let middle = CGPoint(x: Self.size.width / 2, y: Self.size.height / 2)
        var bottom = middle.y
        var right = middle.x

        if text == "\u{221E}" {
            lighting(context) { infinity(context, center: middle) }
            return
        }
        let layout = Self.layout(text ?? Self.unlit)
        let height = layout.map { min(GaugeMetrics.readoutHeight, room / $0.width) } ?? 0
        if let layout, height >= Self.smallestCell {
            let origin = CGPoint(x: middle.x - (layout.width * height + unitWidth) / 2, y: middle.y - height / 2)
            context.saveGState()
            context.translateBy(x: origin.x, y: origin.y)
            context.concatenate(CGAffineTransform(a: 1, b: 0, c: -Self.slant, d: 1, tx: Self.slant * height / 2, ty: 0))
            let ghost = pale ? GaugeArt.ink(0.08) : GaugeArt.white(1, 0.09)
            fill(context, layout.cells, height: height, lit: false, ghost)
            if text != nil {
                lighting(context) { fill(context, layout.cells, height: height, lit: true, ink) }
            }
            context.restoreGState()
            bottom = middle.y + height / 2
            right = origin.x + layout.width * height
        } else if let text {
            // Same size as the digits, narrowed until it fits.
            var size: CGFloat = 34
            var width = room
            while size > 11 {
                width = GaugeArt.line(text, font: Self.typeface(size)).width
                if width <= room { break }
                size -= 1
            }
            let font = Self.typeface(size)
            let center = CGPoint(x: middle.x - unitWidth / 2, y: middle.y)
            lighting(context) { GaugeArt.text(context, text, center: center, font: font, color: ink) }
            bottom = middle.y + font.capHeight / 2
            right = center.x + width / 2
        }
        if let unit, text != nil {
            GaugeArt.text(context, unit, center: CGPoint(x: right + 2.5 + unitWidth / 2, y: bottom - Self.unitFont.capHeight / 2),
                          font: Self.unitFont, tracking: 0.6, color: pale ? GaugeArt.ink(0.66) : GaugeArt.white(1, 0.6))
        }
    }

    private static func typeface(_ size: CGFloat) -> NSFont {
        .systemFont(ofSize: size, weight: .medium, width: .condensed)
    }

    /// Lit segments glow in the dark; on porcelain, like liquid crystal, they
    /// drop a small shadow on the plate behind them.
    private func lighting(_ context: CGContext, _ draw: () -> Void) {
        context.saveGState()
        if pale {
            context.setShadow(offset: CGSize(width: scale, height: -1.6 * scale), blur: 1.6 * scale,
                              color: GaugeArt.white(0, 0.22))
        } else if let glow {
            context.setShadow(offset: .zero, blur: 8 * scale, color: glow)
        }
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        draw()
        context.endTransparencyLayer()
        context.restoreGState()
    }

    /// Nil when a character has no segments.
    private static func layout(_ text: String) -> (cells: [Cell], width: CGFloat)? {
        var cells: [Cell] = []
        var x: CGFloat = 0
        let isWord = !text.contains { digits[$0] != nil && $0 != "-" }
        for raw in text.uppercased() {
            let character: Character = raw == "\u{2014}" || raw == "\u{2013}" ? "-" : raw
            if character == ":" {
                cells.append(Cell(glyph: .colon, x: x, height: 1))
                x += 0.24
            } else if character == "." || character == "," {
                cells.append(Cell(glyph: .point, x: x - spacing * 0.72, height: 1))
                x += 0.06
            } else if character == " " || character == "\u{00A0}" || character == "\u{202F}" {
                x += spacing
            } else if digits[character] != nil {
                cells.append(Cell(glyph: .digit(character), x: x, height: 1))
                x += digitWidth + spacing
            } else if letters[character] != nil {
                let height = isWord ? 1 : unitHeight
                cells.append(Cell(glyph: .letter(character), x: isWord ? x : x - 0.03, height: height))
                x += (letterWidth + spacing) * height + (isWord ? 0 : 0.02)
            } else {
                return nil
            }
        }
        guard !cells.isEmpty else { return nil }
        return (cells, x - spacing)
    }

    private func fill(_ context: CGContext, _ cells: [Cell], height: CGFloat, lit: Bool, _ color: CGColor) {
        context.beginPath()
        for cell in cells {
            let size = height * cell.height
            let origin = CGPoint(x: cell.x * height, y: height - size)
            func add(_ points: [CGPoint]) {
                context.addLines(between: points.map { CGPoint(x: origin.x + $0.x, y: origin.y + $0.y) })
                context.closePath()
            }
            func dot(_ y: CGFloat) {
                let side = height * 0.13
                context.addRect(CGRect(x: origin.x, y: y - side / 2, width: side, height: side))
            }
            switch cell.glyph {
            case .digit(let character), .letter(let character):
                let on = (Self.digits[character] ?? Self.letters[character]) ?? ""
                let isLetter = Self.letters[character] != nil
                for (name, shape) in Self.segments(height: size, isLetter: isLetter)
                where (text != nil && on.contains(name)) == lit {
                    add(shape)
                }
            case .colon where lit == (text != nil):
                dot(height * 0.3)
                dot(height * 0.7)
            case .point where lit:
                dot(height * 0.935)
            default:
                break
            }
        }
        context.setFillColor(color)
        context.fillPath()
    }

    /// One cell's segments as polygons, mitred where they meet.
    private static func segments(height: CGFloat, isLetter: Bool) -> [(name: Character, shape: [CGPoint])] {
        let width = height * (isLetter ? letterWidth : digitWidth)
        let thick = height * (isLetter ? 0.105 : 0.135)
        let half = thick / 2
        let gap = height * 0.026
        let middle = height / 2
        let corner = gap + thick * 0.12
        func polygon(_ points: (CGFloat, CGFloat)...) -> [CGPoint] { points.map { CGPoint(x: $0.0, y: $0.1) } }
        func bar(_ y: CGFloat, inward: CGFloat) -> [CGPoint] {
            polygon((corner, y), (width - corner, y), (width - gap - thick, y + inward), (gap + thick, y + inward))
        }
        func side(_ x: CGFloat, inward: CGFloat, upper: Bool) -> [CGPoint] {
            let up: CGFloat = upper ? -1 : 1
            let tip = middle + up * gap / 2
            return polygon((x, upper ? corner : height - corner), (x + inward, upper ? gap + thick : height - gap - thick),
                           (x + inward, tip + up * half), (x + inward / 2, tip), (x, tip + up * half * 0.9))
        }
        func crossbar(_ from: CGFloat, _ to: CGFloat) -> [CGPoint] {
            polygon((from, middle), (from + half, middle - half), (to - half, middle - half), (to, middle),
                    (to - half, middle + half), (from + half, middle + half))
        }
        var result: [(Character, [CGPoint])] = [
            ("a", bar(0, inward: thick)), ("d", bar(height, inward: -thick)),
            ("b", side(width, inward: -thick, upper: true)), ("c", side(width, inward: -thick, upper: false)),
            ("f", side(0, inward: thick, upper: true)), ("e", side(0, inward: thick, upper: false))
        ]
        let edge = half + gap * 0.9
        guard isLetter else {
            result.append(("g", crossbar(edge, width - edge)))
            return result
        }
        let center = width / 2
        result.append(("g", crossbar(edge, center - gap / 2)))
        result.append(("h", crossbar(center + gap / 2, width - edge)))
        func post(_ top: CGFloat, _ bottom: CGFloat) -> [CGPoint] {
            polygon((center, top), (center + half, top + half), (center + half, bottom - half), (center, bottom),
                    (center - half, bottom - half), (center - half, top + half))
        }
        result.append(("j", post(thick + gap, middle - gap / 2)))
        result.append(("m", post(middle + gap / 2, height - thick - gap)))
        let slope = thick * 1.08
        let outer = CGPoint(x: thick + gap * 1.3, y: thick + gap * 1.3)
        let inner = CGPoint(x: center - half - gap, y: middle - half - gap)
        for (name, right, down) in [(Character("i"), false, false), ("k", true, false), ("l", false, true), ("n", true, true)] {
            func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: right ? width - x : x, y: down ? height - y : y)
            }
            result.append((name, [place(outer.x, outer.y), place(outer.x, outer.y + slope),
                                  place(inner.x, inner.y), place(inner.x, inner.y - slope)]))
        }
        return result
    }

    /// Two loops in eight strokes with the display's own gaps between them.
    private func infinity(_ context: CGContext, center: CGPoint) {
        let height: CGFloat = 34
        let strokes = 8
        context.beginPath()
        for index in 0..<strokes {
            let from = 2 * CGFloat.pi * (CGFloat(index) + 0.5) / CGFloat(strokes) + 0.035
            let to = 2 * CGFloat.pi * (CGFloat(index) + 1.5) / CGFloat(strokes) - 0.035
            context.addLines(between: (0...24).map { step in
                let t = from + (to - from) * CGFloat(step) / 24
                return CGPoint(x: center.x + height * 0.62 * sin(t), y: center.y - height * 0.3 * sin(2 * t))
            })
        }
        context.setLineWidth(height * 0.135)
        context.setLineJoin(.round)
        context.setStrokeColor(ink)
        context.strokePath()
    }
}

// MARK: - Layers

/// The dial as Core Animation layers. A new value moves two things, the
/// needle's rotation and the light's mask, and both spring in the render
/// server: the main thread draws nothing while the needle moves or the page
/// around the dial slides.
private final class GaugeDialView: NSView {
    struct State: Equatable {
        var progress: Double
        var isOn: Bool
        var glows: Bool
        var tint: CGColor
        var readoutInk: CGColor
        var readout: String?
        var unit: String?
        var marks: [HeroGauge.Mark]
        var start: String?
        var end: String?
        var pale: Bool
    }

    private typealias M = GaugeMetrics
    private static let bounds = CGRect(x: 0, y: 0, width: M.full, height: M.full)
    /// The mask starts a little before the sweep, to keep the arc's round end.
    private static let lead = 3.0

    private let base = CALayer(), glass = CALayer(), digits = CALayer()
    private let wash = CALayer(), washShape = CALayer()
    private let light = CALayer(), lightTint = CALayer(), lightShape = CALayer(), lightCore = CALayer()
    private let ramp = CAGradientLayer()
    private let needleShadow = CALayer(), needle = CALayer(), needleBody = CALayer()
    private let hotSpot = CALayer(), hotShape = CALayer(), hotCore = CALayer()
    private var state: State?
    private var readout: GaugeReadout?
    private var artKey: GaugeArt.Key?

    init() {
        super.init(frame: Self.bounds)
        let root = CALayer()
        layer = root
        wantsLayer = true
        layerContentsRedrawPolicy = .never

        ramp.type = .conic
        ramp.startPoint = CGPoint(x: 0.5, y: 0.5)
        let start = (135 - Self.lead) * .pi / 180
        // Layer space has y up, and the gradient turns the other way there, so
        // it runs from the start of the sweep back through the unlit part.
        ramp.endPoint = CGPoint(x: 0.5 + cos(start) / 2, y: 0.5 - sin(start) / 2)
        wash.mask = washShape
        lightTint.mask = lightShape
        light.mask = ramp
        light.addSublayer(lightTint)
        light.addSublayer(lightCore)
        hotSpot.mask = hotShape
        [needleBody, hotSpot, hotCore].forEach(needle.addSublayer)
        for layer in [base, glass, wash, washShape, light, lightTint, lightShape, lightCore, ramp,
                      needleShadow, needle, needleBody, hotSpot, hotShape, hotCore] {
            layer.frame = Self.bounds
        }
        // The light falls from above, so the shadow sits just under the hand.
        needleShadow.position.y -= 1.5
        digits.frame = CGRect(x: (M.full - GaugeReadout.size.width) / 2, y: (M.full - GaugeReadout.size.height) / 2,
                              width: GaugeReadout.size.width, height: GaugeReadout.size.height)
        [base, wash, light, needleShadow, needle, digits, glass].forEach(root.addSublayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize { Self.bounds.size }
    /// The SwiftUI view around it takes the clicks and drags.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        if let state { show(state, animated: false) }
    }

    func show(_ new: State, animated: Bool) {
        let old = state
        state = new
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let key = GaugeArt.Key(pale: new.pale, scale: scale, marks: new.marks, start: new.start, end: new.end)
        guard old != new || artKey != key else { return }
        let animates = animated && window != nil && old != nil

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let art = GaugeArt.set(for: key)
        if artKey != key {
            artKey = key
            base.contents = art.base
            glass.contents = art.glass
            washShape.contents = art.wash
            lightCore.contents = art.core
            needleShadow.contents = art.needleShadow
            hotShape.contents = art.hotSpot
            hotCore.contents = art.hotCore
            let low: CGFloat = new.pale ? 0.45 : 0.16
            ramp.colors = [0, 0, 1, low + (1 - low) * 0.38, low].map { GaugeArt.white(1, $0) }
        }
        let blooms = new.isOn && new.glows
        let idle = new.pale ? GaugeArt.ink(0.24) : GaugeArt.white(1, 0.2)
        wash.backgroundColor = new.tint
        lightTint.backgroundColor = new.isOn ? new.tint : idle
        lightShape.contents = blooms ? art.lit : art.litPlain
        needleBody.contents = new.isOn ? art.needle : art.idleNeedle
        hotSpot.backgroundColor = new.tint
        fade(wash, visible: blooms, animates)
        fade(lightCore, visible: new.isOn, animates)
        fade(light, visible: new.progress > 0, animates)
        fade(hotSpot, visible: new.isOn, animates)
        fade(hotCore, visible: new.isOn, animates)
        move(to: new.progress, from: old?.progress, animates)

        let text = GaugeReadout(text: new.readout, unit: new.unit, ink: new.readoutInk,
                                glow: blooms ? new.tint.copy(alpha: 0.75) : nil, pale: new.pale, scale: scale)
        if text != readout {
            readout = text
            digits.contents = text.image()
        }
    }

    private func fade(_ layer: CALayer, visible: Bool, _ animated: Bool) {
        let target: Float = visible ? 1 : 0
        guard layer.opacity != target else { return }
        if animated {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = layer.presentation()?.opacity ?? layer.opacity
            fade.duration = 0.2
            layer.add(fade, forKey: "fade")
        }
        layer.opacity = target
    }

    private static func locations(_ progress: Double) -> [NSNumber] {
        let head = (progress * 270 + lead) / 360
        return [0, 1 - head - 0.0015, 1 - head, 1 - head / 2, 1].map { NSNumber(value: $0) }
    }

    private static func rotation(_ progress: Double) -> Double {
        -(135 + 270 * progress) * .pi / 180
    }

    private func move(to progress: Double, from old: Double?, _ animated: Bool) {
        guard progress != old else { return }
        // Where the needle is now, read back from the mask: a layer's rotation
        // reads back wrapped to half a turn.
        var current = old ?? progress
        if animated, let shown = ramp.presentation()?.locations, shown.count == 5 {
            current = ((1 - shown[2].doubleValue) * 360 - Self.lead) / 270
        }
        ramp.locations = Self.locations(progress)
        for layer in [needle, needleShadow] {
            layer.setValue(Self.rotation(progress), forKeyPath: "transform.rotation.z")
        }
        guard animated else {
            ramp.removeAnimation(forKey: "sweep")
            [needle, needleShadow].forEach { $0.removeAnimation(forKey: "sweep") }
            return
        }
        func spring(_ keyPath: String, _ from: Any, _ to: Any) -> CASpringAnimation {
            let spring = CASpringAnimation(perceptualDuration: 0.3, bounce: 0.12)
            spring.keyPath = keyPath
            spring.fromValue = from
            spring.toValue = to
            spring.duration = spring.settlingDuration
            return spring
        }
        ramp.add(spring("locations", Self.locations(current), Self.locations(progress)), forKey: "sweep")
        for layer in [needle, needleShadow] {
            layer.add(spring("transform.rotation.z", Self.rotation(current), Self.rotation(progress)), forKey: "sweep")
        }
    }
}

private struct GaugeDial: NSViewRepresentable {
    let progress: Double
    let isOn: Bool
    let glows: Bool
    let tint: Color
    let readoutTint: Color?
    let readout: String?
    let unit: String?
    let marks: [HeroGauge.Mark]
    let scale: (start: String, end: String)?

    func makeNSView(context: Context) -> GaugeDialView { GaugeDialView() }

    func updateNSView(_ view: GaugeDialView, context: Context) {
        let pale = context.environment.colorScheme == .light
        // Resolved here, since a layer keeps one plain color.
        func resolved(_ color: Color) -> CGColor {
            var result = GaugeArt.white(1)
            NSAppearance(named: pale ? .aqua : .darkAqua)?.performAsCurrentDrawingAppearance {
                result = (NSColor(color).usingColorSpace(.sRGB) ?? .white).cgColor
            }
            return result
        }
        view.show(GaugeDialView.State(progress: progress, isOn: isOn, glows: glows, tint: resolved(tint),
                                      readoutInk: resolved(readoutTint ?? HUDInk.primary),
                                      readout: readout, unit: unit.flatMap { $0.isEmpty ? nil : $0 }, marks: marks,
                                      start: scale?.start, end: scale?.end, pale: pale),
                  animated: !context.environment.accessibilityReduceMotion)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: GaugeDialView, context: Context) -> CGSize? {
        CGSize(width: GaugeMetrics.full, height: GaugeMetrics.full)
    }
}

// MARK: - Gauge

/// Physical instrument dial: turned metal bezel, recessed face under glass,
/// and a backlit arc around the rim whose light ramps along the sweep, dim at
/// the start and hottest at the value, where the needle's tip carries the one
/// hot spot. The readout is a segmented display with its unlit segments
/// showing. In light the face is porcelain, the light a saturated color and
/// the readout liquid crystal. Off shows the dial and its display unlit;
/// `glows: false` lights the arc in `tint` with no bloom.
/// Nothing redraws while the needle moves: see `GaugeArt` and `GaugeDialView`.
/// With `drag`, the pointer follows the cursor around the sweep; the parent
/// snaps the reported fraction to its detents and commits on release.
struct HeroGauge: View {
    /// Pointer dragging. `changed` gets the fraction of the sweep under the
    /// cursor (0 at the lower left, 1 at the lower right) on every move;
    /// `ended` fires once on release.
    struct Drag {
        var changed: (Double) -> Void
        var ended: () -> Void
    }

    /// One tick of a dial whose steps are not even.
    struct Mark: Hashable {
        var fraction: Double
        var major: Bool
        /// Small numeral inside the tick.
        var label: String?
    }

    var value: Double?
    var isOn: Bool
    var readout: String?
    /// Small spaced unit set on the readout's baseline ("%").
    var unit: String?
    var caption: String?
    /// Numerals at the start and end of the scale, such as "0" and "100".
    var scale: (start: String, end: String)?
    /// Light color; nil uses the panel accent.
    var tint: Color?
    /// Readout digit color; nil keeps the numerals in the primary ink.
    var readoutTint: Color?
    /// False lights the arc, ticks and needle in `tint` with no bloom,
    /// backlight or digit glow (a neutral, unpowered reading).
    var glows: Bool
    /// Major tick intervals across the sweep: 10 marks every tenth, 7 marks
    /// seven detents.
    var majorTicks: Int
    /// Exact tick positions; replaces the even ticks.
    var marks: [Mark]?
    var accessibilityLabel: String
    var accessibilityValue: String?
    var action: (() -> Void)?
    var drag: Drag?
    /// Accessibility increment (+1) and decrement (-1).
    var adjust: ((Int) -> Void)?

    @Environment(\.panelAccent) private var accent
    /// Set while a drag is under way, so its release is not also a tap.
    @State private var dragged = false
    /// The last reported fraction, so the drag cannot wrap across the gap.
    @State private var dragFraction: Double?

    init(value: Double?,
         isOn: Bool,
         readout: String?,
         unit: String? = nil,
         caption: String?,
         scale: (start: String, end: String)? = nil,
         tint: Color? = nil,
         readoutTint: Color? = nil,
         glows: Bool = true,
         majorTicks: Int = 10,
         marks: [Mark]? = nil,
         accessibilityLabel: String,
         accessibilityValue: String? = nil,
         action: (() -> Void)? = nil,
         drag: Drag? = nil,
         adjust: ((Int) -> Void)? = nil) {
        self.value = value
        self.isOn = isOn
        self.readout = readout
        self.unit = unit
        self.caption = caption
        self.scale = scale
        self.tint = tint
        self.readoutTint = readoutTint
        self.glows = glows
        self.majorTicks = majorTicks
        self.marks = marks
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityValue = accessibilityValue
        self.action = action
        self.drag = drag
        self.adjust = adjust
    }

    private static let size = GaugeMetrics.size
    private static let captionInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.45, light: 0x12161C, 0.6)

    private struct Adjustable: ViewModifier {
        let adjust: ((Int) -> Void)?

        @ViewBuilder
        func body(content: Content) -> some View {
            if let adjust {
                content.accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: adjust(1)
                    case .decrement: adjust(-1)
                    @unknown default: break
                    }
                }
            } else {
                content
            }
        }
    }

    var body: some View {
        if let action {
            Button {
                guard !dragged else {
                    dragged = false
                    return
                }
                PanelHaptics.tap()
                action()
            } label: {
                dial
            }
            // A draggable dial does not squish while it is held.
            .buttonStyle(TactilePressStyle(scale: drag == nil ? 0.97 : 1))
            .simultaneousGesture(pointerDrag, including: drag == nil ? .subviews : .all)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(accessibilityValue ?? readout ?? "")
            .modifier(Adjustable(adjust: adjust))
        } else {
            dial
                .gesture(pointerDrag, including: drag == nil ? .subviews : .all)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue(accessibilityValue ?? readout ?? "")
                .modifier(Adjustable(adjust: adjust))
        }
    }

    private var pointerDrag: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { change in
                guard let drag else { return }
                let dx = change.location.x - Self.size / 2
                let dy = change.location.y - Self.size / 2
                // Near the hub the angle is noise.
                guard dx * dx + dy * dy > 324 else { return }
                let fraction = Self.sweepFraction(dx: dx, dy: dy, previous: dragFraction)
                dragged = true
                dragFraction = fraction
                drag.changed(fraction)
            }
            .onEnded { _ in
                dragFraction = nil
                guard let drag, dragged else { return }
                drag.ended()
                // A release inside the dial also reaches the button, which
                // clears the flag; one outside it does not.
                DispatchQueue.main.async { dragged = false }
            }
    }

    /// The sweep runs clockwise from 135 degrees (lower left) through the top
    /// to 45 degrees (lower right). In the gap at the bottom, or on a jump
    /// across it, the pointer holds the end the drag came from, so
    /// overshooting the top of the scale never flips it to the bottom.
    private static func sweepFraction(dx: CGFloat, dy: CGFloat, previous: Double?) -> Double {
        var offset = (atan2(Double(dy), Double(dx)) * 180 / .pi - 135).truncatingRemainder(dividingBy: 360)
        if offset < 0 { offset += 360 }
        let held: Double = (previous ?? (offset < 315 ? 1 : 0)) >= 0.5 ? 1 : 0
        guard offset <= 270 else { return held }
        let fraction = offset / 270
        if let previous, abs(fraction - previous) > 0.5 { return held }
        return fraction
    }

    private var dial: some View {
        GaugeDial(progress: min(1, max(0, value ?? 0)),
                  isOn: isOn,
                  glows: glows,
                  tint: tint ?? accent,
                  readoutTint: readoutTint,
                  readout: readout,
                  unit: unit,
                  marks: marks ?? Self.evenMarks(majors: max(1, majorTicks)),
                  scale: scale)
            .frame(width: GaugeMetrics.full, height: GaugeMetrics.full)
            .allowsHitTesting(false)
            .overlay {
                // Hung under the readout, which keeps its place without it.
                if readout != nil, let caption, !caption.isEmpty {
                    PanelTag(caption, color: isOn ? tint ?? accent : Self.captionInk, fits: true)
                        .frame(width: GaugeMetrics.captionWidth)
                        .offset(y: GaugeMetrics.captionOffset)
                        .allowsHitTesting(false)
                }
            }
            .padding(-GaugeMetrics.margin)
            .contentShape(Circle())
    }

    /// Major marks spread evenly, each interval split in five.
    private static func evenMarks(majors: Int) -> [Mark] {
        let steps = majors * 5
        return (0...steps).map { Mark(fraction: Double($0) / Double(steps), major: $0 % 5 == 0) }
    }
}
