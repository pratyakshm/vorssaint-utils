// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Saving a place: a name to call it by, where it goes, and the words that
/// get filled in when it opens. Deliberately three fields and a picker — the
/// person has to look at it once and know what to do.
struct CommandBarLinkEditor: View {
    @State var draft: CommandBarLink
    let text: CommandBarFeatureStrings
    let common: SnippetFeatureStrings
    let save: (CommandBarLink) -> Void
    let cancel: () -> Void

    @ObservedObject private var l10n = L10n.shared

    init(draft: CommandBarLink, text: CommandBarFeatureStrings, common: SnippetFeatureStrings,
         save: @escaping (CommandBarLink) -> Void, cancel: @escaping () -> Void) {
        _draft = State(initialValue: draft)
        self.text = text
        self.common = common
        self.save = save
        self.cancel = cancel
    }

    private var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
            && !draft.destination.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.rowGap) {
            Text(text.linksTitle)
                .font(DS.Font.cardTitle)

            Picker("", selection: $draft.kind) {
                Text(text.linkKindLink).tag(CommandBarLink.Kind.link)
                Text(text.linkKindPlace).tag(CommandBarLink.Kind.place)
                Text(text.linkKindScript).tag(CommandBarLink.Kind.script)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                Text(common.nameLabel)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
                TextField("", text: $draft.name)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: DS.Space.xSmall) {
                Text(text.linkDestinationLabel)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: DS.Space.xSmall) {
                    TextField("", text: $draft.destination)
                        .textFieldStyle(.roundedBorder)
                    if draft.kind == .place || draft.kind == .script {
                        // Typing a path by hand is how people get it wrong.
                        Button(FeatureStrings.radialMenu(l10n.language).chooseButton) {
                            chooseDestination()
                        }
                    }
                }
            }

            if draft.kind != .script {
                HStack(spacing: DS.Space.xSmall) {
                    ForEach(CommandBarLinkPlaceholder.allCases) { placeholder in
                        Button {
                            draft.destination += placeholder.token
                        } label: {
                            VStack(spacing: DS.Space.rowTextStack) {
                                Text(placeholder.token)
                                    .font(DS.Font.panelFloorEmphasis)
                                Text(meaning(of: placeholder))
                                    .font(DS.Font.panelFloor)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, DS.Space.rowTitleGap)
                            .padding(.vertical, DS.Space.xxSmall)
                            .background(Capsule().fill(Color.primary.opacity(0.06)))
                        }
                        .buttonStyle(.plain)
                        .help(meaning(of: placeholder))
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: DS.Space.rowTitleGap) {
                    Toggle(text.scriptRunsWithoutArgument, isOn: $draft.runsWithoutArgument)
                        .font(DS.Font.caption)
                    Toggle(text.scriptRunsDirectly, isOn: $draft.runsDirectly)
                        .font(DS.Font.caption)
                }
            }

            HStack {
                Spacer()
                Button(l10n.s.uninstallerCancel, action: cancel)
                Button(common.saveButton) {
                    var clean = draft
                    clean.name = clean.name.trimmingCharacters(in: .whitespaces)
                    clean.destination = clean.destination.trimmingCharacters(in: .whitespaces)
                    save(clean)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSave)
            }
        }
        .padding(DS.Space.xLarge)
        .frame(width: 440)
    }

    private func meaning(of placeholder: CommandBarLinkPlaceholder) -> String {
        switch placeholder {
        case .query: return text.placeholderQuery
        case .clipboard: return text.placeholderClipboard
        case .selection: return text.placeholderSelection
        case .date: return text.placeholderDate
        }
    }

    private func chooseDestination() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        // A script is a file, never a folder; a place can be either.
        panel.canChooseDirectories = draft.kind == .place
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        draft.destination = url.path
        if draft.name.isEmpty { draft.name = url.lastPathComponent }
    }
}
