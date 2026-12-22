// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The island's card as OnePlus buds connect or disconnect: the buds turning
/// in 3D, what happened, and their charge in a ring.
struct NotchBudsCard: View {
    let status: String
    let name: String
    let content: NotchBudsContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: DS.Space.medium) {
            BudsModelView(pose: .pair, isLit: content.connected)
                .frame(width: 76, height: NotchBudsContent.rowHeight)
            VStack(alignment: .leading, spacing: DS.Space.micro) {
                Text(status)
                    .font(DS.Font.captionEmphasis)
                    .foregroundStyle(.white.opacity(0.55))
                Text(name)
                    .font(DS.Font.cardTitle)
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.8)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if content.connected {
                NotchBudsRing(level: content.battery)
                    .frame(width: 40, height: 40)
                    .transition(.opacity)
            }
        }
        .frame(height: NotchBudsContent.rowHeight)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: content.connected)
    }
}

/// The charge as an arc with its number inside. On the card the arc sweeps up
/// to it; without a reading only the track shows.
struct NotchBudsRing: View {
    let level: Int?
    /// Beside the camera there is room for the arc alone.
    var isSmall = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFilled = false

    var body: some View {
        let isLow = (level ?? 100) < 20
        let tint = isLow ? Color(red: 1, green: 0.27, blue: 0.23) : Color(red: 0.19, green: 0.82, blue: 0.35)
        let line: CGFloat = isSmall ? 3 : 4
        ZStack {
            Circle()
                .stroke(tint.opacity(0.24), lineWidth: line)
            Circle()
                .trim(from: 0, to: isFilled || isSmall ? CGFloat(level ?? 0) / 100 : 0)
                .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(level == nil ? 0 : 1)
            if let level, !isSmall {
                Text("\(level)")
                    .font(DS.Font.metricCompact)
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .transition(.opacity)
            }
        }
        .padding(line / 2)
        .animation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.1), value: level)
        // Once the island has opened far enough to show it.
        .animation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.1).delay(0.2), value: isFilled)
        .onAppear { isFilled = true }
    }
}
