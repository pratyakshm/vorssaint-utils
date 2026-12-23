// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// One row of the Settings window: a tool as people name it, which can be made
/// of several features. Home, All tools, pages, search and links read nothing
/// else. How to add one: see the group files beside this one.
struct Tool: Identifiable {
    enum Group: CaseIterable {
        case windows, input, launch, files, capture, sound, display, system, work, app
    }

    enum Opens {
        case page
        /// Its own window. The row gets an Open button; settings, if any, stay
        /// on its detail page.
        case window(SettingsPage)
    }

    let id: String
    let group: Group
    let title: String
    /// One plain sentence.
    let line: String
    let features: [AppFeature]
    /// The feature the leading switch turns on and off. Without one the row
    /// has no switch and says how many of its features are on.
    let main: AppFeature?
    let opens: Opens
    let keywords: [String]
    /// Old Settings pages this tool answers for, besides its features' own.
    let pages: [SettingsPage]
    /// A short live fact at the right of the row: a shortcut, a count.
    let readout: () -> String?
    /// Something other than a permission that keeps the tool from working.
    let need: () -> ToolNeed?
    /// Extra check for tools that include a preference-only behavior besides
    /// their `features`.
    let active: (() -> Bool)?
    /// Plain explanation when this Mac cannot run the tool; hides its switch.
    let unavailableNote: (() -> String?)?
    let settings: [Setting]

    init(_ id: String, _ group: Group, _ title: String, _ line: String,
         features: [AppFeature] = [], main: AppFeature? = nil, opens: Opens = .page,
         keywords: [String] = [], pages: [SettingsPage] = [],
         readout: @escaping () -> String? = { nil },
         need: @escaping () -> ToolNeed? = { nil },
         active: (() -> Bool)? = nil,
         unavailableNote: (() -> String?)? = nil,
         settings: [Setting] = []) {
        self.id = id
        self.group = group
        self.title = title
        self.line = line
        self.features = features
        self.main = main ?? (features.count == 1 ? features[0] : nil)
        self.opens = opens
        self.keywords = keywords
        self.pages = pages
        self.readout = readout
        self.need = need
        self.active = active
        self.unavailableNote = unavailableNote
        self.settings = settings
    }
}

/// What a row asks for, in orange, with the button that fixes it.
struct ToolNeed {
    var permission: AppPermission? = nil
    let text: String
    let button: String
    let action: () -> Void
}

/// One control. `changed` is the service call its key needs: many keys do
/// nothing until their service is told, and no view does that any more.
struct Setting: Identifiable {
    enum Tier { case core, more }

    /// Stable, "tool.name". Links and tests may hold on to it.
    let id: String
    let title: String
    let control: Control
    /// For a switch that needs one more thing: its shortcut or a short choice,
    /// drawn left of the switch while that is on.
    let beside: Control?
    /// Core settings show at once, five at most. The others sit under More.
    let tier: Tier
    /// Heading above the first setting that carries it, under More or on a page.
    let section: String?
    /// Optional monochrome SF Symbol, used only on section navigation rows (such as Island parts).
    let icon: String?
    /// Routine explanation for hover and assistive technology.
    let help: String?
    /// Current status or important context that must remain visible.
    let note: () -> String?
    /// Same place, in orange: why this does not work right now.
    let warning: () -> String?
    let keywords: [String]
    /// The feature this setting belongs to when that is not the tool's main
    /// one. The setting hides while that feature is off.
    let feature: AppFeature?
    /// Old destinations that land on this control.
    let links: [FeatureSettingsDestination]
    /// Whether it can be changed while its tool is off.
    let worksWhileOff: Bool
    let visible: () -> Bool
    let enabled: () -> Bool
    let changed: () -> Void

    init(_ id: String, _ title: String, _ control: Control, beside: Control? = nil, tier: Tier = .more,
         section: String? = nil, icon: String? = nil,
         help: String? = nil, note: @escaping @autoclosure () -> String? = nil,
         warning: @escaping @autoclosure () -> String? = nil,
         keywords: [String] = [], feature: AppFeature? = nil,
         links: [FeatureSettingsDestination] = [], worksWhileOff: Bool = false,
         visible: @escaping @autoclosure () -> Bool = true,
         enabled: @escaping @autoclosure () -> Bool = true,
         changed: @escaping () -> Void = {}) {
        self.id = id
        self.title = title
        self.control = control
        self.beside = beside
        self.tier = tier
        self.section = section
        self.icon = icon
        self.help = help
        self.note = note
        self.warning = warning
        self.keywords = keywords
        self.feature = feature
        self.links = links
        self.worksWhileOff = worksWhileOff
        self.visible = visible
        self.enabled = enabled
        self.changed = changed
    }
}

/// One option of a choice. `art` is drawn in the current foreground color, so
/// a tile can invert when it is chosen; it is only used by tiles.
struct Choice {
    let id: String
    let title: String
    let art: AnyView?

    init(_ id: String, _ title: String) {
        self.id = id
        self.title = title
        art = nil
    }

    init<Art: View>(_ id: String, _ title: String, @ViewBuilder art: () -> Art) {
        self.id = id
        self.title = title
        self.art = AnyView(art())
    }
}

/// Everything a setting can be. Built with the functions below, most of which
/// take the preference key and leave the saved format alone.
enum Control {
    case toggle(get: () -> Bool, set: (Bool) -> Void)
    /// The one on/off switch of a feature inside a tool made of several.
    case feature(AppFeature)
    /// `get` answers nil when the saved keys match no option; the row then
    /// says "Custom" and stays that way until an option is picked.
    case choice(options: () -> [Choice], get: () -> String?, set: (String) -> Void)
    /// The same, as drawn tiles across the sheet.
    case tiles(options: () -> [Choice], get: () -> String?, set: (String) -> Void)
    case slider(SliderSpec)
    case shortcut(GlobalShortcutRole)
    /// A line of text, saved when the field is left or Return is pressed.
    case text(prompt: String, get: () -> String, set: (String) -> Void)
    /// A fact with no control.
    case value(() -> String)
    /// A button at the right, after an optional live value.
    case button(String, value: () -> String?, action: () -> Void)
    case permission(AppPermission)
    case apps(AppListSpec)
    /// A pushed page made of settings.
    case page([Setting])
    /// One row that both toggles a module on/off and pushes its options page.
    case togglePage(get: () -> Bool, set: (Bool) -> Void, canOpen: () -> Bool, settings: [Setting])
    /// A pushed page around an existing editor. Written `.editor { MyEditor() }`.
    case editorView(() -> AnyView)
    /// Any view, at the full width of the text column. It keeps its own state
    /// and makes its own service calls. Written `.custom { MyView() }`.
    case customView(() -> AnyView)
}

struct SliderSpec {
    enum Commit {
        /// Writes while it moves.
        case live
        /// Writes once, when let go. For keys whose every value has an effect
        /// that cannot be taken back.
        case onRelease
    }

    let range: ClosedRange<Double>
    let step: Double
    let commit: Commit
    let format: (Double) -> String
    let get: () -> Double
    let set: (Double) -> Void
}

struct AppListSpec {
    /// Bundle identifiers, in any order.
    let get: () -> [String]
    let set: ([String]) -> Void
    /// Whether the picker offers every app rather than only installed ones.
    var reachesEveryApp = false
    /// Whether a program that is not packaged as an app may be added.
    var acceptsExecutables = false
    /// Options per listed app, such as a rule. A new app takes the first one.
    var options: [Choice] = []
    var option: (String) -> String? = { _ in nil }
    var setOption: (String, String) -> Void = { _, _ in }
}

extension Control {
    private static var defaults: UserDefaults { .standard }

    // MARK: Switches

    /// `inverted` shows the opposite of what is saved.
    static func toggle(_ key: String, inverted: Bool = false) -> Control {
        .toggle(get: { defaults.bool(forKey: key) != inverted },
                set: { defaults.set($0 != inverted, forKey: key) })
    }

    // MARK: Choices

    /// For a key that holds a string.
    static func choice(_ key: String, _ options: @escaping @autoclosure () -> [Choice]) -> Control {
        .choice(options: options, get: saved(key, options), set: { defaults.set($0, forKey: key) })
    }

    /// For a key that holds an integer; the option ids are its decimal form.
    static func choice(int key: String, _ options: @escaping @autoclosure () -> [Choice]) -> Control {
        .choice(options: options, get: saved(key, options),
                set: { if let value = Int($0) { defaults.set(value, forKey: key) } })
    }

    static func tiles(_ key: String, _ options: @escaping @autoclosure () -> [Choice]) -> Control {
        .tiles(options: options, get: saved(key, options), set: { defaults.set($0, forKey: key) })
    }

    private static func saved(_ key: String, _ options: @escaping () -> [Choice]) -> () -> String? {
        {
            guard let value = defaults.string(forKey: key) else { return nil }
            return options().contains { $0.id == value } ? value : nil
        }
    }

    // MARK: Sliders

    static func slider(_ range: ClosedRange<Double>, step: Double, commit: SliderSpec.Commit = .live,
                       format: @escaping (Double) -> String,
                       get: @escaping () -> Double, set: @escaping (Double) -> Void) -> Control {
        .slider(SliderSpec(range: range, step: step, commit: commit, format: format, get: get, set: set))
    }

    /// For a key that holds a decimal number.
    static func slider(_ key: String, _ range: ClosedRange<Double>, step: Double,
                       commit: SliderSpec.Commit = .live,
                       format: @escaping (Double) -> String) -> Control {
        .slider(range, step: step, commit: commit, format: format,
                get: { defaults.double(forKey: key) }, set: { defaults.set($0, forKey: key) })
    }

    /// For a key that holds an integer.
    static func slider(int key: String, _ range: ClosedRange<Double>, step: Double,
                       commit: SliderSpec.Commit = .live,
                       format: @escaping (Double) -> String) -> Control {
        .slider(range, step: step, commit: commit, format: format,
                get: { Double(defaults.integer(forKey: key)) },
                set: { defaults.set(Int($0.rounded()), forKey: key) })
    }

    // MARK: The rest

    static func text(_ key: String, prompt: String = "") -> Control {
        .text(prompt: prompt, get: { defaults.string(forKey: key) ?? "" },
              set: { defaults.set($0, forKey: key) })
    }

    static func button(_ title: String, action: @escaping () -> Void) -> Control {
        .button(title, value: { nil }, action: action)
    }

    /// For a key that holds a plain list of bundle identifiers.
    static func apps(_ key: String, reachesEveryApp: Bool = false, acceptsExecutables: Bool = false) -> Control {
        .apps(AppListSpec(
            get: { Defaults.sanitizedBundleIdentifierList(defaults.stringArray(forKey: key) ?? []) },
            set: { defaults.set(Defaults.sanitizedBundleIdentifierList($0), forKey: key) },
            reachesEveryApp: reachesEveryApp, acceptsExecutables: acceptsExecutables))
    }

    static func custom<Content: View>(@ViewBuilder _ view: @escaping () -> Content) -> Control {
        .customView { AnyView(view()) }
    }

    static func editor<Content: View>(@ViewBuilder _ view: @escaping () -> Content) -> Control {
        .editorView { AnyView(view()) }
    }
}
