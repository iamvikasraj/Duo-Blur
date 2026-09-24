import SwiftUI
import UIKit

/// iPad "Duo" — a home screen reimagined as the inner display of a book-fold
/// device. The home screen stays FLAT and intact; the "fold" is faked on the
/// screen SURFACE: a screen-space variable blur (iOS's own private
/// `CAFilter("variableBlur")`) plus a dark scrim frosts the left half and SWEEPS
/// from the outer edge toward the centre crease as the device tilts, so the
/// receding edge never reads as empty. It reaches the crease around ~45° and
/// then deepens, held at `maxFold`.
///
/// The fold is gyro-driven (see `MotionManager`). With no device motion — e.g.
/// in the Simulator — it rests flat at the clean, unfolded home screen.
///
/// The layout rebuilds a Figma reference: image widget cards, an app-icon grid,
/// a Liquid Glass sidebar, and a wallpaper. The icon and wallpaper artwork are
/// placeholders standing in for the real thing — swap in your own assets.
struct iPadDuoView: View {
    /// Called when the Mail app icon is tapped, so the shell can open Mail over
    /// the home screen. Defaults to a no-op for standalone previews.
    var onOpenMail: () -> Void = {}
    /// Called when the Notes app icon is tapped.
    var onOpenNotes: () -> Void = {}
    /// Called when the Primary/Secondary ("Arrange") icon is tapped.
    var onOpenArrange: () -> Void = {}

    private let design = CGSize(width: 1194, height: 834)

    // Grid geometry measured from the Figma render.
    private let colX: [CGFloat] = [590, 700, 811, 921]   // icon left edges
    private let rowY: [CGFloat] = [309, 430, 551, 672]    // icon top edges
    private let icon: CGFloat = 75

    // Rows of (label, hex) — solid tile colours sampled from the render.
    private let grid: [[(String, String)]] = [
        [("FaceTime", "62DE76"), ("Calendar", "C5C0B9"), ("App Store", "0088E5"), ("Camera", "D2CDCE")],
        [("Mail", "009DE7"),     ("Notes", "EACD2B"),    ("Clock", "EEECED"),     ("Maps", "00D458")],
        [("News", "F90058"),     ("Tv", "2C2E35"),       (ArrangeAppIcon.label, "302E68"), ("Photos", "EFEEEC")],
        [("Health", "FC0068"),   ("Wallet", "292A30"),   ("Siri", "91898A"),      ("Settings", "A29DA1")]
    ]

    /// Grid label → its art in the namespaced "Medium-icons" catalog group
    /// (the exported asset names are cased inconsistently). "Arrange" is drawn in
    /// code (`ArrangeAppIcon`); a label with no art falls back to its tile colour.
    private let mediumIcon: [String: String] = [
        "FaceTime": "Facetime", "Calendar": "Calendar", "App Store": "App Store", "Camera": "Camera",
        "Mail": "Mail",         "Notes": "Notes",       "Clock": "Clock",         "Maps": "maps",
        "News": "News",         "Tv": "tv",                                       "Photos": "photos",
        "Health": "health",     "Wallet": "wallet",     "Siri": "siri",           "Settings": "settings"
    ]

    // MARK: Fold state

    @State private var motion = MotionManager()

    // Baked-in tuning.
    private let maxBlur: Double = 90        // max variable-blur radius (pt) at full fold
    private let darkStrength: Double = 0.60 // max scrim opacity at the outer edge
    private let sweepAt: Double = 0.5       // fold fraction at which the frost front reaches centre (~45°)
    private let gridSlide: Double = 24      // how far the icon grid nudges right at full fold, pt
    private let leftFoldAngle: Double = 80  // left panel's fold about the crease at full fold, degrees (near-edge-on, ~78–80°)
    private let maxFold: Double = 0.85      // fold caps here and holds — blur/angle/dark freeze at the max-open look
    private let gyroGain: Double = -1.6     // gyro sensitivity + direction (signed): tilt → fold. Negative folds on the opposite tilt.

    var body: some View {
        GeometryReader { geo in
            // Fill the screen (cover), not fit — otherwise the 1194-wide canvas
            // letterboxes inside the 1210-wide 11" display, leaving a sharp gutter
            // beside the frosted edge. Cover trims a few px of bleed instead.
            let scale = max(geo.size.width / design.width, geo.size.height / design.height)
            ZStack {
                TimelineView(.animation) { _ in
                    let fold = currentFold()
                    foldedCanvas(fold: fold)
                        .frame(width: design.width, height: design.height)
                        .scaleEffect(scale)
                        .frame(width: geo.size.width, height: geo.size.height)
                }
                .allowsHitTesting(false)   // visuals don't capture touches

                // The one interactive layer: transparent hit targets over the
                // app icons that open something — Mail (row 1, col 0), Notes (row 1,
                // col 1) and Arrange (row 2, col 2).
                launchTarget("Mail", col: 0, row: 1, scale: scale, in: geo.size, action: onOpenMail)
                launchTarget("Notes", col: 1, row: 1, scale: scale, in: geo.size, action: onOpenNotes)
                launchTarget(ArrangeAppIcon.label, col: 2, row: 2, scale: scale, in: geo.size,
                             action: onOpenArrange)
            }
        }
        .background(.black)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { motion.start(); UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { motion.stop(); UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: Fold assembly

    /// The home screen stays flat and intact; the fold is told on the SCREEN
    /// SURFACE. The screen splits at the centre crease: the LEFT panel half-folds
    /// away while the RIGHT stays flat. A screen-space variable blur + dark scrim
    /// (clipped to the left half) frosts the folding panel and sweeps toward the
    /// crease; the right-hand group (widgets + grid) nudges right. `fold` is 0
    /// (open, sharp) … 1 (fully folded).
    private func foldedCanvas(fold: Double) -> some View {
        let f = min(max(fold, 0), maxFold)   // cap the fold so it maxes at the 85% look and holds
        let slide = CGFloat(gridSlide) * CGFloat(f)   // the icon grid nudges right with the fold
        let angle = leftFoldAngle * f                 // the left panel's half-fold
        return ZStack(alignment: .topLeading) {
            // Dim, out-of-focus backdrop so the area the left panel vacates as it
            // folds never reads as pure black.
            Wallpaper()
                .frame(width: design.width, height: design.height)
                .blur(radius: 60, opaque: true)
                .overlay(Color.black.opacity(0.45))

            // Split at the centre crease: the LEFT panel half-folds away about
            // the crease; the RIGHT panel stays flat, facing the viewer.
            HStack(spacing: 0) {
                leaf(.left, gridShiftX: slide)
                    .rotation3DEffect(.degrees(-angle), axis: (x: 0, y: 1, z: 0),
                                      anchor: .trailing, perspective: 0.55)
                leaf(.right, gridShiftX: slide)
            }
            .frame(width: design.width, height: design.height)

            // Screen-surface frost + scrim over the folded (left) panel.
            FoldFrost(fold: f, size: design, maxBlur: maxBlur,
                      darkStrength: darkStrength, sweepAt: sweepAt)
        }
        .frame(width: design.width, height: design.height, alignment: .topLeading)
    }

    private enum Leaf { case left, right }

    /// Half of the home screen, clipped at the centre crease. Rendered from the
    /// full canvas so the halves line up seamlessly when the fold is flat.
    private func leaf(_ side: Leaf, gridShiftX: CGFloat) -> some View {
        canvas(gridShiftX: gridShiftX)
            .frame(width: design.width / 2, height: design.height,
                   alignment: side == .left ? .leading : .trailing)
            .clipped()
    }

    // MARK: Fold source

    /// Fold amount 0…1, driven by the gyro. Rests at 0 — the clean, unfolded home
    /// screen — when no device motion is available (e.g. in the Simulator).
    private func currentFold() -> Double {
        motion.isUsingGyro ? gyroFold() : 0
    }

    /// Gyro-driven fold for the LANDSCAPE iPad. Screen-space roll maps to the
    /// device's LONG axis (`gy`). The two landscape orientations are mirror
    /// images, so `landscapeLeft` flips the sign; `gyroGain` (signed) sets overall
    /// sensitivity and direction. A small deadzone keeps a level iPad unfolded.
    private func gyroFold() -> Double {
        let roll = (interfaceOrientation == .landscapeLeft) ? -motion.gy : motion.gy
        return min(max(roll * gyroGain - 0.03, 0), 1)
    }

    private var interfaceOrientation: UIInterfaceOrientation {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.effectiveGeometry.interfaceOrientation ?? .landscapeRight
    }

    /// Maps a point in the 1194×834 design canvas to a screen point, matching the
    /// cover-scale + centering the visuals use — so an overlay lands exactly over
    /// its icon regardless of display size.
    private func screenPoint(x: CGFloat, y: CGFloat, scale: CGFloat, in size: CGSize) -> CGPoint {
        let originX = (size.width - design.width * scale) / 2
        let originY = (size.height - design.height * scale) / 2
        return CGPoint(x: originX + x * scale, y: originY + y * scale)
    }

    /// The home screen. `gridShiftX` nudges the RIGHT-hand group — the Weather
    /// and Find My widgets plus the app icon grid — to the right together; the
    /// left widgets (Music, Calendar) and everything else stay put.
    private func canvas(gridShiftX: CGFloat = 0) -> some View {
        ZStack(alignment: .topLeading) {
            Wallpaper().frame(width: design.width, height: design.height)

            // Left-panel widgets — hold (they fold with the left panel).
            imageWidget("music",    x: 90,  y: 66,  w: 420, h: 198, radius: 30, label: "Music")
            imageWidget("Calendar", x: 90,  y: 308, w: 420, h: 444, radius: 34, label: "Calendar")

            // Right-hand group — the two top widgets + the app icon grid —
            // nudges right together with the fold.
            ZStack(alignment: .topLeading) {
                imageWidget("weather", x: 584, y: 66, w: 200, h: 198, radius: 30, label: "Weather")
                imageWidget("find my", x: 804, y: 66, w: 200, h: 198, radius: 30, label: "Find My")
                ForEach(0..<grid.count, id: \.self) { r in
                    ForEach(0..<grid[r].count, id: \.self) { c in
                        appTile(grid[r][c].0, hex: grid[r][c].1, x: colX[c], y: rowY[r])
                    }
                }
            }
            .frame(width: design.width, height: design.height, alignment: .topLeading)
            .offset(x: gridShiftX)   // the right-hand group nudges right as the fold deepens

            // Dock + chrome ------------------------------------------------
            statusGlyph
            dock
            searchButton
        }
        .frame(width: design.width, height: design.height, alignment: .topLeading)
    }

    // MARK: Widgets

    /// A widget rendered from a user-provided image, clipped to a rounded card
    /// with a caption underneath.
    private func imageWidget(_ name: String, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat,
                             radius: CGFloat, label: String) -> some View {
        Image(name)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .position(x: x + w / 2, y: y + h / 2)
            .overlay(caption(label, cx: x + w / 2, cy: y + h + 14))
    }

    private func caption(_ text: String, cx: CGFloat, cy: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .regular))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.3), radius: 2)
            .position(x: cx, y: cy)
    }

    // MARK: App icons

    /// A catalog image sized to `size` and masked to the iOS squircle, with the
    /// standard tile shadow — shared by the app grid and the sidebar dock.
    private func maskedIcon(_ asset: String, size: CGFloat) -> some View {
        Image(asset)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
    }

    /// A hit target over an app icon, positioned in design space and scaled to match
    /// the canvas. It's a bit larger than the tile so it stays over the icon as the
    /// grid nudges right with the fold.
    private func launchTarget(_ label: String, col: Int, row: Int, scale: CGFloat, in size: CGSize,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Color.clear
                .frame(width: 104 * scale, height: 104 * scale)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(screenPoint(x: colX[col] + icon / 2, y: rowY[row] + icon / 2,
                              scale: scale, in: size))
        .accessibilityLabel(label)
    }

    private func appTile(_ label: String, hex: String, x: CGFloat, y: CGFloat) -> some View {
        // Icon art from the namespaced "Medium-icons" group (see `mediumIcon` for
        // the label → asset map). A label without art falls back to the sampled
        // tile colour.
        let center = CGPoint(x: x + icon / 2, y: y + icon / 2)
        let asset = mediumIcon[label].map { "Medium-icons/\($0)" }
        return Group {
            if label == ArrangeAppIcon.label {
                ArrangeAppIcon(size: icon).position(center)
            } else if let asset, UIImage(named: asset) != nil {
                maskedIcon(asset, size: icon).position(center)
            } else {
                RoundedRectangle(cornerRadius: icon * 0.2237, style: .continuous)
                    .fill(Color(hex: hex))
                    .frame(width: icon, height: icon)
                    .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
                    .position(center)
            }
            caption(label, cx: center.x, cy: y + icon + 15)
        }
    }

    // MARK: Dock

    private var dock: some View {
        // Sidebar app icons (Phone, Safari, Messages, Music) from the namespaced
        // Medium-icons/Sidebar group, each 57×57 and masked to the iOS squircle.
        // Content sits INSIDE the Liquid Glass, positioned by centre.
        let icons = ["call", "safari", "message", "music"]
        return VStack(spacing: 19) {
            ForEach(icons, id: \.self) { name in
                maskedIcon("Medium-icons/\(name)", size: 57)
            }
        }
        .padding(14)
        .liquidGlass(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .position(x: 1132, y: 429.5)
    }

    // MARK: Chrome (status glyph + search circle)

    private var statusGlyph: some View {
        // The reserved-region live clock, shared with Mail (and anywhere else) via
        // `DuoStatusBar` so the status bar is one consistent element across screens.
        DuoStatusBar().position(x: 1137, y: 86)
    }

    private var searchButton: some View {
        Image(systemName: "magnifyingglass")
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(.white.opacity(0.9))
            .frame(width: 56, height: 56)
            .liquidGlass(Circle())
            .position(x: 1133, y: 774)
    }

}

// MARK: - Wallpaper

private struct Wallpaper: View {
    var body: some View {
        Image("iPhone-Duo-wallpaper-Apple-dark")
            .resizable()
            .aspectRatio(contentMode: .fill)
            .clipped()
    }
}

// MARK: - Fold frost

/// The fold, told on the screen surface: a variable blur + dark scrim over one
/// half of the screen, heaviest at that half's outer edge and sweeping toward the
/// centre crease as `fold` grows (0 = sharp … 1). Shared by the home and Mail so
/// every fold frosts the same way. `edge` picks the folding half.
struct FoldFrost: View {
    var fold: Double
    var edge: HorizontalEdge = .leading
    var size: CGSize
    var maxBlur: Double = 90        // variable-blur radius (pt) at full fold
    var darkStrength: Double = 0.60 // scrim opacity at the outer edge
    var sweepAt: Double = 0.5       // fold fraction at which the front reaches the crease (~45°)

    var body: some View {
        let f = max(fold, 0)
        let bite = pow(f, 0.4)   // front-loaded attack
        let front = CGFloat(min(f / max(sweepAt, 0.05), 1) * 0.5)   // 0.5 = the full half-width
        let radius = CGFloat(maxBlur * bite)
        let dark = darkStrength * bite
        let fromRight = edge == .trailing
        ZStack(alignment: fromRight ? .topTrailing : .topLeading) {
            // Clipped to its half so the flat half is never under the effect layer.
            // Omitted at rest. `front` is a full-width fraction, so it doubles to
            // the half-width view's space.
            if radius > 0.5 {
                VariableBlur(maxBlurRadius: radius, front: min(front * 2, 1), fromRight: fromRight)
                    .frame(width: size.width / 2, height: size.height)
            }

            // Dark scrim over the frosted band, heaviest at the outer edge.
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(dark), location: 0),
                    .init(color: .black.opacity(dark * 0.55), location: front * 0.55),
                    .init(color: .clear, location: max(front, 0.001))
                ],
                startPoint: fromRight ? .trailing : .leading,
                endPoint: fromRight ? .leading : .trailing
            )
        }
        .frame(width: size.width, height: size.height,
               alignment: fromRight ? .topTrailing : .topLeading)
        .allowsHitTesting(false)
    }
}

// MARK: - Screen-space variable blur

/// A SwiftUI wrapper over UIKit's variable (progressive) blur — the same
/// private `CAFilter("variableBlur")` iOS uses for its own gradient blurs (the
/// frost behind the status bar, nav bars, the keyboard). It frosts its BACKDROP
/// (whatever sits behind it in the ZStack). The blur is full `maxBlurRadius` at
/// the LEFT edge and tapers to sharp by `front` (0 … 1 across the width), so
/// moving `front` sweeps the frost horizontally across the screen.
struct VariableBlur: UIViewRepresentable {
    var maxBlurRadius: CGFloat
    var front: CGFloat
    var fromRight: Bool = false   // mirror the ramp so the frost is heaviest on the RIGHT edge

    func makeUIView(context: Context) -> VariableBlurUIView { VariableBlurUIView() }

    func updateUIView(_ view: VariableBlurUIView, context: Context) {
        view.update(maxBlurRadius: maxBlurRadius, mask: Self.mask(front: front, fromRight: fromRight))
    }

    /// A white ramp whose ALPHA (what `variableBlur` reads) is opaque = full blur
    /// at the free edge and fades to transparent = sharp by `front`. Two rows,
    /// stretched over the layer → a purely horizontal sweep. `fromRight` mirrors
    /// it so the heavy edge is the right instead of the left.
    static func mask(front: CGFloat, fromRight: Bool = false, width: Int = 512) -> CGImage? {
        let f = Double(min(max(front, 0.004), 1))
        let height = 2
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for x in 0..<width {
            let t = Double(x) / Double(width - 1)
            let u = fromRight ? (1 - t) : t   // distance from the heavy (free) edge
            // Heavy at the free edge, easing to 0 at the front; powered for a soft tail.
            let a = u < f ? pow(1 - u / f, 1.6) : 0
            let v = UInt8(max(0, min(1, a)) * 255)   // premultiplied white → RGB == A
            for y in 0..<height {
                let i = (y * width + x) * 4
                bytes[i] = v; bytes[i + 1] = v; bytes[i + 2] = v; bytes[i + 3] = v
            }
        }
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: cs,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true,
                       intent: .defaultIntent)
    }
}

/// UIVisualEffectView whose backdrop layer carries the variable-blur filter.
final class VariableBlurUIView: UIVisualEffectView {
    private var lastRadius: CGFloat = 0
    private var lastMask: CGImage?

    init() {
        super.init(effect: UIBlurEffect(style: .regular))
        // Drop the tint/vibrancy the effect adds — we want only the blur.
        subviews.dropFirst().forEach { $0.alpha = 0 }
        isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func update(maxBlurRadius: CGFloat, mask: CGImage?) {
        lastRadius = maxBlurRadius
        lastMask = mask
        applyFilter()
    }

    // The system can drop `layer.filters` when the view changes windows — reassert.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        applyFilter()
    }

    private func applyFilter() {
        guard let backdrop = subviews.first?.layer, let mask = lastMask else { return }
        guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type,
              let filter = filterClass
                .perform(NSSelectorFromString("filterWithType:"), with: "variableBlur")?
                .takeUnretainedValue() as? NSObject
        else { return }
        filter.setValue(NSNumber(value: Double(lastRadius)), forKey: "inputRadius")
        filter.setValue(mask, forKey: "inputMaskImage")
        filter.setValue(true, forKey: "inputNormalizeEdges")
        backdrop.filters = [filter]
    }
}

// MARK: - Liquid Glass helper

extension View {
    /// Applies iOS 26 Liquid Glass in the given shape, falling back to a
    /// material on older systems.
    @ViewBuilder
    func liquidGlass<S: Shape>(_ shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }
}

// MARK: - Hex color helper

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0; Scanner(string: s).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF) / 255
        let g = Double((v >> 8) & 0xFF) / 255
        let b = Double(v & 0xFF) / 255
        self = Color(red: r, green: g, blue: b)
    }
}

#Preview {
    iPadDuoView()
}
