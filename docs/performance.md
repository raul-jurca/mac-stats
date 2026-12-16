# Performance (phase 7)

The app's own cost, measured against the budget in section 5 of the implementation plan.

## Method

- Release build, ad-hoc signed, on an M4 Pro (14 cores), macOS 27.0.1.
- Each scenario: launch, wait 15 s (launch, first readings, window layout), then take the
  process's CPU time (`ps -o time`) over the measuring period, divided by wall time. That gives
  "% of one core". Footprint is `footprint -p <pid>` (phys_footprint).
- Scenarios are driven by launch arguments, so they need no clicking:
  - Menu bar only: no arguments (default menu bar items: processor, memory, battery; the 2 s
    interval up to the long runs below, then the new 5 s default).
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

## Long runs (the plan's scenario lengths)

Release build at commit 6d8704c (after the final review fixes), same method.

| Scenario | CPU (one core) | Footprint, start → end | Budget |
|---|---|---|---|
| Menu bar only, 30 min | 0.505% | 21 MB → 46 MB | under 0.5%, under 50 MB |
| Window open, 10 min | 1.53% | 171 MB → 50 MB | under 3%, under 90 MB |
| Window hidden, with pause, 30 min | 0.515% | 47 MB → 53 MB | under 0.5%, under 70 MB |

**Memory in the menu bar is not a leak, but it is close to the budget.** A 25-minute trace of
the footprint, read every minute: 22 MB for the first 8 minutes, a single step to 39 MB around
minute 9, then 36–37 MB, flat, to the end. `leaks` reports 26 KB, all of it three connections
inside Apple's AppIntents framework made once at launch. A heap comparison over 10 minutes
shows the growth is in ColorSync colour-conversion tables (`CMMParaCurveTag::MakeInvertedTRC`,
about 7 MB), which AppKit creates when it draws the status item into its menu bar snapshot.
What triggers the step at minute 9 was not found. The 30-minute run ended at 46 MB, so the
headroom under 50 MB is small.

**The window's 171 MB is a launch peak.** It was read 15 s after the window opened, while the
first layout and the process list were being built; it settles to 50 MB. A peak this high is
over the 90 MB budget if the budget is read as a maximum rather than a steady state.

**CPU sits at the 0.5% line** in the menu bar and hidden scenarios at the 2 s interval: see
"Where the remaining time goes". This is why the default became 5 s (next section).

## Default interval: 5 s

The default update interval is now 5 s; 1 s and 2 s stay in Settings. Saved preferences keep
the user's own choice. Release build, 300 s each:

| Scenario | CPU (one core) | Footprint, start → end | Budget |
|---|---|---|---|
| Menu bar only | 0.283% | 20 MB → 20 MB | under 0.5%, under 50 MB |
| Window hidden, with pause | 1.080% | 65 MB → 65 MB | under 0.5%, under 70 MB |

The menu bar now has room inside its budget. The hidden run is the intermittent failure
described above (1.07% before, now 1.08%): it reproduces in about one long hidden run in three,
with a footprint that suggests the window's views are alive, which means the app is not
paused while hidden. Five 40 s runs right after it were all hidden and paused (0.15–0.70%,
about 40 MB). The cause is not found yet; see "Not covered".

The short runs above are noisy at this level: the same build measured 0.45–0.54% over 120 s in
the menu bar.
One 300 s hidden run measured 1.07% with a 55 MB footprint, which looks like the window content
was alive for part of the run (a visible window costs more memory). Three later runs did not
reproduce it. It is listed as an open item below.

## App list sorting and search (16 December 2026)

Window open, 2 s interval, 80–100 s runs starting 15 s after launch, about 770 processes. All
builds were measured in the same session, so compare them with each other, not with the runs above.

| Build and order | CPU (one core) | Footprint |
|---|---|---|
| v1.0.0 before sorting (build 31) | 3.73%, 3.77%, 3.86% | 170–172 MB |
| By usage | 3.67%, 3.77%, 4.26%, 5.11% | 172–175 MB |
| By name, first version | 5.76%, 6.48% | 167–168 MB |
| By usage, after the fix | 3.67% | 173 MB |
| By name, after the fix | 3.20% | 165 MB |

Sorting by name was not the cost: it took 17 ms in 20 s of samples. 374 of the main thread's 620
busy samples were `NSHostingView.updateWindowContentSizeExtremaIfNecessary`: the hosting
controller measured the whole content again after each layout change to derive the window's minimum
size, which the window already sets itself. `sizingOptions = []` turns that off.

Two more runs after the fix measured 1.04% (usage) and 0.61% (name) at 47–50 MB. They are left
out of the table: the window was probably covered, so not drawn. The 10-minute run above (1.53%,
ending at 50 MB) may have the same explanation. **With the window really visible, these runs are
over the 3% and 90 MB budgets, before and after this change.** This is an open item.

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

- The visible window's cost and footprint over budget (3.2–3.9%, about 170 MB in short runs).
- What causes the menu bar footprint step around minute 9, and the window's launch peak.
- Hidden with pause intermittently not pausing (1.07% and 1.08% runs, about one long run in
  three); cause not found.
- Other Macs and macOS versions (the plan asks for a MacBook Air and a MacBook Pro, on the
  minimum and the newest macOS). Only this machine was measured.
- A 24-hour endurance run in the menu bar.
- Instruments' Energy Log.
