# Mac Stats

A low-overhead system monitor for Apple Silicon Macs. See `implementation-plan.md` for the plan and `docs/phase-0-results.md` for what each data source does on real hardware.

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
