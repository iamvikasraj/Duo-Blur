import SwiftUI

/// A fold-driven, iPad-side **emulation of iOS 27.1's `ArrangementView`**.
///
/// The real `ArrangementView` (see Apple's "Strike a pose with adaptive layouts on
/// iPhone Duo") arranges a **primary** and **secondary** view from size class,
/// aspect ratio, and the system's *division reserved region* — the fold. On a
/// device that doesn't physically fold (our iPad emulation), that region never
/// activates, so instead of reading it we take an explicit **`fold`** (0 = flat /
/// fully open … 1 = fully folded) that the app drives from the gyro or an on-screen
/// control.
///
/// The API shape mirrors the system type on purpose — `primary` / `secondary`,
/// a `style`, the same folded behavior — so on real iPhone Duo hardware you can
/// swap this for `ArrangementView` (whose arrangement reacts to the true fold) and
/// leave the surrounding view code unchanged.
///
/// - `.split` — primary beside secondary. The leading pane is **narrower when fully
///   open** and the split **rebalances toward 50/50 as the device folds** (Apple's
///   Notes / Reminders behavior).
/// - `.overlay` — primary sits **over** the secondary when flat, and moves **beside**
///   it as the device folds.
///
/// This view only does the *layout*. Crease treatment (blur / scrim over the fold)
/// is layered by the caller, so the primitive stays reusable.
struct DuoArrangement<Primary: View, Secondary: View>: View {
    enum Style { case split, overlay }

    var style: Style = .split
    /// 0 = flat / fully open, 1 = fully folded. Drive from the gyro or a control.
    var fold: Double
    /// Leading-pane fraction when flat; eases to 0.5 as it folds. Apple shows the
    /// leading (e.g. list) pane narrower when fully open, evening out when folded.
    var openRatio: CGFloat = 0.36

    @ViewBuilder var primary: () -> Primary
    @ViewBuilder var secondary: () -> Secondary

    /// The leading pane's current width fraction for a given fold — handy for the
    /// caller that wants to position a crease overlay at the divider.
    func leadingFraction(_ fold: Double) -> CGFloat {
        let f = CGFloat(min(max(fold, 0), 1))
        return openRatio + (0.5 - openRatio) * f
    }

    var body: some View {
        GeometryReader { geo in
            let f = CGFloat(min(max(fold, 0), 1))
            switch style {
            case .split:  splitLayout(f: f, size: geo.size)
            case .overlay: overlayLayout(f: f, size: geo.size)
            }
        }
    }

    private func splitLayout(f: CGFloat, size: CGSize) -> some View {
        let lead = openRatio + (0.5 - openRatio) * f     // → 0.5 (50/50) when folded
        let leadW = size.width * lead
        return HStack(spacing: 0) {
            primary().frame(width: leadW)
            secondary().frame(width: size.width - leadW)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    /// Overlay: a bottom-centered primary card over the full secondary when flat,
    /// sliding to occupy the leading side (like a split) as the device folds.
    private func overlayLayout(f: CGFloat, size: CGSize) -> some View {
        let cardW = size.width  * (0.62 - 0.12 * f)   // 0.62w flat → 0.5w folded
        let cardH = size.height * (0.5  + 0.5  * f)   // half-height flat → full folded
        let x = (size.width - cardW) / 2 * (1 - f)     // centered flat → leading folded
        let y = (size.height - cardH) * (1 - f)        // bottom flat → top folded
        return ZStack(alignment: .topLeading) {
            secondary().frame(width: size.width, height: size.height)
            primary()
                .frame(width: cardW, height: cardH)
                .clipShape(RoundedRectangle(cornerRadius: 22 * (1 - f), style: .continuous))
                .offset(x: x, y: y)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}
