import SwiftUI
import UIKit

/// A **split arrangement** — a Primary view beside a Secondary view — that
/// collapses with the device tilt, using the same gyro fold as the rest of the
/// Duo.
///
/// Flat, it's an iOS 27 *split* arrangement: Primary and Secondary side by side.
/// Tilt the device and the Secondary folds away while the Primary grows to fill
/// the screen — an *overlay* arrangement with the secondary collapsed. Tilt back
/// to restore the split. The transition tracks the tilt continuously.
///
/// Gyro-only: with no motion data (e.g. the Simulator) it rests on the full
/// split. See Apple's `ArrangementView` for the underlying layout concept; the
/// collapse here is driven by the fold gesture rather than the size class.
struct ArrangementDuoView: View {
    /// Returns to the home screen (top-left glass button + left-edge swipe), like
    /// Mail. No-op by default so the view previews standalone.
    var onClose: () -> Void = {}

    @State private var motion = MotionManager()
    /// Sim/testing fallback: with no gyro, tap anywhere to cycle the poses —
    /// flat → partial fold → full fold → flat — so the split can be exercised
    /// without a device.
    @State private var testFold: Double = 0

    // Palette — the ArrangementView doc's placeholder tones.
    private let primaryFill    = Color(hex: "575593")   // indigo
    private let secondaryFill  = Color(hex: "3E7488")   // teal
    private let primaryLabel   = Color(hex: "6E6FE0")   // periwinkle
    private let secondaryLabel = Color(hex: "18B8D8")   // cyan
    private let accent         = Color(hex: "35D6F2")   // cyan crease + border

    // Fold tuning — mirrors `iPadDuoView`.
    private let gyroGain: Double = -1.6

    var body: some View {
        GeometryReader { geo in
            Group {
                if motion.isUsingGyro {
                    TimelineView(.animation) { _ in
                        arrangement(fold: gyroFold(), size: geo.size)
                    }
                } else {
                    // No gyro (e.g. Simulator): drive the fold by tap for testing.
                    arrangement(fold: testFold, size: geo.size)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                    testFold = testFold >= 1 ? 0 : min(testFold + 0.5, 1)
                }
            }
        }
        .background(.black)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { motion.start(); UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { motion.stop(); UIApplication.shared.isIdleTimerDisabled = false }
    }

    /// Split → overlay: the Secondary's width eases to 0 as the fold deepens and
    /// the Primary expands to fill. The status cluster stays pinned top-trailing
    /// (the reserved region), visible throughout.
    private func arrangement(fold: Double, size: CGSize) -> some View {
        // Split arrangement: leading "Primary" is narrower when fully open and
        // rebalances toward 50/50 as the device folds (the researched behavior).
        ZStack(alignment: .topTrailing) {
            DuoArrangement(style: .split, fold: fold) {
                panel("Primary view", fill: primaryFill, label: primaryLabel)
            } secondary: {
                panel("Secondary view", fill: secondaryFill, label: secondaryLabel)
                    // Cyan outline — its leading edge reads as the crease/divider.
                    .overlay(Rectangle().strokeBorder(accent, lineWidth: 2))
            }

            DuoStatusBar(tint: .black)
                .padding(.top, 30)
                .padding(.trailing, 34)

            // Home: a glass back button top-leading and a left-edge swipe.
            ZStack(alignment: .topLeading) {
                Color.clear
                Button(action: onClose) {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(DS.Label.primary)
                        .frame(width: 56, height: 56)
                        .liquidGlass(Circle())
                }
                .buttonStyle(.plain)
                .padding(.top, 30)
                .padding(.leading, 34)
                .accessibilityLabel("Back to Home")

                Color.clear
                    .frame(width: 20)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 20)
                            .onEnded { if $0.translation.width > 60 { onClose() } }
                    )
            }
        }
    }

    private func panel(_ title: String, fill: Color, label: Color) -> some View {
        fill.overlay(
            Text(title)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(label)
                .fixedSize()
        )
    }

    // MARK: Fold source (gyro-only) — mirrors `iPadDuoView`.

    private func gyroFold() -> Double {
        let roll = (interfaceOrientation == .landscapeLeft) ? -motion.gy : motion.gy
        return min(max(roll * gyroGain - 0.03, 0), 1)
    }

    private var interfaceOrientation: UIInterfaceOrientation {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.effectiveGeometry.interfaceOrientation ?? .landscapeRight
    }
}

// MARK: - Home-screen icon

/// The Primary/Secondary app's home-screen icon, drawn in code so it stays sharp at
/// any scale. A landscape Duo display on a deep-indigo tile, split into the demo's two
/// panes: the narrower periwinkle **Primary** beside the wider cyan **Secondary**, the
/// same open-posture split the app starts in.
struct ArrangeAppIcon: View {
    static let label = "Arrange"
    var size: CGFloat = 75

    var body: some View {
        let s = size
        ZStack {
            LinearGradient(colors: [Color(hex: "302E68"), Color(hex: "14132C")],
                           startPoint: .top, endPoint: .bottom)

            // The display: a landscape card holding the two panes.
            HStack(spacing: s * 0.035) {
                pane([Color(hex: "9596F7"), Color(hex: "5F61D6")])
                    .frame(width: s * 0.26)
                pane([Color(hex: "5CE6FB"), Color(hex: "149FC4")])
            }
            .padding(s * 0.035)
            .frame(width: s * 0.74, height: s * 0.52)
            .background(
                RoundedRectangle(cornerRadius: s * 0.1, style: .continuous)
                    .fill(Color.black.opacity(0.35))
            )

            // Glass sheen: a soft top light and a hairline rim.
            LinearGradient(colors: [.white.opacity(0.18), .clear],
                           startPoint: .top, endPoint: .center)
        }
        .frame(width: s, height: s)
        .clipShape(RoundedRectangle(cornerRadius: s * 0.2237, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: s * 0.2237, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
    }

    private func pane(_ colors: [Color]) -> some View {
        RoundedRectangle(cornerRadius: size * 0.065, style: .continuous)
            .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
    }
}

#Preview { ArrangementDuoView() }
#Preview("Icon") { ArrangeAppIcon(size: 300).padding().background(.black) }
