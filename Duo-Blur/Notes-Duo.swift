import SwiftUI

/// Notes, as a Duo system app. A **split arrangement** like Mail: a leading **notes
/// list** beside the trailing **note**, composed with `DuoArrangement` on the shared
/// 1194×834 design canvas, with Mail's two postures:
///
/// - **flat**: the default split. The list takes about 36% of the width.
/// - **partial fold** (the book pose): a 50/50 split on the fold. Both panes gain an
///   extra inset beside the fold (about 25pt on the list's trailing side, 12pt on the
///   note's leading side) so nothing sits in the crease.
///
/// Tilting switches posture, the same way it does in Mail (gyro on device, the tilt
/// slider on the Simulator). The handwritten note art reflows: it scales with the
/// note column and scrolls. The trailing vertical control axis is pinned to the
/// screen edge, from top to bottom: status, expand, share/more, then the tools group
/// (checklist, attach, markup) and Compose.
///
/// Geometry is measured off two reference screens (flat and partial fold). They are
/// Duo-native renders at 1.125 px/pt, so each value is native × 1.2466 (`k`) on this
/// canvas. Values that differ between postures are interpolated by the fold.
struct NotesDuoView: View {
    /// Back to the home screen (top-left glass button, left-edge swipe).
    var onClose: () -> Void = {}

    private let design = CGSize(width: 1194, height: 834)
    /// Duo native → canvas (834 / 669).
    private let k: CGFloat = 1.2466

    /// Leading-pane fraction when flat (the divider at x = 428.6). A partial fold
    /// evens it to 0.5.
    private let openRatio: CGFloat = 428.6 / 1194.0

    // Hues sampled from the reference.
    private let dividerColor = Color(hex: "252527")
    private let selectedFill = Color(hex: "E4AF0A")   // Notes yellow, selected row
    private let thumbFill    = Color(hex: "1C1C1E")

    @State private var notes: [NoteItem] = seedNotes
    @State private var selectedID: UUID? = seedNotes.first?.id
    /// The note fills the screen, with the list tucked away (the expand control).
    @State private var expanded = false
    /// Bumped on each tap so that control's glyph bounces.
    @State private var taps: [String: Int] = [:]

    // Posture, as in Mail: a tilt switch between flat and partial fold.
    @State private var motion = MotionManager()
    @State private var partialFold = false
    @State private var simTilt: Double = 0
    @State private var switchFrost: Double = 0
    @State private var switching = false
    private let switchAngle: Double = 10
    private let postureSnap = Animation.spring(response: 0.5, dampingFraction: 0.85)

    private var current: NoteItem? { notes.first { $0.id == selectedID } }

    var body: some View {
        GeometryReader { geo in
            let scale = max(geo.size.width / design.width, geo.size.height / design.height)
            canvas(fold: partialFold ? 1 : 0)
                .frame(width: design.width, height: design.height)
                .scaleEffect(scale)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(.black)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
        .onChange(of: motion.gy) { updatePosture(tilt: MailFoldFrost.rightTilt(motion)) }
        .onChange(of: simTilt) { updatePosture(tilt: simTilt) }
    }

    // MARK: - Canvas

    private func canvas(fold: Double) -> some View {
        let f = CGFloat(fold)
        let leadW = expanded ? 0 : design.width * (openRatio + (0.5 - openRatio) * f)
        return ZStack(alignment: .topLeading) {
            DS.Background.primary

            DuoArrangement(style: .split, fold: expanded ? 0 : fold,
                           openRatio: expanded ? 0 : openRatio) {
                listPane(f: f)
            } secondary: {
                notePane(f: f)
            }
            .frame(width: design.width, height: design.height)

            // Pane divider: a 1pt hairline, full height.
            dividerColor
                .frame(width: 1, height: design.height)
                .offset(x: leadW - 0.5)
                .opacity(expanded ? 0 : 1)

            // Trailing vertical control axis, pinned to the screen edge.
            controlAxis

            DuoStatusBar().position(x: 1137, y: 86)

            // Left-edge swipe back to the home screen.
            Color.clear
                .frame(width: 20, height: design.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .onEnded { if $0.translation.width > 60 { onClose() } }
                )

            MailFoldFrost(motion: motion, simTilt: simTilt, switchFrost: switchFrost, size: design)

            #if targetEnvironment(simulator)
            SimTiltSlider(tilt: $simTilt, switchAngle: switchAngle)
                .position(x: 850, y: 810)
            #endif
        }
        .frame(width: design.width, height: design.height, alignment: .topLeading)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ f: CGFloat) -> CGFloat { a + (b - a) * f }

    // MARK: - Leading pane: the notes list

    /// Drawn at the posture's own width and clipped by the pane, so when the note
    /// expands the list slides away to the leading edge instead of squashing.
    private func listPane(f: CGFloat) -> some View {
        let W = design.width * (openRatio + (0.5 - openRatio) * f)
        return GeometryReader { pane in
            ZStack(alignment: .topLeading) {
                Button(action: onClose) { glassCircle("sidebar.left", size: 60) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to Home")
                    .position(x: 54.1, y: 60.9)

                titleBlock.offset(x: 99.5, y: 34)

                Button { bounce("ellipsis.list") } label: {
                    glassCircle("ellipsis", size: 60, bounceKey: "ellipsis.list")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More")
                .position(x: W - lerp(42, 67.6, f), y: 60.9)

                Text("Today")
                    .font(.system(size: 20 * k, weight: .semibold))
                    .foregroundStyle(DS.Label.primary)
                    .frame(height: 32)
                    .offset(x: 35.3, y: 131.9 - 16)

                // Rows: 24.2 in from the leading edge; the trailing inset grows by
                // the fold's reserved band in a partial fold.
                let rowW = W - 24.2 - lerp(20, 45.4, f)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 8) {
                        ForEach(notes) { note in
                            Button {
                                withAnimation(.smooth(duration: 0.3)) { selectedID = note.id }
                            } label: {
                                noteRow(note, selected: note.id == selectedID, width: rowW)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(width: rowW, height: 746.8 - 158.4 - 16, alignment: .top)
                .offset(x: 24.2, y: 158.4)

                searchBar(width: W - 35.3 - lerp(13.6, 38.8, f))
                    .offset(x: 35.3, y: 746.8)
            }
            .frame(width: W, height: design.height, alignment: .topLeading)
            .offset(x: pane.size.width - W)
        }
        .clipped()
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Notes")
                .font(.system(size: 15 * k, weight: .semibold))
                .foregroundStyle(DS.Label.primary)
            Text(notes.count == 1 ? "1 Note" : "\(notes.count) Notes")
                .font(.system(size: 15 * k))
                .foregroundStyle(DS.Label.secondary)
                .contentTransition(.numericText())
        }
    }

    /// 74.3pt row: title over time + first line, with the note's thumbnail trailing.
    /// The selected row is the Notes-yellow card.
    private func noteRow(_ note: NoteItem, selected: Bool, width: CGFloat) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(note.title)
                    .font(.system(size: 17 * k, weight: .semibold))
                    .foregroundStyle(DS.Label.primary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(note.time)
                        .foregroundStyle(selected ? .white.opacity(0.92) : DS.Label.primary)
                    Text(note.detail)
                        .foregroundStyle(selected ? .white.opacity(0.8) : DS.Label.secondary)
                        .lineLimit(1)
                }
                .font(.system(size: 15 * k))
            }
            Spacer(minLength: 0)
            if note.hasArt {
                Image("note-art")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(3)
                    .frame(width: 47.7, height: 47.7)
                    .background(thumbFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
        .padding(.leading, 35.5)
        .padding(.trailing, 15.7)
        .frame(width: width, height: 74.3)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(selected ? selectedFill : .clear)
        )
        .contentShape(Rectangle())
    }

    private func searchBar(width: CGFloat) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17 * k, weight: .medium))
                .foregroundStyle(DS.Label.secondary)
            Text("Search")
                .font(.system(size: 17 * k))
                .foregroundStyle(DS.Label.secondary)
            Spacer()
            Image(systemName: "mic.fill")
                .font(.system(size: 16 * k))
                .foregroundStyle(DS.Label.secondary)
        }
        .padding(.horizontal, 20)
        .frame(width: width, height: 57.6)
        .liquidGlass(Capsule())
    }

    // MARK: - Trailing pane: the note

    /// The note's title and body scroll together in the column left of the control
    /// axis. The handwritten art scales with the column (660pt wide flat, 465pt in a
    /// partial fold). Its black margin starts 7.9% of its width before the title.
    private func notePane(f: CGFloat) -> some View {
        GeometryReader { pane in
            let W = pane.size.width
            let titleX = expanded ? 72 : lerp(44.3, 56.5, f)
            let artW = expanded ? 720 : lerp(660.4, 465.4, f)
            let artH = artW * 753 / 596                  // note-art aspect
            let artTop = expanded ? 187.3 : lerp(187.3, 192.8, f)
            let scrollW = W - 100                        // clear of the control axis
            ScrollView(showsIndicators: false) {
                if let note = current {
                    ZStack(alignment: .topLeading) {
                        Text(note.title)
                            .font(.system(size: 28 * k, weight: .bold))
                            .foregroundStyle(DS.Label.primary)
                            .frame(height: 44)
                            .offset(x: titleX, y: 92 - 22)
                        if note.hasArt {
                            Image("note-art")
                                .resizable()
                                .frame(width: artW, height: artH)
                                .offset(x: titleX - 0.0789 * artW, y: artTop)
                        } else {
                            Text(note.detail)
                                .font(.system(size: 17 * k))
                                .foregroundStyle(DS.Label.tertiary)
                                .offset(x: titleX, y: 140)
                        }
                    }
                    .frame(width: scrollW,
                           height: note.hasArt ? artTop + artH + 48 : design.height,
                           alignment: .topLeading)
                    .id(note.id)
                    .transition(.opacity)
                }
            }
            .frame(width: scrollW, height: pane.size.height)
            .clipped()
        }
    }

    // MARK: - Trailing vertical control axis

    /// Rail column centred at x = 1132.2 (60pt controls, 48pt native). From the top:
    /// expand; share + more; then, at the bottom, checklist / attach / markup and
    /// the detached Compose.
    private var controlAxis: some View {
        let x: CGFloat = 1132.2
        return ZStack(alignment: .topLeading) {
            railCircle(expanded ? "arrow.down.right.and.arrow.up.left"
                                : "arrow.up.left.and.arrow.down.right",
                       key: "expand", label: expanded ? "Show Notes List" : "Expand Note") {
                withAnimation(postureSnap) { expanded.toggle() }
            }
            .position(x: x, y: 182.8)

            railCapsule([("square.and.arrow.up", "Share"), ("ellipsis", "More")],
                        height: 120.8)
                .position(x: x, y: (229.4 + 350.2) / 2)

            railCapsule([("checklist", "Checklist"), ("paperclip", "Attach"),
                         ("pencil.tip.crop.circle", "Markup")],
                        height: 186)
                .position(x: x, y: (544 + 730) / 2)

            railCircle("square.and.pencil", key: "compose", label: "New Note", action: newNote)
                .position(x: x, y: 773.5)
        }
        .frame(width: design.width, height: design.height, alignment: .topLeading)
    }

    private func railCircle(_ symbol: String, key: String, label: String,
                            action: @escaping () -> Void) -> some View {
        Button {
            bounce(key)
            action()
        } label: {
            railGlyph(symbol, key: key).frame(width: 60, height: 60)
        }
        .buttonStyle(RailPressStyle())
        .liquidGlass(Circle())
        .accessibilityLabel(label)
    }

    private func railCapsule(_ items: [(symbol: String, label: String)], height: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(items, id: \.symbol) { item in
                Button { bounce(item.symbol) } label: {
                    railGlyph(item.symbol, key: item.symbol)
                        .frame(width: 60, height: height / CGFloat(items.count))
                }
                .buttonStyle(RailPressStyle())
                .accessibilityLabel(item.label)
            }
        }
        .frame(width: 60, height: height)
        .liquidGlass(Capsule())
    }

    private func railGlyph(_ symbol: String, key: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 22, weight: .regular))
            .foregroundStyle(DS.Label.primary)
            .symbolEffect(.bounce, value: taps[key, default: 0])
            .contentTransition(.symbolEffect(.replace))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }

    private func glassCircle(_ symbol: String, size: CGFloat, bounceKey: String? = nil) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(DS.Label.primary)
            .symbolEffect(.bounce, value: taps[bounceKey ?? symbol, default: 0])
            .frame(width: size, height: size)
            .liquidGlass(Circle())
    }

    private func bounce(_ key: String) { taps[key, default: 0] += 1 }

    // MARK: - Actions

    /// Compose: a blank note at the top of Today, selected. It also brings the list
    /// back if the note was expanded.
    private func newNote() {
        let note = NoteItem(title: "New Note",
                            time: Date.now.formatted(date: .omitted, time: .shortened),
                            detail: "No additional text", hasArt: false)
        withAnimation(.spring(response: 0.4, dampingFraction: 0.88)) {
            notes.insert(note, at: 0)
            selectedID = note.id
            expanded = false
        }
    }

    /// Mail's posture switch: tilt right past `switchAngle` for the partial fold,
    /// left for flat. The left half frosts over, the layout shifts under it, then the
    /// frost clears.
    private func updatePosture(tilt: Double) {
        guard !switching else { return }
        let target: Bool
        if !partialFold, tilt >= switchAngle { target = true }
        else if partialFold, tilt <= -switchAngle { target = false }
        else { return }

        switching = true
        withAnimation(.easeIn(duration: 0.25)) { switchFrost = 1 } completion: {
            withAnimation(postureSnap) { partialFold = target }
            withAnimation(.easeOut(duration: 0.45).delay(0.3)) {
                switchFrost = 0
            } completion: {
                switching = false
            }
        }
    }
}

// MARK: - Sample data

private struct NoteItem: Identifiable {
    let id = UUID()
    let title: String
    let time: String
    /// The row's second line, after the time.
    let detail: String
    /// The note is the handwritten maple sketch (`note-art`).
    let hasArt: Bool
}

private let seedNotes: [NoteItem] = [
    NoteItem(title: "Nature Walks", time: "11:28 AM", detail: "Handwritten note", hasArt: true),
]

#Preview { NotesDuoView() }
