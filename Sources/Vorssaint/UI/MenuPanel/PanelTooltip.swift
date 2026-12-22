// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

extension View {
    /// Explains a control once the pointer has rested on it for 350 ms. The
    /// system's own tooltip takes over a second and cannot show a title.
    @ViewBuilder
    func panelTooltip(_ title: String, _ text: String?) -> some View {
        if let text, !text.isEmpty {
            modifier(PanelTooltipModifier(title: title, text: text))
        } else {
            self
        }
    }
}

private struct PanelTooltipModifier: ViewModifier {
    let title: String
    let text: String
    @State private var anchor = PanelTooltipAnchor()

    func body(content: Content) -> some View {
        content
            .background(PanelTooltipAnchorView(anchor: anchor))
            .onHover { inside in
                if inside {
                    PanelTooltip.shared.enter(anchor, title: title, text: text)
                } else {
                    PanelTooltip.shared.exit(anchor)
                }
            }
            .onDisappear { PanelTooltip.shared.exit(anchor) }
            .accessibilityHint(text)
    }
}

/// The spot on screen a tooltip belongs to.
private final class PanelTooltipAnchor {
    weak var view: NSView?
}

private struct PanelTooltipAnchorView: NSViewRepresentable {
    let anchor: PanelTooltipAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        anchor.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { anchor.view = view }
}

/// The one tooltip window. It is a child of the popover's window, never takes
/// the mouse or the keyboard, and goes away on any click, key or scroll.
@MainActor
private final class PanelTooltip {
    static let shared = PanelTooltip()

    private static let delay: TimeInterval = 0.35
    /// Moving on to a neighbour this soon shows its text without a new wait.
    private static let warmTime: TimeInterval = 0.4
    private static let maxTextWidth: CGFloat = 200
    private static let gap: CGFloat = 6

    private var current: PanelTooltipAnchor?
    private var pending: DispatchWorkItem?
    private var hiddenAt: TimeInterval = 0
    private var eventMonitor: Any?

    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.setAccessibilityElement(false)
        return panel
    }()

    func enter(_ anchor: PanelTooltipAnchor, title: String, text: String) {
        pending?.cancel()
        current = anchor
        let now = ProcessInfo.processInfo.systemUptime
        if panel.isVisible || now - hiddenAt < Self.warmTime {
            show(anchor, title: title, text: text)
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.show(anchor, title: title, text: text)
        }
        pending = work
        watchEvents()
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.delay, execute: work)
    }

    func exit(_ anchor: PanelTooltipAnchor) {
        // The next control may already have taken over.
        guard current === anchor else { return }
        hide()
    }

    private func show(_ anchor: PanelTooltipAnchor, title: String, text: String) {
        pending = nil
        guard current === anchor, let view = anchor.view, let window = view.window, window.isVisible else { return }
        let bubble = PanelTooltipBubble(title: title, text: text, textWidth: Self.textWidth(title: title, text: text))
        let host = NSHostingView(rootView: bubble)
        let size = host.fittingSize
        let spot = window.convertToScreen(view.convert(view.bounds, to: nil))
        let screen = (window.screen ?? NSScreen.main)?.visibleFrame ?? spot
        var origin = CGPoint(x: spot.midX - size.width / 2, y: spot.minY - Self.gap - size.height)
        if origin.y < screen.minY + 4 { origin.y = spot.maxY + Self.gap }
        origin.x = min(max(origin.x, screen.minX + 4), screen.maxX - size.width - 4)

        let wasVisible = panel.isVisible
        panel.appearance = view.effectiveAppearance
        panel.contentView = host
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
        panel.invalidateShadow()
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
        }
        panel.level = max(window.level, .popUpMenu)
        watchEvents()
        guard !wasVisible else { return }
        panel.alphaValue = 0
        panel.orderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }
    }

    private func hide() {
        pending?.cancel()
        pending = nil
        current = nil
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        eventMonitor = nil
        guard panel.isVisible else { return }
        hiddenAt = ProcessInfo.processInfo.systemUptime
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    private func watchEvents() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .scrollWheel, .keyDown]) { [weak self] event in
                self?.hide()
                // Acting on a control ends its explanation; the next one waits again.
                self?.hiddenAt = 0
                return event
            }
    }

    private static func textWidth(title: String, text: String) -> CGFloat {
        func width(_ string: String, _ font: NSFont) -> CGFloat {
            ceil((string as NSString).size(withAttributes: [.font: font]).width)
        }
        let widest = max(width(title, .systemFont(ofSize: 11.5, weight: .semibold)),
                         width(text, .systemFont(ofSize: 11.5)))
        return min(maxTextWidth, widest + 2)
    }
}

private struct PanelTooltipBubble: View {
    let title: String
    let text: String
    let textWidth: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.row, style: .continuous)
        VStack(alignment: .leading, spacing: DS.Space.micro) {
            Text(title)
                .fontWeight(.semibold)
                .foregroundStyle(HUDInk.primary)
            Text(text)
                .foregroundStyle(HUDInk.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(DS.Font.footnote)
        .frame(width: textWidth, alignment: .leading)
        .padding(.horizontal, DS.Space.rowIconGap)
        .padding(.vertical, DS.Space.small)
        .background(shape.fill(HUDInk.adaptive(dark: 0x23272E, light: 0xFFFFFF)))
        .overlay(shape.strokeBorder(HUDInk.hairline, lineWidth: 0.7))
    }
}
