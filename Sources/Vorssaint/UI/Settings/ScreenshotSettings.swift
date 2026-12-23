// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct ScreenshotDefaultActionPicker: View {
    let strings: ScreenshotFeatureStrings
    @Binding var selection: String

    var body: some View {
        Picker(strings.defaultActionLabel, selection: $selection) {
            Text(strings.defaultActionNone).tag(ScreenshotDefaultAction.none.rawValue)
            Text(strings.saveButton).tag(ScreenshotDefaultAction.save.rawValue)
            Text(strings.defaultActionSaveAndCopy).tag(ScreenshotDefaultAction.saveAndCopy.rawValue)
            Text(strings.copyButton).tag(ScreenshotDefaultAction.copy.rawValue)
            Text(strings.editButton).tag(ScreenshotDefaultAction.edit.rawValue)
        }
    }
}
