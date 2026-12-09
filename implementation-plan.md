# Implementation plan: system monitor for macOS

Version: 9 December 2026 · Status: proposal, with two open decisions (see section 2)

## 1. Goal and priority

A MacBook app that shows how heavily each resource is used, which apps are using them and how much each one uses, plus temperature and the other data macOS makes available.

**Top priority: the app itself uses minimal resources.** Any feature that conflicts with this requirement is simplified or deferred.

The reference design is on the canvas "Monitor de sistem macOS – variante de design", C2 artboards. The interface copy on the canvas is in Romanian.
- Main window: https://claude.ai/artifact/Qdezpx4bzdqvDn7Smd4Dpz#artboard-Aplicatii3D
- Desktop widgets: https://claude.ai/artifact/Qdezpx4bzdqvDn7Smd4Dpz#artboard-Widgeturi
- Menu bar widget: https://claude.ai/artifact/Qdezpx4bzdqvDn7Smd4Dpz#artboard-BaraMeniu

## 2. Decisions and assumptions

| Topic | Status | Value used in this plan |
|---|---|---|
| Stack | Recommended, to be confirmed | Swift, SwiftUI with AppKit where needed, WidgetKit, Swift Charts |
| Distribution | **Open** | Assumption: direct distribution (signed and notarized), updates through Sparkle |
| Minimum macOS version | **Open** | Assumption: macOS 26, the first version with Liquid Glass |
| Processors | Assumption | Apple Silicon only in v1 |
| Visual style | Settled | iOS 27 / Liquid Glass, with an opaque info bar to reduce resource use |
| Languages | Assumption | Romanian and English |

Why distribution matters: the Mac App Store requires App Sandbox, and a sandboxed app cannot read processor temperature or fan speeds, and reading the full process list is problematic. If the App Store is chosen, phase 4 and part of phase 3 shrink or disappear.

## 3. Scope of version 1

**Main window**
- Customizable info bar: the user chooses from eight values (processor, memory, graphics, temperature, battery, network, storage, fans). Default: the first five.
- List of running apps, ordered by total impact.
- Details for the selected app: processor, memory, energy and network, each with a percentage bar and the percentage shown; processor history; process ID, threads, disk activity.
- Actions: "Force Quit" and "Show in Finder".
- "Monitor footprint" card: the app's own resource use, update interval (1, 2 or 5 seconds), pause when the window is hidden.

**Menu bar widget**
- Shows only the percentages the user chooses. Available: processor, memory, graphics, storage, battery.
- Default: processor, memory, battery. A button restores the defaults.

**Desktop widgets**
- Three sizes: small (one value), medium (four values), large (top seven apps).
- Not real time: the system limits each widget to a few dozen updates a day. They show a snapshot, not second-by-second values.

**Out of scope for version 1**
- Fan control, notifications and rules, a separate light theme, Intel Macs, per-app network if no stable data source is found.

## 4. Architecture

Three targets in one Xcode project:

| Target | Role |
|---|---|
| `MonitorCore` (Swift package) | Reading data, scheduling reads, data model, in-memory history |
| `MonitorApp` | Main window, menu bar widget, preferences |
| `MonitorWidgets` (WidgetKit extension) | Desktop widgets |

**Data flow**
1. Samplers (`Sampler`) read raw values from the system on a low-priority background thread.
2. The scheduler (`Scheduler`) decides what is read and how often, based on what is visible.
3. The state store (`Store`) holds the latest values and a short in-memory history (ring buffer, no disk writes).
4. The interface observes the store and redraws only what changed.
5. For widgets, the app writes a small snapshot to the App Group container and requests widget reloads sparingly.

**Sampling tiers**

| Tier | What it reads | When | Interval |
|---|---|---|---|
| Fast | Processor, memory, total network | Always, while anything is displayed | User's choice: 1, 2 or 5 s |
| Slow | Battery, storage, graphics | Always | 10–30 s |
| Sensors | Temperature, fans | Only if displayed | 5–10 s |
| Processes | App list and per-app details | Only while the window is visible | Same as the fast tier |

**Data sources to validate in phase 0**

| Data | Likely source | Stability |
|---|---|---|
| Processor, memory | Mach kernel interfaces | Public, stable |
| Processes: processor, memory, energy, threads | libproc | Public, stable |
| Battery | IOKit (power sources) | Public; battery temperature is no longer available this way on macOS 27 |
| Storage | Volume resource values | Public, stable |
| Total network | Network interface statistics | Public, stable |
| Graphics | IOKit performance statistics | Undocumented |
| Temperature, fans | SMC and HID sensors | Undocumented, can break between releases |
| Per-app network | No public API | High risk; candidate for deferral |

The exact call names are confirmed in phase 0, on the target macOS version, before anything is built on them.

## 5. Resource budget

Design targets, to be verified by measurement. These are estimates, not measured values.

| Mode | Processor (of one core) | Memory |
|---|---|---|
| Menu bar only | under 0.5% | under 50 MB |
| Window open | under 3% | under 90 MB |
| Window hidden, with pause | under 0.5% | under 70 MB |

**Implementation rules**
- No active timer for data nobody is looking at.
- Timers with tolerance, so the system can coalesce them with other wake-ups.
- The process list is read only while the window is visible.
- No continuous animations; redraw only when values change.
- Liquid Glass only on elements that rarely redraw; glass elements are grouped in a single container.
- History stays in memory; no periodic disk writes.
- Respect the system settings "Reduce Transparency" and "Reduce Motion".

**How it is measured**
- Instruments (Time Profiler, Allocations, Energy Log) and the Energy tab in Activity Monitor.
- Three fixed scenarios: 30 minutes in the menu bar only; 10 minutes with the window open; 30 minutes with the window hidden.
- The budget is checked at the end of phases 2, 3, 4 and 7. A phase does not close while it exceeds the budget.

## 6. Phases

Durations are indicative, for a single developer experienced in Swift.

| Phase | Content | Duration | Done when |
|---|---|---|---|
| 0. Setup and technical verification | Xcode project, the three targets, signing. Minimal prototypes for each data source in section 4. The distribution decision. | 1 week | Every data source has a result: works, works with limits, or does not work |
| 1. Sampling engine | Samplers for processor, memory, network, battery, storage. Tiered scheduler. State store with history. | 2 weeks | Values match Activity Monitor within 2 percentage points |
| 2. Menu bar widget | Chosen percentages, the panel with toggles, defaults, launch at login. | 1 week | Runs for 30 minutes within the menu bar budget |
| 3. Main window | Customizable bar, app list, details with percentage bars, history, actions, footprint card, pause when hidden. | 2–3 weeks | Every element of the C2 artboard works with real data, within budget |
| 4. Sensors and graphics | Temperature, fans, graphics usage. Fallback behavior when a source is missing. | 1–2 weeks | Values appear on the test Macs; a missing sensor does not break the interface |
| 5. Desktop widgets | WidgetKit extension, shared snapshot, the three sizes, content choice. | 1 week | Widgets update without exceeding the system's limit |
| 6. Preferences, languages, accessibility | Settings window, Romanian and English, VoiceOver, keyboard navigation, increased contrast. | 1 week | Every control is labeled and usable without a mouse |
| 7. Performance and stability | Measuring the three scenarios, optimizations, tests on several Mac models and macOS versions. | 1 week | The section 5 budget holds on every test machine |
| 8. Release | Developer ID signing, notarization, Sparkle, download page, privacy policy. | 1 week | A clean install on a new Mac passes Gatekeeper and receives an update |

Indicative total: 11–13 weeks.

The order is chosen so that something usable every day exists after phase 2: the menu bar widget.

## 7. Testing

- **Unit tests** for calculations: percentages, deltas between two samples, the ring buffer, value formatting.
- **Comparison tests**: the app's values against Activity Monitor and `top`, on the same machine at the same moment.
- **Endurance tests**: 24 hours in the menu bar, watching for memory growth.
- **Interface tests**: selecting an app, customizing the bar, the menu bar toggles, restoring defaults.
- **Machine matrix**: at least one MacBook Air and one MacBook Pro with Apple Silicon, on the minimum and on the newest macOS version.

## 8. Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Sensors have no public API | Temperature or fans disappear after a macOS update | Separate sensor layer with an "unavailable" fallback; test on every beta release |
| The process list is expensive | Budget exceeded with the window open | Read only while the window is visible; a separate, longer interval if needed |
| Per-app network has no stable source | The "Network" value in details cannot be shown | Deferred past v1; details keep processor, memory, energy |
| Choosing the App Store | Sensors and probably per-app details are lost | Decision made in phase 0, before phase 3 |
| Liquid Glass costs on redraw | Extra graphics cost | Opaque info bar; glass only on static buttons |
| Desktop widgets look "frozen" | Wrong expectations | Clear text with the time of the last update |

## 9. Next steps

1. Confirm the two open decisions: distribution and minimum macOS version.
2. Start phase 0 with the data source prototypes.
3. Update this plan after phase 0 with the confirmed sources and what drops out of version 1.

## Sources

- Apple, Human Interface Guidelines: Color, Typography, Materials
- Apple, "Keeping a widget up to date" (update limit for widgets)
- Apple, "Improving your app's rendering efficiency" (cost of redrawing under Liquid Glass)
- Apple, App Sandbox (Mac App Store requirement)
- Stats (exelban/stats), section on the cost of the sensor modules
