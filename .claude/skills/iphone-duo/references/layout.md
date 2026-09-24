# Layout foundations (what iPhone Duo builds on)

The Duo guidance rests on Apple's general **Layout** HIG
(https://developer.apple.com/design/human-interface-guidelines/layout, updated
2026-09-09). Only the parts that matter for building adaptive Duo layouts are
distilled here; the page's tvOS grids, visionOS, watchOS, and macOS specifics are
out of scope for iPhone Duo.

## Visual hierarchy
- **Order by importance in reading order** — top → bottom, leading → trailing. Put
  the most important items near the top and leading edge. Prefer standard components
  so right-to-left languages flip automatically.
- **Align, and use indentation for hierarchy.** People read aligned items as related
  and indented items as subordinate to what they follow — so alignment/indentation
  are how you *show* structure, not just decoration.
- **Group related items** with negative space, container shapes, or separators.
- **Progressive disclosure** — don't show everything at once; use disclosure, menus,
  nested/scrollable views to keep the surface calm.
- **Differentiate controls from content.** Use **Liquid Glass** for controls rather
  than a solid/semi-opaque slab; let a scroll edge effect elevate them over content.
  Extend full-screen background content **underneath** sidebars, toolbars, and tab
  bars. When a sidebar/inspector would cover an important part of a background image,
  use the **background extension effect** (`backgroundExtensionEffect()` /
  `UIBackgroundExtensionView`) — it **flips and blurs the image beneath the adjacent
  component** so the background appears to continue under it. (This mirror+blur is the
  same idea as frosting the folding leaf.)

## Adaptability
- Apps must adapt to **display sizes, orientation, window sizes, and multitasking**.
  Use SwiftUI / Auto Layout; respect system safe areas, margins, and guides.
- **Even an orientation-locked app must resize well** across devices and window sizes.
- **Support Dynamic Type.** Larger text may force horizontally-adjacent views to stack
  vertically, and rows to grow in height so text isn't clipped.
- **Scale background artwork to fill — never change its aspect ratio.** Windows can be
  very wide-and-short or tall-and-narrow, so artwork often has to extend well beyond a
  standard aspect ratio; scale to fill completely rather than letterbox/pillarbox.
- Preview across devices, size classes, localizations, and text sizes (Device Hub).

## Size classes — the model the Duo doc uses
Each axis (horizontal, vertical) is **compact** or **regular**. Horizontal =
narrow (compact) vs wide (regular); vertical = short (compact) vs tall (regular). The
system sets them from device type, window configuration, and multitasking state, so an
app can appear in any combination:

| | Compact height | Regular height |
|---|---|---|
| **Compact width** | narrow + short | narrow + tall |
| **Regular width** | wide + short | wide + tall |

- **Decide layout by size class, not device type or orientation.** Orientation/idiom
  don't tell you how much space you actually have; the size class does.
- **Consider every combination** — a landscape-only iPhone layout may waste the vertical
  space a resized iPad window offers, and vice-versa.
- **Keep functionality identical as size classes change**, but you may change how *much*
  is visible — e.g. swap a tab bar for a sidebar, or surface actions that were in an
  overflow menu, when more space appears. The **idiom stays constant** even as size
  classes change, so keep the layout recognizable for the platform.

**For iPhone Duo specifically:** the **outer display is compact width**, the **inner
display is regular width**, and every pose is just the layout expanding/contracting
between those two — which is why "build to resize with size classes and safe areas" (not
per-pose layouts) is the whole game.

## Guides & safe areas
- A **layout guide** is a rectangular region for positioning/aligning/spacing; the
  system provides standard margins and a readable text-width guide, and you can define
  custom ones (`UILayoutGuide` / `NSLayoutGuide`).
- A **safe area** is the region not covered by a hardware feature or a bar (toolbar,
  tab bar, status bar). Respect it so the Dynamic Island and other system UI never
  obstruct content or controls (`SafeAreaRegions`; on Duo also the reserved regions —
  see `references/hig.md`).

## iPhone Duo setup specifics (from "Prepare your app for iPhone Duo")

From the Tech Talk https://developer.apple.com/videos/play/tech-talks/111461. Concrete
facts for making an app resize correctly on iPhone Duo:

- **SDK behavior:** built pre-iOS-27 → the app uses the space left of the status
  bar/camera when closed, familiar size when open. iOS 27 SDK → extends left of the
  status bar on the inner display. **iOS 27.1 SDK → edge-to-edge, with nav/toolbar
  buttons laid out vertically under the status bar.** Preview with **Xcode 27.1 → the
  iPhone Duo simulator in Device Hub** (buttons to open/close/rotate/fold).
- **Size classes per display:**
  - **Outer** — like other iPhones: **portrait = regular height + compact width;
    landscape = compact height + compact width.**
  - **Inner** — the extra space makes it **regular width + regular height** (so you can
    show sidebars, etc.).
- **Don't branch on idiom or interface orientation** — the inner display doesn't honor
  supported orientations. Decide layout from **size classes**. Duo is a good reason to
  support landscape (people prop it up like a tent).
- **Avoid `UIScreen.main` / main-screen references** (ambiguous with two displays; being
  deprecated). Use the environment, trait collection, the scene's bounds, or the window
  scene's screen; e.g. `traitCollection.displayScale` instead of `UIScreen.main.scale`.
- **Match the screen corners** with the iOS 26 Concentricity APIs, updated for Duo:
  SwiftUI `ConcentricRectangle`, UIKit `UICornerConfiguration`.
- **Standard navigation adapts for free:** `NavigationSplitView`/`UISplitViewController`
  (collapse to a stack when closed; tiled + overlays when open) and `TabView`/
  `UITabBarController` (tabs go vertical). Opt into a **sidebar** on the inner display:
  SwiftUI `.defaultTabBarPlacement(.sidebar)`, UIKit `tabBarController.preferredPlacement
  = .sidebar`. Sheets/popovers/menus/alerts adapt per pose.
- **Safe areas & layout margins are asymmetric on Duo** (vertical buttons on one edge) —
  **handle each side independently; never assume opposite insets are equal.** Put
  interactive/foreground content inside the safe area; let background art extend past it
  (`ignoresSafeArea` / `view.bounds`).
- **Custom edge-to-edge UI / custom bars:** use `ReservedRegion` (SwiftUI) /
  `UIViewReservedRegion` (UIKit) to stay clear of system UI while maximizing space
  (details in `references/adaptive-layouts.md`).
- Xcode 27.1 ships an **App Resizability skill** (formerly the app-modernization skill,
  now covering SwiftUI + iPhone Duo) to audit adaptive-layout issues.
