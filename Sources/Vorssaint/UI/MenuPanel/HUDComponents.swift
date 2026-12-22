// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Small uppercase accent label. Replaces pills and capsules: no background,
/// no border, just saturated text. Every label in the popover uses this one
/// size (`DS.Font.hudLabel`, 11 pt medium).
struct PanelTag: View {
    let text: String
    var color: Color? = nil
    var lines: Int = 1
    /// Lets a long translation shrink slightly instead of truncating.
    var fits: Bool = false
    @Environment(\.panelAccent) private var accent

    init(_ text: String, color: Color? = nil, lines: Int = 1, fits: Bool = false) {
        self.text = text
        self.color = color
        self.lines = lines
        self.fits = fits
    }

    var body: some View {
        Text(text)
            .font(DS.Font.hudLabel)
            .tracking(0.5)
            .foregroundStyle(color ?? accent)
            .textCase(.uppercase)
            .lineLimit(lines)
            .minimumScaleFactor(fits ? 0.85 : 1)
    }
}

/// One cell of a `PanelMetaGrid`. An icon with an empty label shows only the
/// icon (an illustration instead of text).
struct PanelMetaItem: Identifiable {
    let id = UUID()
    var icon: String?
    var label: String
    var value: String
    /// Non-nil makes the cell a toggle: on tints accent, off dims.
    var isOn: Bool?
    var action: (() -> Void)?
    var valueColor: Color?
    var help: String?
    /// An information cell with nothing to report right now (its feature is
    /// off): label and value dim like an off toggle.
    var dimmed: Bool

    init(icon: String? = nil,
         label: String,
         value: String,
         isOn: Bool? = nil,
         action: (() -> Void)? = nil,
         valueColor: Color? = nil,
         help: String? = nil,
         dimmed: Bool = false) {
        self.icon = icon
        self.label = label
        self.value = value
        self.isOn = isOn
        self.action = action
        self.valueColor = valueColor
        self.help = help
        self.dimmed = dimmed
    }
}

/// Three columns, up to two rows of label-over-value cells. No cell chrome;
/// only spacing separates them. Columns match a three-up `HStack` with
/// `DS.Space.small` spacing, so a row of big numbers above lines up with them.
struct PanelMetaGrid: View {
    let items: [PanelMetaItem]
    /// Adds extra space after this many rows (1-based), to set an info row
    /// apart from a toggle row without lines or borders.
    var breakAfterRow: Int?
    @Environment(\.panelAccent) private var accent

    private static let dimTint = HUDInk.adaptive(dark: 0xFFFFFF, 0.35, light: 0x12161C, 0.5)
    private static let columns = Array(
        repeating: GridItem(.flexible(), spacing: DS.Space.small, alignment: .topLeading),
        count: 3
    )

    init(items: [PanelMetaItem], breakAfterRow: Int? = nil) {
        self.items = items
        self.breakAfterRow = breakAfterRow
    }

    private func grid(_ slice: ArraySlice<PanelMetaItem>) -> some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: DS.Space.large) {
            ForEach(Array(slice)) { item in
                cell(item)
            }
        }
    }

    var body: some View {
        let capped = items.prefix(6)
        if let breakAfterRow, breakAfterRow > 0, capped.count > breakAfterRow * 3 {
            let cut = capped.startIndex + breakAfterRow * 3
            VStack(alignment: .leading, spacing: DS.Space.xLarge) {
                grid(capped[capped.startIndex..<cut])
                grid(capped[cut...])
            }
        } else {
            grid(capped)
        }
    }

    @ViewBuilder
    private func cell(_ item: PanelMetaItem) -> some View {
        if let action = item.action {
            Button(action: action) {
                cellContent(item)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(item.help ?? "")
            .accessibilityHint(item.help ?? "")
        } else {
            cellContent(item)
                .help(item.help ?? "")
        }
    }

    private func cellContent(_ item: PanelMetaItem) -> some View {
        let dimmed = item.isOn == false || item.dimmed
        let tint: Color = dimmed ? Self.dimTint : accent
        let valueTint: Color = item.valueColor
            ?? (dimmed ? Self.dimTint : (item.isOn == true ? accent : HUDInk.primary))
        return VStack(alignment: .leading, spacing: DS.Space.xxSmall) {
            if item.label.isEmpty, let icon = item.icon {
                Image(systemName: icon)
                    .font(DS.Font.hudValue)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            } else {
                HStack(spacing: DS.Space.xxSmall) {
                    if let icon = item.icon {
                        Image(systemName: icon)
                            .font(DS.Font.hudIcon)
                            .foregroundStyle(tint)
                            .fixedSize()
                            .frame(minWidth: 12, alignment: .leading)
                            .accessibilityHidden(true)
                    }
                    Text(item.label)
                        .font(DS.Font.hudMetaLabel)
                        .tracking(0.6)
                        .textCase(.uppercase)
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            Text(item.value)
                .font(DS.Font.hudMetaValue)
                .foregroundStyle(valueTint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A page opened on top of a section card: options, a per-app breakdown, the
/// curve editor. It is an overlay, so opening it covers the card instead of
/// growing the popover, and nothing on the page behind it moves. The content
/// scrolls inside the card's own height.
struct PanelDetailCover<Content: View>: View {
    let title: String
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.panelAccent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.small) {
            Button(action: onClose) {
                HStack(spacing: DS.Space.xSmall) {
                    Image(systemName: "chevron.left")
                        .font(DS.Font.hudIcon)
                        .foregroundStyle(accent)
                    PanelTag(title)
                    Spacer(minLength: DS.Space.small)
                    Image(systemName: "xmark")
                        .font(DS.Font.hudIcon)
                        .foregroundStyle(HUDInk.adaptive(dark: 0xFFFFFF, 0.45, light: 0x12161C, 0.55))
                }
                .frame(height: 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)

            ScrollView(.vertical, showsIndicators: false) {
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(DS.Space.medium)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { plate }
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                .strokeBorder(HUDInk.hairline, lineWidth: 0.7)
        )
        .shadow(color: Color.black.opacity(colorScheme == .light ? 0.2 : 0.55), radius: 16, x: 0, y: 8)
        .transition(.opacity)
    }

    /// Light covers sit on the popover's native material, so they take its
    /// tone: the system window grey over a blur, dense enough that the card
    /// underneath never shows through.
    @ViewBuilder
    private var plate: some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
        if colorScheme == .light {
            shape.fill(.thickMaterial)
                .overlay(shape.fill(Color(nsColor: .windowBackgroundColor).opacity(0.94)))
        } else {
            shape.fill(PanelSurface.baseFill(for: colorScheme))
        }
    }
}

/// 270 degree arc, open at the bottom, starting at the lower left.
private struct GaugeArc: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard progress > 0 else { return path }
        let radius = min(rect.width, rect.height) / 2
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY),
                    radius: radius,
                    startAngle: .degrees(135),
                    endAngle: .degrees(135 + 270 * min(1, progress)),
                    clockwise: false)
        return path
    }
}

/// Tapered needle along +x between two radii; the parent rotates it. It never
/// reaches the center, so it cannot cross the readout.
private struct GaugePointer: Shape {
    var innerRadius: CGFloat
    var outerRadius: CGFloat
    var baseWidth: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let half = baseWidth / 2
        path.move(to: CGPoint(x: center.x + innerRadius, y: center.y - half))
        path.addLine(to: CGPoint(x: center.x + outerRadius, y: center.y - 0.45))
        path.addQuadCurve(to: CGPoint(x: center.x + outerRadius, y: center.y + 0.45),
                          control: CGPoint(x: center.x + outerRadius + 0.8, y: center.y))
        path.addLine(to: CGPoint(x: center.x + innerRadius, y: center.y + half))
        path.closeSubpath()
        return path
    }
}

/// Machined metal ring around the dial: gunmetal in dark, turned aluminium in
/// light. Only the appearance feeds it, so SwiftUI never redraws it when the
/// gauge value changes.
private struct GaugeBezel: View {
    let size: CGFloat
    let width: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    /// Alternating reflections around the ring, first and last equal.
    private static let darkMetal: [Color] = [0.30, 0.09, 0.22, 0.07, 0.28, 0.10, 0.30].map { Color(white: $0) }
    private static let lightMetal: [Color] = [0.99, 0.82, 0.96, 0.78, 0.97, 0.84, 0.99].map { Color(white: $0) }

    var body: some View {
        let pale = colorScheme == .light
        ZStack {
            Circle()
                .fill(AngularGradient(colors: pale ? Self.lightMetal : Self.darkMetal, center: .center))
            // Rounds the ring: darker toward the outer rim.
            Circle()
                .fill(RadialGradient(colors: [Color.clear, Color.black.opacity(pale ? 0.12 : 0.38)],
                                     center: .center, startRadius: size * (pale ? 0.42 : 0.3),
                                     endRadius: size / 2))
            if pale {
                brushing
            }
            // Knurled outer edge: fine radial grooves catch the light unevenly.
            Canvas { context, canvas in
                let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                let outer = size / 2 - 1.5
                let inner = outer - 3
                var grooves = Path()
                for index in 0..<144 {
                    let angle = Double(index) / 144 * 2 * .pi
                    grooves.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                    grooves.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                }
                context.stroke(grooves, with: .color(Color.black.opacity(pale ? 0.2 : 0.32)), lineWidth: 0.6)
            }
            if pale {
                // Pale metal on a pale panel needs its own outline.
                Circle()
                    .strokeBorder(LinearGradient(colors: [Color.black.opacity(0.14), Color.black.opacity(0.34)],
                                                 startPoint: .top, endPoint: .bottom),
                                  lineWidth: 0.75)
            }
            // Specular highlight on the top outer edge.
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(pale ? 0.95 : 0.55),
                                                      Color.white.opacity(pale ? 0.2 : 0.06), Color.clear],
                                             startPoint: .top, endPoint: .center),
                              lineWidth: 1)
                .padding(pale ? 0.75 : 0)
            // Inner bevel: the step down to the face is shaded at the top and
            // lit at the bottom, where it faces the light.
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.black.opacity(pale ? 0.42 : 0.75),
                                                      Color.black.opacity(pale ? 0.1 : 0.2)],
                                             startPoint: .top, endPoint: .bottom),
                              lineWidth: pale ? 1.5 : 2.5)
                .padding(width - (pale ? 1.5 : 2.5))
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.clear, Color.clear, Color.white.opacity(pale ? 0.95 : 0.24)],
                                             startPoint: .top, endPoint: .bottom),
                              lineWidth: pale ? 1 : 0.75)
                .padding(width - (pale ? 2.5 : 3.25))
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(pale ? 0.24 : 0.6), radius: pale ? 8 : 10, x: 0, y: pale ? 5 : 6)
    }

    /// Fine concentric lathe marks on the aluminium.
    private var brushing: some View {
        Canvas { context, canvas in
            let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            var bright = Path()
            var shaded = Path()
            for step in 0..<8 {
                let radius = size / 2 - 5.5 - CGFloat(step)
                let ring = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                                  width: radius * 2, height: radius * 2))
                if step.isMultiple(of: 2) { bright.addPath(ring) } else { shaded.addPath(ring) }
            }
            context.stroke(bright, with: .color(Color.white.opacity(0.4)), lineWidth: 0.5)
            context.stroke(shaded, with: .color(Color.black.opacity(0.08)), lineWidth: 0.5)
        }
    }
}

/// Recessed dial face: radial falloff (the vignette), faint static scanlines and
/// a soft rim shadow. Porcelain in light. Only the appearance feeds it.
private struct GaugeFace: View {
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    private static let darkFace = [Color(white: 0.115), Color(white: 0.05), Color(white: 0.012)]
    private static let lightFace = [Color(red: 0.995, green: 0.995, blue: 0.99),
                                    Color(red: 0.972, green: 0.974, blue: 0.976),
                                    Color(red: 0.918, green: 0.925, blue: 0.935)]

    var body: some View {
        let pale = colorScheme == .light
        ZStack {
            Circle()
                .fill(RadialGradient(colors: pale ? Self.lightFace : Self.darkFace,
                                     center: .center, startRadius: 0, endRadius: radius))
            Canvas { context, canvas in
                var lines = Path()
                var y: CGFloat = 0.5
                while y < canvas.height {
                    lines.move(to: CGPoint(x: 0, y: y))
                    lines.addLine(to: CGPoint(x: canvas.width, y: y))
                    y += 2
                }
                context.stroke(lines, with: .color(pale ? Color.black.opacity(0.014) : Color.white.opacity(0.022)),
                               lineWidth: 0.5)
            }
            .clipShape(Circle())
            // The bezel's shadow on the face; light falls from above, so on
            // porcelain it is deeper at the top.
            Circle()
                .stroke(Color.black.opacity(pale ? 0.34 : 0.85), lineWidth: pale ? 7 : 10)
                .blur(radius: pale ? 5 : 6)
                .offset(y: pale ? 2.5 : 0)
                .clipShape(Circle())
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

/// Cover glass: one soft reflection across the upper face.
private struct GaugeGlass: View {
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Ellipse()
            .fill(LinearGradient(colors: [Color.white.opacity(colorScheme == .light ? 0.26 : 0.075), Color.white.opacity(0)],
                                 startPoint: .top, endPoint: .bottom))
            .frame(width: radius * 1.55, height: radius * 0.95)
            .offset(y: -radius * 0.45)
            .frame(width: radius * 2, height: radius * 2)
            .clipShape(Circle())
            .allowsHitTesting(false)
    }
}

/// Physical tachometer dial: knurled metallic bezel, recessed face with
/// scanlines and cover glass, fine tick ring, and a backlit arc whose light
/// ramps along the sweep: dim at the start, hottest at the value, where a
/// small hot spot sits under the needle. Glow layers are slim and added with
/// `.plusLighter`, so the core reads white-hot without a thick halo. On the
/// light porcelain face added light would vanish, so the same layers blend
/// normally as a soft colored shadow under a saturated arc. Off
/// shows the dial unlit; `glows: false` lights it in `tint` with no bloom.
/// The static parts never redraw; the rest redraws only when `value` changes.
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
    struct Mark {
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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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

    /// Wide enough to fill the popover column; the readout keeps its type
    /// size, so the face has room around the numerals.
    private static let size: CGFloat = 232
    private static let bezelWidth: CGFloat = 14
    private static let faceRadius: CGFloat = 101
    private static let arcRadius: CGFloat = 70
    private static let arcWidth: CGFloat = 4.5
    private static let tickOuter: CGFloat = 96
    private static let majorTick: CGFloat = 10
    private static let minorTick: CGFloat = 5
    private static let scaleRadius: CGFloat = 79
    private static let pointerInner: CGFloat = 54
    private static let pointerOuter: CGFloat = 70
    private static let readoutWidth: CGFloat = 120
    /// A dragged length ("7H 30M") stays inside the needle's inner end.
    private static let dragReadoutWidth: CGFloat = 92
    /// Numerals at the major marks, in the band between the arc and the ticks.
    private static let markRadius: CGFloat = 79.5
    private static let markFont = Font.system(size: 8, weight: .semibold).width(.condensed).monospacedDigit()
    private static let markInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.5, light: 0x12161C, 0.72)
    private static let minorInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.14, light: 0x12161C, 0.3)
    private static let majorInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.34, light: 0x12161C, 0.66)
    private static let scaleInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.4, light: 0x12161C, 0.6)
    private static let captionInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.45, light: 0x12161C, 0.6)
    private static let unitInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.55, light: 0x12161C, 0.64)
    private static let idleArcInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.2, light: 0x12161C, 0.24)
    private static let idleNeedleInk = HUDInk.adaptive(dark: 0xFFFFFF, 0.32, light: 0x12161C, 0.5)
    private static let grooveEdge = HUDInk.adaptive(dark: 0x000000, 0.7, light: 0x12161C, 0.15)
    private static let grooveFloor = HUDInk.adaptive(dark: 0xFFFFFF, 0.06, light: 0xFFFFFF, 0.45)

    private var progress: Double { min(1, max(0, value ?? 0)) }
    /// Light output, 0...1: none when off, brighter as the value climbs.
    private var glow: Double { isOn ? 0.35 + 0.65 * progress : 0 }
    private var light: Color { tint ?? accent }
    private var blooms: Bool { isOn && glows }
    private var pale: Bool { colorScheme == .light }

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
        ZStack {
            GaugeBezel(size: Self.size, width: Self.bezelWidth)
            GaugeFace(radius: Self.faceRadius)
            if blooms {
                backlight
            }
            ticks
            channel
            if isOn {
                Light(progress: progress, color: light, glows: glows, glow: glow)
                    .frame(width: Self.arcRadius * 2, height: Self.arcRadius * 2)
                    .frame(width: Self.size, height: Self.size)
                    .allowsHitTesting(false)
            } else {
                GaugeArc(progress: progress)
                    .stroke(Self.idleArcInk, style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
                    .frame(width: Self.arcRadius * 2, height: Self.arcRadius * 2)
                    .allowsHitTesting(false)
            }
            pointer
            GaugeGlass(radius: Self.faceRadius)
            readoutStack
        }
        .frame(width: Self.size, height: Self.size)
        .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.12), value: value)
        .contentShape(Circle())
    }

    /// Light behind the dial: a faint wash on the face and a spill on the
    /// bezel that, like the arc, brightens toward the value.
    private var backlight: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [light.opacity(0.03 + 0.06 * glow), Color.clear],
                                     center: .center, startRadius: 0, endRadius: Self.faceRadius))
                .frame(width: Self.faceRadius * 2, height: Self.faceRadius * 2)
            // Reflection on the metal ring, held to the ring itself.
            GaugeArc(progress: progress)
                .stroke(Self.ramp(progress, light, from: 0, to: pale ? 0.16 + 0.24 * glow : 0.08 + 0.12 * glow),
                        style: StrokeStyle(lineWidth: Self.bezelWidth * 0.5, lineCap: .round))
                .frame(width: Self.size - Self.bezelWidth * 1.4, height: Self.size - Self.bezelWidth * 1.4)
                .blur(radius: 4)
                .frame(width: Self.size, height: Self.size)
                .mask { Circle().strokeBorder(Color.black, lineWidth: Self.bezelWidth) }
                .blendMode(pale ? .normal : .plusLighter)
        }
        .frame(width: Self.size, height: Self.size)
        .allowsHitTesting(false)
    }

    /// Opacity ramp along the lit sweep: `from` at the start, `to` at the value.
    fileprivate static func ramp(_ progress: Double, _ color: Color, from low: Double, to high: Double) -> AngularGradient {
        AngularGradient(stops: [.init(color: color.opacity(low), location: 0),
                                .init(color: color.opacity(high), location: 1)],
                        center: .center,
                        startAngle: .degrees(135),
                        endAngle: .degrees(135 + 270 * max(progress, 0.002)))
    }

    private var ticks: some View {
        let lit = isOn ? progress : -1
        let color = light
        let shadow = blooms ? glow : -1
        let scale = scale
        let marks = marks ?? Self.evenMarks(majors: max(1, majorTicks))
        let coldest = pale ? 0.36 : 0.22
        let shade = pale ? 0.6 : 1
        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            var dimMinor = Path()
            var dimMajor = Path()
            var litTicks: [(path: Path, fraction: Double, major: Bool)] = []
            for mark in marks {
                let major = mark.major
                let fraction = mark.fraction
                let angle = Angle.degrees(135 + 270 * fraction).radians
                let outer = Self.tickOuter
                let inner = outer - (major ? Self.majorTick : Self.minorTick)
                var tick = Path()
                tick.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                tick.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                if fraction <= lit + 0.0001 {
                    litTicks.append((tick, fraction, major))
                } else if major {
                    dimMajor.addPath(tick)
                } else {
                    dimMinor.addPath(tick)
                }
            }
            context.stroke(dimMinor, with: .color(Self.minorInk), lineWidth: 0.8)
            context.stroke(dimMajor, with: .color(Self.majorInk), lineWidth: 1.5)
            if !litTicks.isEmpty {
                context.drawLayer { layer in
                    if shadow >= 0 {
                        layer.addFilter(.shadow(color: color.opacity((0.55 + 0.3 * shadow) * shade), radius: 1.2 + 1.3 * shadow))
                    }
                    // Each lit tick brightens toward the value, like the arc.
                    for tick in litTicks {
                        let heat = lit > 0 ? tick.fraction / lit : 1
                        layer.stroke(tick.path,
                                     with: .color(color.opacity(coldest + (1 - coldest) * heat)),
                                     lineWidth: tick.major ? 1.7 : 0.9)
                    }
                }
            }
            for mark in marks {
                guard let label = mark.label else { continue }
                let angle = Angle.degrees(135 + 270 * mark.fraction).radians
                context.draw(Text(label).font(Self.markFont).foregroundStyle(Self.markInk),
                             at: CGPoint(x: center.x + cos(angle) * Self.markRadius,
                                         y: center.y + sin(angle) * Self.markRadius))
            }
            if let scale {
                // Just past each end of the sweep, under the arc's end caps.
                let radius = Self.scaleRadius
                for (text, degrees) in [(scale.start, 117.0), (scale.end, 63.0)] {
                    let angle = Angle.degrees(degrees).radians
                    let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                    context.draw(Text(text)
                                    .font(DS.Font.hudLabel.monospacedDigit())
                                    .foregroundStyle(Self.scaleInk),
                                 at: point)
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// Major marks spread evenly, each interval split in five.
    private static func evenMarks(majors: Int) -> [Mark] {
        let steps = majors * 5
        return (0...steps).map { Mark(fraction: Double($0) / Double(steps), major: $0 % 5 == 0) }
    }

    /// Recessed channel the light sits in.
    private var channel: some View {
        ZStack {
            GaugeArc(progress: 1)
                .stroke(Self.grooveEdge, style: StrokeStyle(lineWidth: Self.arcWidth + 2, lineCap: .round))
            GaugeArc(progress: 1)
                .stroke(Self.grooveFloor, style: StrokeStyle(lineWidth: Self.arcWidth, lineCap: .round))
        }
        .frame(width: Self.arcRadius * 2, height: Self.arcRadius * 2)
        .allowsHitTesting(false)
    }

    /// The lit arc. Animatable, so the ramp and the hot spot travel with the
    /// arc's end while the value springs to a new reading.
    private struct Light: View, Animatable {
        var progress: Double
        var color: Color
        var glows: Bool
        var glow: Double
        @Environment(\.colorScheme) private var colorScheme

        var animatableData: Double {
            get { progress }
            set { progress = newValue }
        }

        var body: some View {
            let width = HeroGauge.arcWidth
            let pale = colorScheme == .light
            let blend: BlendMode = pale ? .normal : .plusLighter
            ZStack {
                if progress > 0 {
                    if glows {
                        // Narrow bloom, only bright near the value; on
                        // porcelain it drops below the arc as its shadow.
                        GaugeArc(progress: progress)
                            .stroke(HeroGauge.ramp(progress, color, from: 0, to: 0.3 + 0.3 * glow),
                                    style: StrokeStyle(lineWidth: width + 6, lineCap: .round))
                            .blur(radius: pale ? 4 : 5)
                            .offset(y: pale ? 2.5 : 0)
                            .blendMode(blend)
                        // Tight halo hugging the tube.
                        GaugeArc(progress: progress)
                            .stroke(HeroGauge.ramp(progress, color, from: 0.04, to: pale ? 0.45 : 0.75),
                                    style: StrokeStyle(lineWidth: width + 2, lineCap: .round))
                            .blur(radius: 1.4)
                            .blendMode(blend)
                    }
                    GaugeArc(progress: progress)
                        .stroke(HeroGauge.ramp(progress, color, from: pale ? 0.36 : 0.26, to: 1),
                                style: StrokeStyle(lineWidth: width, lineCap: .round))
                    // White-hot core, fading in toward the value.
                    GaugeArc(progress: progress)
                        .stroke(HeroGauge.ramp(progress, Color.white, from: 0, to: pale ? 0.5 : (glows ? 0.9 : 0.5)),
                                style: StrokeStyle(lineWidth: 1, lineCap: .round))
                        .blendMode(blend)
                }
            }
        }
    }

    private var pointer: some View {
        let inner = Self.pointerInner
        let outer = Self.pointerOuter
        let rotation = Angle.degrees(135 + 270 * progress)
        let needleFill: AnyShapeStyle = isOn
            ? AnyShapeStyle(LinearGradient(colors: [light.opacity(pale ? 0.55 : 0.4), light, pale ? light : Color.white],
                                           startPoint: UnitPoint(x: 0.5 + inner / Self.size, y: 0.5),
                                           endPoint: UnitPoint(x: 0.5 + outer / Self.size, y: 0.5)))
            : AnyShapeStyle(Self.idleNeedleInk)
        return ZStack {
            GaugePointer(innerRadius: inner, outerRadius: outer, baseWidth: 3)
                .fill(needleFill)
                .rotationEffect(rotation)
                .shadow(color: Color.black.opacity(pale ? 0.32 : 0.7), radius: 1.5, x: 0, y: pale ? 1.5 : 1)
            if isOn {
                // The one hot spot on the dial: the needle tip, where the lit
                // sweep ends; its white core melts into the needle's tip.
                ZStack {
                    if glows {
                        Circle()
                            .fill(light.opacity(0.5 + 0.3 * glow))
                            .frame(width: 6 + 4 * glow, height: 6 + 4 * glow)
                            .blur(radius: 1.5 + glow)
                            .blendMode(pale ? .normal : .plusLighter)
                    }
                    Circle()
                        .fill(Color.white.opacity(0.95))
                        .frame(width: 3, height: 3)
                }
                .offset(x: outer)
                .rotationEffect(rotation)
            }
        }
        .frame(width: Self.size, height: Self.size)
        .allowsHitTesting(false)
    }

    /// Condensed tabular numerals with a small spaced unit on their baseline
    /// and a faint glow in the light color while lit.
    private var readoutStack: some View {
        VStack(spacing: DS.Space.micro) {
            if let readout {
                HStack(alignment: .firstTextBaseline, spacing: DS.Space.micro) {
                    Text(readout)
                        .font(DS.Font.hudHero)
                        .foregroundStyle(readoutTint ?? HUDInk.primary)
                        .shadow(color: blooms ? light.opacity(pale ? 0.22 : 0.45) : Color.clear,
                                radius: pale ? 4 : 7, x: 0, y: pale ? 2 : 0)
                    if let unit, !unit.isEmpty {
                        Text(unit)
                            .font(DS.Font.hudLabel)
                            .tracking(1)
                            .foregroundStyle(Self.unitInk)
                            .fixedSize()
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                if let caption, !caption.isEmpty {
                    PanelTag(caption, color: isOn ? light : Self.captionInk, fits: true)
                }
            }
        }
        .frame(width: dragFraction != nil && unit == nil ? Self.dragReadoutWidth : Self.readoutWidth)
        .offset(y: 4)
        .allowsHitTesting(false)
    }
}
