// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

extension Animation {
    /// Detail opening in place. The popover's own edge moves on this same
    /// spring, so the edge, the rows below and the detail travel as one.
    static let panelReveal = Animation.spring(duration: 0.3, bounce: 0)
}

extension AnyTransition {
    /// Uncovers a view from its top edge down. The view takes its full height
    /// in the layout at once and is only masked, so nothing inside it is
    /// squashed and the popover is resized a single time.
    static let panelReveal = AnyTransition.modifier(active: PanelRevealMask(shown: 0),
                                                    identity: PanelRevealMask(shown: 1))
}

private struct PanelRevealMask: ViewModifier {
    let shown: CGFloat

    func body(content: Content) -> some View {
        content
            // Rows may draw a little outside their frame, so only the bottom
            // edge of the mask is ever tight.
            .mask(alignment: .top) {
                Rectangle()
                    .padding(-DS.Space.small)
                    .scaleEffect(x: 1, y: shown, anchor: .top)
            }
            .opacity(shown)
    }
}

/// Extra detail that opens inside the page, under whatever asked for it.
/// Everything above stays where it is.
struct PanelReveal<Content: View>: View {
    let isOpen: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        if isOpen {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PanelScrollIntoView())
                .transition(.panelReveal)
        }
    }
}

/// A row that opens its detail right below itself: options, a per-app list,
/// the curve editor. The row never moves, so a second click closes it again.
struct PanelDisclosure<Accessory: View, Content: View>: View {
    let title: String
    let icon: String?
    @Binding var isOpen: Bool
    let accessory: () -> Accessory
    let content: () -> Content

    @Environment(\.panelAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    init(title: String,
         icon: String? = nil,
         isOpen: Binding<Bool>,
         @ViewBuilder accessory: @escaping () -> Accessory,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.icon = icon
        self._isOpen = isOpen
        self.accessory = accessory
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                PanelHaptics.tap()
                withAnimation(reduceMotion ? nil : .panelReveal) { isOpen.toggle() }
            } label: {
                HStack(spacing: DS.Space.xSmall) {
                    if let icon {
                        Image(systemName: icon)
                            .font(DS.Font.hudGlyph)
                            .instrumentInk(isOpen ? .lit(accent) : .mark(accent))
                            .frame(width: 16, alignment: .leading)
                            .accessibilityHidden(true)
                    }
                    PanelTag(title, fits: true)
                    Spacer(minLength: DS.Space.small)
                    accessory()
                    Image(systemName: "chevron.right")
                        .font(DS.Font.hudIcon)
                        .foregroundStyle(isHovered || isOpen ? accent : HUDInk.idle)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                        .accessibilityHidden(true)
                }
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(TactilePressStyle())
            .onHover { isHovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
            .accessibilityAddTraits(isOpen ? .isSelected : [])

            PanelReveal(isOpen: isOpen) {
                content().padding(.top, DS.Space.xSmall)
            }
        }
    }
}

extension PanelDisclosure where Accessory == EmptyView {
    init(title: String,
         icon: String? = nil,
         isOpen: Binding<Bool>,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, icon: icon, isOpen: isOpen, accessory: { EmptyView() }, content: content)
    }
}

/// On a screen too short for the opened page the detail would land under the
/// popover's bottom edge; this scrolls the page just far enough to show it.
struct PanelScrollIntoView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Anchor() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Anchor: NSView {
        private var hasScrolled = false

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil, !hasScrolled else { return }
            hasScrolled = true
            // Once the popover has finished growing.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { [weak self] in
                guard let self, self.window != nil else { return }
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.25
                    context.allowsImplicitAnimation = true
                    self.scrollToVisible(self.bounds)
                }
            }
        }
    }
}
