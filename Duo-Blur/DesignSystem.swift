import SwiftUI

/// Design tokens for the iOS / iPadOS 27 **iPhone Duo** UI, taken verbatim from
/// the Figma UI kit (file `df6HrKQt8npjGiFRdxielY`) so every Duo app view stays
/// consistent instead of re-guessing values:
///
/// - **Colors** — the dark system palette (Figma "Colors", node 5707:28659).
/// - **Materials** — Liquid Glass, Regular / Medium / Large (node 5583:28439);
///   in SwiftUI these map to `.glassEffect(.regular, in:)` (see `liquidGlass`).
/// - **Typography** — SF Pro, Regular (400) / Semibold (590), the standard text
///   styles (node 5418:27121). SwiftUI's semantic `Font` styles already realize
///   this ramp with the correct sizes, leading and tracking, so views use those.
/// - **Metrics / device** — the vertical control bar module (node 12887:21023)
///   and the device sizes (node 12887:20891).
///
/// The full, human-readable spec these tokens realize lives at
/// `docs/iOS27-Duo-Spec.md`. Colors here are the **dark** mode (the app renders
/// dark); Figma's `Colors` collection also has a light mode — see the spec doc.
enum DS {

    // MARK: Colors (dark) — Figma "Colors" 5707:28659

    /// Grouped backgrounds, darkest → lightest.
    enum Background {
        static let primary          = Color(hex: "000000")
        static let secondary        = Color(hex: "1C1C1E")
        static let tertiary         = Color(hex: "2C2C2E")
        static let secondaryElevated = Color(hex: "2C2C2E")
        static let tertiaryElevated  = Color(hex: "3A3A3C")
    }

    /// Label colors. iOS encodes these as white-lavender `#EBEBF5` at fixed
    /// opacities (primary is pure white).
    enum Label {
        static let primary    = Color.white
        static let secondary  = Color(hex: "EBEBF5").opacity(0.70) // #ebebf5b2
        static let tertiary   = Color(hex: "EBEBF5").opacity(0.30) // #ebebf54d
        static let quaternary = Color(hex: "EBEBF5").opacity(0.16) // #ebebf529
    }

    enum Separator {
        static let opaque    = Color(hex: "38383A")
        static let nonOpaque = Color.white.opacity(0.17)           // #ffffff2b
    }

    enum Gray {
        static let gray  = Color(hex: "8E8E93")
        static let gray2 = Color(hex: "AEAEB2")
        static let gray3 = Color(hex: "48484A")
        static let gray4 = Color(hex: "3A3A3C")
        static let gray5 = Color(hex: "2C2C2E")
        static let gray6 = Color(hex: "1C1C1E")
    }

    /// System accent colors.
    enum Accent {
        static let red    = Color(hex: "FF4245")
        static let orange = Color(hex: "FF9230")
        static let yellow = Color(hex: "FFD600")
        static let green  = Color(hex: "30D158")
        static let mint   = Color(hex: "00DAC3")
        static let teal   = Color(hex: "00D2E0")
        static let cyan   = Color(hex: "3CD3FE")
        static let blue   = Color(hex: "0091FF")
        static let indigo = Color(hex: "6D7CFF")
        static let purple = Color(hex: "DB34F2")
        static let pink   = Color(hex: "FF375F")
        static let brown  = Color(hex: "B78A66")
    }

    // MARK: Typography — Figma "Text Styles" 5418:17464 (SF Pro)
    //
    // The standard iOS text-style point sizes. The design must only ever draw type at
    // one of these sizes — anything measured off a mockup gets snapped to the nearest
    // via `nearest(_:)`, so the app never carries an off-scale value. Kept as raw
    // point sizes (not `Font`) because weight/leading is decided at the call site.
    enum TypeScale {
        /// Standard SF Pro text-style sizes, ascending. (Caption2 11 → LargeTitle 34.)
        static let sizes: [CGFloat] = [11, 12, 13, 15, 16, 17, 20, 22, 28, 34]

        static let caption2:   CGFloat = 11
        static let caption1:   CGFloat = 12
        static let footnote:   CGFloat = 13
        static let subheadline: CGFloat = 15
        static let callout:    CGFloat = 16
        static let body:       CGFloat = 17   // also Headline (weight distinguishes)
        static let title3:     CGFloat = 20
        static let title2:     CGFloat = 22
        static let title1:     CGFloat = 28
        static let largeTitle: CGFloat = 34

        /// Snap an arbitrary point size to the nearest standard size (ties round up),
        /// so a value read off a Figma frame lands on the scale instead of near it.
        static func nearest(_ size: CGFloat) -> CGFloat {
            var best = sizes[0]
            for s in sizes {
                let d = abs(s - size), db = abs(best - size)
                if d < db || (d == db && s > best) { best = s }
            }
            return best
        }
    }

    // MARK: Liquid Glass — Figma "Liquid Glass" material params
    //
    // Figma's authoring parameters for the Regular / Medium+Large glass. SwiftUI's
    // `.glassEffect(.regular/.clear, in:)` (see `liquidGlass`) realizes these
    // natively, so they're kept here as the source-of-truth reference, not applied
    // by hand. The tab-bar capsule additionally carries a `Component Fill`
    // (#0000001A) over the glass and a selection `Component Stroke` (#C399FF).
    enum Material {
        /// Regular — the default control glass (rails, buttons, sheets).
        enum Regular {
            static let frost: Double = 6
            static let opacity: Double = 25      // %
            static let depth: Double = 30
            static let splay: Double = 20
            static let refraction: Double = 70
            static let dispersion: Double = 20
            static let lightAngle: Double = 0
        }
        /// Medium / Large — heavier frost for larger surfaces.
        enum Medium {
            static let frost: Double = 16
            static let depth: Double = 30
            static let splay: Double = 20
        }
        /// Tab-bar capsule fill over the glass, and its selection stroke.
        static let componentFill   = Color(hex: "000000").opacity(0.10) // #0000001A
        static let componentStroke = Color(hex: "C399FF")
    }

    // MARK: Vertical control bar — Figma "Tab Bar - iPhone Duo" 12887:21023
    //
    // Items are a 48pt module; the bar is a fully-rounded Liquid Glass capsule
    // with a 6pt inner inset and 2pt between items, and a detached circle (search
    // / prominent / compose) sits 12pt beyond the capsule. The trailing safe-area
    // band the bar lives in is 84pt wide (76pt inside a sheet).
    enum Rail {
        static let item: CGFloat = 48
        static let inset: CGFloat = 6
        static let gap: CGFloat = 2
        static let detachedGap: CGFloat = 12
        /// Trailing safe-area band width the rail occupies on a full screen.
        static let barWidth: CGFloat = 84
        /// …and inside a presented sheet.
        static let sheetBarWidth: CGFloat = 76
    }

    // MARK: Layout — Figma anatomy 12892:62092 / size ref 12887:20891
    //
    // See `docs/iOS27-Duo-Spec.md` §2–3, §6–7 for the full anatomy.
    enum Layout {
        /// Standard content margin from the display edges (safe-area inset band).
        static let margin: CGFloat = 20
        /// Content margin inside a presented sheet (tighter than full screen).
        static let sheetMargin: CGFloat = 16
        /// Top toolbar band height, full width.
        static let toolbarHeight: CGFloat = 84
        /// Top-right reserved region (camera) — keep clear of controls.
        static let reservedCamera = CGSize(width: 84, height: 119)
        /// Sheet drag grabber.
        static let grabber = CGSize(width: 60, height: 4)
        /// iPhone Duo **inner** display, landscape, in points (usable 951×669).
        static let innerLandscape = CGSize(width: 1031, height: 749)
        /// Inner display, portrait — controls return to horizontal bars here.
        static let innerPortrait  = CGSize(width: 749, height: 1031)
    }
}
