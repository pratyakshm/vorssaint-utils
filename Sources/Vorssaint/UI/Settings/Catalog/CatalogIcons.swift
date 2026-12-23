// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

extension Tool {
    var icon: String {
        switch id {
        // Windows and Dock
        case "switcher": return "rectangle.stack"
        case "dockPreview": return "dock.rectangle"
        case "dockClick": return "cursorarrow.click.2"
        case "windowLayout": return "rectangle.split.2x2"
        case "windowMaximizer": return "arrow.up.left.and.arrow.down.right"
        case "autoQuit": return "xmark.square"
        case "quitProtection": return "shield"
        case "quitApps": return "power"

        // Mouse and keyboard
        case "scrolling": return "arrow.up.arrow.down"
        case "zoom": return "plus.magnifyingglass"
        case "mouseButtons": return "computermouse"
        case "pointer": return "cursorarrow.motionlines"
        case "superKey": return "command"
        case "keyDebounce": return "keyboard"
        case "textSnippets": return "text.quote"

        // Launch
        case "commandBar": return "magnifyingglass"
        case "quickLauncher": return "square.grid.2x2"
        case "quickToggles": return "switch.2"
        case "radialMenu": return "circle.grid.cross"
        case "scratchpad": return "note.text"

        // Clipboard and files
        case "clipboard": return "doc.on.clipboard"
        case "finder": return "folder"
        case "shelf": return "tray.full"
        case "urlCleaner": return "link"

        // Capture
        case "screenshot": return "camera.viewfinder"
        case "screenRecorder": return "record.circle"
        case "screenOCR": return "text.viewfinder"
        case "colorPicker": return "eyedropper"
        case "cameraPreview": return "video"

        // Sound
        case "mixer": return "slider.vertical.3"
        case "soundOutputSwitcher": return "speaker.wave.2"
        case "audioPriority": return "list.number"
        case "micMute": return "mic.slash"
        case "musicBlock": return "music.note"

        // Energy and display
        case "keepAwake": return "cup.and.saucer"
        case "displays": return "sun.max"
        case "bluetoothSleep": return "moon.zzz"
        case "wallpaper": return "photo"
        case "cleaningMode": return "sparkles"

        // System
        case "monitor": return "display"
        case "fanControl": return "fan"
        case "island": return "capsule.inset.filled"

        // Work tools
        case "uninstaller": return "trash"
        case "killProcess": return "xmark.octagon"
        case "portManager": return "network"
        case "cleaner": return "wand.and.stars"
        case "homebrew": return "shippingbox"
        case "appUpdates": return "arrow.down.app"
        case "media": return "photo.on.rectangle.angled"

        // App settings
        case "general": return "gearshape"
        case "menuBar": return "menubar.rectangle"
        case "popover": return "rectangle.topthird.inset.filled"
        case "shortcuts": return "command.square"
        case "permissions": return "hand.raised"
        case "updates": return "arrow.triangle.2.circlepath"
        case "backup": return "externaldrive"
        case "about": return "info.circle"

        default: return "circle"
        }
    }
}

/// Small, uncached vectors. Light falls from the upper left.
struct SettingsGlyph: View {
    let name: String
    let tint: Color
    var side: CGFloat = DS.Settings.iconSlot
    @Environment(\.self) private var environment

    var body: some View {
        let rgb = tint.resolve(in: environment)
        let light = Color(red: 0.56 + 0.44 * Double(rgb.red), green: 0.56 + 0.44 * Double(rgb.green),
                          blue: 0.56 + 0.44 * Double(rgb.blue))
        let shade = Color(red: 0.49 * Double(rgb.red), green: 0.49 * Double(rgb.green),
                          blue: 0.49 * Double(rgb.blue))
        Group {
            switch name {
            case "doc.on.clipboard", "display", "fan", "magnifyingglass", "rectangle.stack", "xmark.octagon":
                Canvas { c, size in
                    c.scaleBy(x: size.width / 20, y: size.height / 20)
                    func paint(_ path: Path, _ colors: [Color]) {
                        let box = path.boundingRect
                        c.fill(path, with: .linearGradient(Gradient(colors: colors),
                            startPoint: CGPoint(x: box.minX, y: box.minY),
                            endPoint: CGPoint(x: box.maxX, y: box.maxY)))
                    }
                    func plate(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                               _ r: CGFloat, _ colors: [Color]) {
                        paint(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), colors)
                    }
                    let metal = [light, tint, shade]
                    let glass = [shade, tint, light]
                    switch name {
                    case "display":
                        plate(8, 13, 4, 5, 1, glass)
                        plate(5, 17, 10, 1.6, 0.8, metal)
                        plate(0, 2, 20, 13.5, 2.5, metal)
                        plate(1.4, 3.4, 17.2, 10, 1.2, glass)
                        plate(3, 5, 6, 1, 0.5, [.white.opacity(0.65), .clear])
                    case "xmark.octagon":
                        func octagon(_ inset: CGFloat) -> Path {
                            let near = inset, far = 20 - inset, cut = (far - near) * 0.293
                            var path = Path()
                            path.addLines([CGPoint(x: near + cut, y: near), CGPoint(x: far - cut, y: near),
                                           CGPoint(x: far, y: near + cut), CGPoint(x: far, y: far - cut),
                                           CGPoint(x: far - cut, y: far), CGPoint(x: near + cut, y: far),
                                           CGPoint(x: near, y: far - cut), CGPoint(x: near, y: near + cut)])
                            path.closeSubpath()
                            return path
                        }
                        paint(octagon(0.5), metal)
                        paint(octagon(1.8), glass)
                        var cross = Path()
                        cross.move(to: CGPoint(x: 6.8, y: 6.8)); cross.addLine(to: CGPoint(x: 13.2, y: 13.2))
                        cross.move(to: CGPoint(x: 13.2, y: 6.8)); cross.addLine(to: CGPoint(x: 6.8, y: 13.2))
                        c.stroke(cross, with: .color(.white), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    case "rectangle.stack":
                        for i in 0...2 {
                            let d = CGFloat(i) * 2.5
                            plate(5-d, 1+d, 15, 12.5, 2.5, metal)
                            plate(6-d, 2+d, 13, 10, 1.5, glass)
                        }
                        plate(2, 8, 11, 1.5, 0.75, [.white, light])
                    case "doc.on.clipboard":
                        plate(2.5, 2, 15, 17.5, 2.5, metal)
                        plate(4, 3.5, 12, 14, 1.5, [.white, light])
                        for y: CGFloat in [8, 11, 14] { plate(6, y, y == 14 ? 5 : 8, 1, 0.5, [shade, tint]) }
                        plate(6, 0.5, 8, 5, 1.6, [light, shade, tint])
                        plate(8, 1.5, 4, 1, 0.5, [.white, light])
                    case "fan":
                        c.translateBy(x: 10, y: 10)
                        for _ in 0..<5 {
                            var blade = Path()
                            blade.move(to: .zero)
                            blade.addQuadCurve(to: CGPoint(x: 4, y: -8), control: CGPoint(x: -4, y: -11))
                            blade.addQuadCurve(to: .zero, control: CGPoint(x: 8, y: -4))
                            paint(blade, metal)
                            c.rotate(by: .degrees(72))
                        }
                        plate(-3, -3, 6, 6, 3, glass)
                        plate(-2, -2, 4, 4, 2, [.white, tint])
                    default:
                        var handle = Path()
                        handle.move(to: CGPoint(x: 12, y: 12))
                        handle.addLine(to: CGPoint(x: 18, y: 18))
                        paint(handle.strokedPath(.init(lineWidth: 3.5, lineCap: .round)), metal)
                        plate(0.5, 0.5, 15, 15, 7.5, metal)
                        plate(2.5, 2.5, 11, 11, 5.5, glass)
                        plate(4, 4, 4, 2, 1, [.white, light])
                    }
                }
            default:
                Image(systemName: name)
                    .symbolVariant(.fill)
                    .symbolRenderingMode(.palette)
                    .font(.system(size: side * 0.76, weight: .medium))
                    .foregroundStyle(
                        LinearGradient(colors: [light, tint, tint, shade], startPoint: .topLeading, endPoint: .bottomTrailing),
                        LinearGradient(colors: [tint, shade], startPoint: .top, endPoint: .bottom))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}
