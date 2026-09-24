import SwiftUI

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            DuoRootView()
        }
    }
}

/// The apps the home screen opens, and where each icon sits on the home grid
/// (design coordinates), so every launch zooms out of its own icon.
enum DuoApp {
    case mail, notes, arrange

    var iconCenter: CGPoint {
        switch self {
        case .mail:    CGPoint(x: 627.5, y: 467.5)   // row 1, col 0
        case .notes:   CGPoint(x: 737.5, y: 467.5)   // row 1, col 1
        case .arrange: CGPoint(x: 848.5, y: 588.5)   // row 2, col 2
        }
    }
}

/// The Duo shell: the folding home screen, with an app opening on top when its icon
/// is tapped. The open mimics iOS's app-launch — the app grows out of its icon's
/// exact frame as an **opaque** rounded tile (its corner radius morphing from the
/// icon squircle to the full screen), while the home dims, blurs and scales back
/// behind it. It's opaque throughout, so the home never ghosts through the way a
/// cross-fade would. Closing reverses it back into the icon.
struct DuoRootView: View {
    // `openApp` mounts the app; `appProgress` drives the zoom 0 (at the icon)
    // → 1 (full screen). Splitting them lets the app mount at the icon, then animate.
    @State private var openApp: DuoApp?
    @State private var appProgress: CGFloat = 0

    private let design = CGSize(width: 1194, height: 834)
    private let iconSize: CGFloat = 75

    private var launch: Animation { .spring(response: 0.4, dampingFraction: 0.9) }

    var body: some View {
        GeometryReader { geo in
            // Map an icon's design-space frame onto the screen, matching the home's
            // cover-scale + centering.
            let coverScale = max(geo.size.width / design.width, geo.size.height / design.height)
            let originX = (geo.size.width - design.width * coverScale) / 2
            let originY = (geo.size.height - design.height * coverScale) / 2

            ZStack {
                // Home — recedes behind the opening app (dim + blur + scale back).
                iPadDuoView(onOpenMail: { open(.mail) }, onOpenNotes: { open(.notes) },
                            onOpenArrange: { open(.arrange) })
                    .scaleEffect(1 - 0.05 * appProgress)
                    .blur(radius: 4 * appProgress)
                    .overlay(Color.black.opacity(0.22 * appProgress).ignoresSafeArea())
                    .allowsHitTesting(openApp == nil)

                // The app — an opaque tile that zooms out of its icon.
                if let app = openApp {
                    appView(app)
                        .modifier(IconZoom(progress: appProgress,
                                           iconCenter: CGPoint(x: originX + app.iconCenter.x * coverScale,
                                                               y: originY + app.iconCenter.y * coverScale),
                                           iconSize: iconSize * coverScale,
                                           screen: geo.size))
                        .onAppear { withAnimation(launch) { appProgress = 1 } }
                        .zIndex(1)
                }
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder private func appView(_ app: DuoApp) -> some View {
        switch app {
        case .mail:    MailDuoView(onClose: close)
        case .notes:   NotesDuoView(onClose: close)
        case .arrange: ArrangementDuoView(onClose: close)
        }
    }

    private func open(_ app: DuoApp) { openApp = app }

    private func close() {
        withAnimation(launch) { appProgress = 0 } completion: { openApp = nil }
    }
}

/// Transforms a full-screen view into an opaque tile at `iconCenter`/`iconSize`
/// when `progress` is 0, growing to fill the screen at 1 — with the visible
/// corner radius morphing from the icon squircle to the screen's square corner.
private struct IconZoom: ViewModifier {
    var progress: CGFloat
    var iconCenter: CGPoint
    var iconSize: CGFloat
    var screen: CGSize

    func body(content: Content) -> some View {
        let s0 = iconSize / screen.width                 // tile scale at the icon
        let scale = s0 + (1 - s0) * progress
        let dx = (iconCenter.x - screen.width / 2) * (1 - progress)
        let dy = (iconCenter.y - screen.height / 2) * (1 - progress)
        // Keep the on-screen corner at the icon's squircle radius, easing to 0.
        // Divide by `scale` because the clip is applied before the scale.
        let visibleRadius = iconSize * 0.2237 * (1 - progress)
        let clipRadius = visibleRadius / max(scale, 0.0001)
        return content
            .clipShape(RoundedRectangle(cornerRadius: clipRadius, style: .continuous))
            .scaleEffect(scale)
            .offset(x: dx, y: dy)
    }
}

#Preview("Home") { DuoRootView() }
