# iPhone Duo — diagram reference

Official HIG figures from *Designing for iPhone Duo*, saved in
`assets/diagrams/`. Each entry says what the figure establishes — read the PNG
when you need the exact geometry. Colors/labels are Apple's.

## Device geometry
- **`device-layout-outer.png`** — Outer display is **portrait** (taller than wide).
  **Camera top-right corner**; **hinge on the leading (left) edge**.
- **`device-layout-inner.png`** — Inner display is **landscape** (wider than tall).
  **Camera top-right**; the **hinge/crease is a vertical band down the middle,
  slightly right of center** (not dead-center).

## Reserved regions
- **`safe-area-outer-camera.png`** — Outer display: the one reserved region is the
  **outer camera**, top-right corner.
- **`safe-area-inner-camera.png`** — Inner display: **two** reserved regions — the
  **inner camera** (top-right, only when active) and the **folding region** (a
  vertical band down the middle, slightly right of center). Keep content clear of
  both; grids should use an even column count so nothing lands in the fold.

## Poses
- **`poses.png`** — The six poses, left→right: closed single panel (portrait) ·
  tent/propped · flat landscape · book (open "V") · flat portrait · partially-folded
  landscape (trapezoid). Support them via size classes, not per-pose layouts.

## Vertical controls (the signature rail) — matches our build
- **`tab-bar-toolbar-layout.png`** — Trailing-edge stack, **top → bottom**:
  **Dynamic Island → status bar (9:41 + Wi-Fi) → toolbar group (Back `<`, ellipsis) →
  [gap] → tab bar (glass capsule of tabs) → detached search circle**. This is the
  canonical vertical rail our home + Mail already emulate.
- **`multitasking.png`** — Split View: two apps, each with its controls on its **own
  outer edge** (left app → far-left rail, right app → far-right rail incl. the status
  bar); the hinge/grabber sits in the center between them.
- **`compact-layout-tab-bar.png`** — Compression, **navigation-focused**: keep the
  full **tab bar**, collapse toolbar items into an **overflow (…)** at top.
- **`compact-layout-toolbar.png`** — Compression, **task-focused**: keep the full
  **toolbar items**, **minimize the tab bar** to a single control.

## Two-pane content
- **`pane-controls.png`** — Mail on the inner display, panes tinted: **leading pane
  (list)** has its controls at the **top of the pane** (sidebar toggle + filter/ellipsis
  group), because they act on the *list*; **trailing pane (email)** has its controls on
  the **trailing edge** (status, compose, reply/reply-all/forward, trash, folder).
  Locate controls with the content they affect. (This figure is effectively our
  `MailDuoView`.)
- **`view-layout-split.png`** — **Split arrangement**: Primary (leading, ~50%) beside
  Secondary (trailing, ~50%), status top-right. Matches `ArrangementDuoView`'s split
  state.
- **`view-layout-overlay.png`** — **Overlay arrangement**: the **Secondary fills the
  whole display** and the **Primary is a smaller, bottom-centered floating card** over
  it — *not* a width collapse. "Collapse the secondary" hides the secondary layer.

## Fold adaptation (split panes rebalance)
- **`notes-sidebar-open.png`** — **Fully open**: leading pane (note **list**) is
  **narrower** than the trailing pane (the **note**).
- **`notes-sidebar-folded.png`** — **Partially folded**: the two panes become
  **equal width (~50/50)** so each stays clearly visible around the fold. So folding
  **rebalances** the split (list widens toward parity) rather than collapsing a pane —
  the key behavior for a gyro-driven fold.

## Full-width interfaces
- **`calculator-full-screen.png`** — iPhone 16 portrait (**4 columns × 5 rows**) vs
  iPhone Duo outer (**5 columns × 4 rows**). Wider/shorter display → more columns,
  fewer rows, full-width with no side bars. Reflow the grid; don't letterbox.
