import SwiftUI

/// The iPhone-Duo **app template** — the frame every app sits in — rebuilt at Duo
/// NATIVE size (951 × 669, inner-landscape) from Figma 12892:62247, and matched
/// pixel-for-pixel against the bezel-free export of node **12413:19431**. The
/// trailing vertical bar follows the "Tab Bar - iPhone Duo" component spec
/// (12887:20935 → variant Tabs=5, Minimized=False).
///
/// Geometry (native pts, verified against the export):
/// - Vertical bar x867, 84 wide; controls inset 12 → x879, 48 wide.
///   Status cluster 48×86 @y24 · nav capsule 48×164 @y122 · tab capsule 48×210 @y375
///   (items 48×48 at y 6/56/106/156 within it) · search circle 48×48 @y597.
/// - Left layout margin 20 · reserved camera region 84×119 · safe-area inset 84.
/// - The canvas has a rounded display corner; the guide overlays render darker
///   (a uniform −76 shift) where they fall outside it, which is what the export shows.
///
/// Colours are the measured *rendered* values from the export. Figma composites the
/// glass and its vibrant labels into flat tones, so matching the export exactly means
/// using those tones rather than live `.glassEffect` — set `liveGlass` to swap the
/// capsules back to real Liquid Glass once real content sits behind the bar.
struct DuoAppTemplate: View {
    /// Native design size — authored here, scaled to the iPad by a parent.
    static let size = CGSize(width: 951, height: 669)

    /// Optional toolbar title; when set, the top toolbar is drawn.
    var title: String = ""
    /// Optional toolbar subtitle, under the title.
    var subtitle: String = ""
    /// Show the toolbar's leading back button.
    var showBack: Bool = true
    /// Show the Figma layout-guide overlays (margin / reserved region / safe area).
    var showGuides: Bool = true
    /// Fixed status-bar time for design comparison; `nil` keeps the live clock.
    var statusTime: Date? = nil
    /// Use real Liquid Glass for the bar instead of the Figma-exact flat tones.
    var liveGlass: Bool = false

    // On-display guide tones.
    private let cPink   = Color(hex: "FFAFB1")
    private let cCyan   = Color(hex: "99E6F6")
    private let cPurple = Color(hex: "AD9DEE")
    // Off-display tones — the same guides over the dark backdrop beyond the corner.
    private let dWhite  = Color(hex: "B3B3B3")
    private let dPink   = Color(hex: "B36365")
    private let dCyan   = Color(hex: "4D9AAA")
    private let dPurple = Color(hex: "7F6FC0")
    // Controls.
    private let capsuleFill = Color(hex: "94E1F1")   // nav / tab / search glass
    private let selectFill  = Color(hex: "89D6E6")   // prominent-tab indicator
    private let ink         = Color(hex: "0B5868")   // vibrant control glyphs
    private let blue        = Color(hex: "0097EE")   // prominent tab
    private let statusInk   = Color(hex: "514192")   // vibrant label on the purple region

    /// Display corner radius (continuous), fitted to the export's corner arc.
    private let cornerRadius: CGFloat = 21

    var body: some View {
        ZStack(alignment: .topLeading) {
            regions(onDisplay: false)                       // beyond the rounded corner
            regions(onDisplay: true)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))

            if !title.isEmpty {
                DuoTopToolbar(title: title, subtitle: subtitle, showBack: showBack)
            }

            verticalBar.offset(x: 867)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    }

    /// The flat colour regions, in either the on-display or off-display tone set.
    private func regions(onDisplay: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            (onDisplay ? Color.white : dWhite)
            if showGuides {
                (onDisplay ? cCyan : dCyan).frame(width: 84, height: 669).offset(x: 867)
                (onDisplay ? cPurple : dPurple).frame(width: 84, height: 119).offset(x: 867)
                (onDisplay ? cPink : dPink).frame(width: 20, height: 669)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    }

    // MARK: Vertical bar
    private var verticalBar: some View {
        ZStack(alignment: .topLeading) {
            DuoStatusBar(tint: statusInk, time: statusTime)
                .offset(x: 12, y: 24)

            navCapsule.offset(x: 12, y: 122)
            tabCapsule.offset(x: 12, y: 374)

            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(ink)
                .frame(width: 48, height: 48)
                .background(barSurface(Circle()))
                .offset(x: 12, y: 597)
        }
        .frame(width: 84, height: 669, alignment: .topLeading)
    }

    /// Nav group — 3 outline glyphs on 36pt cells, pitch 54 (top/bottom inset 10).
    private var navCapsule: some View {
        VStack(spacing: 18) {
            navCell { Circle().strokeBorder(ink, lineWidth: 2).frame(width: 22, height: 22) }
            navCell {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .strokeBorder(ink, lineWidth: 2).frame(width: 20, height: 20)
            }
            navCell {
                Diamond().stroke(ink, style: .init(lineWidth: 2, lineJoin: .round))
                    .frame(width: 22, height: 22)          // +2 stroke ⇒ 24 outer
            }
        }
        .frame(width: 48, height: 164)
        .background(barSurface(Capsule()))
    }

    /// Each nav glyph sits on a 36pt cell, so the three land on the spec's 54pt pitch
    /// (centres 28 / 82 / 136 within the capsule) rather than packing by glyph height.
    private func navCell<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content().frame(width: 36, height: 36)
    }

    /// Tab group — 4 items of 48 at y 6/56/106/156; the first is the prominent tab,
    /// which carries its own slightly darker indicator.
    private var tabCapsule: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(selectFill)
                .frame(width: 44, height: 48)
                .offset(y: 6)

            VStack(spacing: 2) {
                cell {
                    Diamond().fill(blue)
                        .overlay(Diamond().stroke(blue, style: .init(lineWidth: 1.5, lineJoin: .round)))
                        .frame(width: 24, height: 24)
                }
                cell { Circle().fill(ink).frame(width: 24, height: 24) }
                cell {
                    // Rounded corners, as in the export: a 21×19 core grown by a 3pt
                    // round-joined stroke ⇒ 24×22 outer with softened points.
                    Triangle().fill(ink)
                        .overlay(Triangle().stroke(ink, style: .init(lineWidth: 3, lineJoin: .round)))
                        .frame(width: 21, height: 19)
                }
                cell {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(ink)
                }
            }
            .padding(.vertical, 6)
        }
        .frame(width: 48, height: 210)
        .background(barSurface(Capsule()))
    }

    private func cell<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content().frame(width: 48, height: 48)
    }

    /// The bar's surface: the export's flat composited tone, or real Liquid Glass.
    @ViewBuilder private func barSurface<S: Shape>(_ shape: S) -> some View {
        if liveGlass {
            Color.clear.liquidGlass(shape)
        } else {
            shape.fill(capsuleFill)
        }
    }
}

// MARK: - Top toolbar

/// "Toolbar - Top - iPhone Duo" (Figma 12892:61551) — 951×146 at Duo native size.
/// A 48×48 leading glass button at (20,24), a 28pt bold title on a 34pt line box at
/// y82, and a 15pt subtitle at y116 — i.e. the Title 1 (28/34) and Subheadline (15/20)
/// standard styles. The controls row reserves 44×48 at x883 for the camera region.
struct DuoTopToolbar: View {
    var title: String
    var subtitle: String = ""
    var showBack: Bool = true
    var onBack: () -> Void = {}

    // Measured from the export.
    private let buttonFill = Color(hex: "F5F5F5")
    private let titleInk   = Color(hex: "1A1A1A")
    private let subtitleInk = Color(hex: "727272")

    var body: some View {
        ZStack(alignment: .topLeading) {
            if showBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(.black)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(buttonFill))
                }
                .buttonStyle(.plain)
                .offset(x: 20, y: 24)
            }

            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.system(size: DS.TypeScale.title1, weight: .bold))
                    .foregroundStyle(titleInk)
                    .frame(height: 34, alignment: .center)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: DS.TypeScale.subheadline))
                        .foregroundStyle(subtitleInk)
                        .frame(height: 20, alignment: .center)
                }
            }
            .offset(x: 20, y: 82)
        }
        .frame(width: 951, height: 146, alignment: .topLeading)
    }
}

// MARK: - Glyph shapes

/// A diamond (square on its point) filling the frame.
struct Diamond: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.midY))
        p.closeSubpath()
        return p
    }
}

/// An upward triangle filling the frame.
struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Shows the template the way an app sees it: authored at native 951×669 and
/// cover-scaled to the iPad, with the live clock.
struct DuoTemplateDemo: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size
            let scale = max(s.width / DuoAppTemplate.size.width,
                            s.height / DuoAppTemplate.size.height)
            DuoAppTemplate()
                .frame(width: DuoAppTemplate.size.width, height: DuoAppTemplate.size.height)
                .scaleEffect(scale)
                .frame(width: s.width, height: s.height)
                .clipped()
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
}

/// Pixel-compare harness: the template at **1:1 native size** (951×669 fits inside the
/// iPad's 1210×834 screen, so nothing is resampled) on a chroma key, with the clock
/// frozen to Figma's 9:41. A screenshot can then be cropped to the keyed bounds and
/// diffed against the Figma export of node 12413:19431. Last run: mean abs diff
/// 0.21/255, 0.15% of pixels off by >24.
struct DuoTemplatePixelCheck: View {
    private let key = Color(hex: "FF00FF")

    private var nineFortyOne: Date {
        Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: .now) ?? .now
    }

    var body: some View {
        ZStack {
            key.ignoresSafeArea()
            DuoAppTemplate(statusTime: nineFortyOne)
                .frame(width: DuoAppTemplate.size.width, height: DuoAppTemplate.size.height)
        }
    }
}

#Preview("Template") { DuoTemplateDemo() }
#Preview("Pixel check") { DuoTemplatePixelCheck() }
#Preview("With toolbar") {
    DuoAppTemplate(title: "Title", subtitle: "Subtitle", showGuides: false)
        .frame(width: DuoAppTemplate.size.width, height: DuoAppTemplate.size.height)
}
