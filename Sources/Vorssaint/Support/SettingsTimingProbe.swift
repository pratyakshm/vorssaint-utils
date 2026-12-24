// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

#if VORSSAINT_DEVELOPMENT
import AppKit

/// The timing mode of `SettingsSnapshotProbe`: `--settings-timing <dir>`, with
/// `--size`, `--appearance` and `--features` as there. One process is one run;
/// compare runs of the same build type (`--dev --optimized`).
///
/// Pages are asked for by `FeatureSettingsDestination`, as every opener in the
/// app does, so the same command times any Settings window. It is on screen (an
/// offscreen window has no display to pace its animations) but fully clear and
/// ignores the pointer. What the window server spends is not in here.
///
/// Writes `settings-timing.tsv`, one line per action, milliseconds since the
/// request:
/// - frame: end of the first main run loop pass that did work, Core
///   Animation's commit included: the first frame leaves the app
/// - settled: end of the last pass over 4 ms
/// - longest: longest single pass; no event is taken while it lasts
///
/// The second hide and show of the sidebar also count the passes too long for
/// a frame at 120 and at 60 Hz.
///
/// Memory lines hold the footprint, then what the heap has in use and what it
/// keeps from the system. `--cycles <n>` closes and reopens that often (default
/// 3). `--pause` waits while the window is closed, for `heap` and `vmmap`: it
/// writes `paused` in the directory and goes on once that file is gone.
enum SettingsTimingProbe {
    private struct Timing {
        var frame = 0.0
        var settled = 0.0
        var longest = 0.0
        /// Passes longer than a frame at 120 and at 60 Hz.
        var over8 = 0
        var over16 = 0
    }

    private static let openSeconds: TimeInterval = 2
    private static let pageSeconds: TimeInterval = 0.7
    private static let keySeconds: TimeInterval = 0.6
    private static let restSeconds: TimeInterval = 0.2
    /// Matches many tools, the slow case for a first key.
    private static let query = "sc"

    static func run(size: CGSize, look: String, directory: URL) -> Never {
        let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical],
                                                             reason: "Settings timing")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        var lines = ["action\tframe\tsettled\tlongest"]
        var failures: [String] = []
        func log(_ name: String, _ timing: Timing) {
            lines.append(([name] + [timing.frame, timing.settled, timing.longest].map(number)).joined(separator: "\t"))
        }
        func logMemory(_ name: String) { lines.append("memory \(name), MB\t\(number(footprint()))\t\(heap())") }
        func pause(_ label: String) {
            guard CommandLine.arguments.contains("--pause") else { return }
            let file = directory.appendingPathComponent("paused")
            try? label.write(to: file, atomically: false, encoding: .utf8)
            while FileManager.default.fileExists(atPath: file.path) { SettingsSnapshotProbe.advance(0.2) }
        }
        let cycles = CommandLine.arguments.firstIndex(of: "--cycles")
            .flatMap { CommandLine.arguments.dropFirst($0 + 1).first }.flatMap(Int.init) ?? 3

        weak var closedWindow: NSWindow?
        weak var closedHost: NSViewController?
        weak var closedModel: SettingsModel?
        func close(_ window: NSWindow) {
            closedWindow = window
            closedHost = window.contentViewController
            closedModel = SettingsModel.current
            window.close()
            SettingsWindowVisibility.shared.set(false)
        }
        func checkClose(_ label: String) {
            for _ in 0..<10 { autoreleasepool { SettingsSnapshotProbe.advance(0.2) } }
            logMemory(label)
            if closedWindow != nil { failures.append(label + ": retained window") }
            if closedHost != nil { failures.append(label + ": retained host") }
            if closedModel != nil { failures.append(label + ": retained model") }
        }
        let frame = NSScreen.screens.first?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        func open() -> NSWindow {
            let window = SettingsSnapshotProbe.makeWindow(size: size)
            window.alphaValue = 0
            window.setFrameOrigin(CGPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
            window.orderFrontRegardless()
            SettingsWindowVisibility.shared.set(true)
            return window
        }

        SettingsSnapshotProbe.prepareApplication(look: look)
        logMemory("before opening")
        var leftOpen: Data?
        autoreleasepool {
            var window: NSWindow!
            log("open, cold", measure(openSeconds) { window = open() })
            logMemory("after opening")

            // Compare hide/show separately from a real close and rebuild.
            window.orderOut(nil)
            SettingsWindowVisibility.shared.set(false)
            SettingsSnapshotProbe.advance(1)
            log("open, warm", measure(openSeconds) {
                window.orderFrontRegardless()
                SettingsWindowVisibility.shared.set(true)
            })

            let pages = CommandLine.arguments.contains("--navigation-only")
                ? destinations().filter { [.switcher, .clipboard, .windowLayout, .mouse, .dock].contains($0.page) }
                : destinations()
            for visit in ["first", "again"] {
                for page in pages {
                    // A link from a page that is not Home opens a tab.
                    SettingsModel.current?.goHome()
                    SettingsSnapshotProbe.advance(restSeconds)
                    log("\(name(of: page)), \(visit)", measure(pageSeconds) {
                        SettingsRouter.shared.request(page)
                    })
                    SettingsSnapshotProbe.advance(restSeconds)
                }
            }
            logMemory("after all pages")

            // General may route to an app detail. Start typing on Home.
            if let model = SettingsModel.current {
                model.goHome()
                SettingsSnapshotProbe.advance(restSeconds)
                if CommandLine.arguments.contains("--navigation-only") {
                    checkNavigation(window, model: model, failures: &failures)
                    model.goHome()
                    SettingsSnapshotProbe.advance(restSeconds)
                }
                for id in ["switcher", "windowLayout", "clipboard", "mouseButtons"] {
                    guard let tool = model.catalog.tool(id), tool.isOffered else { continue }
                    log("open row \(id)", measure(pageSeconds) { model.activate(tool) })
                    if model.place != .page(tool: id, setting: nil) { failures.append("wrong detail for \(id)") }
                    // Measure the invalidation after a control changes without running a service.
                    log("refresh \(id)", measure(keySeconds) { model.touch() })
                    log("back \(id)", measure(pageSeconds) { model.back() })
                    if model.place != .home { failures.append("wrong return from \(id)") }
                }
            }
            if let model = SettingsModel.current {
                timeSidebar(window, model: model, failures: &failures) { name, timing in
                    log(name, timing)
                    guard name.hasPrefix("sidebar hide, ") || name.hasPrefix("sidebar show, ") else { return }
                    lines.append("passes over 8.3 and 16.7 ms, \(name)\t\(timing.over8)\t\(timing.over16)")
                }
            }
            logMemory("before tabs")
            if let model = SettingsModel.current { timeTabs(window, model: model, failures: &failures, log: log) }
            logMemory("with tabs")
            leftOpen = SettingsModel.current?.tabs.saved
            if let model = SettingsModel.current {
                while model.tabs.all.count > 1 { model.closeTab(model.tabs.frontID) }
                model.goHome()
            }
            SettingsSnapshotProbe.advance(1)
            for visit in ["first", "again"] {
                guard let field = searchField(in: window), window.makeFirstResponder(field),
                      let editor = field.currentEditor() as? NSTextView else {
                    failures.append("no search field takes typing")
                    break
                }
                for (index, key) in query.enumerated() {
                    log("search key \(index + 1), \(visit)", measure(keySeconds) {
                        editor.insertText(String(key), replacementRange: NSRange(location: NSNotFound, length: 0))
                    })
                }
                if editor.string != query { failures.append("search field holds \"\(editor.string)\"") }
                editor.insertText("", replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
                SettingsSnapshotProbe.advance(1)
            }

            close(window)
        }
        checkClose("after browsing and closing")
        pause("browsed")
        for cycle in 1...max(1, cycles) {
            autoreleasepool {
                // One of the openings finds tabs left open.
                SettingsSnapshotProbe.override([DefaultsKey.settingsTabs: cycle == 2 ? leftOpen ?? Data() : ""])
                var next: NSWindow!
                log(cycle == 1 ? "open, rebuilt" : "reopen \(cycle)", measure(openSeconds) { next = open() })
                let count = SettingsModel.current?.tabs.all.count ?? 0
                if (count > 1) != (cycle == 2) { failures.append("opening \(cycle) shows \(count) tabs") }
                close(next)
            }
            checkClose("after close \(cycle)")
        }
        pause("cycled")

        let report = lines.joined(separator: "\n") + "\n"
        print(report)
        do {
            try report.write(to: directory.appendingPathComponent("settings-timing.tsv"), atomically: false, encoding: .utf8)
        } catch {
            failures.append("could not write the report: \(error)")
        }
        failures.forEach { print("SETTINGS TIMING FAILED: \($0)") }
        exit(failures.isEmpty ? 0 : 1)
    }

    // MARK: Pages

    /// Every screen the app can ask for by itself: plain pages once, and pages
    /// that show one tool at a time once a tool.
    /// Deliver clicks only to this process's clear probe window.
    private static func checkNavigation(_ window: NSWindow, model: SettingsModel, failures: inout [String]) {
        func click(_ x: CGFloat, expecting place: SettingsModel.Place) {
            let location = NSPoint(x: columnLeft(window, model) + x,
                                   y: window.frame.height - 82)
            // Flush launch and focus events before posting the first click.
            while let event = NSApp.nextEvent(matching: .any, until: .distantPast, inMode: .default, dequeue: true) {
                NSApp.sendEvent(event)
            }
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(with: type, location: location, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { continue }
                NSApp.postEvent(event, atStart: false)
            }
            while let event = NSApp.nextEvent(matching: .any, until: .distantPast, inMode: .default, dequeue: true) {
                NSApp.sendEvent(event)
            }
            SettingsSnapshotProbe.advance(0.35)
            print("title click", x, model.place, "arrival", model.arrival.map { "\($0)" } ?? "none")
            if model.place != place { failures.append("click at \(x) expected \(place), got \(model.place)") }
        }
        model.push(.place(.windows))
        model.showMore()
        SettingsSnapshotProbe.advance(0.35)
        guard let list = SettingsSnapshotProbe.scroller(in: window) else {
            failures.append("missing All tools scroll view")
            return
        }
        // A place that fits its window has nothing to come back to.
        let room = max(0, (list.documentView?.frame.height ?? 0) - list.contentView.bounds.height)
        list.contentView.scroll(to: NSPoint(x: 0, y: min(240, room)))
        list.reflectScrolledClipView(list.contentView)
        SettingsSnapshotProbe.advance(0.25)
        let offset = list.contentView.bounds.minY
        let detail = SettingsModel.Place.page(tool: "windowLayout", setting: nil)
        model.push(detail)
        SettingsSnapshotProbe.advance(0.35)
        model.push(.page(tool: "windowLayout", setting: "windowLayout.layoutShortcuts"))
        SettingsSnapshotProbe.advance(0.35)
        click(20, expecting: detail)
        click(20, expecting: .place(.windows))
        let restored = SettingsSnapshotProbe.scroller(in: window)?.contentView.bounds.minY ?? -1
        print("scroll", offset, restored)
        if abs(restored - offset) > 1 { failures.append("scroll \(offset) restored to \(restored)") }
        click(-3, expecting: .home)
        model.push(.app)
        SettingsSnapshotProbe.advance(0.35)
        click(-22, expecting: .home)
    }

    /// Where the page's column starts, beside the sidebar or without it.
    private static func columnLeft(_ window: NSWindow, _ model: SettingsModel) -> CGFloat {
        model.sidebar.look.columnLeft(model.sidebar.look.isOpen, in: window.frame.width)
    }

    /// Where the strip with the sidebar's button and the tabs starts.
    private static func stripLeft(_ window: NSWindow) -> CGFloat {
        window.titlebarAccessoryViewControllers.first { $0.layoutAttribute == .left }?
            .view.convert(NSPoint.zero, to: nil).x ?? 0
    }

    private static func send(_ event: NSEvent?) {
        guard let event else { return }
        NSApp.postEvent(event, atStart: false)
        while let next = NSApp.nextEvent(matching: .any, until: .distantPast, inMode: .default, dequeue: true) {
            NSApp.sendEvent(next)
        }
    }

    /// `y` counts from the top of the window.
    private static func mouse(_ window: NSWindow, _ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat,
                              _ flags: NSEvent.ModifierFlags = []) {
        send(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: window.frame.height - y), modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1))
    }

    /// Clicks the sidebar's button and lines, with events given only to this
    /// process's clear window.
    private static func timeSidebar(_ window: NSWindow, model: SettingsModel, failures: inout [String],
                                    log: (String, Timing) -> Void) {
        func click(_ x: CGFloat, _ y: CGFloat) {
            mouse(window, .leftMouseDown, x, y)
            mouse(window, .leftMouseUp, x, y)
        }
        func toggle() { click(stripLeft(window) + SettingsTabStrip.toggleWidth / 2, 26) }
        /// The first place under Home.
        func pick() {
            click(100, SettingsSidebarList.middle(1, of: model.sidebarItems.count, in: window.frame.height))
        }
        func openFirst() {
            if !model.sidebar.look.isOpen { model.sidebar.toggle() }
            SettingsSnapshotProbe.advance(0.5)
        }
        model.goHome()
        openFirst()
        for visit in ["", ", again"] {
            log("sidebar hide" + visit, measure(pageSeconds, toggle))
            if model.sidebar.look.isOpen { failures.append("a click does not hide the sidebar") }
            SettingsSnapshotProbe.advance(restSeconds)
            log("sidebar show" + visit, measure(pageSeconds, toggle))
            if !model.sidebar.look.isOpen { failures.append("a click does not show the sidebar") }
            SettingsSnapshotProbe.advance(restSeconds)
        }
        let items = model.sidebarItems
        for visit in ["", ", again"] where items.count > 2 {
            model.goHome()
            openFirst()
            log("sidebar pick" + visit, measure(pageSeconds, pick))
            if model.place != items[1].page || model.sidebarPlace != items[1].place {
                failures.append("a click in the sidebar opens \(model.place), not \(items[1].page)")
            }
        }
        model.goHome()
        SettingsSnapshotProbe.advance(restSeconds)
    }

    /// Opens tabs by key and by click and goes round them, with events given
    /// only to this process's clear window.
    private static func timeTabs(_ window: NSWindow, model: SettingsModel, failures: inout [String],
                                 log: (String, Timing) -> Void) {
        func check(_ isRight: Bool, _ what: String) {
            if !isRight { failures.append("tabs: \(what); \(model.tabs.all.map(\.place)), front \(model.tabs.frontID)") }
        }
        func press(_ character: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = .command) {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: character,
                charactersIgnoringModifiers: character, isARepeat: false, keyCode: code) else { return }
            // As NSApplication does for the key window, which this one is not.
            if !window.performKeyEquivalent(with: event) { window.sendEvent(event) }
        }
        func click(_ x: CGFloat, _ y: CGFloat = 26, _ flags: NSEvent.ModifierFlags = []) {
            mouse(window, .leftMouseDown, x, y, flags)
            mouse(window, .leftMouseUp, x, y, flags)
        }
        model.goHome()
        SettingsSnapshotProbe.advance(0.5)
        click(window.frame.width - 24)
        SettingsSnapshotProbe.advance(0.3)
        check(model.tabs.all.count == 2, "plus opens a tab")
        press("w", 13)
        check(model.tabs.all.count == 1, "Command-W closes one")
        SettingsSnapshotProbe.advance(0.3)
        // The first tile of Home, with or without a permission line above it.
        let row = columnLeft(window, model) + 100
        click(row, 220, .command)
        SettingsSnapshotProbe.advance(0.3)
        check(model.tabs.all.count == 2 && model.place == .home, "Command-click opens behind")
        press("", 125, [])
        press("\r", 36)
        SettingsSnapshotProbe.advance(0.3)
        check(model.tabs.all.count == 3 && model.place == .home, "Command-Return opens behind")
        for (name, key) in [("2", UInt16(19)), ("3", 20), ("1", 18)] {
            log("tab \(name)", measure(pageSeconds) { press(name, key) })
        }
        for (name, key) in [("2", UInt16(19)), ("3", 20), ("1", 18)] {
            log("tab \(name), again", measure(pageSeconds) { press(name, key) })
        }
        check(model.tabs.frontID == model.tabs.all[0].id, "Command-1 goes to the first")
        log("tab next", measure(pageSeconds) { press("\t", 48, .control) })
        check(model.tabs.frontID == model.tabs.all[1].id, "Control-Tab goes to the next")
        let left = stripLeft(window)
        let first = left + SettingsTabStrip.lead(model.sidebar.look.isOpen, left) + 36
        log("tab 1 by click", measure(pageSeconds) { click(first) })
        check(model.tabs.frontID == model.tabs.all[0].id, "a click goes to a tab")
        let ids = model.tabs.all.map(\.id)
        guard ids.count == 3 else { return }
        mouse(window, .leftMouseDown, first, 26)
        for x in stride(from: first + 10, through: first + 210, by: 20) {
            mouse(window, .leftMouseDragged, x, 26)
            SettingsSnapshotProbe.advance(0.02)
        }
        mouse(window, .leftMouseUp, first + 210, 26)
        SettingsSnapshotProbe.advance(0.3)
        check(model.tabs.all.map(\.id) == [ids[1], ids[0], ids[2]], "a drag moves a tab")
        press("w", 13)
        press("t", 17, [.command, .shift])
        SettingsSnapshotProbe.advance(0.3)
        check(model.tabs.all.map(\.id) == [ids[1], ids[0], ids[2]], "Shift-Command-T brings it back")
        // One list keeps its own scroll position.
        press("t", 17)
        model.push(.app)
        SettingsSnapshotProbe.advance(0.4)
        if let list = SettingsSnapshotProbe.scroller(in: window) {
            list.contentView.scroll(to: NSPoint(x: 0, y: 60))
            list.reflectScrolledClipView(list.contentView)
        }
        SettingsSnapshotProbe.advance(0.2)
        press("1", 18)
        SettingsSnapshotProbe.advance(0.3)
        log("tab at a scrolled list", measure(pageSeconds) { press("9", 25) })
        let offset = SettingsSnapshotProbe.scroller(in: window)?.contentView.bounds.minY ?? -1
        check(abs(offset - 60) < 1, "scrolled to \(offset) instead of 60")
    }

    private static func destinations() -> [FeatureSettingsDestination] {
        let perTool: Set<SettingsPage> = [.general, .energy, .screenshot]
        let plain: [SettingsPage] = [.general, .features, .shortcuts, .advanced, .about, .releaseNotes, .support]
        let tools = AppFeature.allCases.filter(\.isAvailable).map(\.settingsDestination)
            .map { perTool.contains($0.page) ? $0 : FeatureSettingsDestination($0.page) }
        var seen = Set<FeatureSettingsDestination>()
        let pages = (plain.map { FeatureSettingsDestination($0) } + tools).filter { seen.insert($0).inserted }
        // Going to the page already shown costs nothing; end where search starts.
        return Array(pages.dropFirst()) + pages.prefix(1)
    }

    private static func name(of destination: FeatureSettingsDestination) -> String {
        "page \(destination.page)" + (destination.sectionAnchor.map { " \($0.rawValue)" } ?? "")
    }

    private static func searchField(in window: NSWindow) -> NSTextField? {
        var queue = [window.contentView?.superview ?? window.contentView].compactMap { $0 }
        var plain: NSTextField?
        while !queue.isEmpty {
            let view = queue.removeFirst()
            if view.isHidden { continue }
            if let field = view as? NSSearchField { return field }
            if plain == nil, let field = view as? NSTextField, field.isEditable { plain = field }
            queue += view.subviews
        }
        return plain
    }

    // MARK: Measuring

    private static func number(_ value: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    /// What Activity Monitor calls Memory.
    private static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    private static func heap() -> String {
        var total = malloc_statistics_t()
        malloc_zone_statistics(nil, &total)
        return [total.size_in_use, total.size_allocated].map { number(Double($0) / 1_048_576) }.joined(separator: "\t")
    }

    /// Runs `action`, then the main run loop for `seconds`, and notes every
    /// pass from waking to going back to sleep. The action counts toward the
    /// first pass, as an event handler would. The observers bracket everything
    /// else in a pass, Core Animation's commit included.
    private static func measure(_ seconds: TimeInterval, _ action: () -> Void) -> Timing {
        func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e6 }
        let start = now()
        var began: Double? = start
        var passes: [(began: Double, ended: Double)] = []
        func slept() {
            guard let from = began else { return }
            passes.append((from, now()))
            began = nil
        }
        let wake: CFRunLoopActivity = [.entry, .afterWaiting]
        let sleep: CFRunLoopActivity = [.beforeWaiting, .exit]
        let observers = [(wake, CFIndex.min), (sleep, CFIndex.max)].compactMap { activity, order in
            CFRunLoopObserverCreateWithHandler(nil, activity.rawValue, true, order) { _, activity in
                if !wake.contains(activity) { slept() } else if began == nil { began = now() }
            }
        }
        observers.forEach { CFRunLoopAddObserver(CFRunLoopGetMain(), $0, .commonModes) }
        action()
        SettingsSnapshotProbe.advance(seconds)
        slept()
        observers.forEach { CFRunLoopRemoveObserver(CFRunLoopGetMain(), $0, .commonModes) }

        var timing = Timing()
        timing.longest = passes.map { $0.ended - $0.began }.max() ?? 0
        timing.over8 = passes.filter { $0.ended - $0.began > 8.3 }.count
        timing.over16 = passes.filter { $0.ended - $0.began > 16.7 }.count
        timing.frame = passes.first { $0.ended - $0.began >= 1 }.map { $0.ended - start } ?? 0
        timing.settled = passes.last { $0.ended - $0.began >= 4 }.map { $0.ended - start } ?? timing.frame
        return timing
    }
}
#endif
