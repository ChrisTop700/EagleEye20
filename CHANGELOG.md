# Changelog

All notable changes to Eagle Eye 20/20/20 are documented here.

## 0.23.0-beta

### Added

- **Action Bar Button widget style & Action Bar Macro mode** — switch between `Standard Panel`, compact `Action Bar Button` (38x38 icon with radial cooldown sweep and badge), and `Action Bar Macro Only` via Options or `/ee20 style [panel|button|macro]`. Use `/ee20 macro` or the **Grab Action Bar Macro** button to create/pick up a smart `/ee20 action` macro.
- **Appearance & Themes options panel** — customize Running/Resting, Prepare, and Ready state accent colors, widget background color & opacity, custom border color, and border style (`Accent`, `Thick (2px)`, `Thin (1px)`, `None`), plus a **Reset Theme Colors** button.
- **Reset to Defaults button** — 1-click factory reset for the active profile (with confirmation popup; preserves lifetime stats and logs), plus `/ee20 defaults`.
- **Log export format options** — export Event Log reports as **Text**, **CSV**, **Markdown**, or **JSON**.
- **Tradeskill / batch crafting sync** — detects batch/long tradeskill casts via `UNIT_SPELLCAST_START` + `UnitCastingInfo` and offers a `CRAFTING - BREAK?` / `BREAK NOW` prompt when under 5 minutes remain.
- **Post-break micro-exercise & posture tips (opt-in)** — optional rotating post-break toast (neck/shoulder reset, wrist flex, posture check, blink & relax) that appears after the 20s eye rest completes and auto-hides in combat (`/ee20 exercise` to preview).
- **Hourly hydration & posture check (opt-in)** — independent 15–120 min reminder toast with `Done` and `+10m` snooze buttons, combat-safe deferral, and `/ee20 hydrate` preview.
- **Gamification, streaks & compliance target** — configurable compliance goal (50%–100%, default 90%), daily/weekly streak tracking, and 8 unlockable milestones displayed in the Event Log, Minimap tooltip, and Wellness & Goals panel.
- **Per-character & activity profiles** — automatic migration into `Default`, seeded `Raiding`, `Leveling`, and `Crafting` profiles, per-character active profile selection, a **Profiles** options panel, and `/ee20 profile [name|list|new <name>|delete <name>]`.
- **LibDataBroker (LDB) integration** — optional zero-dependency LDB-1.1 data feed for TitanPanel, ChocolateBar, ElvUI, and similar broker bars.

### Fixed

- Updated chat announcements to use `C_ChatInfo.SendChatMessage` on Retail with Classic `SendChatMessage` fallback.
- Fixed missing `arg2` parameter in `Events.lua` taint diagnostic handler.

## 0.22.0-beta

### Added

- **Timer persistence** - the timer now survives `/reload`, relog and client restarts. State and a wall-clock timestamp are saved to `EagleEye20DB.timer` every 5 seconds and on logout. On load, the time spent away is subtracted from the work timer.
- A break that was due stays due after a reload, and a break interrupted by a reload is still owed.
- **Absence reset option** - new "Reset after away" slider (1-60 min, default 5 min, `absenceResetSeconds`). Being away at least this long counts as a real break and the work timer starts fresh.
- `TIMER_RESTORED` log entries describe each restore.

### Fixed

- The version shown in the options panel, log header and minimap tooltip was hardcoded and out of date. `ns.version` is now read from the TOC `## Version` field.

## 0.20.0-alpha-tbc (TBC Anniversary port)

### Changed

- **Target client** — ported to **WoW Classic Anniversary (The Burning Crusade)**, Interface `20506`. The addon's feature-detection layer (`ns.NewFrame` backdrop shim, `ns.InGroup`/`ns.InRaid`, `ns.IsAFK` polling, `Settings.*` options registration with `InterfaceOptions_*` fallbacks, `PlaySound` kit-ID handling) already covers this client's modern API surface, so no behavioral code changes were required.
- Version strings bumped to `0.20.0-alpha-tbc` (TOC metadata, `ns.version`, options footer, log header).

### Compatibility

- WoW Classic Anniversary client (TBC), Interface `20506`.
- No addon dependencies; SavedVariables remain `EagleEye20DB`.

## 0.20.0-alpha

Cumulative changes since `0.10.0-beta`. (`0.11.0-alpha` was an intermediate build containing most of the feature work below.)

### Added

- **Death / Ghost safety gate** — the break is held while dead or corpse-running, showing `DEAD / GHOST - WAITING`. An active break is interrupted on death and returns to the safety gate.
- **Vehicle safety gate** — holds the break while in a vehicle, showing `IN VEHICLE - WAITING`.
- **Cinematic safety gate** — holds the break during cutscenes, showing `CINEMATIC - WAITING`, and interrupts an active break when a cinematic starts.
- **Hold toggles** — new `Hold break while dead` and `Hold break in vehicle` options (both enabled by default).
- **Soft Dimming Vignette** — alternative break visual with smooth edge shading, selectable via the new `Break visual style` dropdown.
- **Break screen opacity slider** — single dynamic slider that adjusts solid blackout opacity or vignette dimming depending on the selected style.
- **Repeating ready chime** — optional repeat interval for the ready alert while waiting out of combat (Off, 30s, 60s, 2m). Defaults to 30 seconds.
- **Widget lock** — `[U]`/`[L]` button on the floating widget, `Shift+Right-Click` shortcut, and `/ee20 lock` command.
- **Version display** — version shown in the options footer, minimap tooltip, addon compartment tooltip, and event log header.
- **TOC metadata** — added `## X-Version` and `## X-Category` for addon manager discovery.
- **Simulator harness** — `EagleEye_Simulator.html` for offline UI testing.

### Changed

- Safety checks are now centralized in a single context check covering combat, death, vehicles, and cinematics.
- Widget status text now reports the specific blocking reason instead of only combat.
- Widget tooltips refresh immediately on lock/unlock instead of waiting for mouse-out.
- Options panel layout expanded to fit the new controls; minimap shape moved to the first column.
- README updated with the new safety gates, visual modes, and slash commands.

### Fixed

- **ESC key taint block** — removed `UISpecialFrames` registration on `EagleEye20Blackout` which caused `UIParentPanelManager.lua:1109` to taint `ToggleGameMenu()`, resulting in `ADDON FORBIDDEN: SpellStopTargeting()` and `ClearTarget()` when pressing Escape.
- **Keybinding category taint** — corrected `category` to `ADDONS` and set `header="EAGLEEYE20"` in `Bindings.xml` to prevent `Keybindings.lua:221` taint.
- **Settings taint** — removed the `RegisterAddOnCategory` call on subcategories, which caused `ADDON_ACTION_BLOCKED` errors.
- Gradient textures fall back gracefully on clients without gradient support, preventing a blank or solid-only overlay.

### Compatibility

- WoW Classic Anniversary client (TBC), Interface `20506`.
- No addon dependencies; SavedVariables remain `EagleEye20DB`.
