// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import EventKit
import SwiftUI

/// Per-calendar switches, grouped by account like Calendar.app. Unchecked
/// calendars stay out of the Calendar section and the event countdown.
struct NotchCalendarSelection: View {
    @State private var choices: [NotchCalendarChoice] = []
    @State private var excluded = NotchCalendarSupport.excludedCalendars()

    var body: some View {
        let groups = NotchCalendarSupport.grouped(choices)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(groups, id: \.first?.sourceID) { group in
                if let source = group.first?.source, !source.isEmpty {
                    Text(source).font(DS.Settings.captionEmphasis).foregroundStyle(DS.Settings.ink2)
                        .padding(.top, 10).padding(.bottom, 2)
                }
                ForEach(group) { choice in
                    Toggle(isOn: shown(choice.id)) {
                        HStack(spacing: DS.Settings.gap) {
                            Circle().fill(choice.color.color).frame(width: 9, height: 9)
                            Text(choice.title).lineLimit(1)
                        }
                    }
                    .frame(minHeight: DS.Settings.controlHeight)
                    .accessibilityLabel(choice.title)
                    if choice.id != group.last?.id { IslandRule() }
                }
            }
        }
        .task { await reload() }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            Task { await reload() }
        }
    }

    private func reload() async {
        choices = await NotchCalendarService.shared.calendarChoices()
    }

    private func shown(_ identifier: String) -> Binding<Bool> {
        Binding(get: { !excluded.contains(identifier) }, set: { shown in
            NotchCalendarSupport.setCalendar(identifier, shown: shown)
            excluded = NotchCalendarSupport.excludedCalendars()
            NotchCalendarService.shared.syncWithPreferences()
        })
    }
}
