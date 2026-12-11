# Mac Stats

A low-overhead system monitor for Apple Silicon Macs. See `implementation-plan.md` for the plan and `docs/phase-0-results.md` for what each data source does on real hardware.

## Download

Get the latest `.dmg` from [Releases](https://github.com/raul-jurca/mac-stats/releases/latest). It needs macOS 26 or later on Apple silicon.

The current build is not signed with an Apple Developer ID. The first time you open it, macOS blocks it: go to **System Settings → Privacy & Security** and click **Open Anyway**. The release notes have the details.

## Layout

| Path | What |
|---|---|
| `MonitorCore/` | Swift package: samplers, tiered scheduler, observable store, in-memory history |
| `MonitorCore/Sources/monitor-probe` | Command-line tool for phase 0: data source report and cost benchmarks |
| `MonitorApp/` | The app: AppKit status item and popover, main window, settings, Sparkle updater |
| `MonitorWidgets/` | WidgetKit extension (small, medium, large) |
| `scripts/release/` | Release script (Developer ID, notarization, DMG, appcast) and Sparkle key setup |
| `site/` | Download page and privacy policy |
| `docs/` | Phase 0 results, performance measurements, release steps |
| `project.yml` | XcodeGen definition of the Xcode project (three targets) |

## Commands

```sh
cd MonitorCore
swift test                                   # unit and live-sampler tests
swift build -c release
.build/release/monitor-probe                 # which data sources work on this Mac, and what each read costs
.build/release/monitor-probe --sensors       # every temperature sensor the SMC exposes
.build/release/monitor-probe --engine 30     # scheduler cost in the three plan section 5 scenarios
cd .. && brew install xcodegen && xcodegen generate   # creates MacStats.xcodeproj

# Local build, ad-hoc signed. Ad-hoc builds need the hardened runtime off, or library
# validation refuses the embedded Sparkle framework (release builds keep it on).
xcodebuild -project MacStats.xcodeproj -scheme MonitorApp -configuration Release -derivedDataPath build \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual ENABLE_HARDENED_RUNTIME=NO build

# Release: docs/release.md
TEAM_ID=<team> NOTARY_PROFILE=<profile> scripts/release/release.sh 0.2.0
```
