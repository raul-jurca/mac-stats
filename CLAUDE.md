# Mac Stats: guide for agents

A system monitor for Apple silicon Macs: a menu bar item, a main window and desktop widgets. Swift 6, SwiftUI hosted in AppKit, macOS 26+, arm64 only, English and Romanian.

**The top priority is using as few resources as possible.** When a feature and the budget below conflict, the budget wins.

This repository is public. Never commit secrets, signing keys, personal details, or screenshots of real data (they show which apps someone runs).

## Where to read more

| File | Read it for |
|---|---|
| `README.md` | What users see: features, install, usage, known limits |
| `implementation-plan.md` | The original scope, architecture, budget and phases. Code comments saying "plan, section N" mean this file |
| `docs/performance.md` | How cost is measured, every result, open questions |
| `docs/phase-0-results.md` | What each system data source does on real hardware, and what it costs |
| `docs/release.md` | Signed releases, Sparkle and notarization |
| `MonitorIcons/README.md` | The icon set |

The plan is history: where it disagrees with the code or `docs/`, trust those. For example, the default interval is now 5 s.

## Commands

```sh
# Tests: fast, run them after every change
cd MonitorCore && swift test
swift test --filter StoreTests

# Generate the Xcode project: first time, and after adding, moving or removing files or editing project.yml
xcodegen generate

# Build the app (from the repository root; use Debug for the debug arguments below)
xcodebuild -project MacStats.xcodeproj -scheme MonitorApp -configuration Release -derivedDataPath build \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual ENABLE_HARDENED_RUNTIME=NO build

scripts/screenshots.sh                       # re-render the README images with sample data
DRY_RUN=1 scripts/release/release.sh <ver>   # ad-hoc signed DMG in release/<ver>/
```

`swift test` covers `MonitorCore` only. Changes in `MonitorApp` or `MonitorWidgets` also need an `xcodebuild` build.

Launch arguments, passed to `build/Build/Products/<config>/Mac Stats.app/Contents/MacOS/Mac Stats`:

| Argument | Effect | Builds |
|---|---|---|
| `--show-window` | Opens the main window at launch | All |
| `--hide-after N` | Hides the app after N seconds | All |
| `--render-snapshots <dir>` | Renders the views to PNG files, then quits. Use it to check the interface without screen access | Debug |
| `--sample-data` | With `--render-snapshots`: invented data instead of live data | Debug |
| `--search <text>` | With `--render-snapshots`: renders the app list filtered by that text | Debug |
| `--simulate-missing-sensors` | Behaves like a Mac without SMC sensors or a battery | Debug |

With `--render-snapshots`, `--simulate-missing-sensors` also turns on every info bar value and **saves** that to the preferences.

## Structure

| Path | What belongs there |
|---|---|
| `MonitorCore/` | Swift package with all logic that can be tested without an interface. No SwiftUI or AppKit |
| `…/Samplers/` | Read the system: Mach, libproc, IOKit, SMC, sysctl |
| `…/Model/` | Value types and the arithmetic on them |
| `…/Engine/` | `Demand`, `SchedulePlan`, `Scheduler`, `Store`, `Preferences`, window visibility |
| `…/Presentation/` | Values turned into display text, rows, the app list's order and search, glyph names and Force Quit decisions |
| `…/Widgets/`, `…/Release/` | Widget snapshot and refresh policy; whether updates are configured |
| `MonitorCore/Sources/monitor-probe/` | Command-line tool: data source report and benchmarks |
| `MonitorApp/` | The app (not sandboxed): `MenuBar/`, `Window/`, `Shared/`, settings, updater |
| `MonitorWidgets/` | WidgetKit extension (sandboxed) |
| `MonitorIcons/` | Asset catalog compiled into both the app and the widgets |
| `site/` | Download page and privacy policy |

`WidgetViews.swift` and `GlyphImage.swift` are compiled into both the app and the widget extension.

`MacStats.xcodeproj` is generated and git-ignored. `Info.plist` and `.entitlements` files are tracked but also generated. Change all of them in `project.yml`, never by hand.

## How data flows

```
what is on screen → Demand → SchedulePlan → Scheduler (one timer per tier) → TierReaders
                                                                                  ↓
                          views ← @Observable Store (main actor) ← Reading
```

- `AppModel` owns the preferences, scheduler and store. Changes to preferences, window state or the open panel update the demand.
- The scheduler reads only metrics that are on screen. A tier nobody needs has no timer.

| Tier | Reads | Interval |
|---|---|---|
| fast | Processor, memory, network | 1, 2 or 5 s (the user's choice) |
| slow | Battery, storage, graphics | 15 s |
| sensors | Temperature, fans | 5 s, or 10 s with the 5 s choice |
| processes | Every process | Same as fast, only while the window is active |

- History is kept in memory only. On disk: the preferences and the widget snapshot.
- The widget writer has its own samplers. It refreshes at most every 30 minutes, and only if a widget is installed.

## Rules for the code

### Performance

Budget, as a share of **one** core:

| Scenario | Processor | Memory |
|---|---|---|
| Menu bar only | under 0.5% | under 50 MB |
| Window open | under 3% | under 90 MB |
| Window hidden, with pause | under 0.5% | under 70 MB |

These choices came from measurements. Don't undo them without measuring again:

- The menu bar item is an AppKit `NSStatusItem`, not SwiftUI's `MenuBarExtra`, which alone went over the budget. Set its title only when the text changes, and keep its fixed width.
- The panel's views exist only while it is shown. The main window is created on demand and released on close.
- The main window's hosting controller has `sizingOptions = []`. Otherwise it measures all the content again after each layout change.
- A hidden, paused window drops its views. Hidden SwiftUI views still re-render on every reading.
- Store values stay `Equatable`, so unchanged values don't redraw views.
- No continuous animations. Liquid Glass only on views that rarely redraw.
- Add a metric to an existing tier. Don't add timers or polling.
- Don't read the disk in a view body. `IconCache` loads each app icon once.

After touching sampling, the scheduler, the menu bar item or window lifetime, measure with the method in `docs/performance.md` and update that file. Measure a Release build. Saved preferences override the defaults, so check the interval in use.

### Swift

- Swift 6 language mode: fix concurrency warnings, don't silence them. Interface types are `@MainActor`. `@unchecked Sendable` needs a comment saying what protects the state.
- Samplers are not thread-safe. They are used only from the queue that owns them.
- Put decisions in `MonitorCore` as pure functions or value types, and keep views thin.
- Missing data is `nil` and shows as "Not available", never 0 or a made-up value.
- Comments explain why, often with the measurement behind it.

### Tests

- Swift Testing (`@Suite`, `@Test`, `#expect`), not XCTest.
- Write the failing test first, for features and for bug fixes.
- Inject fakes through `TierReaders`. `LiveSamplerTests` reads the real Mac.
- `GlyphTests` checks that every glyph named in code exists in the asset catalog.

### Interface

- Dark only. Use the colours in `Theme` (`WidgetTheme` in widgets), not literals.
- Use `GlyphImage` with `Metric.glyph` or `Glyph` for icons from the set.
- Give controls and values accessibility labels. Decorative images are hidden from VoiceOver.

### Text and translations

- Every user-visible string needs English and Romanian, in `MonitorApp/Localizable.xcstrings` or `MonitorWidgets/Localizable.xcstrings`. Both are complete today: keep them so.
- When a script edits those files, write JSON with 2-space indent, sorted keys, non-ASCII characters kept and no trailing newline. Otherwise the whole file shows as changed.
- Format numbers with `Format`, which follows the user's locale.

### Safety and privacy

- Force Quit must keep its guards: refuse the app itself and protected system paths (`ForceQuitTarget`), and re-check each pid's start time on confirmation (`ForceQuitRequest`), because pids are reused.
- The only network access is Sparkle's update check. No analytics. If that changes, update `site/privacy.html` in both languages first.

## Things that will catch you out

- **Ad-hoc builds need `ENABLE_HARDENED_RUNTIME=NO`.** Otherwise macOS refuses the embedded Sparkle framework and the app doesn't start. Signed releases keep it on.
- **Mac Stats' percentages are shares of the whole Mac.** Activity Monitor counts one core as 100%. The exception is the "Monitor footprint" card, which uses one core.
- **Widgets show no data in ad-hoc builds.** The shared App Group needs a signing team.
- **Updates are off** while `SUFeedURL` and `SUPublicEDKey` in `project.yml` are placeholders (`UpdateConfiguration`). The menu command and the setting are then hidden.
- **The bundle id is still `com.example.macstats`.** Changing it makes existing users lose their saved preferences.
- **Closing a window is final.** AppKit can report an occlusion change after the close; `WindowVisibility` ignores it.
- **`AppDelegate` owns the Dock icon**, based on the app's open windows.
- **A blank app icon in a local build** is usually stale Launch Services data, not a broken asset.
- **`/release/` in `.gitignore` starts with a slash on purpose.** Without it, it also matches `MonitorCore/…/Release/`.

## Open issues

- With the window visible, short runs measure 3.2–3.9% of a core and about 170 MB at the 2 s interval, over the budget. See `docs/performance.md`.
- Hiding the app (⌘H) sometimes doesn't pause the window: about 1% of a core instead of 0.5%. Cause unknown.
- Menu bar memory once stepped from 22 to 39 MB after about 9 minutes. It is AppKit colour tables, not a leak in this code. The trigger is unknown.
- Processor temperature is approximate on M4: there is no per-chip sensor table yet.
- Measured on one Mac only (M4 Pro). There is no 24-hour run and no energy measurement.
- `site/privacy.html` still needs a contact address.

Remove an item when it is fixed, and update "Known limits" in `README.md` too.

## Git and releases

- Work on a branch, one commit per task, then fast-forward `main`. Commit messages are short and say what changed.
- No AI attribution in commits, pull requests or release notes.
- Ask before pushing, publishing a release, or changing anything else public.
- Keep the configured git identity and remote as they are. Publish with the GitHub account that owns the repository, and restore the previously active `gh` account afterwards.

To publish a version without a Developer ID, as v1.0.0 was:

1. Set `MARKETING_VERSION` in `project.yml`. In `site/index.html`, update the version **and** the DMG file name in the link, which breaks otherwise.
2. Run the tests, commit and merge to `main`.
3. Run `DRY_RUN=1 scripts/release/release.sh <ver>`. The build number is the commit count.
4. Launch the app from the DMG to check that it starts.
5. Push `main`, then create the release `v<ver>` with `release/<ver>/MacStats-<ver>.dmg`. The notes include install steps, known limits and the SHA-256.
6. Download it from the public link and compare the checksum.

Signed releases follow `docs/release.md`.

## Before you say it is done

- `swift test` passes, and the app builds if you touched it.
- Interface changes: look at the rendered snapshots. If the window or panel changed, run `scripts/screenshots.sh`.
- `README.md`, `docs/` and this file still match the code.
