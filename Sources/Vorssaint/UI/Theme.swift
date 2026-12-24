// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Central design tokens: one place for text sizes and spacing so panels
/// read larger and more breathable. New and migrated views use `DS`;
/// unmigrated views keep their literals until their panel is adopted.
enum DS {
    enum Font {
        /// Card headings on Settings pages (was `.headline`, ~13).
        static let cardTitle = SwiftUI.Font.system(size: 15, weight: .semibold)
        /// Row titles in settings and panels (was implicit body, ~13).
        static let rowTitle = SwiftUI.Font.system(size: 14, weight: .regular)
        /// A palette result row's title: Tinycast's 13pt body, one step
        /// quieter than a settings row so a long list stays dense.
        static let resultRowTitle = SwiftUI.Font.system(size: 13, weight: .regular)
        /// A palette row's trailing kind label or secondary caption.
        static let resultRowTrailing = SwiftUI.Font.system(size: 12, weight: .regular)
        /// A palette row's accent value, such as a sum's result.
        static let resultRowValue = SwiftUI.Font.system(size: 12, weight: .semibold, design: .rounded)
        /// A symbol drawn in a palette row's icon slot.
        static let resultRowGlyph = SwiftUI.Font.system(size: 14, weight: .medium)
        /// Standard body text, and the point size for `SearchHighlightText`.
        static let bodySize: CGFloat = 13.5
        static let body = SwiftUI.Font.system(size: bodySize, weight: .regular)
        /// Explanations under row titles (was `.caption`, 11).
        static let caption = SwiftUI.Font.system(size: 12.5, weight: .regular)
        /// A caption that names something rather than explains it
        /// (was `.caption.weight(.medium)`).
        static let captionEmphasis = SwiftUI.Font.system(size: 12.5, weight: .medium)
        /// Tertiary hints (was `.caption2` / 9-10).
        static let footnote = SwiftUI.Font.system(size: 11.5, weight: .regular)
        /// Small badges (was 8 bold).
        static let badge = SwiftUI.Font.system(size: 10, weight: .bold)
        /// Uppercase section labels (was 10 semibold).
        static let section = SwiftUI.Font.system(size: 11, weight: .semibold)
        /// Panel row titles and values (was 9-10.5).
        static let panelTitle = SwiftUI.Font.system(size: 12.5, weight: .semibold)
        static let panelBody = SwiftUI.Font.system(size: 12, weight: .regular)
        /// Orbital telemetry hero, metric, and tab typography.
        static let heroValue = SwiftUI.Font.system(size: 24, weight: .bold, design: .rounded)
        static let metricValue = SwiftUI.Font.system(size: 18, weight: .semibold, design: .rounded)
        static let metricCompact = SwiftUI.Font.system(size: 14, weight: .semibold, design: .rounded)
        static let tabLabel = SwiftUI.Font.system(size: 11, weight: .medium)
        /// Game-HUD typography: `hudLabel` pairs with `.textCase(.uppercase)` and 0.5 tracking.
        /// The one label size in the popover; values carry the weight, labels stay quiet.
        static let hudLabel = SwiftUI.Font.system(size: 11, weight: .medium)
        /// The glyph beside a `hudLabel`, a touch smaller so it sits on the cap height.
        static let hudIcon = SwiftUI.Font.system(size: 10, weight: .medium)
        /// A glyph that has to be recognised rather than just decorate its
        /// label: meta-grid cells and disclosure rows.
        static let hudGlyph = SwiftUI.Font.system(size: 12, weight: .medium)
        /// Meta-grid labels. One step below `hudLabel` so the two label rows
        /// (hero columns and meta grid) read as different levels.
        static let hudMetaLabel = SwiftUI.Font.system(size: 10, weight: .medium)
        /// Meta-grid values, larger than `hudValue` so the readings carry the grid.
        static let hudMetaValue = instrument(size: 22.5, weight: 600)
        /// Oxanium's ∞ is small and square; this one stands as tall as the numbers.
        static let hudInfinity = SwiftUI.Font.system(size: 27, weight: .semibold)
        /// Instrument numerals: Oxanium, squared like the digits of a cluster
        /// display, every digit as wide as the next, so a changing reading
        /// keeps its width.
        static let hudValue = instrument(size: 19.5, weight: 600)
        /// Watts under the power flow art.
        static let hudFlowValue = instrument(size: 16.5, weight: 600)
        static let hudHero = instrument(size: 37, weight: 500)
        /// A reading grouped under a hero number (usage under a temperature).
        static let hudSecondary = instrument(size: 14.5, weight: 500)
        /// A popover tab dock glyph at its largest, under the pointer.
        static let dockIcon = SwiftUI.Font.system(size: 22, weight: .medium)
        /// Smallest text allowed in panels and the command bar (was 8-9.5).
        static let panelFloor = SwiftUI.Font.system(size: 11, weight: .regular)
        static let panelFloorEmphasis = SwiftUI.Font.system(size: 11, weight: .semibold)
        /// Row icon glyphs (was 12 semibold).
        static let rowIcon = SwiftUI.Font.system(size: 13, weight: .semibold)
        /// The clipboard header's query field, the palette's own 20pt bar text.
        static let searchField = SwiftUI.Font.system(size: 20, weight: .regular)
        /// A palette bar control's label.
        static let bar = SwiftUI.Font.system(size: 12, weight: .medium)
        /// A section header inside a list (subheadline medium).
        static let sectionHeader = SwiftUI.Font.system(size: 11, weight: .medium)
        /// A popover menu row.
        static let menuRow = SwiftUI.Font.system(size: 13, weight: .regular)
        /// A keycap legend, and a menu row's shortcut.
        static let keyCap = SwiftUI.Font.system(size: 11, weight: .regular)
        /// A palette keycap legend: Tinycast's 10pt caption, below the 11pt
        /// body floor because a keycap is a glyph, not prose.
        static let paletteKeyCap = SwiftUI.Font.system(size: 10, weight: .regular)
        /// The header's back chevron.
        static let headerIcon = SwiftUI.Font.system(size: 18, weight: .medium)
        /// A menu button's leading glyph, and the header filter's.
        static let menuIcon = SwiftUI.Font.system(size: 13, weight: .medium)
        /// A menu button's trailing disclosure chevron.
        static let disclosure = SwiftUI.Font.system(size: 10, weight: .semibold)
        /// The preview's monospaced body; `previewTextSize` feeds its AppKit twin.
        static let previewTextSize: CGFloat = 12
        static let previewText = SwiftUI.Font.system(size: previewTextSize, design: .monospaced)

        private static let oxanium: NSFontDescriptor? = {
            guard let url = Bundle.main.url(forResource: "Oxanium", withExtension: "ttf"),
                  let faces = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [NSFontDescriptor]
            else { return nil }
            return faces.first
        }()

        /// Oxanium has Latin only, so other scripts fall back to SF Condensed
        /// at the same weight. So does everything if the file is missing.
        private static func instrument(size: CGFloat, weight: CGFloat) -> SwiftUI.Font {
            let system = NSFont.systemFont(ofSize: size, weight: weight >= 600 ? .semibold : .medium, width: .condensed)
            guard let oxanium else { return SwiftUI.Font(system as CTFont).monospacedDigit() }
            let descriptor = oxanium.addingAttributes([
                .variation: [NSNumber(value: 0x77676874): weight], // 'wght'
                .cascadeList: [system.fontDescriptor],
            ])
            guard let font = NSFont(descriptor: descriptor, size: size) else {
                return SwiftUI.Font(system as CTFont).monospacedDigit()
            }
            return SwiftUI.Font(font as CTFont)
        }
    }

    enum Space {
        static let micro: CGFloat = 2
        static let xxSmall: CGFloat = 4
        static let xSmall: CGFloat = 6
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
        static let xLarge: CGFloat = 20
        /// Card outer padding (was 10-16 depending on surface).
        static let card: CGFloat = 18
        /// Vertical rhythm inside a card (was 13).
        static let cardStack: CGFloat = 16
        /// Row internals (was 12 / 2 / 6).
        static let rowGap: CGFloat = 14
        static let rowTextStack: CGFloat = 4
        static let rowTitleGap: CGFloat = 8
        /// An icon and the one-line title beside it.
        static let rowIconGap: CGFloat = 10
        /// Hero (gauge or big readings) to the meta grid under it.
        static let heroGap: CGFloat = 30
    }

    enum Radius {
        static let panel: CGFloat = 26
        static let card: CGFloat = 14
        static let row: CGFloat = 10
        static let thumbnail: CGFloat = 6
        static let keyCap: CGFloat = 6
        static let barControl: CGFloat = 8
        static let menuPanel: CGFloat = 16
        static let menuRow: CGFloat = 6
        static let tile: CGFloat = 11
        static let pill: CGFloat = 8
    }

    enum Size {
        /// The clipboard list column, fixed beside the preview.
        static let clipboardListWidth: CGFloat = 290
        static let headerHeight: CGFloat = 36
        static let headerPadding: CGFloat = 10
        static let headerIconSlot: CGFloat = 22
        static let bottomBarHeight: CGFloat = 52
        static let barButtonHeight: CGFloat = 28
        static let resultRowIcon: CGFloat = 26
        static let keyCap: CGFloat = 18
        static let menuButton: CGFloat = 36
        static let actionMenuWidth: CGFloat = 300
        static let clipboardFilterMenuWidth: CGFloat = 180
        static let menuRowHeight: CGFloat = 30
    }

    /// The Settings window: black and white like the app icon. Orange is the
    /// only color and always means "needs you". Three elevation levels:
    /// `page` (window ground) -> `group` (raised list surface) -> `sheet` (open tool).
    enum Settings {
        static let page = color(light: 0xECECEF, dark: 0x111214)
        /// Beside the page, a step nearer. Its edge is the change of color.
        static let sidebar = color(light: 0xF7F7F9, dark: 0x17181B)
        /// A raised group of rows on top of the window ground.
        static let group = color(light: 0xFFFFFF, dark: 0x1B1C20)
        /// An open tool, clearly above the list.
        static let sheet = color(light: 0xFFFFFF, dark: 0x24262B)
        /// Text, and neutral high-contrast controls.
        static let ink = color(light: 0x101113, dark: 0xF5F5F6)
        static let ink2 = color(light: 0x5B5E65, dark: 0x9FA3AB)
        /// The question while nothing is typed.
        static let ghost = color(light: 0x686B72, dark: 0x8B8E96)
        /// Knob and text on top of `ink`.
        static let onInk = color(light: 0xFFFFFF, dark: 0x141518)
        /// System/user accent for active switches, chosen controls, and focus.
        static let accent = Color.accentColor
        static let onAccent = Color.white
        /// Neutral switch track behind the white knob.
        static let off = color(light: 0x94969E, dark: 0x646770)
        /// Keys, chips and quiet buttons.
        static let fill = color(light: 0xEAEAEF, dark: 0x2E3037)
        static let track = color(light: 0xD2D4DA, dark: 0x45474F)
        static let warn = color(light: 0xC44808, dark: 0xFF9E4A)
        static let ok = color(light: 0x15803D, dark: 0x34D399)
        static let rule = color(light: 0x101113, dark: 0xFFFFFF, alpha: 0.08)
        static let hover = color(light: 0x101113, dark: 0xFFFFFF, alpha: 0.048)
        static let sheetEdge = color(light: 0x101113, dark: 0xFFFFFF, alpha: 0.12)
        static let groupShadow = color(light: 0x000000, dark: 0x000000, alpha: 0.06)

        /// Cohesive four-tint category family for leading glyphs (never tiles).
        static let tintBlue = color(light: 0x2563EB, dark: 0x5B9BFF)
        static let tintTeal = color(light: 0x0D8A9E, dark: 0x2DD4DF)
        static let tintIndigo = color(light: 0x5B4CE0, dark: 0x9487FF)
        static let tintAmber = color(light: 0xB86B00, dark: 0xF5B041)

        /// A Home tile: a face with two lines around it, as thick on every
        /// side. On light a white one outside a dark one; on dark the other
        /// way round, and faint.
        static let tile = color(light: 0xFCFCFD, dark: 0x1B1C20)
        static let tileOuter = color(light: 0xFFFFFF, dark: 0x000000, lightAlpha: 1, darkAlpha: 0.35)
        static let tileInner = color(light: 0x101113, dark: 0xFFFFFF, lightAlpha: 0.13, darkAlpha: 0.05)

        /// One flat, very light color a place, for its line in the sidebar.
        /// Solid: no gradient, edge or shadow.
        private static let blueFill = color(light: 0xE6EFFE, dark: 0x1C2638)
        private static let tealFill = color(light: 0xE0F4F6, dark: 0x162A2E)
        private static let indigoFill = color(light: 0xECE9FD, dark: 0x25223B)
        private static let pinkFill = color(light: 0xFDE8EF, dark: 0x351F29)
        private static let amberFill = color(light: 0xFDF1DC, dark: 0x302818)
        private static let greenFill = color(light: 0xE2F5E9, dark: 0x182C21)

        static func placeFill(_ place: ToolPlace.ID) -> Color {
            switch place {
            case .mac, .input: return tealFill
            case .write: return indigoFill
            case .launch, .windows: return blueFill
            case .island, .capture: return pinkFill
            case .sleep, .apps: return amberFill
            case .sound: return greenFill
            }
        }

        static func tint(for group: Tool.Group) -> Color {
            switch group {
            case .windows, .launch, .app: return tintBlue
            case .input, .capture, .system: return tintTeal
            case .files, .sound: return tintIndigo
            case .display, .work: return tintAmber
            }
        }

        /// The places' pictures. Brighter on light than the glyph family above,
        /// which has to carry thin shapes.
        static func placeTint(_ place: ToolPlace.ID) -> Color {
            switch place {
            case .mac, .input: return color(light: 0x0FA3B8, dark: 0x2DD4DF)
            case .write: return color(light: 0x6E5CF0, dark: 0x9487FF)
            case .launch, .windows: return color(light: 0x3478F6, dark: 0x5B9BFF)
            case .island, .capture: return color(light: 0xEE4B7C, dark: 0xFF7A9C)
            case .sleep, .apps: return color(light: 0xEE9A1A, dark: 0xF5B041)
            case .sound: return color(light: 0x25A55A, dark: 0x4ADE80)
            }
        }

        static let question = SwiftUI.Font.system(size: 28, weight: .semibold)
        static let title = SwiftUI.Font.system(size: 22, weight: .semibold)
        static let row = SwiftUI.Font.system(size: 15, weight: .medium)
        /// A tool on Home and in its place.
        static let bigRow = SwiftUI.Font.system(size: 17, weight: .medium)
        static let found = SwiftUI.Font.system(size: 15.5, weight: .regular)
        static let control = SwiftUI.Font.system(size: 14, weight: .regular)
        static let controlEmphasis = SwiftUI.Font.system(size: 14, weight: .medium)
        /// A slider's number.
        static let value = SwiftUI.Font.system(size: 14, weight: .semibold).monospacedDigit()
        static let line = SwiftUI.Font.system(size: 13.5, weight: .regular)
        static let readout = SwiftUI.Font.system(size: 13, weight: .regular)
        static let caption = SwiftUI.Font.system(size: 12.5, weight: .regular)
        static let captionEmphasis = SwiftUI.Font.system(size: 12.5, weight: .semibold)
        /// Key caps, chips and quiet buttons.
        static let cap = SwiftUI.Font.system(size: 12.5, weight: .medium)
        static let footer = SwiftUI.Font.system(size: 13.5, weight: .medium)

        /// Every page has this one width, so all of them start at the same x.
        static let column: CGFloat = 640
        /// What a narrower page keeps at each side.
        static let margin: CGFloat = 40
        static let tileRadius: CGFloat = 14
        static let bigRowHeight: CGFloat = 70
        static let bigInset: CGFloat = 20
        static let bigIcon: CGFloat = 32
        static let bigGap: CGFloat = 16
        /// Legacy gutter constant kept for call sites during transition.
        static let gutter: CGFloat = 0
        static let gap: CGFloat = 12
        static let iconSlot: CGFloat = 20
        static let rowInset: CGFloat = 16
        static let sheetInset: CGFloat = 22
        static let rowHeight: CGFloat = 44
        static let foundHeight: CGFloat = 60
        static let controlHeight: CGFloat = 40
        static let capHeight: CGFloat = 25
        static let groupRadius: CGFloat = 12
        static let sheetRadius: CGFloat = 16
        static let rowRadius: CGFloat = 9
        static let capRadius: CGFloat = 6

        private static func color(light: Int, dark: Int, alpha: CGFloat = 1) -> Color {
            color(light: light, dark: dark, lightAlpha: alpha, darkAlpha: alpha)
        }

        private static func color(light: Int, dark: Int, lightAlpha: CGFloat, darkAlpha: CGFloat) -> Color {
            Color(nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                let hex = isDark ? dark : light, alpha = isDark ? darkAlpha : lightAlpha
                return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                               blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
            })
        }
    }

    /// How Settings moves: calm springs without a bounce, slow enough to
    /// follow with the eye, and only after a click. A key acts at once.
    enum Motion {
        /// A button giving way under the pointer.
        static let press = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.2)
        /// Fills and tints under the pointer.
        static let hover = Animation.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.2)
        /// A switch, a chosen option, and the rows that come or go with them.
        static let change = Animation.spring(duration: 0.38, bounce: 0)
        /// A page, and the tiles of a window that just opened.
        static let enter = Animation.spring(duration: 0.45, bounce: 0)
        /// How far a page comes from the side, and a tile or card from below.
        static let travel: CGFloat = 20
        static let rise: CGFloat = 12
        /// Between one tile or card and the next.
        static let stagger = 0.045

        /// Whether a click is being answered right now. Ask in the action: a
        /// view is often drawn later, after the pointer has moved on.
        static var isClick: Bool {
            switch NSApplication.shared.currentEvent?.type {
            case .leftMouseUp, .otherMouseDown: return true
            default: return false
            }
        }
    }
}

/// Shared look & feel: brand colors, card styling and the brand mark.
enum Theme {
    /// Near-black background behind the brand mark. Neutral greys into black, no
    /// colour cast, with just a hint of depth so the badge does not read as flat.
    static let spaceGradient = LinearGradient(
        colors: [Color(white: 0.10),
                 Color(white: 0.04),
                 Color.black],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

enum PanelMetricColor {
    static func green(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x0A / 255, green: 0x7E / 255, blue: 0x4E / 255)
            : Color(red: 0x34 / 255, green: 0xD3 / 255, blue: 0x99 / 255)
    }

    static func cyan(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x02 / 255, green: 0x78 / 255, blue: 0xB8 / 255)
            : Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
    }

    static func mint(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x0B / 255, green: 0x7D / 255, blue: 0x76 / 255)
            : Color(red: 0x2D / 255, green: 0xD4 / 255, blue: 0xBF / 255)
    }

    static func yellow(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xB8 / 255, green: 0x62 / 255, blue: 0x00 / 255)
            : Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
    }

    static func red(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xC8 / 255, green: 0x1E / 255, blue: 0x2E / 255)
            : Color(red: 0xF8 / 255, green: 0x71 / 255, blue: 0x71 / 255)
    }

    static func orange(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xC9 / 255, green: 0x4A / 255, blue: 0x12 / 255)
            : Color(red: 0xFB / 255, green: 0x92 / 255, blue: 0x3C / 255)
    }

    static func pink(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xBE / 255, green: 0x18 / 255, blue: 0x5D / 255)
            : Color(red: 0xF4 / 255, green: 0x72 / 255, blue: 0xB6 / 255)
    }
}

/// Orbital Telemetry accent palette calibrated for light porcelain and dark
/// obsidian panel surfaces.
enum PanelPalette {
    static func compute(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x2B / 255, green: 0x5C / 255, blue: 0xE6 / 255)
            : Color(red: 0x66 / 255, green: 0x9B / 255, blue: 0xFF / 255)
    }

    static func gpu(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x0B / 255, green: 0x82 / 255, blue: 0x96 / 255)
            : Color(red: 0x32 / 255, green: 0xD4 / 255, blue: 0xEA / 255)
    }

    static func memory(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x0A / 255, green: 0x8A / 255, blue: 0x5F / 255)
            : Color(red: 0x34 / 255, green: 0xD3 / 255, blue: 0x99 / 255)
    }

    static func awakeActive(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xD9 / 255, green: 0x6B / 255, blue: 0x08 / 255)
            : Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
    }

    static func awakeIdle(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x55 / 255, green: 0x60 / 255, blue: 0x7A / 255)
            : Color(red: 0x90 / 255, green: 0x9C / 255, blue: 0xB8 / 255)
    }

    static func powerSystem(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xD9 / 255, green: 0x4E / 255, blue: 0x1F / 255)
            : Color(red: 0xFB / 255, green: 0x92 / 255, blue: 0x3C / 255)
    }

    static func powerAdapter(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x24 / 255, green: 0x5C / 255, blue: 0xE0 / 255)
            : Color(red: 0x60 / 255, green: 0xA5 / 255, blue: 0xFA / 255)
    }

    static func powerBattery(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x06 / 255, green: 0x86 / 255, blue: 0x5A / 255)
            : Color(red: 0x34 / 255, green: 0xD3 / 255, blue: 0x99 / 255)
    }

    static func powerHealth(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0xCE / 255, green: 0x1D / 255, blue: 0x4E / 255)
            : Color(red: 0xFB / 255, green: 0x71 / 255, blue: 0x85 / 255)
    }

    static func fan(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0x02 / 255, green: 0x80 / 255, blue: 0xC4 / 255)
            : Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
    }

    static func thermal(celsius: Double, for scheme: ColorScheme) -> Color {
        if celsius < 45 { return fan(for: scheme) }
        if celsius < 62 { return memory(for: scheme) }
        if celsius < 78 { return awakeActive(for: scheme) }
        return PanelMetricColor.red(for: scheme)
    }

    static func sectionAccent(for section: PanelSectionID, scheme: ColorScheme) -> Color {
        switch section {
        case .system, .network: return compute(for: scheme)
        case .keepAwake, .disk: return awakeActive(for: scheme)
        case .power: return powerBattery(for: scheme)
        case .fanControl: return fan(for: scheme)
        default: return .accentColor
        }
    }
}

private struct NotchPresentationKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var notchPresentation: Bool {
        get { self[NotchPresentationKey.self] }
        set { self[NotchPresentationKey.self] = newValue }
    }
}

/// Popover ink that follows light and dark on its own: every color here
/// resolves against the color scheme it is drawn in, so a view needs no
/// branch and the island, which forces dark, keeps its dark values.
enum HUDInk {
    /// Numbers and titles.
    static let primary = adaptive(dark: 0xFFFFFF, light: 0x12161C)
    /// Units and secondary readings.
    static let secondary = adaptive(dark: 0xFFFFFF, 0.6, light: 0x12161C, 0.68)
    /// Small labels on the pale popover, where the accent marks only what is
    /// on or open; on the dark one they wear the accent.
    static func label(_ accent: Color, for scheme: ColorScheme) -> Color {
        scheme == .light ? Color(.sRGB, red: 0x59 / 255, green: 0x61 / 255, blue: 0x6B / 255) : accent
    }
    /// Off, idle and empty states.
    static let idle = adaptive(dark: 0xFFFFFF, 0.4, light: 0x12161C, 0.5)
    /// Unlit ticks, tracks and floors.
    static let faint = adaptive(dark: 0xFFFFFF, 0.14, light: 0x12161C, 0.16)
    static let hairline = adaptive(dark: 0xFFFFFF, 0.08, light: 0x12161C, 0.1)
    /// Text and glyphs on a solid accent fill.
    static let onAccent = adaptive(dark: 0x000000, 0.85, light: 0xFFFFFF)

    static func adaptive(dark: Int, _ darkOpacity: Double = 1, light: Int, _ lightOpacity: Double = 1) -> Color {
        func color(_ hex: Int, _ opacity: Double) -> NSColor {
            NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: opacity)
        }
        let darkColor = color(dark, darkOpacity), lightColor = color(light, lightOpacity)
        return Color(nsColor: NSColor(name: nil) {
            $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? darkColor : lightColor
        })
    }
}

/// The panel's single accent. Presets are user-selectable; `critical` is for
/// critical warnings only and is not a preset. Each preset has a deeper light
/// variant, because the dark values are illegible on a pale panel.
enum PanelAccent: String, CaseIterable, Identifiable {
    case lime, amber, cyan, magenta, ice

    var id: String { rawValue }
    static let fallback: PanelAccent = .lime
    static let critical = HUDInk.adaptive(dark: 0xF87171, light: 0xC81E2E)

    var color: Color {
        switch self {
        case .lime: return HUDInk.adaptive(dark: 0xA3E635, light: 0x237A12)
        case .amber: return HUDInk.adaptive(dark: 0xFBBF24, light: 0xB45309)
        case .cyan: return HUDInk.adaptive(dark: 0x22D3EE, light: 0x0E7490)
        case .magenta: return HUDInk.adaptive(dark: 0xF472B6, light: 0xBE185D)
        case .ice: return HUDInk.adaptive(dark: 0xE2E8F0, light: 0x475569)
        }
    }

    static func sanitized(_ raw: String?) -> PanelAccent {
        guard let raw, let value = PanelAccent(rawValue: raw) else { return fallback }
        return value
    }

    /// The stored preset, read straight from UserDefaults.
    static var stored: PanelAccent {
        sanitized(UserDefaults.standard.string(forKey: DefaultsKey.panelAccent))
    }
}

/// A dial level read as a temperature: calm green, amber past the middle,
/// red at the top. Shared by the Keep Awake length dial and the fan dial.
enum PanelGaugeRamp {
    private static let dark = [0xA3E635, 0xFBBF24, 0xF87171]
    private static let light = [0x237A12, 0xB45309, 0xC81E2E]

    static func color(for fraction: Double) -> Color {
        let position = min(1, max(0, fraction)) * 2
        let low = min(1, Int(position))
        return HUDInk.adaptive(dark: mix(dark[low], dark[low + 1], position - Double(low)),
                               light: mix(light[low], light[low + 1], position - Double(low)))
    }

    private static func mix(_ low: Int, _ high: Int, _ amount: Double) -> Int {
        [16, 8, 0].reduce(0) { result, shift in
            let from = Double((low >> shift) & 0xFF), to = Double((high >> shift) & 0xFF)
            return result | (Int((from + (to - from) * amount).rounded()) << shift)
        }
    }
}

private struct PanelAccentKey: EnvironmentKey {
    static var defaultValue: Color { PanelAccent.stored.color }
}

extension EnvironmentValues {
    var panelAccent: Color {
        get { self[PanelAccentKey.self] }
        set { self[PanelAccentKey.self] = newValue }
    }
}

enum PanelSurface {
    /// Whether the menu popover hosts the panel across its whole balloon, so the
    /// panel's own surface can reach the arrow (#1030). Only macOS 26 lays the
    /// content out that way. On macOS 15, `hasFullSizeContent` publishes the
    /// full-size safe area but leaves the view at its content size in the frame's
    /// lower-left corner: the popover grows by that safe area, the panel sits off
    /// center, and a band of system material shows along the top and right edges.
    static var popoverHostsFullSizeContent: Bool {
        if #available(macOS 26.0, *) { return true }
        return false
    }

    static func baseFill(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0.96, green: 0.97, blue: 0.985).opacity(0.76)
            : Color(red: 0.02, green: 0.025, blue: 0.03).opacity(0.97)
    }

    static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.white.opacity(0.74) : Color.white.opacity(0.035)
    }

    static func tileFill(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.045)
            : Color.white.opacity(0.05)
    }

    static func tileBorder(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.065) : Color.clear
    }

    static func cardShadow(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.055) : Color.black.opacity(0.55)
    }

    static func reticleStroke(for scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0.08, green: 0.12, blue: 0.22).opacity(0.14)
            : Color.white.opacity(0.18)
    }

    static func controlFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.055) : Color.white.opacity(0.085)
    }

    /// A list row's selected fill, and the fainter layer under a resting pointer.
    static func selectionFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.09) : Color.white.opacity(0.10)
    }

    static func rowHoverFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.045) : Color.white.opacity(0.05)
    }

    /// A row added to a batch selection; it stays lit while the pointer is away.
    static func batchSelectionFill(for scheme: ColorScheme) -> Color {
        Color.accentColor.opacity(scheme == .light ? 0.14 : 0.16)
    }

    /// Raised contrast is asked for by someone who cannot see a hairline at a
    /// tenth of an opacity, so the outlines that separate one card from the
    /// next are the ones that answer. A panel is rebuilt every time it opens,
    /// which is when a change to this setting shows.
    static func border(for scheme: ColorScheme) -> Color {
        let raised = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        return scheme == .light
            ? Color.black.opacity(raised ? 0.24 : 0.09)
            : Color.white.opacity(raised ? 0.28 : 0.11)
    }

    /// An outlined keycap's edge: darker than a panel border so the cap reads
    /// as a key, at Tinycast's fixed 0.20 dark / 0.18 light.
    static func keyCapBorder(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.18) : Color.white.opacity(0.20)
    }

    /// A control that sits ON a glass surface rather than in it: the system's
    /// own round toggles read as physical because they are lighter than what
    /// is behind them and carry their own shadow.
    static func raisedFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.white.opacity(0.88) : Color.white.opacity(0.14)
    }

    static func raisedBorder(for scheme: ColorScheme) -> Color {
        let raised = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        return scheme == .light
            ? Color.black.opacity(raised ? 0.22 : 0.07)
            : Color.white.opacity(raised ? 0.32 : 0.16)
    }

    static func raisedShadow(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.14) : Color.black.opacity(0.38)
    }

    /// The lit edge of a glass surface: bright where the light comes from,
    /// gone by the bottom. Without it a translucent panel reads as paper.
    static func rimHighlight(for scheme: ColorScheme) -> LinearGradient {
        LinearGradient(colors: [Color.white.opacity(scheme == .light ? 0.95 : 0.30),
                                Color.white.opacity(scheme == .light ? 0.12 : 0.04)],
                       startPoint: .top,
                       endPoint: .bottom)
    }
}

func sectionTitle(_ text: String) -> some View {
    Text(text.uppercased())
        .font(DS.Font.section)
        .kerning(0.5)
        .foregroundStyle(.secondary)
}

extension View {
    /// The rounded card background used by every panel section. A card
    /// holding a list of rows is not padded: each row brings its own insets,
    /// so hover highlights and separators can reach the card's edges.
    /// The popover draws no plate behind it; `plated` is for ordinary windows.
    func panelCard(interactive: Bool = true, padded: Bool = true, plated: Bool = false) -> some View {
        modifier(PanelCardModifier(interactive: interactive, padded: padded, plated: plated))
    }

    /// A restrained glass base where the popover hosts full-size content.
    /// Inset content uses the popover's native material; see PanelGlassSurface.
    func panelGlassSurface() -> some View {
        background(PanelGlassSurface())
    }
}

private struct PanelCardModifier: ViewModifier {
    var interactive: Bool
    var padded = true
    var plated = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation

    func body(content: Content) -> some View {
        if notchPresentation {
            content.padding(padded ? DS.Space.card : 0).modifier(NotchControlSurface(cornerRadius: 18, interactive: interactive))
        } else {
            let shape = RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
            // The HUD popover has no card plates: spacing alone groups a
            // section. A light window keeps the fill and rim.
            let shows = plated && colorScheme == .light
            content
                .padding(padded ? DS.Space.medium : 0)
                .background(shape.fill(shows ? PanelSurface.cardFill(for: colorScheme) : Color.clear))
                .overlay {
                    if shows {
                        shape
                            .strokeBorder(PanelSurface.rimHighlight(for: colorScheme), lineWidth: 0.7)
                            .opacity(0.65)
                        shape.strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.7)
                    }
                }

        }
    }
}

private struct PanelGlassSurface: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.notchGlassSurface) private var notchGlassSurface
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage(DefaultsKey.liquidGlassEnabled) private var liquidGlassEnabled = false

    var body: some View {
        // AppKit hands the hosted panel a safe area for the popover's border and
        // arrow, so a surface that stopped at the panel would leave the tip in the
        // plain system material. The panel content keeps that inset and never sits
        // under the arrow; only this background bleeds into it. The popover clips
        // it to its own balloon, so the surface is a plain rectangle: rounding would
        // expose the system material at the corners, while stroking would duplicate
        // the outline AppKit already draws. Before macOS 26, inset content uses
        // the native popover material alone: a separate rounded card cannot
        // follow the balloon's corners and leaves a second outline (#2225).
        if notchPresentation {
            Rectangle().fill(notchGlassSurface ? Color.clear : .black)
        } else if PanelSurface.popoverHostsFullSizeContent {
            surface.ignoresSafeArea()
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private var surface: some View {
        if colorScheme == .dark {
            // The dark HUD popover is a flat near-black plate; no material or glass.
            Rectangle().fill(PanelSurface.baseFill(for: .dark))
        } else {
            lightSurface
        }
    }

    @ViewBuilder
    private var lightSurface: some View {
#if compiler(>=6.2)
        if #available(macOS 26.0, *), liquidGlassEnabled, !reduceTransparency {
            Rectangle()
                .fill(Color.clear)
                .glassEffect(.regular, in: Rectangle())
                .overlay(
                    Rectangle()
                        .fill(PanelSurface.baseFill(for: colorScheme).opacity(colorScheme == .light ? 0.35 : 0.45))
                )
        } else {
            standardSurface
        }
#else
        standardSurface
#endif
    }

    @ViewBuilder
    private var standardSurface: some View {
        Rectangle()
            .fill(.regularMaterial)
            .overlay(Rectangle().fill(PanelSurface.baseFill(for: colorScheme)))
    }
}

func appDelegate() -> AppDelegate? {
    NSApp.delegate as? AppDelegate
}

/// The official mark (Resources/Brand/logo.png, trimmed at build time),
/// tintable for light or dark surfaces.
struct BrandMark: View {
    var width: CGFloat
    var tint: Color = .white

    private static let mark: NSImage? = {
        guard let url = Bundle.main.url(forResource: "BrandMark", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        if let mark = Self.mark {
            Image(nsImage: mark)
                .renderingMode(.template)
                .interpolation(.high)
                .antialiased(true)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundStyle(tint)
                .frame(width: width)
        } else {
            Image(systemName: "circle.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundStyle(tint)
                .frame(width: width * 0.5)
        }
    }
}

struct DiscordMark: View {
    var width: CGFloat

    private static let mark: NSImage? = {
        guard let url = Bundle.main.url(forResource: "discord-symbol",
                                        withExtension: "svg",
                                        subdirectory: "Images") else { return nil }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        if let mark = Self.mark {
            Image(nsImage: mark)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: width)
        }
    }
}

/// Squircle badge with the mark on the space gradient — the app's face in the
/// About tab and onboarding.
struct BrandBadge: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(Theme.spaceGradient)
            BrandMark(width: size * 0.8)
        }
        .frame(width: size, height: size)
    }
}
