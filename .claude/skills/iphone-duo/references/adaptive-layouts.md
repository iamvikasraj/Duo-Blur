# Adaptive layouts — displacement, reserved-region APIs & arrangements

From the Apple Tech Talk **"Strike a pose with adaptive layouts on iPhone Duo"**
(https://developer.apple.com/videos/play/tech-talks/111463). This is the deep-dive the
hinge talk defers to for *layout* ("for layout, use the arrangement and region APIs").
System arrangements ship in **iOS 27.1**.

## Displacement (a design pattern)

**Displacement** adjusts the *frame* of existing elements based on available space, to
keep content visible, reachable, and unobstructed when the device is partially folded.
You're **moving / resizing / reorganizing what's already there — not adding or removing
functionality.** A photo spread across a book's spine stops reading as one image; app
content and controls that span the fold behave the same, so displace them off the crease.

- **A centered element (device open) moves to a region that supports its purpose after
  the fold.** Scope can be a single button, a container, or a larger layout chunk.
- **Match scope to content.** Move an element alone if it can adapt independently; move
  related elements **together** to preserve their relationship (e.g. a photo's context
  menu aligns *with* the photo around the fold). Avoid excessive movement — moving
  something far from its source weakens the visual relationship.
- **Scrolling content does NOT displace** — articles, feeds, documents, lists already
  adapt through scrolling; relocating them interrupts continuity.
- **Purpose + pose decide the destination:**
  - *Book-fold:* alerts move to the **trailing** side (closer to where the experience
    continues on the outer display as it closes).
  - *Propped on a table:* **top region** = content that reads well at a distance (an
    alert); **bottom region** = interactive controls (media controls — a stabler touch
    surface).
  - *Search* stays over the view it searches, adapting width/position as the device folds.
- **Contextual, lightweight surfaces** (action sheets, alerts, menus, popovers) — the
  system automatically repositions them around reserved regions; just keep them fully
  visible.
- **Split view** (Reminders): the system keeps both columns visible by adjusting width →
  an **even 50/50 split** when folded. **Grid** (Fitness): preserve the outer margins but
  **increase spacing around the hinge** so each cell stays within its region.

## Reserved Region API

Two kinds of region:
- **Division** — divides an area into smaller areas. **The fold is a division region.**
  Active only when folded; when flat it's **inactive with width 0**.
- **Occlusion** — occludes a small frame within your bounds. **The FaceTime (inner)
  camera is an occlusion region.** Active only when the camera is active.

Query with the region **`frame`**; by default only *active* regions return — pass
`includeInactive` to also get inactive ones (useful for high-level decisions, e.g. prefer
even column counts whenever a division region exists, active or not).

```swift
// SwiftUI — from a GeometryReader / onGeometryChange proxy
GeometryReader { proxy in
    let fold      = proxy.reservedRegions(kind: .division)
    let foldAny   = proxy.reservedRegions(kind: .division, options: .includeInactive)
    let cameraOcc = proxy.reservedRegions(kind: .occlusion)
    let frames    = fold.map(\.frame)
}
```
```swift
// UIKit
let regions = view.reservedRegions(kind: .division)
let frames  = regions.map(\.frame)
```

## Arrangements — the two-view layout container

An **arrangement** is a layout container (between navigation containers and content
containers) that arranges a **primary** and **secondary** view by rules — a function of
**inputs → outputs**:
- Inputs: horizontal & vertical **size class**, **aspect ratio** (w/h), **active division
  regions**.
- Outputs: **whether to show a view at all**, and if shown, **its frame**.

```swift
// SwiftUI
NavigationStack {
    ArrangementView {
        PlayerView()            // primary
    } secondary: {
        UpNextView()            // secondary
    }
    .arrangementViewStyle(.split)          // default; or .overlay
}
```
```swift
// UIKit
let arrangementVC = UIArrangementViewController()
let nav = UINavigationController(rootViewController: arrangementVC)
arrangementVC.setViewController(playerVC, for: .primary)
arrangementVC.setViewController(upNextVC, for: .secondary)
arrangementVC.updateArrangement(.split.axes(.horizontal))
```

### Split style
Splits its bounds between primary & secondary — **horizontally when wider than tall,
vertically when taller than wide**. Restrict with `.split.axes(.horizontal)` (or
`.vertical`). **If it can't split along its primary axis, it shows a single view** (e.g.
a tall view limited to horizontal split shows only the primary). Folded, the split
**rebalances toward an even 50/50** so both stay visible (the Reminders/Notes behavior).

### Overlay style
Prefers stacking content **above/below**; unfolded it layers primary over secondary.
**Folded, it places primary & secondary side by side** (more breathing room). Read
`overlayArrangementZIndex` to swap collapsed/expanded versions as it folds:

```swift
struct UpNextView: View {
    @Environment(\.overlayArrangementZIndex) private var zIndex: Int
    var minimization: UpNextMinimization { zIndex > 0 ? .collapsed : .expanded }
    // UIKit: arrangementVC.state(for: .primary)?.zIndex
}
```

### Choosing split vs overlay
- **Follow existing patterns:** HStack/VStack-like → **split**; ZStack-like → **overlay**.
- No existing pattern: **overlay** when there's a clear **foreground/background** relation
  (e.g. Accessibility Reader — controls over scrollable content, OK to partially obscure);
  **split** when it's **main–detail** and neither view may be obscured (e.g. Podcasts
  now-playing + transcript). Podcasts folded also **keeps the now-playing view constrained
  to the leading region** (not centered) so controls stay reachable; taller-than-wide → no
  split, transcript shown inline.

### When NOT to use an ArrangementView
- Arrangements don't provide navigation — **don't put `NavigationSplitView`/nav containers
  inside** one (keep navigation around it).
- **Don't put an ArrangementView inside a scrollable container** (`List`, `ScrollView`).

## Audit checklist (Apple's)
1. Audit **centered layouts** → can it be two-column, or which displacement pattern fits?
2. Lean on **standard containers/presentations** for free adaptation.
3. Custom horizontal-split / overlay layouts → adopt **ArrangementView**.
4. High-priority **manually laid-out controls** → adopt **ReservedRegions** for your own
   displacement.

> **For Duo-Blur:** our `ArrangementDuoView` is exactly a **split** arrangement, and the
> "fold should move panes toward 50/50" behavior we deduced from the Notes diagrams is the
> split style's documented folded behavior. Emulating on iPad, the gyro `fold` stands in
> for the fold's active division region.
