# Mac Stats

A low-overhead system monitor for Apple Silicon Macs. See `implementation-plan.md` for the plan and `docs/phase-0-results.md` for what each data source does on real hardware.

## Layout

| Path | What |
|---|---|
| `MonitorCore/` | Swift package: samplers, tiered scheduler, observable store, in-memory history |
| `MonitorCore/Sources/monitor-probe` | Command-line tool for phase 0: data source report and cost benchmarks |
| `MonitorApp/`, `MonitorWidgets/` | App and WidgetKit extension entry points (stubs for phases 2–5) |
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
```
