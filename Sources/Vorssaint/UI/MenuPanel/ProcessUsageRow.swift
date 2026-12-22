// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct ProcessUsageRow: View {
    /// In the popover, whose lists reserve their rows before these load.
    static let panelHeight: CGFloat = 23

    let row: ProcessUsage
    let value: String
    var iconSize: CGFloat = 15
    var leadingPadding: CGFloat = 0

    @Environment(\.notchPresentation) private var inNotch
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.panelAccent) private var hudAccent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var l10n = L10n.shared
    @State private var isHovered = false

    var body: some View {
        Group {
            if AppFeature.killProcess.isAvailable {
                activatableContent
                    .contextMenu {
                        Button(FeatureStrings.killProcess(l10n.language).forceKillButton,
                               role: .destructive) {
                            ProcessUsageService.shared.confirmForceQuit(row, inNotch: inNotch)
                        }
                        .disabled(!ProcessUsageService.shared.canForceQuit(row))
                    }
            } else {
                activatableContent
            }
        }
        .help(row.name)
    }

    private var activatableContent: some View {
        Group {
            if ProcessUsageService.shared.canActivate(row) {
                Button {
                    ProcessUsageService.shared.activate(row)
                } label: {
                    rowContent(isInteractive: true)
                }
                .buttonStyle(.plain)
                .onHover { isHovered = $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
            } else {
                rowContent(isInteractive: false)
            }
        }
    }

    private func rowContent(isInteractive: Bool) -> some View {
        HStack(spacing: DS.Space.rowTitleGap) {
            Image(nsImage: ResponsibleProcess.icon(for: row.pid))
                .resizable()
                .frame(width: iconSize, height: iconSize)
            Text(row.name)
                .font(DS.Font.panelFloor)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            Text(value)
                .font(DS.Font.panelFloorEmphasis)
                .monospacedDigit()
                .foregroundStyle(inNotch ? Color.secondary : hudAccent)
                .padding(.horizontal, DS.Space.xSmall)
                .padding(.vertical, 1.5)
                .background {
                    if inNotch {
                        Capsule()
                            .fill(PanelSurface.tileFill(for: colorScheme))
                    }
                }
        }
        .padding(.vertical, 3)
        .frame(height: inNotch ? nil : Self.panelHeight)
        .padding(.horizontal, DS.Space.xSmall)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                .fill(isInteractive && isHovered ? PanelSurface.rowHoverFill(for: colorScheme) : Color.clear)
        )
        .contentShape(Rectangle())
        .padding(.leading, leadingPadding)
    }
}

/// Holds a process list at the height of `rowCount` rows whatever it has
/// loaded so far, so neither the first reading nor a refresh moves the page.
struct ProcessUsageSlots<Content: View>: View {
    let rowCount: Int
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity,
                   minHeight: CGFloat(rowCount) * (ProcessUsageRow.panelHeight + DS.Space.micro) - DS.Space.micro,
                   alignment: .topLeading)
    }
}
