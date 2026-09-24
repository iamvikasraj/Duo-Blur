---
name: iphone-duo
description: >-
  Apple's Human Interface Guidelines for Designing for iPhone Duo — the foldable,
  dual-display iPhone (inner + outer display, center hinge, a camera in each).
  Use this whenever designing or building UI for iPhone Duo or any foldable /
  dual-display layout: vertical (side) toolbars and tab bars, split or overlay
  arrangement views, reserved regions (front cameras and the fold), device poses,
  and adaptive layouts that must resize across the two displays. Trigger it even
  when the user doesn't say "iPhone Duo" by name but is emulating a foldable,
  moving controls to the trailing edge, adapting a layout to a fold/crease, or
  building a split/overlay two-pane view that reshapes as the device folds.
  Covers anatomy, poses, dynamic layouts, reserved regions, split views,
  arrangement views (split & overlay), and the vertical-controls pattern.
---

# Designing for iPhone Duo

iPhone Duo is a foldable iPhone with **two displays** (inner + outer), a **center
hinge**, and a **front-facing camera in each display**. The goal is one continuous
experience as the device opens, closes, and is held in different poses. You're
still designing for iPhone and iOS patterns still apply — but three things change:
**controls move to the vertical (trailing) edge**, **the layout must resize
fluidly**, and **reserved regions (the cameras and the fold) carve into the usable
area**.

## The one rule that prevents most mistakes

**Build to resize, not to fixed sizes.** Use size classes, layout margins, and
safe-area insets; never hard-code a width or branch on a specific display. The
**outer display is a compact-width layout**; the **inner display is regular-width**.
Every pose is just that layout expanding or contracting between those two states —
so don't design a bespoke layout per pose, and don't reinvent the app when it
resizes. Let the existing layout expand into the space it's given. If you use
standard system components, most of this happens automatically and you only refine.

## Anatomy & poses

- **Outer display** (device closed): wider and shorter than a normal iPhone, so the
  system puts toolbars/tab bars on the **side** to preserve vertical space for
  content.
- **Inner display** (device open): controls **stay on the side in landscape** so the
  experience is continuous with the outer display at the same vertical height. In
  **portrait** there's enough height to keep standard **horizontal** bars.
- **Poses**: partially folded like a book, flat on a surface, standing on its edges.
  Support them with size classes, not per-pose layouts. (Xcode's **Device Hub**
  previews the poses.)
- **Keep functionality and element state identical** across displays and poses.
  Controls may overflow and content may move or resize, but the same actions and
  content must stay reachable however the device is held. You may surface **one
  extra level of hierarchy** on the larger inner display when it genuinely helps —
  e.g. Mail shows a list *or* an email when closed, and **both side by side** when
  open.

## Reserved regions — plan around them

Beyond normal safe areas, three regions carve into the display. Content avoids them;
components adapt to them (think iPad window controls).

1. **Outer front camera** — always present, in the corner, vertically aligned with
   the side controls; expands into the **Dynamic Island** for Live Activities. When
   controls are on the side, the system arranges around it automatically.
2. **Inner front camera** — only present **while the camera is active**; the UI moves
   aside to reveal it, and it's hidden otherwise.
3. **The folding region** — conditional on how the device is held. When partially
   open it **divides the inner display into usable regions and excludes the center**
   as the display folds.

Many components (alerts, context menus, sheets, split views) adapt automatically.
For **custom** content, use **`ReservedRegion` (SwiftUI)** / **`UIView.ReservedRegion`
(UIKit)** to keep important elements clear of these regions. In grid layouts, prefer
an **even number of columns** so content divides cleanly around the fold. **Avoid
extreme rearrangement as the device folds** — move only what's necessary to keep
things visible and tappable; controls that jump around are hard to find and track.

## Two-pane layouts: split views & arrangement views

- **Split view** (`NavigationSplitView` / `UISplitViewController`): expands on the
  inner display and collapses to a single pane on the outer display — the same
  regular↔compact adaptation as elsewhere on iPhone. Built from standard components,
  it adjusts pane width and margins to the fold automatically. Notes' list + note is
  the canonical example.
- **Arrangement view** (`ArrangementView` / `UIArrangementViewController`): a
  container holding a **primary** and a **secondary** view, arranged by size,
  orientation, and reserved regions. Two kinds:
  - **Split arrangement** — divides its area between the two views. Splits
    **horizontally** when it's wider than tall, **vertically** when taller than wide.
    You can limit which axes it uses. (Mirrors an `HStack`/`VStack`.)
  - **Overlay arrangement** — layers primary over secondary. When **partially
    folded**, the two move to occupy each side; otherwise the primary sits atop the
    secondary. You can **collapse the secondary** when you don't want it to appear.
    (Mirrors a `ZStack`.)
- **Keep navigation OUTSIDE arrangement views.** An arrangement view lays out content
  but doesn't handle navigation — place `NavigationSplitView` / tab views *around* it,
  never inside it.

## Vertical controls (the signature pattern)

Toolbars, tab bars, and navigation controls that normally sit at the top/bottom move
to the **side**, preserving vertical space and keeping controls hardware-aligned and
within reach. **Exception:** the **inner display in portrait** keeps standard
horizontal bars. The vertical axis carries the Dynamic Island, the status bar, the
toolbar (including nav buttons), and the tab bar. With **Split View multitasking**,
each app puts its controls on its **own outer edge** (left app → controls on the
left). Because they stay hardware-aligned, they hold position relative to the camera
and stay on the same side in right-to-left languages.

Rules that keep it feeling native:

- **Placement order, top → down:** primary navigation (**Back/Close**) → prominent
  actions (**Done**) → a **system-provided gap** → the remaining toolbar/bottom-bar
  groups in their original groupings. Preserves familiar navigation while keeping key
  actions reachable.
- **Account for asymmetry** — controls hug one edge, so content space is lopsided; use
  safe areas so controls never cover content, including the *other* app's controls in
  Split View.
- **Keep relative positions consistent across poses** so people don't relearn where
  actions live as they fold/unfold.
- **Prioritize frequently-used items.** Items overflow **bottom → top**; assign
  visibility priority (whole groups first, then individual items) so key actions
  (Compose, New Note) and status/badge items stay visible longest.
  (`ToolbarItemVisibilityPriority` / `UIBarButtonItemVisibilityPriority`.)
- **Group with `ToolbarItemGroup` / `UIBarButtonItemGroup`** — groups self-space and
  adapt to available space; don't add manual fixed spacing.
- **Keep controls near their content.** Controls that affect a non-trailing area
  (e.g. Mail's list filters) stay with that area, not on the trailing edge —
  proximity makes the relationship clear.
- **Give every non-text item a title *and* a symbol** — the system picks the right
  representation and uses the title in overflow menus. **Minimize text-only buttons**;
  they force a horizontal bar, so prefer a symbol wherever one works.
- **Compression** — when space is tight, preserve either the toolbar or the tab bar
  based on the experience: navigation-focused → overflow the toolbar, keep the tab bar
  (the default); task-focused → minimize the tab bar, keep the toolbar actions central
  to the task. (`ToolbarVerticalCompressionBehavior` / `UIVerticalBarCompressionBehavior`.)
- **Use the system overflow menu.** Move app-specific overflow into the system menu so
  everything's in one place; reserve the **ellipsis** for overflow and give other
  menus a distinct symbol. (`ToolbarOverflowMenu` / `additionalOverflowItems`.)
- **Don't override default bar placement.** The vertical axis is a core Duo pattern;
  familiar positions make the app instantly learnable and reinforce the platform.
- **Full-width interfaces are fine** when bars aren't needed — immersive, non-scrolling
  views (Calculator uses the full width) — as long as nothing conflicts with the
  Dynamic Island or status bar. You can mix: a full-width background/header with inset
  scrollable content.

## Games

Lock to portrait or landscape if you like, but **fill the screen** as the pose
changes and keep text/control sizes consistent when resizing. **Prefer changing the
aspect ratio over letterboxing/pillarboxing**; if you can't avoid bars, fill the
padding with artwork so it still feels full-screen.

## Quick "which one" guide

- Two views side-by-side or stacked, no navigation → **split arrangement**.
- Two layered views, secondary optional → **overlay arrangement** (collapse the secondary).
- Master/detail with navigation → **split view**, with navigation *around* it.
- Custom content near a camera or the fold → **ReservedRegion**.
- Controls → let the system place them on the vertical axis; **refine, don't relocate**.

## Full guideline text, diagrams & developer APIs

- `references/hig.md` — the complete guideline text (every best-practice callout in
  Apple's exact wording), reserved-region and arrangement details, and the full
  SwiftUI/UIKit API cross-reference. Read it for precise wording or the exact API.
- `references/vertical-bars.md` — the toolbar/tab-bar **API set** for the vertical axis
  (from "Raise the bar"): `axisBehavior`, placement (`.cancellationAction` /
  `.topBarPinnedTrailing`), `toolbarVerticalCompressionBehavior`, `ToolbarOverflowMenu`,
  `visibilityPriority`, `toolbarVerticalEdge` detection, opt-out, `.badge`, and the
  shared-bar-region rules. Read it when building or refining the vertical rail in code.
- `references/diagrams.md` — a catalog of Apple's official figures (saved in
  `assets/diagrams/`) with the geometry each one establishes: the vertical-rail stack
  order, reserved-region positions, split vs. overlay arrangement, the leading/trailing
  pane control placement, and how split panes **rebalance to ~50/50 as the device
  folds**. Read it (and open the PNGs) when you need the visual layout, not just words.
- `references/layout.md` — the general **Layout** foundation the Duo guidance builds on:
  visual hierarchy (reading order, alignment/indentation, differentiate controls with
  Liquid Glass + the flip-and-blur **background extension effect**), adaptability
  (resize gracefully, Dynamic Type, scale artwork to fill), the **size-class model**
  (compact/regular; outer = compact width, inner = regular width), and safe areas /
  layout guides. Read it for the resize/size-class fundamentals underneath everything.
  Also carries the **"Prepare your app" setup specifics** — exact per-display size
  classes, asymmetric safe areas/margins, `UIScreen.main` avoidance, Concentricity
  corner APIs, standard-nav/sidebar adaptation, and the App Resizability skill.
- `references/adaptive-layouts.md` — the arrangement/region deep-dive (Apple's Tech Talk):
  the **displacement** design pattern (move existing elements off the fold by purpose/pose),
  the **Reserved Region API** (division vs occlusion regions, active/inactive,
  `reservedRegions(kind:options:)`), and **Arrangements** (`ArrangementView` /
  `UIArrangementViewController`; split rebalances to 50/50 when folded, `.axes()` limiting,
  single-view fallback; overlay + `overlayArrangementZIndex`; split-vs-overlay choosing;
  iOS 27.1). Read it for the two-pane fold behavior and the exact APIs.
- `references/hinge-and-scenes.md` — the *behavior/API* side (from Apple's Tech Talk):
  the **hinge API** (`onHingeChange` / `UIHingeInteraction`: status `closed/partiallyOpen/
  fullyOpen` + continuous `angle`) that drives the Home Screen's hinge-angle **zoom**,
  the hinge-is-for-effects-not-layout rule, Split View **multiscene** behavior (outer
  display can't spawn windows; `UIWindowSceneActivationAction`), and **scene accessories**
  (`CameraCaptureAccessory` — outer-display UI during capture). Read it when building the
  runtime fold interaction or multi-display features.
