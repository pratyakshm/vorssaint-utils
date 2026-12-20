// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The "Until…" chip beside the duration chips. It opens hour and minute
/// wheels (scroll, click a neighbour, or arrow keys) plus a field to type an
/// exact time, and starts the session from the popover. While that session
/// runs the chip shows its end time, and a click stops it like any chip.
struct KeepAwakeEndTimePicker: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selection: Date
    /// The end of a running "until" session, shown on the highlighted chip.
    var activeEnd: Date?
    var onStop: () -> Void
    var onStart: () -> Void
    @State private var isPresented = false

    /// A time with the widest hour, so the reserved width fits any end time.
    private static let widestTime = Calendar.current.date(bySettingHour: 22, minute: 22, second: 0, of: Date()) ?? Date()

    var body: some View {
        Button {
            if activeEnd != nil { onStop() } else { isPresented.toggle() }
        } label: {
            HStack(spacing: DS.Space.xxSmall) {
                Image(systemName: "clock")
                    .font(DS.Font.panelFloorEmphasis)
                // Both labels hold their width, so starting or stopping never
                // resizes the chip and moves the row between one and two lines.
                ZStack {
                    Text(l10n.s.keepAwakeUntilLabel + "…")
                        .opacity(activeEnd == nil ? 1 : 0)
                    Text(activeEnd ?? Self.widestTime, style: .time)
                        .opacity(activeEnd == nil ? 0 : 1)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(KeepAwakeChipStyle(isSelected: activeEnd != nil))
        .accessibilityAddTraits(activeEnd != nil ? .isSelected : [])
        .accessibilityLabel(l10n.s.keepAwakeUntilLabel)
        .accessibilityValue(activeEnd.map { $0.formatted(date: .omitted, time: .shortened) } ?? "")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            editor
        }
    }

    private var editor: some View {
        let activeTint = PanelPalette.awakeActive(for: colorScheme)
        let solidFill = PanelPalette.awakeActive(for: .light)
        return VStack(spacing: DS.Space.medium) {
            HStack(spacing: DS.Space.small) {
                Label(l10n.s.keepAwakeUntilLabel, systemImage: "clock")
                    .font(DS.Font.panelTitle)
                    .foregroundStyle(.primary)
                Spacer()
                DatePicker(l10n.s.keepAwakeUntilLabel, selection: $selection,
                           displayedComponents: .hourAndMinute)
                    .datePickerStyle(.field)
                    .controlSize(.small)
                    .labelsHidden()
                    .fixedSize()
            }

            HStack(spacing: DS.Space.xSmall) {
                TimeDigitWheel(title: labels.hour, range: 24, tint: activeTint, value: part(.hour))
                Text(":")
                    .font(DS.Font.heroValue)
                    .foregroundStyle(.tertiary)
                TimeDigitWheel(title: labels.minute, range: 60, tint: activeTint, value: part(.minute))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.Space.small)
            .padding(.horizontal, DS.Space.medium)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                    .fill(PanelSurface.tileFill(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.tile, style: .continuous)
                    .strokeBorder(PanelSurface.tileBorder(for: colorScheme), lineWidth: 0.7)
            )

            HStack(spacing: DS.Space.small) {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(endSummary(now: context.date))
                        .font(DS.Font.panelFloor)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: DS.Space.xSmall)
                Button(l10n.s.keepAwakeUntilStart) {
                    isPresented = false
                    onStart()
                }
                .buttonStyle(TactilePressStyle())
                .font(DS.Font.panelFloorEmphasis)
                .foregroundStyle(Color.white)
                .padding(.horizontal, DS.Space.medium)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .fill(solidFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .strokeBorder(activeTint.opacity(0.45), lineWidth: 0.7)
                )
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.medium)
        .frame(width: 232)
    }

    private func part(_ component: Calendar.Component) -> Binding<Int> {
        Binding(
            get: { Calendar.current.component(component, from: selection) },
            set: { value in
                // Edit on a neutral date: the session resolves the next
                // occurrence at activation, including a DST transition.
                var parts = Calendar.current.dateComponents([.hour, .minute], from: selection)
                parts.setValue(value, for: component)
                parts.year = 2001
                parts.month = 1
                parts.day = 15
                if let date = Calendar.current.date(from: parts) { selection = date }
            }
        )
    }

    private func endSummary(now: Date) -> String {
        let end = KeepAwakeAutomationSupport.resolvedUntilDate(picked: selection, now: now)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: l10n.language.rawValue)
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.doesRelativeDateFormatting = true
        let left = DateComponentsFormatter()
        left.calendar = { var c = Calendar.current; c.locale = formatter.locale; return c }()
        left.unitsStyle = .abbreviated
        left.allowedUnits = [.hour, .minute]
        let remaining = left.string(from: max(60, end.timeIntervalSince(now))) ?? ""
        return "\(formatter.string(from: end)) · \(remaining)"
    }

    private var labels: (hour: String, minute: String) {
        switch l10n.language {
        case .enUS: return ("Hour (0–23)", "Minute")
        case .nl: return ("Uur (0–23)", "Minuut")
        case .ptBR: return ("Hora (0–23)", "Minuto")
        case .tr: return ("Saat (0–23)", "Dakika")
        case .ru: return ("Час (0–23)", "Минута")
        case .es: return ("Hora (0–23)", "Minuto")
        case .ca: return ("Hora (0–23)", "Minut")
        case .sk: return ("Hodina (0–23)", "Minúta")
        case .cs: return ("Hodina (0–23)", "Minuta")
        case .de: return ("Stunde (0–23)", "Minute")
        case .fr: return ("Heure (0–23)", "Minute")
        case .it: return ("Ora (0–23)", "Minuto")
        case .ja: return ("時 (0–23)", "分")
        case .ko: return ("시 (0–23)", "분")
        case .uk: return ("Година (0–23)", "Хвилина")
        case .zhHans: return ("小时 (0–23)", "分钟")
        case .zhTW, .zhHK: return ("小時 (0–23)", "分鐘")
        }
    }
}

/// One scrollable two-digit column: the current value with its neighbours
/// above and below. Scrolling, clicking a neighbour, or the arrow keys step
/// it, wrapping at the ends.
private struct TimeDigitWheel: View {
    let title: String
    let range: Int
    let tint: Color
    @Binding var value: Int
    @State private var hovering = false
    @State private var monitor: Any?
    @State private var accumulated: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            neighbour(-1)
            Text(String(format: "%02d", value))
                .font(DS.Font.heroValue)
                .monospacedDigit()
                .foregroundStyle(tint)
                .frame(width: 56, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .fill(tint.opacity(hovering ? 0.22 : 0.14))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.pill, style: .continuous)
                        .strokeBorder(tint.opacity(hovering ? 0.45 : 0.26), lineWidth: 0.7)
                )
            neighbour(1)
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .focusable()
        .onKeyPress(.upArrow) { step(-1); return .handled }
        .onKeyPress(.downArrow) { step(1); return .handled }
        .onAppear(perform: installMonitor)
        .onDisappear {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(String(format: "%02d", value))
        .accessibilityAdjustableAction { direction in
            step(direction == .increment ? 1 : -1)
        }
    }

    private func neighbour(_ offset: Int) -> some View {
        Text(String(format: "%02d", wrapped(value + offset)))
            .font(DS.Font.panelBody)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(width: 52, height: 20)
            .contentShape(Rectangle())
            .onTapGesture { step(offset) }
    }

    private func step(_ delta: Int) {
        value = wrapped(value + delta)
    }

    private func wrapped(_ n: Int) -> Int {
        (n % range + range) % range
    }

    private func installMonitor() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            guard hovering else { return event }
            // Momentum is ignored so a flick stops where the finger lifts.
            guard event.momentumPhase.isEmpty else { return nil }
            // Trackpads report fine deltas; a mouse wheel reports whole notches.
            let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 8 : 1
            accumulated += event.scrollingDeltaY
            while abs(accumulated) >= threshold {
                // Content follows the finger, as in a scroll view: moving it up
                // brings the next (larger) value into the middle.
                step(accumulated < 0 ? 1 : -1)
                accumulated += accumulated < 0 ? threshold : -threshold
            }
            return nil
        }
    }
}
