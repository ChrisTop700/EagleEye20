<p align="center">
  <img src="assets/Logo.png" alt="Eagle Eye 20 Logo" width="280"/>
</p>

<h1 align="center">Eagle Eye 20/20/20 (<code>EagleEye20</code>)</h1>

<p align="center">
  A combat-aware 20-20-20 eye strain timer for <strong>World of Warcraft</strong> (WoW Forever, Classic Anniversary TBC, and Retail).
</p>

Every cycle the addon counts down your screen time, then asks you to confirm you are in a safe spot before it blacks out the screen for a 20 second eye break. Because it is built for an active MMO, the break never traps you mid-pull: combat cancels the blackout, AFK pauses the clock, and flight paths offer an early break.

---

## Features

- **Timer presets** - `20/20/20` (default), `30/30/20`, `45/45/20`, `60/60/20`, or a fully **custom** scheme you define yourself (work minutes / look-away feet / rest seconds).
- **5-state engine** - running, prepare, ready gate, resting blackout, paused.
- **Safety gates (Combat, Death, Vehicle, Cinematic)** - the break only starts when you confirm and are safe:
  - In combat: displays `IN COMBAT - WAITING` and holds.
  - Dead or ghost: displays `DEAD / GHOST - WAITING` and suppresses prompts while dead or corpse-running.
  - In vehicle: displays `IN VEHICLE - WAITING` during vehicle combat and quests.
  - In cutscene: displays `CINEMATIC - WAITING` during cinematics.
- **Visual break modes** - choose between classic **Solid Blackout** (default 95% opacity) or gentle **Soft Dimming Vignette** (70% dimming with smooth edge shading), both with customizable opacity sliders.
- **Fullscreen break overlay** with a large countdown, `LOOK X FEET AWAY` instruction, and emergency exit (double-click or `ESC`).
- **Combat & death interrupt** - entering combat or dying during a break instantly restores the screen and returns to the safety gate.
- **Repeating ready alert sound** - optional repeat chime interval (e.g., every 30s, 60s, or 2m) while holding in `READY_WAITING` out of combat so pending breaks aren't missed.
- **Quick lock & widget polish** - mini `[U]`/`[L]` button directly on the widget to lock/unlock position, Shift+Right-Click shortcut, and `/ee20 lock`.
- **Display modes & Action Bar Macro** - choose between the **Standard Panel**, compact **Action Bar Button** (with radial cooldown sweep), or **Action Bar Macro Only** (`/ee20 macro` creates a smart `/ee20 action` macro).
- **Appearance & Themes** - customize Running, Prepare, and Ready state accent colors, widget background color/opacity, and border color/style (`Accent`, `Thick`, `Thin`, `None`).
- **Timer persistence** - survives `/reload`, relogs, and client restarts with configurable away-reset threshold (`Reset after away`, 1–60 min).
- **Smart context** - pauses while AFK (auto-resets after 60s), offers a break during flight paths or batch tradeskill crafting with under 5 minutes left, and can auto-start inside an inn or city.
- **Wellness & Goals (opt-in)** - optional post-break micro-exercise & posture tips and independent hourly hydration/movement reminders, both combat-aware.
- **Event log, streaks, milestones & export** - session and lifetime break counts, configurable compliance goal (default 90%), daily/weekly streaks, 8 unlockable milestones, 100-entry history, and **Text / CSV / Markdown / JSON** export.
- **Per-character & activity profiles** - switch between `Default`, `Raiding`, `Leveling`, `Crafting`, or custom profiles per character, plus a 1-click **Reset to Defaults** option.
- **LibDataBroker (LDB) support** - optional zero-dependency data feed for TitanPanel, ChocolateBar, ElvUI, and other broker bars.
- **Party announcements** - optional start/end messages to `PARTY` (or `RAID` with the extra opt-in), with `{distance}` and `{rest}` tokens.
- **Minimap button** - the Eagle Eye icon sits on the minimap rim (left-click opens options, right-click pauses or resumes, drag to reposition, `/ee20 minimap` to hide it).
- **Flat modern UI** - no external libraries, no Blizzard dialog chrome. The logo artwork is used in the options header and the break screen.

## Installation

1. Copy the `EagleEye20` addon folder into your client's `Interface\AddOns\` directory.
2. Restart the client (or `/reload`).
3. The mini timer appears near the center of the screen; drag it where you like.

## Slash commands

All of `/ee20`, `/eagleeye20` and `/202020` work.

| Command | Action |
| --- | --- |
| `/ee20` | Open the options panel |
| `/ee20 start` | Resume (or start) the timer |
| `/ee20 pause` | Pause the timer |
| `/ee20 reset` | Reset the work timer to a full cycle |
| `/ee20 safe` or `/ee20 confirm` | Confirm you are safe and start the break |
| `/ee20 action` | Smart action (Safe Now / Pause / Shift=Snooze / Ctrl=Reset) |
| `/ee20 snooze [seconds]` | Push the break gate back (default 60s) |
| `/ee20 preset [20\|30\|45\|60\|custom]` | Switch the timer scheme |
| `/ee20 profile [name\|list\|new\|delete]` | Manage or switch activity profiles |
| `/ee20 style [panel\|button\|macro]` | Switch widget / Action Bar display mode |
| `/ee20 macro` | Create and pick up the smart Action Bar macro |
| `/ee20 defaults` | Reset active profile to factory defaults |
| `/ee20 hydrate` / `/ee20 exercise` | Preview hourly hydration or post-break exercise toast |
| `/ee20 log` | Toggle the event log window |
| `/ee20 lock` | Lock or unlock the floating widget |
| `/ee20 widget` or `/ee20 show` | Show or hide the floating countdown widget |
| `/ee20 center` | Center and show the floating widget |
| `/ee20 minimap` | Show or hide the minimap button |
| `/ee20 panic` | Force-clear the break overlay if needed |
| `/ee20 test` | Run a 5 second test cycle through warning, gate and blackout |
| `/ee20 help` | List commands |

## Presets

The three numbers are **work minutes / look-away feet / rest seconds**.

| Preset | Work | Look away | Rest |
| --- | --- | --- | --- |
| `20/20/20` | 20 min | 20 ft | 20 s |
| `30/30/20` | 30 min | 30 ft | 20 s |
| `45/45/20` | 45 min | 45 ft | 20 s |
| `60/60/20` | 60 min | 60 ft | 20 s |
| `CUSTOM` | 1-120 min | 1-100 ft | 5-120 s |

Both the blackout instruction (`LOOK X FEET AWAY`) and the default party messages follow the active scheme. Changing the scheme mid-cycle restarts the work timer at the new duration.

## Compatibility

- Multi-flavor single build: WoW Forever (`16001`), WoW Classic Anniversary TBC (`20506`), and Retail (`120105`).
- Built for the modern WoW API surface with Classic fallbacks: `BackdropTemplate` frames, `IsInGroup`/`IsInRaid`, `C_ChatInfo.SendChatMessage`, `Settings.RegisterCanvasLayoutCategory` options pages, `ColorPickerFrame:SetupColorPickerAndShow`, and `UIPanelScrollFrameTemplate` scrolling.
- Zero required dependencies (optional `LibDataBroker-1.1` support if another addon provides `LibStub`).
- SavedVariables: `EagleEye20DB`.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for release history.

## License

MIT - see `LICENSE`.
