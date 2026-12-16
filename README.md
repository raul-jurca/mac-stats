<p align="center">
  <img src="MonitorIcons/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" alt="Mac Stats icon">
</p>

<h1 align="center">Mac Stats</h1>

<p align="center">
  A small system monitor for Apple silicon Macs.<br>
  Processor, memory and battery in your menu bar, and a window that shows which apps are using your Mac.
</p>

<p align="center">
  <a href="https://github.com/raul-jurca/mac-stats/releases/latest"><b>Download the latest version</b></a>
  · macOS 26 or later · Apple silicon · English and Romanian
</p>

![The Mac Stats window: an info bar at the top, the list of apps by impact on the left, and details for the selected app on the right](docs/images/window.png)

<sub>Screenshots use sample data.</sub>

## What it does

- **Menu bar:** processor, memory, graphics, storage and battery at a glance. You choose which ones to show.
- **Apps by impact:** every running app, with its helper processes counted together, sorted by processor and memory use. Search by name, or sort by name or usage in either direction.
- **App details:** processor, memory, energy and disk use, plus a chart of recent processor use.
- **Actions:** force quit an app, or show it in Finder.
- **Sensors:** temperature and fan speed, on Macs that report them.
- **Light:** it reads only what is on screen, and shows its own processor and memory use in the window.

## Install

1. Download the `.dmg` from [Releases](https://github.com/raul-jurca/mac-stats/releases/latest) and open it.
2. Drag **Mac Stats** to **Applications**, then open it from there.
3. macOS says it "could not verify" the app, because this build is not signed with an Apple Developer ID. Click **Done**.
4. Go to **System Settings → Privacy & Security**, scroll down to **Security**, and click **Open Anyway** next to "Mac Stats was blocked".
5. Confirm, and the app opens. You do this once per version.

Mac Stats has no Dock icon until you open its window. Look for it in the menu bar, at the top right of the screen.

## Using Mac Stats

### Menu bar

<img src="docs/images/menubar-panel.png" width="320" align="right" alt="The menu bar panel, with a switch for each value">

Click the values in the menu bar to open the panel.

- **Switches** choose which values the menu bar shows. The default is processor, memory and battery. If you turn them all off, the app's icon stays so you can still open the panel.
- **Restore defaults** goes back to the default values.
- **Open Monitor…** opens the main window.
- **Settings…** opens the settings.
- **Open at login** starts Mac Stats when you log in.
- **Quit Mac Stats** closes the app completely.

<br clear="right">

### Main window

- **Info bar** (top): live values for the whole Mac. Click **Customize** to choose from processor, memory, graphics, temperature, battery, network, storage and fans.
- **App list** (left): the first 30 apps, with the highest impact on top. **Show all** lists the rest. Click an app, or use the ↑ and ↓ keys, to see its details.
- **Search apps** shows only the apps whose name contains what you type. Capitals and accents don't matter.
- **Name** and **Usage** sort the list. Click the same button again to reverse the order; the arrow shows the direction. Usage is the app's total impact: its processor and memory use combined. Mac Stats remembers the order you choose.
- **App details** (right): the percentages are shares of the whole Mac for processor and memory, and shares of all apps for energy and disk.
- **Force Quit** asks first, then ends the app right away. Unsaved changes are lost. It is switched off for parts of macOS and for Mac Stats itself.
- **Show in Finder** opens the folder the app is in.
- **Monitor footprint** (bottom left): what Mac Stats itself is using.

**Why does Activity Monitor show a bigger number?** Mac Stats shows an app's processor use as a share of the whole Mac. Activity Monitor counts one core as 100%, so on a 10-core Mac, 5% here is 50% there.

### Settings

| Setting | What it does | Default |
|---|---|---|
| Open at login | Starts Mac Stats when you log in | Off |
| Update interval | How often values refresh: 1, 2 or 5 seconds. Longer is lighter. | 5 s |
| Pause when the window is hidden | Stops updating the window while you can't see it | On |
| Menu Bar tab | Values shown in the menu bar | Processor, memory, battery |
| Info Bar tab | Values shown at the top of the window | Processor, memory, graphics, temperature, battery |

Mac Stats follows your Mac's language, in English or Romanian. To change it for this app only, use **System Settings → General → Language & Region → Applications**.

### Uninstall

Turn off **Open at login**, choose **Quit Mac Stats** in the panel, then move the app from Applications to the Trash.

## How light is it?

Measured on an M4 Pro, as a share of **one** processor core. [docs/performance.md](docs/performance.md) has the method and all the runs.

| | Processor | Memory |
|---|---|---|
| Menu bar only, every 5 s (default), 5 minutes | 0.28% | 20 MB |
| Menu bar only, every 2 s, 30 minutes | 0.5% | 21 MB, rising to 46 MB |
| Window open, every 2 s, 80–100 seconds | 3–4% | about 170 MB |

Expect about 20–50 MB in the menu bar over time. The window costs more, but only while it is open. For the lowest use, keep the 5 s interval and close the window when you are done.

## Known limits

- **Desktop widgets show no data** in the current download. They need a build signed with an Apple Developer ID.
- **No automatic updates.** Check [Releases](https://github.com/raul-jurca/mac-stats/releases) for new versions.
- **Hiding the app (⌘H) sometimes doesn't pause the window.** It then uses about 1% of a core instead of 0.5%. Closing the window avoids it.
- **Some values depend on the Mac.** A Mac without a battery or fans shows "Not available" for them.

## Privacy

Mac Stats has no accounts and no analytics, and your readings stay on your Mac. The only network feature is checking for updates, which is switched off in the current download.

## Build it yourself

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate          # creates MacStats.xcodeproj

# Ad-hoc signed. These builds need the hardened runtime off, or macOS refuses the embedded
# Sparkle framework.
xcodebuild -project MacStats.xcodeproj -scheme MonitorApp -configuration Release -derivedDataPath build \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual ENABLE_HARDENED_RUNTIME=NO build
open "build/Build/Products/Release/Mac Stats.app"
```

<details>
<summary>Tests, tools and project layout</summary>

```sh
cd MonitorCore
swift test                                   # unit and live-sampler tests
swift build -c release
.build/release/monitor-probe                 # which data sources work on this Mac, and what each read costs
.build/release/monitor-probe --sensors       # every temperature sensor the SMC exposes
.build/release/monitor-probe --engine 30     # scheduler cost in three scenarios
cd ..
scripts/screenshots.sh                       # renders the images above, with sample data
DRY_RUN=1 scripts/release/release.sh 1.0.0   # unsigned DMG; signed releases: docs/release.md
```

| Path | What |
|---|---|
| `MonitorCore/` | Swift package: samplers, scheduler, observable store, in-memory history |
| `MonitorApp/` | The app: menu bar item and panel, main window, settings, Sparkle updater |
| `MonitorWidgets/` | Desktop widgets (small, medium, large) |
| `MonitorIcons/` | App icon and interface icons |
| `scripts/` | Release script, Sparkle key setup, screenshots |
| `site/` | Download page and privacy policy |
| `docs/` | Data source results, performance measurements, release steps |
| `project.yml` | XcodeGen definition of the Xcode project |

The original plan is in [implementation-plan.md](implementation-plan.md).

</details>
