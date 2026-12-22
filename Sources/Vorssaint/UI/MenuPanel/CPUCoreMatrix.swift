// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// One bar per logical core, grouped by core class (Performance, Efficiency…)
/// and wrapped to the available width.
struct CPUCoreMatrix: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.notchPresentation) private var notchPresentation
    @Environment(\.panelAccent) private var hudAccent
    @State private var width: CGFloat = 280
    let usage: [Double?]

    var body: some View {
        let strings = FeatureStrings.cpuCores(l10n.language)
        let layout: [[CPUCoreSegment]] = CPUCoreLayout.rows(groups: CPUCoreTopology.groups(for: usage.count),
                                                            width: max(70, width - DS.Space.small * 2))
        let rowCount = CGFloat(layout.count)
        let height: CGFloat = rowCount * 80 + max(0, rowCount - 1) * DS.Space.medium + DS.Space.small * 2
        GeometryReader { proxy in
            grid(layout, strings: strings)
                .onAppear { width = proxy.size.width }
                .onChange(of: proxy.size.width) { _, value in width = value }
        }
        .frame(height: height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(strings.title)
        .accessibilityHint(strings.hint)
    }

    private func grid(_ layout: [[CPUCoreSegment]], strings: CPUCoreFeatureStrings) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.medium) {
            ForEach(layout.indices, id: \.self) { row in
                HStack(alignment: .top, spacing: DS.Space.medium) {
                    ForEach(layout[row].indices, id: \.self) { index in
                        coreGroup(layout[row][index], strings: strings)
                    }
                }
            }
        }
        .padding(DS.Space.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            PanelSurface.tileFill(for: colorScheme),
            in: RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
        )
        .overlay {
            if notchPresentation {
                RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                    .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.75)
            }
        }
    }

    private func groupColor(for rawName: String) -> Color {
        if !notchPresentation {
            // One accent; efficiency cores sit at a lower opacity.
            return rawName.lowercased() == "efficiency" ? hudAccent.opacity(colorScheme == .light ? 0.65 : 0.55) : hudAccent
        }
        switch rawName.lowercased() {
        case "super": return Color.purple
        case "performance": return PanelPalette.compute(for: colorScheme)
        case "efficiency": return PanelPalette.gpu(for: colorScheme)
        default: return PanelPalette.compute(for: colorScheme)
        }
    }

    private func coreGroup(_ segment: CPUCoreSegment, strings: CPUCoreFeatureStrings) -> some View {
        let name = switch segment.group.name.lowercased() {
        case "super": strings.superCores
        case "performance": strings.performanceCores
        case "efficiency": strings.efficiencyCores
        default: segment.group.name
        }
        let accent = groupColor(for: segment.group.name)
        return VStack(alignment: .leading, spacing: DS.Space.xSmall) {
            HStack(spacing: DS.Space.xxSmall) {
                ForEach(segment.group.indices, id: \.self) { index in
                    coreBar(index, width: segment.barWidth, color: accent, strings: strings)
                }
            }
            HStack(spacing: DS.Space.xxSmall) {
                Circle()
                    .fill(accent)
                    .frame(width: 5, height: 5)
                Text("\(name) ×\(segment.group.indices.count)")
                    .font(DS.Font.panelFloorEmphasis)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(height: 22, alignment: .topLeading)
        }
        .frame(width: segment.width, alignment: .leading)
    }

    private func coreBar(_ index: Int, width: Double, color: Color, strings: CPUCoreFeatureStrings) -> some View {
        let value: Double? = usage[index]
        let increasedContrast = contrast == .increased
        let slotShape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        return GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Rectangle().fill(Color.primary.opacity(colorScheme == .light ? 0.09 : 0.045))
                if let value {
                    let clamped = min(1, max(0, value))
                    ZStack(alignment: .top) {
                        Rectangle()
                            .fill(
                                notchPresentation
                                    ? AnyShapeStyle(LinearGradient(
                                        colors: [color, color.opacity(0.65)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ))
                                    : AnyShapeStyle(color)
                            )
                        if clamped > 0.05, notchPresentation {
                            Rectangle()
                                .fill(Color.white.opacity(0.5))
                                .frame(height: 1.5)
                                .shadow(color: color.opacity(0.85), radius: 2, y: 0)
                        }
                    }
                    .frame(height: proxy.size.height * clamped)
                } else {
                    Text("–")
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                        .frame(maxHeight: .infinity)
                }
            }
            .clipShape(slotShape)
            .overlay {
                if notchPresentation || increasedContrast {
                    slotShape
                        .strokeBorder(
                            color.opacity(increasedContrast ? 0.65 : 0.22),
                            style: StrokeStyle(lineWidth: increasedContrast ? 1.5 : 0.75,
                                               dash: value == nil ? [2, 2] : [])
                        )
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: value)
        }
        .frame(width: width, height: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: strings.coreFormat, index + 1))
        .accessibilityValue(value.map(MetricFormat.percent) ?? "–")
    }
}
