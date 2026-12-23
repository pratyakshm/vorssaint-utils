// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// A place's picture on Home, drawn on a 48-point grid in its own color. Like
/// `SettingsGlyph`: uncached vectors, drawn once, light from the upper left.
struct PlaceGlyph: View {
    let id: ToolPlace.ID
    let tint: Color
    var side: CGFloat = 44
    @Environment(\.self) private var environment

    var body: some View {
        let rgb = tint.resolve(in: environment)
        func mix(_ to: Double, _ share: Double) -> Color {
            func part(_ value: Float) -> Double { Double(value) + (to - Double(value)) * share }
            return Color(red: part(rgb.red), green: part(rgb.green), blue: part(rgb.blue))
        }
        let pen = Pen(glow: mix(1, 0.78), light: mix(1, 0.42), tint: tint, shade: mix(0, 0.38), deep: mix(0, 0.68))
        return Canvas { context, size in
            context.scaleBy(x: size.width / 48, y: size.height / 48)
            pen.draw(id, in: context)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

private struct Pen {
    let glow: Color, light: Color, tint: Color, shade: Color, deep: Color

    /// Front faces, dark faces behind glass, and bright paper.
    private var face: [Color] { [light, tint, shade] }
    private var glass: [Color] { [deep, shade] }
    private var paper: [Color] { [.white, glow] }

    func draw(_ id: ToolPlace.ID, in base: GraphicsContext) {
        var c = base

        func fill(_ path: Path, _ colors: [Color]) {
            let box = path.boundingRect
            c.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: box.origin,
                                               endPoint: CGPoint(x: box.maxX, y: box.maxY)))
        }
        func plate(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous)
        }
        func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        func line(_ points: [CGPoint], _ width: CGFloat) -> Path {
            var path = Path()
            path.addLines(points)
            return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        func arc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ from: Double, _ to: Double, _ width: CGFloat) -> Path {
            var path = Path()
            path.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .degrees(from), endAngle: .degrees(to),
                        clockwise: false)
            return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round))
        }

        switch id {
        case .mac:
            fill(plate(19, 33, 10, 9, 1), glass)
            fill(plate(12, 40, 24, 4, 2), face)
            fill(plate(2, 5, 44, 31, 6), face)
            fill(plate(5, 8, 38, 25, 3.5), glass)
            fill(arc(24, 26, 11, 180, 360, 4), [shade, shade])
            fill(arc(24, 26, 11, 180, 300, 4), [glow, light])
            fill(line([CGPoint(x: 24, y: 26), CGPoint(x: 28.5, y: 19)], 2.6), paper)
            fill(disc(24, 26, 2.8), paper)

        case .write:
            fill(plate(6, 6, 30, 38, 6), face)
            fill(plate(9.5, 10, 23, 30.5, 3), paper)
            fill(plate(13, 3, 16, 9, 3.5), [light, shade])
            for (y, w) in [(18.0, 15.0), (24.0, 15.0), (30.0, 8.0)] { fill(plate(13.5, y, w, 2.4, 1.2), [tint, shade]) }
            c.translateBy(x: 34, y: 31)
            c.rotate(by: .degrees(45))
            fill(plate(-4, -17, 8, 23, 2), [light, tint, deep])
            fill(plate(-4, -17, 8, 5, 2), [glow, light])
            var tip = Path()
            tip.addLines([CGPoint(x: -4, y: 6), CGPoint(x: 4, y: 6), CGPoint(x: 0, y: 14)])
            tip.closeSubpath()
            fill(tip, [.white, shade])

        case .launch:
            fill(line([CGPoint(x: 31, y: 31), CGPoint(x: 41, y: 41)], 8), [light, tint, deep])
            fill(disc(20, 20, 17.5), face)
            fill(disc(20, 20, 12.5), glass)
            fill(arc(20, 20, 8.6, 185, 265, 2.8), paper)

        case .island:
            fill(plate(7, 15, 34, 28, 8), face)
            fill(plate(12, 29, 24, 3, 1.5), paper)
            fill(plate(12, 35, 14, 3, 1.5), [glow, light])
            fill(plate(0.5, 3.5, 47, 20, 10), [light, tint, shade])
            fill(plate(2, 5, 44, 17, 8.5), [Color(white: 0.02), Color(white: 0.16)])
            fill(disc(11, 13.5, 4.4), [glow, tint])
            for (x, h) in [(29.0, 4.0), (32.6, 9.0), (36.2, 6.0)] { fill(plate(x, 13.5 - h / 2, 2.2, h, 1.1), paper) }

        case .sleep:
            fill(disc(21, 26, 18).subtracting(disc(30, 18, 14.5)), face)
            func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
                var path = Path()
                path.move(to: CGPoint(x: x, y: y - r))
                for (a, b) in [(r, 0.0), (0, r), (-r, 0), (0, -r)] {
                    path.addQuadCurve(to: CGPoint(x: x + a, y: y + b), control: CGPoint(x: x, y: y))
                }
                fill(path, [light, tint])
            }
            star(32, 14, 8)
            star(41, 25, 5)

        case .sound:
            fill(plate(3, 5, 42, 38, 8), face)
            fill(plate(6, 8, 36, 32, 5.5), glass)
            for (x, y) in [(14.0, 27.0), (24.0, 16.0), (34.0, 22.0)] {
                fill(plate(x - 1.3, 12, 2.6, 24, 1.3), [shade, deep])
                fill(plate(x - 1.3, y, 2.6, 36 - y, 1.3), [light, tint])
                fill(plate(x - 4.5, y - 3.2, 9, 6.4, 2.6), paper)
            }

        case .capture:
            fill(plate(14, 6, 20, 12, 4), [light, shade])
            fill(plate(2, 11, 44, 31, 8), face)
            fill(disc(24, 26.5, 12), paper)
            fill(disc(24, 26.5, 9.2), glass)
            fill(disc(24, 26.5, 5), [tint, deep])
            fill(disc(21, 23.2, 2.2), paper)
            fill(disc(39, 18, 2), paper)

        case .windows:
            fill(plate(12, 4, 34, 27, 6), [tint, deep])
            fill(plate(15, 12, 28, 16, 3), glass)
            fill(plate(2, 14, 36, 30, 6), face)
            fill(plate(5, 22, 30, 19, 3.5), paper)
            for x in [8.0, 13.0, 18.0] { fill(disc(x, 18.2, 1.6), paper) }
            fill(plate(5, 22, 10, 19, 3), [light, tint])

        case .input:
            fill(plate(2, 22, 44, 21, 6), [tint, deep])
            for (row, y) in [26.0, 32.0].enumerated() {
                for i in 0..<4 { fill(plate(6 + CGFloat(i) * 5.6 + CGFloat(row) * 1.6, y, 4.2, 4.2, 1.2), [light, tint]) }
            }
            fill(plate(8, 38, 16, 2.6, 1.3), [light, tint])
            fill(plate(26, 5, 19, 32, 9.5), face)
            fill(plate(28, 7, 15, 28, 7.5), paper)
            fill(plate(34, 11, 3, 8, 1.5), [tint, shade])

        case .apps:
            func side(_ points: [(CGFloat, CGFloat)], _ colors: [Color]) {
                var path = Path()
                path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
                path.closeSubpath()
                fill(path.strokedPath(StrokeStyle(lineWidth: 2, lineJoin: .round)).union(path), colors)
            }
            side([(24, 4), (43, 13.5), (24, 23), (5, 13.5)], [glow, light])
            side([(5, 14.5), (23.4, 24), (23.4, 44), (5, 34.5)], [light, tint])
            side([(43, 14.5), (24.6, 24), (24.6, 44), (43, 34.5)], [tint, deep])
            side([(14, 9), (33, 18.5), (33, 26), (29, 28), (29, 20.4), (10, 11)], paper)
        }
    }
}
