# Monitor icon set (concept A · Bars)

## Contents

| Folder | What it holds |
|---|---|
| `Assets.xcassets/AppIcon.appiconset` | App icon as PNG in all ten macOS sizes (16 to 512 pt, 1x and 2x), with `Contents.json` |
| `Assets.xcassets/menu-bar-icon.imageset` | Menu bar icon, 18 pt, vector, template image |
| `Assets.xcassets/glyph-*.imageset` | 16 interface icons, 24 pt, vector, template images |
| `IconComposer/bars-layer.svg` | The three bars alone on a transparent 1024 px canvas, as a foreground layer for Icon Composer |
| `Sources` | Every icon as a standalone SVG |

## Using it in Xcode

1. Drag the image sets from `Assets.xcassets` into your project's asset catalog, or add this catalog to the target.
2. Template images take the color of their context. In SwiftUI: `Image("glyph-processor")`.
3. For the menu bar: `Image("menu-bar-icon")` as the label of the menu bar extra.

## App icon notes

- The PNG set follows the classic macOS layout: an 824 px rounded square centered on a 1024 px canvas. No drop shadow is baked in.
- The 16 px and 32 px files use a simplified drawing (`Sources/AppIcon-small.svg`) with thicker bars aligned to the pixel grid.
- For a Liquid Glass icon on macOS 26 and later, build an Icon Composer file: background color `#2C2C2E`, foreground layer `IconComposer/bars-layer.svg`. Apple's documentation says an Icon Composer file added to the project replaces the asset catalog app icon, so use one or the other.

## Colors

| Use | Value |
|---|---|
| Icon background | `#2C2C2E` |
| Bar track | `#48484A` |
| Blue bar | `#0091FF` |
| Green bar | `#30D158` |
| Orange bar | `#FF9230` |
