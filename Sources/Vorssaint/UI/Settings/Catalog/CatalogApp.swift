// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The app's own settings: General, Menu bar, Popover, Shortcuts, Permissions,
/// Updates, Backup, About. Group `.app`, no features.
extension Catalog {
    static func app(_ c: CatalogContext) -> [Tool] {
        []
    }
}
