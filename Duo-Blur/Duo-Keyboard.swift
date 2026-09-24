import SwiftUI

/// The iPhone-Duo landscape QWERTY keyboard, authored at **Duo native size
/// (951 × 275.33)** straight from Figma 12409:2388. Every value here is in native
/// points; a parent scales the whole view uniformly onto the iPad canvas later, so
/// nothing bakes in the iPad factor — perfect the design at native, scale afterwards.
///
/// Geometry (native, Figma 12409:2388):
/// - A 25pt autocorrection strip after a 24pt top gap, over a 208.33pt key field.
/// - The field flanks a 781pt key block (x = 85) with an emoji column (x = 12) and a
///   mic column (x = 871); each is 68 wide, its glyph sitting in the bottom (row-4) band.
/// - Rows sit at y = 0 / 55.33 / 110.67 / 166; every key is 42.33 tall. Letter keys are
///   69.1 wide on a 79.1 pitch (⇒ 10pt gaps). Shift/Delete are 92.67 wide, 123/Return
///   148.33, Space 417.
///
/// Colours sampled from the Figma render: gray bed #C0C3C7, near-white key faces
/// #F2F3F5, near-black labels #1A1A1A. Type sizes are snapped to the standard scale
/// (`DS.TypeScale`) so the keyboard never carries an off-scale value.
struct DuoKeyboard: View {
    /// Native design size — the whole keyboard is authored in this coordinate space.
    static let size = CGSize(width: 951, height: 275.33)

    var onKey: (String) -> Void = { _ in }
    var onReturn: () -> Void = {}
    var onDelete: () -> Void = {}

    /// The key bed colour, public so a parent can extend the bed edge to edge.
    static let bedColor = Color(hex: "C0C3C7")

    // Palette (Figma 12409:2388, sampled).
    private let bed   = DuoKeyboard.bedColor
    private let face  = Color(hex: "F2F3F5")
    private let label = Color(hex: "1A1A1A")
    private let glyph = Color.black
    private let hint  = Color(hex: "8A8A8E")   // suggestion dividers

    // Metrics (native points).
    private let keyH:   CGFloat = 42.33
    private let keyW:   CGFloat = 69.1
    private let gap:    CGFloat = 10           // pitch 79.1 − width 69.1
    private let wideW:  CGFloat = 92.67        // Shift / Delete
    private let sysW:   CGFloat = 148.33       // 123 / Return
    private let spaceW: CGFloat = 417
    private let radius: CGFloat = 9

    // Font sizes snapped to the standard scale. 20 (Title 3) at native scales to ~25 on
    // the iPad, matching the system keyboard; 16 (Callout) for the word keys; 17 (Body)
    // for the autocorrection suggestions.
    private var letterSize:  CGFloat { DS.TypeScale.nearest(20) }
    private var sysSize:     CGFloat { DS.TypeScale.nearest(16) }
    private var suggestSize: CGFloat { DS.TypeScale.nearest(17) }

    private let row1 = ["Q","W","E","R","T","Y","U","I","O","P"]
    private let row2 = ["A","S","D","F","G","H","J","K","L"]
    private let row3 = ["Z","X","C","V","B","N","M"]

    var body: some View {
        ZStack(alignment: .topLeading) {
            bed
            autocorrect
                .frame(width: 951, height: 25)
                .offset(y: 24)
            keyField
                .frame(width: 951, height: 208.33, alignment: .topLeading)
                .offset(y: 47)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    }

    // MARK: Autocorrection strip — "Design" | Designs | Designed
    private var autocorrect: some View {
        HStack(spacing: 0) {
            suggestion("\u{201C}Design\u{201D}")
            sep
            suggestion("Designs")
            sep
            suggestion("Designed")
        }
    }
    private func suggestion(_ t: String) -> some View {
        Text(t)
            .font(.system(size: suggestSize))
            .foregroundStyle(label)
            .frame(maxWidth: .infinity)
    }
    private var sep: some View {
        Rectangle().fill(hint.opacity(0.5)).frame(width: 1, height: 18)
    }

    // MARK: Key field — emoji column · key block · mic column
    private var keyField: some View {
        ZStack(alignment: .topLeading) {
            glyphButton("face.smiling")
                .frame(width: 68, height: keyH)
                .offset(x: 12, y: 166)
            keyBlock.offset(x: 85, y: 0)
            glyphButton("mic")
                .frame(width: 68, height: keyH)
                .offset(x: 871, y: 166)
        }
    }

    private var keyBlock: some View {
        ZStack(alignment: .topLeading) {
            // Row 1 — QWERTYUIOP
            HStack(spacing: gap) { ForEach(row1, id: \.self, content: letter) }
                .offset(x: 0, y: 0)
            // Row 2 — ASDFGHJKL (inset half a key)
            HStack(spacing: gap) { ForEach(row2, id: \.self, content: letter) }
                .offset(x: 39.67, y: 55.33)
            // Row 3 — Shift · ZXCVBNM · Delete
            HStack(spacing: 0) {
                keyCap(width: wideW) {
                    Image(systemName: "shift.fill").font(.system(size: sysSize)).foregroundStyle(glyph)
                }
                Spacer().frame(width: 26)
                HStack(spacing: gap) { ForEach(row3, id: \.self, content: letter) }
                Spacer().frame(width: 26)
                keyCap(width: wideW, action: onDelete) {
                    Image(systemName: "delete.left").font(.system(size: sysSize)).foregroundStyle(glyph)
                }
            }
            .offset(x: 0, y: 110.67)
            // Row 4 — 123 · space · return
            HStack(spacing: gap) {
                keyCap(width: sysW) {
                    Text("123").font(.system(size: sysSize)).foregroundStyle(label)
                }
                keyCap(width: spaceW, action: { onKey(" ") }) { Color.clear }
                keyCap(width: sysW, action: onReturn) {
                    Image(systemName: "return").font(.system(size: sysSize)).foregroundStyle(glyph)
                }
            }
            .offset(x: 23.67, y: 166)
        }
        .frame(width: 781, height: 208.33, alignment: .topLeading)
    }

    private func letter(_ c: String) -> some View {
        keyCap(width: keyW, action: { onKey(c) }) {
            Text(c).font(.system(size: letterSize)).foregroundStyle(label)
        }
    }

    private func keyCap<Content: View>(width: CGFloat,
                                       action: @escaping () -> Void = {},
                                       @ViewBuilder _ content: () -> Content) -> some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(face)
                .frame(width: width, height: keyH)
                .overlay(content())
                .shadow(color: .black.opacity(0.22), radius: 1, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }

    private func glyphButton(_ symbol: String) -> some View {
        Button(action: {}) {
            Image(systemName: symbol)
                .font(.system(size: 24))
                .foregroundStyle(glyph)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
    }
}

/// Temporary harness: shows the native keyboard bottom-anchored on the Duo inner-landscape
/// canvas (951 × 669), cover-scaled to the iPad screen — so the keyboard is verified at its
/// true native proportions before any iPad scaling is baked in.
struct KeyboardDemoView: View {
    private let design = CGSize(width: 951, height: 669)   // Duo inner-landscape native
    @State private var typed = "Design"

    var body: some View {
        GeometryReader { geo in
            let scale = max(geo.size.width / design.width, geo.size.height / design.height)
            ZStack {
                Color(hex: "1C1C1E")
                VStack(spacing: 0) {
                    Text(typed)
                        .font(.system(size: DS.TypeScale.title1))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(40)
                    DuoKeyboard(
                        onKey:    { typed += ($0 == " " ? " " : $0.lowercased()) },
                        onReturn: { typed += "\n" },
                        onDelete: { if !typed.isEmpty { typed.removeLast() } }
                    )
                    .frame(width: DuoKeyboard.size.width, height: DuoKeyboard.size.height)
                }
                .frame(width: design.width, height: design.height)
            }
            .frame(width: design.width, height: design.height)
            .scaleEffect(scale)
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }
}

#Preview { KeyboardDemoView() }
