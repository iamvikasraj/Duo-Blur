# Duo-Blur — the iPad Duo Mini OS

**Everything built here follows the iPad Duo Mini OS.** This app emulates the
unreleased **iPhone Duo**, the foldable dual-display iPhone, as a small, self-contained
OS running inside an iPad. The iPad is only the host display. Every screen must read as
Duo system UI, never as an iPad app window.

## Rules for every new screen or app

- **The OS boots into `DuoRootView`** ([MyApp.swift](Duo-Blur/MyApp.swift)): the Duo
  home screen (`iPadDuoView`). Apps open from their home icon. Don't leave the app root
  swapped to a demo or test view. Preview new work with `#Preview`, or revert a
  temporary root swap before you finish.
- **Hide all iPad system chrome.** Every full-screen view needs
  `.ignoresSafeArea()`, `.statusBarHidden()`, and `.persistentSystemOverlays(.hidden)`.
  That covers the iPad status bar, the home indicator, and the iPadOS 26+ window resize
  handle. The Duo draws its own status bar (`Duo-StatusBar.swift`).
- **Keep `UIRequiresFullScreen = YES`.** It's what locks the app to landscape. Without it,
  iPadOS 27 ignores the landscape-only orientation setting and rotates the app to portrait,
  which crops the 1194×834 canvases. Its deprecation warning is expected. It doesn't hide
  the iPad chrome, so every screen still needs the modifiers above.
- **Dev and debug controls are Simulator-only.** Wrap them in
  `#if targetEnvironment(simulator)` so they never ship in the mini OS. Examples: Mail's
  fold toggle and its Figma overlay toggle.
- **Apps behave like Duo system apps.** Model new apps on Mail (`MailDuoView` in
  `Mail-Duo.swift`). Mail zooms open from its home icon, returns home with the top-left
  glass button or a left-edge swipe, and uses a trailing-edge vertical control bar.
- **Design to the Duo, not to iPad conventions.** Use the `iphone-duo` skill (Apple's
  "Designing for iPhone Duo" HIG) and the iOS 27 Liquid Glass design language. Take
  tokens from `DS` in [DesignSystem.swift](Duo-Blur/DesignSystem.swift) and layout from
  [docs/iOS27-Duo-Spec.md](docs/iOS27-Duo-Spec.md). Pull exact specs from Figma rather
  than eyeballing screenshots.
- **Build at native Duo size, then scale to the iPad.** Components are authored at the
  Duo's native size, for example `DuoAppTemplate` at 951×669. They scale to the iPad by
  height (834 / 669 ≈ 1.2466) with the aspect ratio preserved.

## Running

`./Scripts/run-sim.sh` builds and launches on the single pinned simulator: "iPad Pro 11
(27)", iOS 27, landscape. This Mac has no Simulator.app, so view the running app in the
Claude app's simulator panel.
