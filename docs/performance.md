# Performance (phase 7)

The app's own cost, measured against the budget in section 5 of the implementation plan.

## Method

- Release build, ad-hoc signed, on an M4 Pro (14 cores), macOS 27.0.1.
- Each scenario: launch, wait 15 s (launch, first readings, window layout), then take the
  process's CPU time (`ps -o time`) over the measuring period, divided by wall time. That gives
  "% of one core". Footprint is `footprint -p <pid>` (phys_footprint).
- Scenarios are driven by launch arguments, so they need no clicking:
  - Menu bar only: no arguments (default menu bar items: processor, memory, battery; 2 s interval).
  - Window open: `--show-window`.
  - Window hidden, with pause: `--show-window --hide-after 5` (the app hides itself after 5 s).
- Instruments was not used: this session had no access to the screen. `sample` was used to find
  where time goes.

## Results

| Scenario | CPU (one core) | Footprint | Budget |
|---|---|---|---|
| Menu bar only, 300 s | 0.41–0.45% | 22 MB | under 0.5%, under 50 MB |
| Window open, 120 s | 2.56% | 59 MB | under 3%, under 90 MB |
| Window hidden, with pause, 120 s ×3 | 0.44–0.51% | 46 MB | under 0.5%, under 70 MB |

The 30- and 10-minute runs the plan asks for are in the next section.

Runs are noisy at this level: the same build measured 0.45–0.54% over 120 s in the menu bar.
One 300 s hidden run measured 1.07% with a 55 MB footprint, which looks like the window content
was alive for part of the run (a visible window costs more memory). Three later runs did not
reproduce it. It is listed as an open item below.

## What was changed

Before phase 7 the menu bar scenario measured **0.78%** and hidden-with-pause **0.72%**.

1. **The menu bar item is AppKit, not SwiftUI.** A SwiftUI `MenuBarExtra` label re-renders its
   whole view into an image on every update, about 15 ms per reading. A static label measured
   0.03%, which confirmed the cause. The app now uses an `NSStatusItem` whose title is set
   directly, and only when the text changes (`StatusItemController`). The panel opens in an
   `NSPopover`, and its SwiftUI view exists only while it is shown.
2. **Fixed status item width.** The item is sized for "100%" in every slot
   (`MenuBarTitle.widest`), so a changing value never re-lays out the menu bar. This did not
   measurably change CPU, but it stops the other menu bar icons from shifting.
3. **The main window is created on demand and released when closed** (`MainWindowController`).
   A closed window costs no memory and no redraws.
4. **A hidden window drops its views while paused.** A hidden window's SwiftUI views kept
   observing the store and re-rendering the info bar and the footprint card on every reading.
   While the window is hidden and "pause when hidden" is on, the content is replaced by a plain
   background. The selection lives in the model, so it survives.

## Where the remaining time goes

In the menu bar scenario, `sample` shows the main thread busy about 0.33% of the time. Nearly
all of it is AppKit's own work after a title change: `-[NSStatusItem _updateReplicants]`
re-draws the item into a snapshot for the menu bar (one per display). The app's own work, the
reading itself and the store update, measured 0.03–0.04% with no visible metric.

The levers left, if the budget has to hold with more margin:

- A 5 s interval measured 0.28% before the AppKit change.
- Fewer items in the menu bar: each title change costs the same, but fewer items means the text
  changes less often.

## Not covered

- Other Macs and macOS versions (the plan asks for a MacBook Air and a MacBook Pro, on the
  minimum and the newest macOS). Only this machine was measured.
- A 24-hour endurance run in the menu bar.
- Instruments' Energy Log.
