# DS — Central Design System Migration Log

Tokens live in `Sources/Vorssaint/UI/Theme.swift` (`DS.Font`, `DS.Space`,
`DS.Radius`). Rule: new and touched views use `DS`; untouched views keep
their literals until their panel is adopted. Smallest body text allowed is
11pt (`DS.Font.panelFloor`).

Token defaults (2026-10-14): cardTitle 15 semibold, rowTitle 14, body 13.5,
caption 12.5, footnote 11.5, badge 10 bold, section 11 semibold,
panelTitle 12.5 semibold, panelBody 12, panelFloor 11 / 11 semibold,
rowIcon 13 semibold. Spaces: card 18, cardStack 16, rowGap 14,
rowTextStack 4, rowTitleGap 8. Radius card 14.

Append one timestamped entry per migration slice below.

## Log

### 2026-12-24 — Settings sidebar and one column

- Home shows the six tools used most (`SettingsModel.homeTools`), no longer the places: those are in the sidebar only. More under Home opens the sidebar.
- `HomeTiles.swift`: white tiles, 88 high, raised by two lines, even on all sides: white outside dark on light, the other way round and faint on dark (`tile`, `tileOuter`, `tileInner`). No gradient and no colored fill; the color is in the picture. Titles use `bigRow`, as on tool pages.
- A page view that holds a `ScrollViewReader` must not be `Equatable` by its model: SwiftUI compares what the closure holds and keeps the old list. `StillPage` around it is.
- `SettingsSidebar.swift`: Home, the places in a fixed order, App settings at the bottom. Solid `DS.Settings.sidebar`, one pill in the place's own color. No edge, shadow or material.
- `slides(with:)` moves whatever goes with the sidebar: layout happens once, then only an offset runs. `SettingsSidebar` holds the open state apart from `SettingsModel`, so the page is not drawn again. Closed, the list leaves the window.
- `column` is 640 on every page and `margin` 40; `wideColumn` is gone. Title and question start at the column's edge, the back arrow hangs in the margin, and only the words fade.

### 2026-12-24 — Settings rows are their switch

- A click anywhere on a row with a switch flips it, edge to edge; the knob stretches and the row lights up while held. Rows with an arrow still open their page.
- `SettingsControls.swift`: `SettingsToggleStyle` takes `insets` and `minHeight`. `RowSwitch` lies behind a row that also holds a button, menu or recorder; `SwitchLine` is a row with only a label and its switch. Use these instead of a bare switch beside a label.
- Still only the switch: rows that drag as a whole (`IslandOrderRows`) and snippets, whose name opens the editor.

### 2026-12-24 01:09 — Settings motion

- New `DS.Motion` in `Theme.swift`: `press`, `hover`, `change`, `enter`, `travel`, `rise`, `stagger`. No other curve or duration in `UI/Settings/Window/`. Calm springs without a bounce; a click moves things, a key acts at once.
- `SettingsEntrance.swift`: a page slides in from the side it lies on; tiles and cards behind More or Add, and Home of a window opened by a click, rise one after the other. The page before it is gone at once, so only one is ever laid out.
- `SettingsModel.touch(moves:)` draws what a click changed in one animated pass: switch, chosen option, and the rows that come or go with them. Ask `DS.Motion.isClick` in the action, never while drawing.
- `SettingsControls.swift`: one `PressMotion` for every button; the switch knob stretches while held; `ClickMotion` for controls whose value comes back later. Reduce Motion keeps fades and drops movement.
- Cards on a place page watch the model. They only held it, so a switch flipped there kept its old look.

### 2026-12-23 23:27 — Option pages of the most used tools

- Command Bar, Monitor, Clipboard, Text snippets, Volume mixer, Keep awake, Dynamic Island and Color picker: the few settings people come for first, the rest in named groups or one page deeper. Every row is `SettingRow` or `SettingLine`, 40 high.
- New shared controls: `Setting(beside:)` puts a shortcut or a choice left of its switch; `SettingsChecks` is a menu of several checks; `SettingsSwatches` holds small pictures or colors; `IslandOrderRows` drags rows into order.
- Island, Companion, AI agents, snippet library, app shortcuts and transition editors use `DS.Settings` rows. Gone: `NotchSettings`, `NotchMascotSettings`, `NotchContentEditor`, `NotchEditorItem`, `NotchSpringTuner`, the feature, choice and menu rows of `SettingsCard.swift`, their live previews and tinted grids.
- `CatalogIcons.swift`: Kill Process is an octagon with a cross. A page with nothing to switch or fix has no header card.
- `Permissions.swift` asks for Accessibility and Screen Recording off the main thread: opening Clipboard waited about 20 ms for that answer.

### 2026-12-23 22:57 — Settings places and big Home tiles

- `ToolPlace.swift` groups the tools into ten places; `PlaceGlyph.swift` draws their pictures as uncached vectors. `SettingsPlaceStrings.swift` names them in 18 languages. The All tools page is gone.
- `HomeTiles.swift`: six tiles in two columns, the rest behind More. New tokens: `wideColumn`, `tile`, `tileRadius`, `tileTop`, `tileEdge`, `placeTint`. Tiles use plain gradients: no blur or shadow filter.
- `PlacePage.swift`: one card per tool. A tool with three settings or fewer shows them under its row (`SettingsModel.isInline`); the others have an arrow after the name. New tokens: `bigRow`, `bigRowHeight`, `bigInset`, `bigIcon`, `bigGap`.
- `CleanerView.swift` draws its schedule in Settings with `DS.Settings` controls. Titles stand 20 points lower, clear of the tabs.

### 2026-12-23 22:43 — Settings tabs

- New SettingsTabStrip.swift, in the title bar row: tabs 30 high, `rowRadius`, `cap` text, 16 pt SettingsGlyph (18 pt PlaceGlyph). Front tab `group` fill, hover `hover` fill, no outline or shadow. Tabs slide 0.16 s for the pointer only.
- HomeTiles, ToolRow and SettingRow take `.opensInTab`: middle click and right-click menu. SettingsRoot page title comes from `SettingsModel.label(of:)`.

### 2026-12-23 22:12 — Settings help and spacing

- Catalog and SettingRow move routine explanations to hover and accessibility help. Live notes, safety information and warnings stay visible.
- Keep Awake editors, MonitorAlertsControls and MonitorSettings use inset grids without nested surfaces. Settings groups, buttons, keycaps and menus use fills. Switches retain 38 × 24 hit areas. Focus rings and row separators remain.

### 2026-12-23 21:45 — Settings title and motion

- SettingsRoot.swift joins title and chevron in one Back button. Pointer navigation moves only the heading. SettingsControls.swift keeps keyboard switching instant. ToolRow.swift reuses active state.

### 2026-12-23 21:36 — Settings navigation

- SettingsRoot.swift and ToolRow.swift use grouped detail pages for tool settings. Removed folding layout and list dimming. Kept DS icons and switches.

### 2026-12-23 21:35 — Settings switches and borders

- SettingsControls.swift uses one button per toggle with a rectangular hit area and a 120 ms transition.
- ToolRow.swift keeps rounded borders and inset separators. Removed straight highlights and unused Theme.swift token.

### 2026-12-23 20:59 — Retired Settings pages

- Removed the sidebar window, directory, standalone tool pages and Island tabs. Catalog hosts the shared editors. Updates and permissions now live in `UpdatesView.swift` and `PermissionRows.swift`.
- Kept release navigation IDs and search normalization. URL Cleaner’s rules editor includes manual paste and copy.

### 2026-12-23 20:55 — New Settings build, FIXLIST 1–15, and visual polish

Done (`S/cool S/compile.sh`, `S/cool ./build.sh --dev` OK; verified with `--settings-snapshot` in dark, light, and German):

- **Window & controls (`UI/Settings/Window/`, `Catalog/`):** native AppKit titlebar gear button; crisp `DS.Settings.ghost` placeholder contrast; tightened header rhythm and removed unused leading gutter on App settings; menu choices stay trailing beside multi-line notes; uniform disabled-row contrast; `Cmd-F` returns to search from All tools and App settings; `Cmd-,` always opens Home without reopening work tools; live search pruning, ancestor page gating, multi-feature Home/permission membership, unsupported Bluetooth on sleep handling, and viewport-scoped permission polling.
- **Restyled hosted views (`GeneralSettings`, `GeneralToolSettings`, `FeatureHubSettings`, `SettingsView`, `AdvancedSettings`, `CatalogWindows+Layout`, `CatalogCaptureSoundDisplay+Display`):** Launch at login, Keep awake session row, Permissions page, Menu bar icon picker page, Updates/Backup actions, and Layout shortcuts now match `DS.Settings` monochrome styling with key caps, leading switches, and no cards in cards.
- **Work tools & services (`UninstallerView`, `KillProcessView`, `CleanerView`, `AppUpdatesSettings`, `AppUpdatesListView`, `PointerDisplayService`, `CatalogSystem`, `CatalogCaptureSoundDisplay+Capture`, `CatalogLaunchFiles+ClipboardFinder`):** removed duplicated settings from work tool windows (keeping live process/Homebrew grouping filters), stopped Kill Process timer on window close/deinit, remembered Monitor alert selection across master toggle, moved QR settings under Copy text keeping `.screenQR` links, decoupled Jump to next display from Window layout, hid empty `.custom` notices cleanly, and dimmed Clipboard auto-clear rows while Clipboard is off.

### 2026-12-23 20:18 — New Settings window: one list, tools open in place

- **`DS.Settings` (`UI/Theme.swift`):** black and white, orange only for "needs you"; type, row heights and radii of the window.
- **`UI/Settings/Catalog/`:** every tool and setting once, with its service call; Home, All tools, sheets, search and links read it.
- **`UI/Settings/Window/`:** the window. `FoldLayout` gives the list its final height at once and only moves the rows under an opening sheet; a row is drawn again only when its own state changes.
- **`ShortcutPreferenceRow(drawsKeyCaps:)`:** the same recorder as key caps.
- Not built or looked at yet; the shared build after the merge does both.

### 2026-12-23 20:30 — Work tools open in their own windows

`ToolWindows.swift` hosts Uninstaller, Kill Process, Port Manager, Cleaner,
Homebrew, App updates and Media. Homebrew and Port Manager drop the header
that repeated the window title; Port Manager's filter row uses `DS.Space`.
Written without a build, checked in the shared build round.

### 2026-12-22 15:00 — Every popover reading explains itself

- **`Core/PanelHelpStrings.swift` (new, 18 languages):** one plain sentence per reading. System columns and cells, Power cells, Fan cells, buds charges and noise modes all use `.panelTooltip`; the title carries the full name or exact value.

### 2026-12-22 14:51 — Island buds card waits for the charge

- **`NotchAccessoryService`, `OnePlusBudsService.readOnConnection`:** the buds are read as they connect and the card opens once their charge is in, so the ring is there from the start and sweeps up. After 5 s without an answer it opens without the charge.

### 2026-12-22 14:49 — Island buds card shows without the accessory extension

- **`NotchAccessorySupport.announcesBuds`:** the card follows the OnePlus Buds tab, not the "accessories" island extension, which can be off. A new output's own level no longer raises the volume notice for its first 4 s, so it cannot cover the card.

### 2026-12-22 14:25 — Merged gauge and inline detail; inks and dock bounce off RenderBox

- **`InstrumentInk.swift`:** same look, but layer shadows (`.shadow`) instead of `ShapeStyle` shadows. Those made every redraw of a number wait for the GPU on the main thread: about 80 ms per tab switch, now 12 to 26 on repeat visits. Do not use `ShapeStyle.shadow` in the panel.
- **`PanelDock.swift`:** the chosen glyph bounces on a scale spring; `symbolEffect` had the same cost for glyphs of several parts (moon, earbuds).
- **`MenuPanelView.swift`:** a page that gets shorter keeps its room until the popover's edge has passed, so closing detail is not cut off.
- **`PowerSection.swift`:** the energy app list holds four rows; process rows are 23 pt, the height their lists reserve. System columns answer VoiceOver's press.

### 2026-12-22 13:46 — Popover tab switches without the stall, 198 pt instrument gauge with segmented digits

Done (`./build.sh --dev --optimized` OK; checked with `--panel-snapshot-active`, `--panel-switch-frames` and `--panel-switch-stalls`; tests not run):

- **`HeroGauge.swift` (new, moved out of `HUDComponents.swift`):** 198 pt (was 232), knurled bezel and glass, dark or porcelain face. Seven-segment digits and fourteen-segment Latin letters over a visible unlit skeleton, one width per digit; other scripts fall back to condensed type. Unit is 11 pt. Static art is cached bitmaps; arc, needle and readout are layers, so an idle or sliding dial draws nothing. Public surface unchanged.
- **`MenuPanelView.swift`:** each tab keeps its own hosting view; a switch attaches it, slides pages as layers and detaches the old one. The popover height runs on a 60 Hz display link instead of a SwiftUI animation, which held the main thread for the rest of the spring. Unvisited tabs are built while the popover is idle. Keyboard focus follows the tab after the move.
- **`PanelLayout.swift`:** `PanelSection` follows only the edit mode of `PanelToolbarBridge`; `stopEditing()` publishes nothing when nothing is edited.
- **Dev only:** `--panel-switch-stalls <dir>` logs the longest main run loop pass per tab switch.

### 2026-12-22 13:00 — Popover: inline detail, swelling dock, explained cells, 3D buds, island buds card

- **`PanelDisclosure.swift` (new):** `PanelDisclosure` is the one row that opens detail in place; `PanelReveal` and `AnyTransition.panelReveal` uncover it from the top edge on `Animation.panelReveal`, the same spring the popover's height uses, so rows above never move and nothing is squashed. A page taller than the screen scrolls the detail into view. `PanelDetailCover` is gone.
- **`SystemSection`, `PowerSection`, `FanControlSection`, `KeepAwakeCard`, `OnePlusBudsSection`:** every former cover is inline. A System column's detail takes the meta grid's place under the big numbers and the other two columns dim. Process lists hold a fixed row count (`ProcessUsageSlots`), so a refresh never resizes the popover. The fan grid lost its max RPM cell (`hudMax` string removed); the target gained an icon.
- **`PanelDock.swift` (new):** tab bar with no fill and no stroke. Glyphs swell toward the pointer, the hovered tab says its name, the chosen glyph glows and bounces once, press and slide runs through tabs. Cells touch, so there is no dead space. Shared by the popover and the island's panel. `DS.Font.dockIcon` is 22 pt, drawn at 78 percent at rest.
- **`PanelTooltip.swift` (new):** `.panelTooltip(title, text)` opens after 350 ms in its own child window, at once when moving on to a neighbour, and leaves on any click, key or scroll.
- **`HUDComponents.swift`:** `PanelMetaItem` ids are its label, `icon` is a `PanelIcon` (SF Symbol or the drawn `closingLid`), and `helpTitle` spells out a short label. `PanelMetaGrid` takes a column count and is plain stacks instead of a lazy grid. New `DS.Font.hudGlyph` (12 pt). Every Keep Awake cell has an icon and an explanation; DISPLAY now reads ON while the display is kept on (it showed the opposite setting before).
- **`PowerFlowArt.swift`:** art, tubes and values about 20 percent smaller (`PowerFlowMetrics.artScale`, new `DS.Font.hudFlowValue`).
- **`UI/Theme.swift`, `Resources/Fonts/Oxanium.ttf` (OFL):** every instrument number in the popover (`hudHero`, `hudMetaValue`, `hudValue`, `hudFlowValue`, `hudSecondary`) is Oxanium, squared and tabular, instead of SF Condensed. Labels stay SF. Scripts Oxanium lacks fall back to SF Condensed.
- **`InstrumentInk.swift` (new):** numbers and glyphs share the gauge's light from above: readings are raised, on is a lamp, off is cut into the panel. Used by meta cells, System heroes, watts, buds charges, disclosure glyphs and the dock. Fixed fills and shadows only, drawn when a value changes. The pale panel gets no blur or glow, just a fine sheen and a hard white lower edge; labels and info glyphs there are neutral grey (`HUDInk.label`), so green (now 0x237A12) marks only what is on or open.
- **`BudsModelView.swift` (new), `Resources/Models/buds.usdc`, `Tools/make-buds-model.py`:** the OnePlus Buds 3 and their case as a real 3D model, black, made by the script; no pictures. SceneKit, loaded off the main thread, no frames while nothing moves. Drag any piece to spin it. Buds tab has no gauge: each piece stands over its own charge, strength keeps its row in every noise mode, DUAL and GAME are toggles, equalizer and output open inline.
- **`UI/Notch/NotchBudsCard.swift` (new):** the island shows a card as OnePlus buds connect (3D buds turning, name, charge ring) and folds it into the strip before leaving; disconnecting shows the same card dimmed. New `disconnected` string in all 18 languages.

### 2026-12-21 01:09 — Popover feedback pass: single gauge hot spot, stable covers, live RPM, tinted flow

Done (`./build.sh --dev --optimized --install` OK; checked with `--panel-snapshot-active`; tests not run):

- **`UI/Theme.swift`:** new `DS.Font.hudMetaLabel` (10 pt medium) and `hudMetaValue` (23 pt semibold condensed tabular) so grid labels shrink and readings carry the grid. New `PanelGaugeRamp.color(for:)` shared green-to-amber-to-red ramp.
- **`HUDComponents.swift`:** `HeroGauge.pointerOuter` matches `arcRadius` (70) and the arc's separate end dot is gone, so needle and arc meet at one hot spot. Optional `readoutTint`. `PanelMetaGrid` rows use `DS.Space.large` and split rows `DS.Space.xLarge`. New `PanelDetailCover` draws detail pages over a card at its current height, so opening a detail never grows the popover.
- **`SystemSection.swift` / `PowerSection.swift` / `MenuPanelView.swift` (OPTIONS):** CPU/GPU/memory breakdowns, energy-apps list, and Keep Awake options open as `PanelDetailCover` overlays instead of inline rows. Energy-apps list loads in the cover.
- **`PowerSection.swift` / `PanelGraphics.swift`:** power dial, flow nodes, conduits and graph share one tint: amber in Low Power Mode, blue otherwise. Conduit pulses run slower (`flowSpeed`) in Low Power Mode.
- **`FanControlSection.swift` / `Core/FanControlStrings.swift`:** popover mode picker removed. Tap gauge hands control to the system; drag sets manual speed and shows target RPM (never percent) on the gauge. Gauge is blue when system managed and uses `PanelGaugeRamp` for custom speed; live RPM shows in system mode too. One `Custom fan curve…` button opens the curve editor as a `PanelDetailCover` and applies the curve. New `customCurveButton` string in all 18 languages.
- **`MenuPanelView.swift` (Keep Awake):** dragging the gauge ramps the dial and timer readout green to amber to red.
- **Dev only:** snapshots checked in `panel-v4` and `panel-v5` scratch dirs.

### 2026-12-21 00:11 — Popover HUD pass: progressive gauge light, draggable dials, condensed numerals, no card plates

Done (`./build.sh --dev --optimized --install` OK; checked with `--panel-snapshot` and `--panel-snapshot-active`; tests not run). Dock status dots ride the glyph corner; a drag past either end of the sweep holds that end:

- **Research applied:** brightness is information (light ramps toward the reading, hottest at the needle), slim additive glow over thick halos, condensed tabular numerals so readings never jitter, a small tracked unit on the numeral's baseline, label above value, one hero reading per instrument with the secondary grouped under it, color only for state.
- **`UI/Theme.swift`:** `DS.Font.hudHero` 38 pt medium and `hudValue` 20 pt semibold are SF Pro condensed with tabular digits (were rounded 34/16); new `hudSecondary` (15 pt condensed) and `dockIcon` (17 pt). Popover cards (`panelCard`) have no fill in dark; spacing groups sections. Light scheme and the island unchanged.
- **`HUDComponents.swift`:** `HeroGauge` is 232 pt (type sizes unchanged, so the face is roomier) with a 4.5 pt arc. The lit arc, its halo, bloom and white core, the bezel spill and the lit ticks ramp from dim at the start to brightest at the value through an angular gradient (`Light`, animatable, so the ramp follows the spring); glow layers are slim and `.plusLighter`, with a hot spot under the needle. New `unit` (small tracked caption on the baseline), `tint`, `glows` (neutral white with no bloom), `majorTicks`, `accessibilityValue` and `drag` (pointer follows the cursor around the sweep; a release is not also a tap). Readout digits carry a faint glow when lit. `PanelMetaGrid` values use the bigger `hudValue`.
- **`MenuPanelView.swift`:** popover tab dock icons are 17 pt; `PanelBetaBadge` is accent with no outline in the dark popover (orange stays in the island). `KeepAwakeCard`: chip grid and +15M/+30M/+1H gone in the popover; dragging the gauge picks off, 15M, 30M, 1H, 2H, 4H, 8H or ∞ (seven majors, `PanelHaptics.detent()` per detent) and starts or restarts the session on release (off stops it); tap still toggles; the needle sits between detents by time left. One gauge view in every state (paused `TimelineView(.animation)`), so a drag survives the readout change. Grid: STARTED, AUTO, ENDS, then LID, DISPLAY, JIGGLE; icons only on LID and DISPLAY. "Until…" moved into OPTIONS.
- **`PowerSection.swift`:** no LOW POWER caption; the dial is amber (#FBBF24) with Low Power Mode on, accent while charging, neutral white with no glow otherwise; "64" with a "%" unit. Icons kept on SOURCE, TEMP, HEALTH only.
- **`FanControlSection.swift` / `FanControlCurveEditor.swift`:** speed slider, presets, Apply Manual and the "MANUAL · 60%" line removed (`FanManualRail` deleted). Dragging the gauge sets manual speed in 10 percent detents (needle lands on the target RPM), switches to Manual and applies on release through `applyConfiguration`. Tapping MANUAL applies it, SYSTEM hands back to the system; CURVE keeps its editor and Apply. With the system in charge in Manual mode the gauge is the Apply Manual control (same accessibility label; disabled while unconfirmed or working), and the status text stays in the accessibility tree (`fanControl.status`), so the pinned tests keep their symbols. TARGET and MAX RPM lose their icons.
- **`SystemSection.swift` / `Core/SystemHUDStrings.swift`:** each column has its name above the number; CPU and GPU lead with temperature ("36 °C"), usage under it over the trace; MEM leads with used GB and its share under it. Grid: COMPRESSED, CACHED, SWAP, APPS (or USED), FREE, UPTIME, no icons; a temperature whose column is hidden keeps a thermometer cell. New `free`/`apps` labels in 18 languages.
- **Dev only (`PanelSnapshotProbe.swift`):** active mode renders Power twice (`power-charging` accent, `power-low-power` amber); Keep Awake shows a 2 h dial session.

### 2026-12-20 18:20 — Popover instrument pass: backlit gauge, HUD traces, lit power flow, localized grid labels

Done (`./build.sh --dev --optimized --install` OK; checked with `--panel-snapshot` and the new `--panel-snapshot-active` renders; tests not run):

- **`UI/Theme.swift`:** `DS.Font.hudLabel` is 11 pt medium (was semibold) with 0.5 tracking everywhere; new `DS.Font.hudIcon` (10 pt medium) for the glyph beside a label.
- **`HUDComponents.swift`:** `HeroGauge` splits into static `GaugeBezel` (knurled edge, top specular, inner bevel dark at top and lit at bottom), `GaugeFace` (radial vignette, static 2 pt scanlines, rim shadow) and `GaugeGlass` (one cover reflection), none of which redraw on value changes. When on: face backlight, faint light on the bezel's inner ring, lit ticks with a Canvas shadow, a soft bloom and tight halo on the arc, a hot filament, a tapered gradient needle with a glowing tip, all scaling with the value. Optional `scale` numerals under the arc ends (0/100, 0/2H, 0/6K). `PanelMetaGrid` columns use `DS.Space.small` spacing to line up with the big-number row; `PanelMetaItem.dimmed` dims info cells with nothing to report; `PanelTag(fits:)` lets long translations shrink to 85 percent rather than truncate.
- **`Sparkline.swift`:** new `HUDSparkline` (Catmull-Rom curve, fill fading to the floor, dotted floor, glowing head, left fade, fitted scale with a minimum span). Draws nothing under 3 samples.
- **`SystemSection.swift`:** columns use `HUDSparkline` in a fixed-height number box so traces align; memory reads "10.5 GB" (one decimal from 10 GB); grid figures "0 KB", not "Zero KB"; COMPRESSED/CACHED/SWAP come from the new `Core/SystemHUDStrings.swift` (18 languages).
- **`FanControlSection.swift` / `Core/FanControlStrings.swift`:** grid is TARGET, CPU, GPU, FAN 1, FAN 2, MAX RPM (thermometer cells like System; new `hudTarget/hudCPU/hudGPU/hudMax` in all 18 languages). MODE cell and status-row BETA tag dropped (status line and header already say them). Resume toggle label is a HUD label.
- **`PanelGraphics.swift` / `PowerSection.swift`:** popover flow nodes are monochrome (lit = accent); battery is lit while charging or discharging (also from `isCharging` / on-battery when the flow reading is missing), dim only when idle. Battery node shows flow watts, not the percent the gauge already shows. Laptop chevron and popover tap removed (the energy-apps row is the toggle; the notch keeps both). Conduit glow scales with watts. Power gauge gets 0/100 numerals; TIME and ADAPTER dim when empty; adapter reads "70 W".
- **`MenuPanelView.swift` (`KeepAwakeCard`):** ENDS/STARTED have icons and dim while off; no hero caption for manual sessions (title already says it); the selected chip keeps its label because the gauge counts down; chips are gradient-lit keys with HUD labels; popover drops the divider above Options. Notch paths unchanged.
- **Dev only (`PanelSnapshotProbe.swift`, `main.swift`, `KeepAwakeManager`, `LowPowerModeController`, `SystemMonitor`, `PanelLayout`):** `--panel-snapshot-active <dir>` injects previews (Keep Awake 1h 24m left of 2h, Low Power Mode on while charging, Fan Control manual with fake RPM) with no assertions, `pmset`, helper calls or saved state. Both modes render Fan Control even when the feature is unavailable, and System settles 9 s so traces have samples. `Tests/generate_sources.py` extracts the new gauge parts.

### 2026-12-20 — Popover feedback pass: 3D hero gauge, uniform labels, icon-only power flow

Done (read-reviewed only; build deliberately not run):

- **`HUDComponents.swift`:** `HeroGauge` is 180 pt with a metallic angular-gradient bezel, specular top edge, recessed radial face with inner shadow, drop shadow (the one allowed shadow), finer 50-step tick ring lit in accent up to the value, core-plus-blurred-glow arc (glow scales with value, none when off) and a short pointer (72-96 percent of its radius) with a glowing tip; no hub, readout pinned to an 84 pt width with `minimumScaleFactor(0.5)`. `PanelTag` no longer auto-shrinks. `PanelMetaGrid` gains `breakAfterRow` (extra row gap, no lines). `GaugeNeedle` became `GaugePointer` (`Tests/generate_sources.py` updated).
- **`SystemSection.swift`:** big-number columns show an accent SF Symbol (cpu, rectangle.connected.to.line.below, memorychip) instead of text; full names stay in help and accessibility. Grid labels COMPR, CACHED, SWAP (full names in help).
- **`MenuPanelView.swift` (KeepAwakeCard):** MODE cell removed; ENDS, STARTED, AUTO toggle, then a larger gap before LID, DISPLAY, JIGGLE. The Options black-hole glyph renders as a template in the panel accent.
- **`PanelGraphics.swift` / `PowerSection.swift`:** popover power flow nodes are icon (22 pt hierarchical) plus value only (adapter plug, laptop, level-matched battery glyph; names, ratings and charge watts in help and accessibility). Popover conduits are a recessed track, bright core, soft glow and three light pulses, animated only while the popover is visible and flow is active (static glow under Reduce Motion). Energy-apps row label is a `PanelTag`. Notch variants unchanged.
- **`PanelSnapshotProbe.swift` / `PanelLayout.swift`:** dev-only `snapshotForcedSection` lets the probe render hidden tabs (Fan Control); the bitmap is filled with the popover background first.

### 2026-12-20 — Wave 5: Fan Control hero RPM gauge and meta grid

Done (read-reviewed only; build and tests deliberately not run, one final build after all waves):

- **`UI/MenuPanel/FanControlSection.swift`:** popover `FanControlCardContent` is one centered `HeroGauge` (average RPM over average max RPM, RPM number plus caption, on while the app controls the fans; tap authorizes, applies the selected mode, or returns to system), the status line (kept, carries `fanControl.status`), a 6-cell `PanelMetaGrid` (MODE, TARGET, CPU TEMP, GPU TEMP, FAN 1, FAN 2 or MAX RPM; temps at 78 C or more in critical), uppercase flat mode segments, flat manual rail with percent presets, the curve editor, flat accent or accent-filled action buttons and the resume toggle. State and error text is critical-colored `hudLabel` text, no banner. Thermal tiles, turbine dial and tachometer tiles are no longer drawn in the popover. Apply stays visible in manual and curve modes (the resume contract tests require it); the notch (`notchPresentation`) keeps the previous card via `notchBody`.
- **`UI/MenuPanel/FanControlCurveEditor.swift`:** popover curve graph uses `\.panelAccent` for line and points, faint white grid, no container fill or stroke, no area fill, no white point rings, plain heat-coded temperature text (critical at 78 C or more), no point-row chrome; new flat `FanManualRail` (draggable, adjustable accessibility action). Notch rendering unchanged.
- **`Tests/generate_sources.py`:** `FanHUD.swift` extracts `PanelAccent`, the accent and notch environment keys, `PanelHaptics`, `TactilePressStyle` and the HUD parts so `FanControlCard.swift` still builds without `Theme.swift`.

### 2026-12-20 — Wave 4: System big numbers and meta grid

Done (read-reviewed only; build and tests deliberately not run, one final build after all waves):

- **`UI/MenuPanel/SystemSection.swift`:** popover System is one row of three whole-column buttons (CPU / GPU / MEM, `PanelTag` label, `hudHero` number with a small unit, thin accent `Sparkline` with no fill, grid, dot or hover) that open the same per-app breakdown the chevrons did (no chevrons). A `PRESSURE HIGH/CRITICAL` critical `PanelTag` appears only when memory pressure is not normal. A 6-cell `PanelMetaGrid` follows (CPU TEMP, GPU TEMP, COMPRESSED, CACHED, SWAP, UPTIME; temps at 78 C or more in critical), honoring the sysTemps/sysMemory/sysUptime toggles. Temperature pills, memory pressure pill, segmented memory bar, memory history graph and uptime footer removed from the popover; connected devices is a plain accent icon and count, Activity Monitor an icon button, both trailing. Edit mode keeps simple rows. The notch (`notchPresentation`) keeps the old cards, bar, pills and footer.
- **`CPUCoreMatrix`, `ProcessUsageRow`, `MetricDetailView`:** popover uses `\.panelAccent` (efficiency cores and secondary graph lines at lower opacity, critical for hot/error), no card, slot or circle strokes (slot stroke stays under Increase Contrast), flat bars, plain-text temperature and pressure readouts, no value capsule; notch rendering unchanged.

### 2026-12-20 — Wave 3: Power hero battery gauge and Low Power Mode

Done (read-reviewed only; build and tests deliberately not run, one final build after all waves):

- **`UI/MenuPanel/PowerSection.swift`:** popover hero is one `HeroGauge` (battery level, accent arc when Low Power Mode is on, tap toggles it, LOW POWER `PanelTag`, critical tag when the toggle fails; desktops show system watts) over a 6-cell `PanelMetaGrid` (SOURCE, TIME, TEMP, HEALTH, CYCLES, ADAPTER; health below 80% in critical). Title, status pill, temperature and health pills removed from the popover. Energy-apps row hit area is the whole row (frame, padding and `contentShape` inside the button label, no border). Peripherals are a `PanelTag` header plus plain rows. Popover uses `\.panelAccent`, white 0.4 and `PanelAccent.critical` only; the notch keeps its old hero, chips and palette.
- **`UI/MenuPanel/PanelGraphics.swift` (`PowerFlowDiagram`):** flat popover variant (no node fills, borders or per-node colors; accent when flowing, white 0.4 idle, critical for a draining battery under 20%); notch variant unchanged.
- **`Services/LowPowerModeController.swift` (new):** reads `ProcessInfo.isLowPowerModeEnabled`, observes `.NSProcessInfoPowerStateDidChange`, toggles through `sudo -n pmset -a lowpowermode 0|1`, installing the new rule behind one admin prompt on first use. **`Services/ShellSupport.swift`, `SudoersSupport.swift`:** separate `/etc/sudoers.d/vorssaint-lowpower` rule (uid spec, 0440, `visudo -c` check that deletes the file on failure); `Sudoers.remove` and `ruleFilesPresent` (so `SelfUninstall`) and `Tools/uninstall.sh` also cover it. Clamshell rule untouched.
- **`Core/LowPowerStrings.swift` (new):** localized labels and admin prompt (18 languages).

### 2026-12-20 — Wave 2: Keep Awake hero gauge and meta grid

Done (read-reviewed only; build and tests deliberately not run, one final build after all waves):

- **`UI/MenuPanel/MenuPanelView.swift` (`KeepAwakeCard`):** popover hero is one `HeroGauge` (timed remaining fraction with 1 Hz countdown only while the popover is visible, indefinite full with infinity, off empty), tap toggles, scroll over it still adds/removes 15 min; `+15M +30M +1H` bare accent text buttons under it while a timed session runs; `PanelMetaGrid` of ENDS / STARTED / MODE plus tappable LID / DISPLAY / JIGGLE toggles replaces the status text, switch and behavior tiles; flat duration chips (white 0.05 tile, solid accent when selected, no border); battery note and Options label are `PanelTag`s; options summary uses bare accent icons. Notch path keeps its old look (`behaviorTiles`, `KeepAwakeBehaviorTileStyle`, hero card, pills stay for it).
- **`UI/MenuPanel/HUDComponents.swift`:** `PanelMetaItem` gains `isOn`, `action`, `valueColor`, `help` (tappable cells, off dims to white 0.35); `PanelTag` gains `lines`.
- **`Core/KeepAwakeHUDStrings.swift` (new):** localized short labels (19 languages). **`Services/KeepAwakeManager.swift`:** `sessionStartDate`.

### 2026-12-20 — Wave 1: dark HUD foundation

Done (read-reviewed only; build and tests deliberately not run, one final build after all waves):

- **`UI/Theme.swift`:** `PanelAccent` presets (lime default, amber, cyan, magenta, ice; `critical` red), `\.panelAccent` environment key, `DS.Font.hudLabel/hudValue/hudHero`; dark popover surface near-black, cards white 0.035 with no stroke and no shadow, tiles 0.05 with no border.
- **`UI/MenuPanel/HUDComponents.swift` (new):** `PanelTag`, `PanelMetaItem`, `PanelMetaGrid`, `HeroGauge` (glow scales with value, glow is its only shadow).
- **`MenuPanelView`, `PowerSection`, `SystemSection`, `MetricDetailView`:** popover always dark with accent injected; corner reticles only in the notch; dock is icon-only with accent icon plus dot, beacons recolored to accent (critical red for critical states); `dockLabel` removed.
- **`AppAppearanceController`:** popover forced to dark Aqua. **`Core/Defaults.swift`, `Core/AppearanceStrings.swift`, `UI/Settings/GeneralSettings.swift`:** `panelAccent` key and swatch picker with localized names (19 languages).

### 2026-12-20 — Shell & Keep Awake tactile pass

Done (`./build.sh` OK; `--test-suite=features` 2,129 checks OK, `--test-suite=metrics` 605 checks OK):

- **`UI/MenuPanel/MenuPanelView.swift`:** popover dock shows one-word labels (top bar keeps full title); active dock pill drifts up to 10 pt toward the swipe target with `sectionSwipeOffset` (none under Reduce Motion); `PanelHaptics.align()` on swipe commit, `.detent()` on duration chips, `.tap()` on the Keep Awake toggle. Keep Awake hero core is a button (toggle, accessibility label), draws a cooldown arc ticking 1 Hz only while the popover is visible, and scrolling over the countdown adds/removes 15 min (min 1 min left) with a detent per step.

### 2026-12-20 — Orbital Telemetry menu panel overhaul

Done (`swiftc -typecheck` across `Sources/Vorssaint/**/*.swift` OK; `./build.sh --test-suite=metrics` 605 checks OK, `--test-suite=repository` 384 checks OK, `--test-suite=features` 2,129 checks OK):

- **Design tokens & foundation (`UI/Theme.swift`, `UI/MenuPanel/PanelGraphics.swift`, `UI/MenuPanel/Sparkline.swift`):**
  Added `DS.Font.heroValue`, `metricValue`, `metricCompact`, `tabLabel` and `DS.Radius.tile`, `pill`; added `PanelPalette` adaptive light porcelain / dark obsidian accents and `PanelSurface` tile/reticle/shadow tokens. Added `PanelGraphics.swift` (`RadialGaugeRing`, `HUDCornerReticle`, `ThermalPill`, `ThermalGradientBar`, `SegmentedCapacityBar`, `TactilePressStyle`, `PanelIconButton`, plus `NotchDecorativeClock`-backed `CALayer` `OrbitalCoreBeacon`, `PowerFlowDiagram`, and `TacticalStatusDot`). Upgraded `Sparkline` to a smooth single-`Canvas` oscilloscope curve with reticle guides and hover value scrubbing.
- **Popover shell & Keep Awake (`UI/MenuPanel/MenuPanelView.swift`, `UI/MenuPanel/PanelLayout.swift`, `UI/MenuPanel/KeepAwakeEndTimePicker.swift`, `UI/KeepAwakeIconPicker.swift`, `UI/KeepAwakeAutomationView.swift`, `UI/Settings/PanelLayoutEditor.swift`):**
  Widened popover to 356 pt, replaced the standalone logo header, duplicate section headers, and bulky bottom footer with one unified top bar (`PanelToolbarBridge`), live-beacon dock strip (`⌘1`–`⌘9` and two-finger swipe via `NotchSectionSwipeCatcher`), Orbital Keep Awake hero card, 2×4 duration pad grid, direct Lid Closed / Display Sleep tiles, collapsed Options drawer, and matching `MenuBarPanelMiniature`.
- **System, Power, Fan Control & Metric Detail (`UI/MenuPanel/SystemSection.swift`, `UI/MenuPanel/CPUCoreMatrix.swift`, `UI/MenuPanel/MetricDetailView.swift`, `UI/MenuPanel/ProcessUsageRow.swift`, `UI/MenuPanel/PowerSection.swift`, `UI/MenuPanel/FanControlSection.swift`, `UI/MenuPanel/FanControlCurveEditor.swift`):**
  Unified CPU/GPU hero instrument tiles with integrated thermal pills and inline drawers, segmented Memory bar + 3-column stat strip, compact bottom utility strip, color-coded CPU core groups, Power radial charge dial + live energy conduit diagram + peripheral grid, Fan Control `NotchDecorativeClock`-backed `FanTurbineDial` + RPM tachometer gauges + 3-up thermal tiles + manual speed presets + live curve temperature indicator, and radial gauge `MetricDetailView`.

### 2026-12-17 — sixth slice (used features, sidebar & remaining notch views)

Done (`swiftc -parse` OK on all 50 modified files; builds and tests skipped
at the maintainer's request):

- **Settings shell & sidebar pages (19 files):** `SettingsView`,
  `NotchSettings`, `FeatureHubSettings`, `NotchMascotSettings`,
  `NotchContentEditor`, `MonitorToken`, `GeneralToolSettings`,
  `EnergySettings`, `CommandBarAppShortcutsView`, `MonitorSettings`,
  `PanelLayoutEditor`, `ScreenCaptureSettings`, `ClaudeAccountSettings`,
  `CodexAccountsSettings`, `NotchEditorItem`, `NotchCalendarSelection`,
  `MonitorAlertsControls`, `ClipboardSettings`, `MonitorPanelConfig`
  (`CommandBarTransitionEditor` already clean).
- **Homebrew & Menu Panel (8 files):** `HomebrewSettings`,
  `HomebrewOperationStatusView`, `PanelHomebrewView`, `MenuPanelView`,
  `FanControlSection`, `AudioPrioritySection`, `PanelClipboardView`,
  `KeepAwakeAutomationView` (`ClipboardEntryPreviewSidebar`,
  `ClipboardQuickPanelView`, `CPUCoreMatrix`, `MetricDetailView`,
  `KeepAwakeEndTimePicker` already clean / kept on purpose).
- **Dynamic Island / Notch (22 files):** `NotchAgentsView`,
  `NotchAgentComponents`, `NotchMusicView`, `NotchLyricsView`,
  `NotchQueueView`, `NotchMixerView`, `NotchControlsView`,
  `NotchComponents`, `NotchSystemView`, `NotchNoticeView`,
  `NotchNotificationsView`, `NotchCalendarView`, `NotchCalendarMonthView`,
  `NotchTimerView`, `NotchWatchView`, `NotchCameraView`,
  `NotchCaptureControlsView`, `NotchDownloadsView`, `NotchFilesView`,
  `NotchLockScreenView`, `NotchScratchpadView`, `NotchUpdateControl`
  (strips, `NotchCapsuleViews`, `NotchSectionsView`, `NotchQuickAccessView`
  kept on purpose for pinned/dynamic capsule geometry).
- **Command Bar (1 file):** `CommandBarView` (remaining raw text/caption/
  spacing/radius literals swapped to `DS.*`; Tinycast palette metrics,
  emoji glyph sizes, and legacy calculator/chip display styles kept).
- **Color picker:** `ScreenCaptureSettings` migrated; the live Color
  Picker / capture loupe overlay lives under `Services/QuickTools/`
  (AppKit drawing geometry, not in `UI/Screenshot/`).

### 2026-12-17 — upstream merge (463 commits to `9f09804e`): DS held on touched panels

Merged `upstream/main` (`9f09804e`, covering 3.4.4–3.4.6 + Unreleased) into
`main` with all fork features, Tinycast Command Bar / Clipboard layouts,
Cursor usage/limits, notch 1.2× hover scaling, interruptible section swipe,
always-on pointer-exit close, and DS tokens kept intact.

- Newly adopted upstream UI in conflicted files tokenized with `DS` on the
  way in: `CommandBarView` (emoji grid, warnings, captions),
  `CommandBarSettings`, `ClipboardQuickPanelView` (note subtitle, plain-text
  paste, Finder image edit), `ClipboardEntryPreviewSidebar`,
  `NotchClipboardView`, `NotchCalendarStrip` (Join meeting control),
  `NotchSettings` (glass slider, level-below toggle), `BrightnessSection`
  (monitor speaker row, software dimming), `FanControlSection`,
  `MixerSection`, `OnboardingView`, `EnergySettings`, `QuickToolsSettings`.
- Added `openingAnimation` and `hiddenApps` properties to
  `NotchEditorStrings` (indexed in `SettingsDirectory`) so
  `SettingsSearchCoverageTests` covers our fork's `NotchSettings` rows.
- Added the 17 fork fields to upstream's new `nl`, `ca`, and `cs` locales
  in `CommandBarStrings.swift` (and 6 clipboard fields in `FeatureStrings.swift`).
- Restored `.sleepDisplays` in `CommandBarSupport.PowerAction`, updated
  `Tests/generate_sources.py` (`selectQuickEntry`), `Tests/mutation_checks.py`
  (Cursor transcript + DB progress filter), and aligned `NotchHoverTests`,
  `NotchDestinationTests`, `NotchTests`, and `SettingsFeatureTests` with fork
  semantics (`notchCloseOnPointerExit` always on, 1.2× hover scale).

Verified: `./build.sh --test` ran 147,193 checks — 147,192 passed (`settings`,
`clipboard`, `agents`, `command-bar`, `emoji`, `keep-awake`, `localization`,
`PREFERENCE CLEANUP`, `UNINSTALL SPACES`, `FINDER EXTENSION UNINSTALL`,
`DEVELOPER INSTALL ISOLATION` all OK); the sole failure was the pre-existing
flaky `NotchCompactTests:377` rail-rows check (line 380 passed after failing
on the prior run, and vice versa). Release build skipped at maintainer's
request.

### 2026-11-14 — fifth slice (settings detail pages)

Done (`swiftc -parse` OK on every touched file; builds and the test suite
were not run in this session at the maintainer's request):

- `UI/Theme.swift` — `DS.Font.captionEmphasis` (12.5 medium) for the
  `.caption.weight(.medium)` labels that name something instead of
  explaining it.
- Settings detail pages, every `.caption` → `DS.Font.caption`,
  `.caption2` → `footnote`, `.callout` → `panelBody` (all three are exact
  matches), `.subheadline.weight(.medium)` → `sectionHeader` (exact),
  `.headline` → `cardTitle`, and raw sizes to the nearest token:
  `QuickToolsSettings.swift` (21), `ShortcutsSettings.swift` (9),
  `AdvancedSettings.swift` (8), `AutoQuitSettings.swift` (8),
  `URLCleanerSettings.swift` (9), `DisplayBrightnessShortcutControls.swift`
  (2), `FeatureHubSettings.swift` (22), `NotchSettings.swift` (22),
  `NotchLayoutEditor.swift` (11), `NotchContentEditor.swift` (9),
  `NotchAgentsSettings.swift` (12), `NotchSpringTuner.swift` (5),
  `PanelLayoutEditor.swift` (6). Tile glyphs 11 → `sectionHeader`, 12 →
  `bar`, 12.5 → `panelTitle`, 13 → `rowIcon`, 16 → `cardTitle`, 20 →
  `headerIcon`; 9/8-bold badges → `badge`; 10 semibold chevrons and grips →
  `disclosure`; 8 medium labels → `panelFloor` (the 11pt floor).

Kept on purpose (page-level system styles, or pinned geometry):

- Page titles stay `.title2.bold()` and module headers `.title3.weight(.semibold)`
  (same as the earlier migrated Settings pages).
- `PanelLayoutEditor`'s `MenuBarPanelMiniature`: 9.5/10/9/8pt glyphs and the
  title scale are miniature renderer geometry, kept pixel-exact (the
  `MenuBarMetricsPreview` precedent).
- `NotchSettings`'s outlined-island silhouette: 9/11pt labels inside the
  drawn capsule, same reason.
- `NotchContentEditor`: the 34pt light camera glyph, the dynamic
  `ScratchpadSupport` text size, the section tile's `side * 0.46` glyph, and
  the 12.5pt section row whose weight follows selection (no token carries a
  runtime weight).
- `URLCleanerSettings`: `.system(.caption, design: .monospaced)` for the
  cleaned URL (a monospaced AppKit-size text; `previewText` is 12pt).

Settings detail pages are now fully migrated; the Remaining section keeps
only the notch view cluster.

### 2026-10-27 — command bar rebuilt to Tinycast palette metrics

Done (`./build.sh` release bundle OK; `./build.sh --test-suite=command-bar`
— 852 checks pass; `./build.sh --test` — 113,466 checks, with one notch
download timing check failing in that run and passing in
`--test-suite=notch`):

- `UI/CommandBar/CommandBarView.swift` — minimal look now follows
  Tinycast's palette: 36pt header under 10pt slack with a 22pt icon slot
  and 20pt search field, list padding 8/4/8 with no row spacing, 11pt
  medium section headers, 26pt icons with the running dot below, 13pt
  row titles, 12pt trailing labels and answers, 8pt/6pt row padding with
  a 10pt continuous radius, white 10% / black 9% selection and white 5%
  / black 4.5% hover. The floating 52pt footer is a
  `.safeAreaInset(edge: .bottom)` on the content, so rows scroll under
  the frosted 36pt menu circle and the frosted action capsule instead of
  stopping above them, and the panel keeps its height. Hover is now
  `@State` inside each row, so a pointer move redraws one row and a
  rebuilt list cannot keep a stale id. Keycap legends use the dedicated
  10pt token and a 0.20 dark / 0.18 light outline. Legacy rows keep their
  own shapes and keyboard behavior; their warning and hint text moved
  from 10.5pt to the 11pt floor.
- `Services/CommandBar/CommandBarPrimaryAction.swift` (new) — the
  primary pill's mapping, stripped of the view and the disk. Emoji rows
  say "Insert Emoji" and the browser says "Open Emoji"; only rows with
  `uninstallAppURL` say "Uninstall …", while the browse and Finder rows
  keep their own titles; saved scripts run, saved links open, places
  open a file or folder from catalog metadata, and window, kill, quit,
  menu, settings, clipboard and answer rows name their real action.
  `revealIsFolder` is read once when the catalog builds the row, never
  from the render path.
- `Core/CommandBarStrings.swift` — full per-kind primary phrases in all
  15 tables (`primaryOpenApp`, `primaryOpenFolder`, `primaryOpenFile`,
  `primaryCopyAnswer`, `primaryCopyColor`, `primaryInsertEmoji`,
  `primaryOpenEmoji`, `primaryRunScript`, `primaryOpenLink`,
  `primarySwitchWindow`, `primaryKillProcess`,
  `primaryRunMenuCommand`), replacing the verb formats so Turkish,
  Slovak and Ukrainian keep the accusative. English placeholder is now
  "Search for apps and commands…" and English `kindApp` reads
  "Application".
- `UI/Theme.swift` — `DS.Font.resultRowTitle`, `resultRowTrailing`,
  `resultRowValue`, `resultRowGlyph`, `paletteKeyCap`, and
  `PanelSurface.keyCapBorder`.
- `Tests/CommandBarFeatureTests.swift` — focused primary-label contract
  for emoji, uninstall, links/scripts, files/folders, clipboard,
  snippets, settings, windows, kill/quit, menus and answers, plus a
  per-language check that every primary phrase is full and contains no
  format placeholder.
- `build.sh` — the new pure helper joins the test source list.

Command Bar files stay under Command Bar Done; no Remaining entries
moved.

### 2026-10-27 — clipboard quick panel review fixes

Done (`./build.sh` release bundle OK; `./build.sh --test-suite=clipboard` —
1,221 checks pass):

- `UI/MenuPanel/ClipboardEntryPreviewSidebar.swift` — multi-file preview
  thumbnail clip radius `3` → `DS.Radius.thumbnail`.
- `UI/MenuPanel/ClipboardQuickPanelView.swift` — a fresh open starts with
  no popover up, so the first Escape still closes the window; the Delete
  row shows the chord the key monitor binds (`⌥⌫`, `⌘⌫` with a pile); row
  equality includes `colorScheme` so the selection fill follows an
  appearance change; the icon-only back and app-menu buttons carry
  localized accessibility labels; header, footer and app-menu strings come
  from `ClipboardFeatureStrings`.
- `Core/FeatureStrings.swift` — `searchPrompt`, `actions`, `filterByType`,
  `menu`, `showPreview` and `hidePreview` in all 15 clipboard tables.
- `Services/Clipboard/ClipboardHistoryService.swift` — `hideHistoryWindow`
  clears `quickMenuIsOpen`, which `orderOut` leaves behind.

Clipboard files stay under Menu panel Done; no Remaining entries moved.

### 2026-10-27 — clipboard quick panel rebuilt to Tinycast palette metrics

Done (`./build.sh` release bundle OK; `./build.sh --test` compiles and
clipboard suites pass — 17 unrelated dock-preview/switcher scroll checks
fail on this display):

- `UI/MenuPanel/ClipboardQuickPanelView.swift` — Tinycast header (16pt
  gutter, back chevron, 20pt search, filter control), fixed 290pt list |
  1pt separator | preview, 26pt rows with 10pt icon gap and 6pt vertical
  padding, section headers at 11pt medium, floating 52pt footer with
  circular app menu and frosted capsule (`Paste to <App>` + `↵`,
  `Actions` + `⌘K`), custom in-panel filter/actions/app popovers.
- `UI/MenuPanel/ClipboardEntryPreviewSidebar.swift` — chrome-free preview:
  12pt horizontal padding, monospaced top-aligned selectable text, bottom
  Information block with Source/Type/Characters/Words/Copied rows at 12pt
  and 8pt row padding; `editingEntryID` binding replaces `isEditing`;
  `ClipboardImageTextCopy` keeps OCR reachable from Actions.
- `UI/MenuPanel/ClipboardTextPreview.swift` — zero text-container inset
  and line-fragment padding; default font is now
  `DS.Font.previewTextSize` monospaced.
- `UI/Theme.swift` — search/bar/section/menu/keycap/header/preview font
  tokens, micro/row-icon spacing, panel/thumbnail/keycap/bar/menu radii,
  `Size` metrics, and selection/hover/batch surface fills.
- `Services/Clipboard/ClipboardHistoryService.swift` — quick type filter,
  Actions request and menu-open state, Escape closes a menu first,
  `pasteTargetDisplayName`, transparent window with 26pt content radius.
- `Services/Clipboard/ClipboardHistorySupport.swift` — `ClipboardQuickTypeFilter`.
- `Tests/ClipboardFeatureTests.swift` — preview fixture gains the filter
  property used by `filteredQuickEntries`.

Clipboard files stay under Menu panel Done; no Remaining entries moved.

### 2026-10-21 — clipboard quick panel: proportional columns + sidebar stragglers

Done (`swiftc -parse` OK; `./build.sh --test` exits 0 — 112,766 checks,
preference cleanup, uninstall spaces, developer isolation OK):

- `UI/MenuPanel/ClipboardQuickPanelView.swift` — preview pane fixed
  `width: 280` → proportional `GeometryReader` split: list 35%,
  sidebar 65% of the window when the preview is open; list alone still
  spans the full width. Window minimum-size math
  (`ClipboardHistoryWindowSizing`) unchanged.
- `UI/MenuPanel/ClipboardEntryPreviewSidebar.swift` — Information header
  `.subheadline.weight(.medium)` → `DS.Font.panelTitle`; info rows
  `.callout` → `DS.Font.panelBody` (exact 12pt match).

Kept on purpose: `ClipboardTextPreview` default
`systemFont(ofSize: 12)` and JSON's `monospacedSystemFont(ofSize: 11.5)`
(AppKit `NSFont`, monospaced design has no DS token); the path rows'
`.system(size: 11, design: .monospaced)` (same), search field's 20pt and
empty-state's 27pt glyph (search-field/display sizes, kept by the second
slice), thumbnail `cornerRadius: 6`.

### 2026-10-14 — DS created, first slice (most-used screens)

Done:

- `UI/Theme.swift` — added `DS`; `sectionTitle` 10pt → `DS.Font.section`
  (11pt); `panelCard` padding 10 → 12, radius 10 → 14.
- `UI/Settings/SettingsCard.swift` — card title → 15pt, row titles 14pt,
  captions → 12.5pt, badge 8 → 10pt, wider stacks. Covers ALL Settings
  pages via the shared shell.
- `UI/CommandBar/CommandBarView.swift` — 8/8.5/9pt floor → 11pt,
  9.5 → 11.5pt.
- `UI/MenuPanel/MenuPanelView.swift` — same floor lift; `PanelRowMetrics`
  iconSpacing 9 → 12, insets 10/8 → 12.
- `UI/MenuPanel/FanControlSection.swift` — badge 7.5 → 10pt,
  status 10 → 12pt, tight stacks widened.
- `UI/Settings/CommandBarSettings.swift` — last 9pt straggler → 11pt.

Commit `2ea65f8e`, pushed to `main`. Full `swift build` not verified in
this environment (pre-existing `SwiftUIMacros` toolchain failure, clean
tree fails identically); files pass `swiftc -parse`.

### 2026-10-14 — second slice (settings details, clipboard panel, notch, menu sections)

Done (token swaps only, no layout reflows; each file passes
`swiftc -parse`):

- Settings: `GeneralSettings.swift`, `MonitorSettings.swift`,
  `MonitorAlertsControls.swift`, `MonitorPanelConfig.swift`,
  `EnergySettings.swift` (Keep awake + Bluetooth on sleep),
  `CommandBarSettings.swift` (rest).
- Clipboard panel: `PanelClipboardView.swift`,
  `ClipboardTextPreview.swift`, `ClipboardThumbnailImage.swift`,
  `ClipboardEntryPreviewSidebar.swift`. `ClipboardClearRecentConfirmation.swift`
  reviewed — alert-only, no literals.
- Command Bar: `CommandBarDroplet.swift` reviewed — AppKit/CALayer only,
  no SwiftUI font/spacing literals.
- Notch core: `NotchView.swift`, `NotchSectionsView.swift`,
  `NotchComponents.swift`, `NotchCapsuleViews.swift`.
- Notch strips: `NotchMusicStrip`, `NotchAgentStrip`, `NotchTimerStrip`,
  `NotchCalendarStrip`, `NotchDownloadsView`, `NotchLyricsView`,
  `NotchQueueView`. `NotchKeepAwakeStrip` reviewed — no hardcoded literals.
- Menu sections: `QuickTogglesSection.swift`, `SystemSection.swift`,
  `MixerSection.swift`, `NetworkSection.swift`, `PowerSection.swift`,
  `DiskSection.swift`, `BrightnessSection.swift`, `MetricDetailView.swift`,
  `CPUCoreMatrix.swift`, `ProcessUsageRow.swift`.
- Other: `KillProcess/KillProcessView.swift`,
  `CleaningMode/CleaningOverlayView.swift`,
  `KeepAwakeAutomationView.swift`, `KeepAwakeIconPicker.swift`,
  `Onboarding/OnboardingView.swift`, `Onboarding/WhatsNewView.swift`,
  `UpdateHighlightsView.swift`, `SharedUI.swift`,
  `MenuBarMetricsPreview.swift` (chrome only — miniature renderer sizes
  kept pixel-exact). `ColorSwatch.swift` reviewed — no literals.

Skipped: `Settings/ClipboardSettings.swift` (foreign uncommitted work at
the time; landed as `26e52ce0` mid-slice — still to migrate).
Full `swift build` not verified (same pre-existing `SwiftUIMacros`
CommandLineTools-only toolchain failure); all touched files pass
`swiftc -parse`.

### 2026-10-15 — test target repair (DS tokens in generated fixtures)

Done:

- `Tests/generate_sources.py` — extracts `enum DS` from
  `UI/Theme.swift` into `build/generated-tests/DSTokens.swift`. The test
  target compiles extracted views (`NotchActivityPicker`, `NotchRail`,
  `UpdateHighlightsView`, `SettingsCard` family) without the full Theme,
  which needs app services. Without this, `./build.sh --test` failed with
  `cannot find 'DS' in scope` (plus cascading `ForEach`/`==` errors on
  `NotchCompactActivity`) since the first DS slice.
- `Tests/NotchSettingsChoiceTests.swift` — hardcoded card padding 16 →
  `DS.Space.card` (4 spots: text column, content bounds, beside-title
  check). Card padding is 18 under DS, so every row measured 2pt off.
- `Tests/FeatureCatalogTests.swift` — onboarding `VStack` spacing check
  accepts `DS.Space.rowGap` as well as the literal 14 (same value).

Verified: `./build.sh --test` exits 0 — TESTS OK (115928 checks),
preference cleanup, uninstall spaces and developer isolation all OK.

### 2026-10-14 — third slice (clipboard leftovers, panel tail, launcher)

Done (token swaps only, no layout reflows; each file passes
`swiftc -parse`):

- `Settings/ClipboardSettings.swift` (11× `.caption` → `DS.Font.caption`,
  1× `.caption2` → `footnote`; Form shell owns spacing).
- `MenuPanel/ClipboardQuickPanelView.swift` (sub-11pt → floor, 11.5 →
  footnote, 12 → panelBody, row radius → `DS.Radius.row`; search-field
  and glyph display sizes kept).
- `MenuPanel/Sparkline.swift` (ceiling label 9pt → floor; chart geometry
  kept pixel-exact), `MenuPanel/PanelLayout.swift`,
  `MenuPanel/KeepAwakeEndTimePicker.swift` (wheel digits kept),
  `MenuPanel/FanControlCurveEditor.swift` (graph geometry kept).
- `QuickLauncher/QuickLauncherView.swift` (18 hardcoded fonts swapped;
  frames/chrome kept). `OverlayPanel.swift` and `NonModalAlert.swift`
  reviewed — AppKit-only, no SwiftUI literals.
- `Settings/DockSettings.swift`.

Full `swift build` not verified (same pre-existing `SwiftUIMacros`
toolchain failure); all touched files pass `swiftc -parse`.

### 2026-10-15 — command-bar invoke transition editor (new view, DS from birth)

Done (new view uses `DS` throughout; `CommandBarSettings.swift` addition
uses the same tokens; each file passes `swiftc -parse`):

- `UI/Settings/CommandBarTransitionEditor.swift` (new) — open/close layer
  stacks, per-layer kind/duration/curve/spring controls, droplet pace,
  Copy config (JSON) + Import, Preview, Reset. Fonts `DS.Font.*`,
  spacing `DS.Space.*`, row radius `DS.Radius.row`.
- `UI/Settings/CommandBarSettings.swift` — new "Invoke transition" section
  (Edit sheet + Copy config), `DS.Space.medium` / `DS.Font.caption`.

Verified: `./build.sh --test` matches the clean-tree baseline — every
suite passes except the pre-existing environment failures in `notch`
(`NotchCompactTests` rail rows), `dock-autohide` and `switcher`
(`SwitcherScrollTests`), which fail identically with these changes
stashed. `command-bar` OK (768 checks, incl. new
`CommandBarAppearTransitionTests`), `repository` OK (314 checks).

### 2026-10-18 — upstream merge (109 commits to `b67dcf1c`): DS held on the touched panels

Resolved (merge commit `4170078e` on `merge/upstream-oct18`; fork behaviors
kept, upstream's new layouts adopted): `NotchView`, `NotchService`,
`NotchClipboardView`, `NotchMusicView`, `NotchComponents`,
`NotchDownloadsView`, `NotchLockScreenView`, `NotchAgentsView`,
`NotchAgentsSettings`, `NotchService`, `MixerSection`, `PowerSection`,
`QuickLauncherView`, `AgentLogParser`, `AgentUsageService`,
`CommandBarService`, tests/README/build script.

- Upstream's rewrites adopted and re-tokened on the way in:
  `MixerSection` (3 literals → `DS.Font.panelFloorEmphasis`), `PowerSection`
  (2 → `DS.Space.xSmall`, + new peripheral-battery row), `QuickLauncherView`
  (1 → `DS.Space.medium`, band chrome by upstream). All three stay
  token-clean (76/27/38 DS refs, 0 literals).
- `NotchView` resolved to upstream's #3140 island layout with the fork's
  section-title swipe re-attached, DS tokens in the re-inserted pieces
  (0 literals; `expansionGeometry.headerTitleFont` was upstream-deleted —
  fork's header title now `DS.Font.cardTitle`).
- Back to literals after upstream's rewrites (re-migration pending):
  `NotchClipboardView` (15, was already Remaining), `NotchMusicView` (12,
  upstream head/transport rewrite — new in Remaining), `NotchComponents`
  (5, regressed from the second slice's rail work).
- `build.sh`/test target: `Harness/CursorReader.swift` (fork's Cursor
  parser, now behind upstream's harness-reader protocol) added to
  `TEST_SOURCES`; `Tests/mutation_checks.py` progress-filter check pinned
  to the fork's cursor-excluding variant.

Verified: `./build.sh --test` exits 0 — TESTS OK (112,707 checks),
preference cleanup, uninstall spaces and developer isolation OK. All
suites pass on this machine, including the previously flaky `notch`
(66,200 checks), `dock-autohide` and `switcher`.

### 2026-10-20 — fourth slice (notch clipboard page)

Done (token swaps only, no layout reflows; file passes
`swiftc -parse`; `./build.sh --test` exits 0 — TESTS OK
(112,766 checks), preference cleanup, uninstall spaces and
developer isolation OK):

- `UI/Notch/NotchClipboardView.swift` — all font literals swapped:
  sub-11pt floors (9/9.5/10) → `DS.Font.panelFloor`, 11 → `panelFloor`,
  12 → `panelBody`, preview text 13 → `rowTitle`, kind icons 13 →
  `rowIcon`. Radii: card/search/open backing 14 → `DS.Radius.card`,
  selected row highlight 10 → `DS.Radius.row`. Spacing exact matches:
  6 → `DS.Space.xSmall`, 8 → `DS.Space.small`, search-field inset 12 →
  `DS.Space.medium`.
- `SearchHighlightText` calls keep their raw `fontSize` values
  (panel-cluster precedent: the matched-range attributed font pins the
  highlight to the row's nominal size; the outer token governs).

Kept on purpose (no token at these values, or pinned geometry): row
paddings of 10 (text starts 10 pt in, which `openTextWidth()` derives
and the open-card backing's edge rests on), 2/5/7-pt stacks, thumbnail
clips at radius 6, and the empty-state VStack's 10.

### 2026-12-23 21:15 IST — Settings lists and layout shortcuts

Done — SettingsRoot, ToolRow, SettingRow, SettingsControls, CatalogIcons,
LayoutShortcutsPageView, FeatureHubSettings, GeneralSettings and
ShortcutRecorderButton use shared Settings colors, type and row geometry.
Home groups repeated permission prompts. Switches follow labels and actions.

### 2026-12-23 21:22 IST — Dimensional Settings icons

Done — CatalogIcons, ToolRow, SettingRow and FeatureHubSettings share
SettingsGlyph. Category and permission colors drive two-tone symbols and
small vector drawings. No stored bitmaps or shadow filters.

### 2026-12-23 23:55 IST — Panel switches after the Settings rewrite

No token changes. MenuPanelView and MixerSection: rows open the Accessibility
pane again when switched on, and Clipboard and the output switcher stay in
the panel after their own switch turns them off.
Controls stays too when its last feature goes off there: rows and section
share `AppFeature.staysInPanel` in PanelLayout, also used by BrightnessSection.

## Remaining

### Settings detail pages

Done — Settings window, Catalog tools and hosted editors migrated.

### Menu panel sections

Done — all migrated (`PanelClipboardView` + previews,
`ClipboardQuickPanelView`, `QuickToggles`, `System`, `Mixer`, `Network`,
`Power`, `Disk`, `Brightness`, `MetricDetailView`, `CPUCoreMatrix`,
`ProcessUsageRow`, `Sparkline`, `KeepAwakeEndTimePicker`,
`FanControlCurveEditor`, `PanelLayout`).

### Command Bar

Done — `CommandBarView.swift` floor plus `CommandBarDroplet.swift`
reviewed (no SwiftUI literals).

### Dynamic Island / Notch

Done — core, strips (pinned geometry kept), and module views migrated
(`NotchAgentsView`, `NotchMusicView`, `NotchLyricsView`, `NotchQueueView`,
`NotchMixerView`, `NotchControlsView`, `NotchComponents`, `NotchSystemView`,
`NotchNoticeView`, `NotchNotificationsView`, `NotchCalendarView`,
`NotchCalendarMonthView`, `NotchTimerView`, `NotchWatchView`,
`NotchCameraView`, `NotchCaptureControlsView`, `NotchDownloadsView`,
`NotchFilesView`, `NotchLockScreenView`, `NotchScratchpadView`,
`NotchUpdateControl`).

### Other active-feature UI

Done — `UI/KillProcess/`, `UI/CleaningMode/`, `UI/ColorSwatch.swift`
(reviewed, no literals), `UI/KeepAwakeAutomationView.swift`,
`UI/KeepAwakeIconPicker.swift`, `UI/MenuBarMetricsPreview.swift`,
`UI/Onboarding/` + `UI/UpdateHighlightsView.swift`, `UI/SharedUI.swift`,
`UI/QuickLauncher/QuickLauncherView.swift`, `UI/NonModalAlert.swift`
(reviewed, AppKit-only), `UI/OverlayPanel.swift` (reviewed, AppKit-only).

### Disabled on this machine (skip unless re-enabled)

- Switcher, Shelf, Recorder, Screenshot, Scratchpad, RadialMenu,
  Uninstall, Finder extras, Homebrew, Media, CameraPreview, Cleaner,
  PortManager, QuitProtection, SnippetLibraryView, WindowGestureControls.
