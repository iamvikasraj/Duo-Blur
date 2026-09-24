# Vertical bars — the toolbar/tab-bar API set

From the Apple Tech Talk **"Raise the bar with iPhone Duo"**
(https://developer.apple.com/videos/play/tech-talks/111462). This is the API companion
to the HIG "vertical controls" section (`hig.md` §8) — how the system moves bars to the
side and how to control it. On the vertical axis, **bars have a fixed width and flexible
height** (the inverse of horizontal bars).

## Opt in
Rebuild against the latest SDK and use **container-provided bars** — SwiftUI `.toolbar`
inside `NavigationStack`/`NavigationSplitView`; UIKit `UINavigationController` /
`UITabBarController`. Custom `UIToolbar`/`UINavigationBar` don't get the treatment.

## Item axis behavior
Whether an item lays out vertically or stays horizontal:
```swift
// SwiftUI
ToolbarItem { SelectOrDoneButton() }.axisBehavior(.horizontalOnly)   // keep horizontal
ToolbarItem { CompassView() }.axisBehavior(.verticalPreferred)       // allow vertical
// UIKit
item.axisBehavior = .horizontalOnly   // or .verticalPreferred
```
- **Text-only items stay horizontal by default; symbol items go vertical.** Prefer
  symbols on the vertical axis (fixed width). Give every non-text item a title *and* a
  symbol so the system can pick a representation.
- **Badge** (iOS 26+) turns a text+symbol item symbol-only: SwiftUI `.badge(7)`, UIKit
  `item.badge = .count(7)`.
- Flexible spacers collapse to zero height vertically; **keyboard accessory bars do NOT
  move to the vertical axis.**

## Placement order (top → down)
Primary navigation (Back/Close) → prominent actions (Done) → a system gap → remaining
groups:
```swift
// SwiftUI
.toolbar {
    ToolbarItem(placement: .cancellationAction) { CloseButton() }        // top
    ToolbarItem(placement: .topBarPinnedTrailing) { DoneButton() }       // prominent
}
// UIKit
navigationItem.leftItemsSupplementBackButton = false
navigationItem.leadingItemGroups   = [ /* nav */ ]
navigationItem.pinnedTrailingGroup = UIBarButtonItemGroup(/* prominent */)
```

## Compression — toolbar vs tab bar
When space is tight, choose which survives (navigation-focused keeps the tab bar and
overflows the toolbar = default; task-focused keeps the toolbar):
```swift
// SwiftUI
.toolbarVerticalCompressionBehavior(.prefersToolbarItems)
// UIKit
navigationItem.verticalBarCompressionBehavior = .prefersBarItems
```

## Overflow — use the system menu
Consolidate your app's overflow into the system menu; reserve the ellipsis for overflow:
```swift
// SwiftUI
.toolbar { ToolbarOverflowMenu { Button("Scan"){}; Button("Connect"){} } }
// UIKit
navigationItem.additionalOverflowItems =
    UIDeferredMenuElement { $0(self.persistentOverflowItems()) }
```
Items overflow **bottom → top** by default; steer the order with **visibility priority**
(whole groups first, then items):
```swift
// SwiftUI
ToolbarItem { Button(…){} }.visibilityPriority(.high)
// UIKit
item.visibilityPriority = .high
```

## Detect / opt out
```swift
// Detect a vertical bar at runtime
// SwiftUI:  @Environment(\.toolbarVerticalEdge) var edge
// UIKit:    traitCollection.verticalBarEdge

// Opt out (keep bars horizontal — do this rarely; the vertical axis is a core pattern)
// SwiftUI:  NavigationStack { ContentView().toolbarVerticalBehavior(.disabled) }
// UIKit:    override var preferredVerticalBarBehavior: UIVerticalBarBehavior { .disabled }
```

## Shared bar region rules
- In a **split view, only the detail column** participates in the vertical bar region;
  other columns keep horizontal bars. Locate list-affecting controls with the leading
  pane (see `diagrams.md` `pane-controls`).
- **Inspectors** don't get their own vertical bar when expanded.
- **Sheets:** outer display lays buttons vertically if a toolbar exists; inner display
  centers them (horizontal) unless repositioned.
- **RTL:** the bar stays on the same *hardware* side; content adapts around it.

## What's new beyond the HIG
The HIG describes the *design* (placement order, minimize text, overflow, compression).
This talk adds the *APIs*: `axisBehavior`, `visibilityPriority`,
`toolbarVerticalCompressionBehavior` / `verticalBarCompressionBehavior`,
`ToolbarOverflowMenu` / `additionalOverflowItems`, `toolbarVerticalEdge` /
`verticalBarEdge`, and `toolbarVerticalBehavior(.disabled)` / `preferredVerticalBarBehavior`.
