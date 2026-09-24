import SwiftUI
import UIKit

/// Mail, reimagined for **iPhone Duo** — recreated on iPad. Built as a real
/// **split arrangement** (Apple's `pane-controls` layout): a leading **list** pane
/// and a trailing **message** pane, composed with `DuoArrangement`. The panes are
/// laid out on the shared **1194×834 design canvas** (scaled cover-to-fill like the
/// home), and **respond to the device fold** with two postures, like the system
/// `ArrangementView`: **flat** (the default split, list narrow) and **partial fold**
/// (the book pose — a 50/50 split on the fold). Tilt is a switch between them — right
/// for 50/50, left for the default — rather than a continuous fold. The tilt itself
/// is shown continuously by the home's fold frost (`FoldFrost`): tilting either way
/// frosts the left half from its edge. A full fold (closed,
/// on the outer display) isn't emulated here. Content that scrolls (the list rows, the message
/// body) reflows to its pane width rather than displacing — per Apple's guidance.
///
/// The fold is driven by the **gyro** (`MotionManager`) on device, and by a **tilt
/// slider** on the Simulator (which has no hinge). The trailing control rail stays
/// pinned to the screen's trailing edge; leading-pane controls stay atop the list.
struct MailDuoView: View {
    /// Dismisses Mail back to the home screen (top-left glass button + left-edge
    /// swipe). No-op by default so the view previews standalone.
    var onClose: () -> Void = {}

    /// The design canvas — identical to `iPadDuoView` so both live at one scale.
    private let design = CGSize(width: 1194, height: 834)

    /// Leading (list) pane fraction when flat. In a partial fold it's 0.5
    /// (`DuoArrangement` at fold 1).
    private let openRatio: CGFloat = 399.74 / 1194.0   // Figma 98:97 pane divider

    // Exact design hues (Figma), kept literal where they aren't in `DS`.
    private let lineColor    = Color(hex: "19191B")  // hairlines / pane divider
    private let bodyColor    = Color(hex: "FBFBFB")  // email body text
    private let subjectGray  = Color(hex: "DEDEDE")  // list subject / "To:"
    private let previewGray  = Color(hex: "8A8A8E")  // list preview
    private let dateGray     = Color(hex: "6E6E72")  // list date / recipient
    private let headerDate   = Color(hex: "87878B")  // message header date
    private let subtitleGray = Color(hex: "626265")  // "Updated Just Now"

    /// Monogram avatar fill — the periwinkle top→bottom gradient sampled from the
    /// reference screenshot (used for every avatar, list and header).
    private static let monogram = LinearGradient(
        colors: [Color(hex: "A6BEDD"), Color(hex: "7A88C1")],
        startPoint: .top, endPoint: .bottom)

    // The mailbox, mutable for delete/undo. Opens on its first email (Orkun's).
    @State private var inbox: [MailItem] = seedInbox
    @State private var selectedID: UUID? = seedInbox.first?.id

    // Compose sheet (docs/Mail-Interactions.md §3). The draft is never nil, so the
    // sheet still has content while it animates away; `composing` presents it.
    // `draftOrigin` is the draft as it opened, so ✕ only asks about real edits.
    @State private var composing = false
    @State private var draft = MailDraft(kind: .new, title: "New Message")
    @State private var draftOrigin = MailDraft(kind: .new, title: "New Message")
    @State private var composeFocus: ComposeField = .to
    /// The keyboard is up. Replies open without it; tapping a field brings it up.
    @State private var editing = false
    @State private var sent: (draft: MailDraft, origin: MailDraft)?   // "Undo Send" window
    @State private var sentTask: Task<Void, Never>?

    // Delete (§5). While `binning`, the message flies into the trash button;
    // `binningItem` keeps it drawn after it has left the inbox.
    @State private var binning = false
    @State private var binningItem: MailItem?
    @State private var trashed: (item: MailItem, index: Int)?     // "Undo" window
    @State private var trashTask: Task<Void, Never>?

    /// Fades the next email in after a delete (§5).
    @State private var messageOpacity: Double = 1
    /// Switching emails: the header rolls to the new values (`.numericText()`).
    private let switchAnimation = Animation.smooth(duration: 0.35)

    /// Bumped on each tap so that button's glyph bounces.
    @State private var taps: [String: Int] = [:]

    private let presentSpring = Animation.spring(response: 0.42, dampingFraction: 0.9)

    // Pose: flat (default split) or a partial fold (50/50). Gyro on device, the
    // tilt slider on the Simulator.
    @State private var motion = MotionManager()
    @State private var partialFold = false
    /// Simulator stand-in for the gyro: screen tilt in degrees (+ = right edge down),
    /// set by the sim-only tilt slider.
    @State private var simTilt: Double = 0
    /// The posture switch's own frost (0…1 of full), on top of the tilt's: it blurs
    /// the left half fully, the layout shifts under it, then it clears.
    @State private var switchFrost: Double = 0
    @State private var switching = false
    @State private var showReference = false   // dev: overlay the Figma 98:97 reference

    /// Tilt works as a switch: tilting **right** past `switchAngle` sets 50/50,
    /// tilting **left** past it sets the default split. Level keeps whichever was
    /// set last, so the layout never follows the tilt.
    private let switchAngle: Double = 10
    private let postureSnap = Animation.spring(response: 0.5, dampingFraction: 0.85)

    /// The selected email, if it's still in the inbox.
    private var current: MailItem? { inbox.first { $0.id == selectedID } }
    /// What the reading pane draws: the email being binned, else the selected one.
    private var shown: MailItem? { binningItem ?? current }

    // Compose sheet and keyboard frames on the canvas: the kit's Large Detent sheet
    // (Figma 12886:24188 flat, 12886:24452 partially folded) and keyboard (12409:2388), native
    // Duo points × k, plus the 4.25pt that centers the 1185.5-wide scaled display.
    private let k = ComposeCard.k
    private var sheetFrame: CGRect {
        partialFold
            ? CGRect(x: 4.25 + 8 * k, y: 82 * k, width: 468 * k, height: 587 * k)
            : CGRect(x: 4.25 + 149 * k, y: 82 * k, width: 653 * k, height: 587 * k)
    }
    private var keyboardHeight: CGFloat { DuoKeyboard.size.height * k }

    var body: some View {
        GeometryReader { geo in
            let scale = max(geo.size.width / design.width, geo.size.height / design.height)
            mailCanvas(fold: partialFold ? 1 : 0)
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

    // MARK: - Canvas: the split arrangement + crease + chrome

    private func mailCanvas(fold: Double) -> some View {
        ZStack(alignment: .topLeading) {
            DS.Background.primary

            // The split: list (leading) beside message (trailing), rebalancing to
            // 50/50 as the device folds.
            DuoArrangement(style: .split, fold: fold, openRatio: openRatio) {
                listPane
            } secondary: {
                detailPane
            }
            .frame(width: design.width, height: design.height)

            // Status bar — the reserved-region cluster, fixed at the top-right
            // (shared with the home via `DuoStatusBar`, outside the folding panes).
            DuoStatusBar().position(x: 1137, y: 86)

            // Crease: a soft scrim over the divider, deepening as it folds.
            creaseOverlay(fold: fold)

            // Dev: the Figma 98:97 reference overlaid for pixel-alignment (toggle
            // with the ⧉/□ button). Clean 1194×834 render (no device bezel), so it
            // sits 1:1 on the canvas — no bezel math needed.
            if showReference {
                Image("mail-reference")
                    .resizable()
                    .frame(width: design.width, height: design.height)
                    .opacity(0.5)
                    .allowsHitTesting(false)
            }

            // Left-edge swipe-back (mirrors iOS's edge swipe).
            Color.clear
                .frame(width: 20, height: design.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .onEnded { if $0.translation.width > 60 { onClose() } }
                )

            // Compose sheet: scrim, card, and the keyboard rising just behind it.
            if composing {
                Color.black.opacity(0.45)
                    .frame(width: design.width, height: design.height)
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .transition(.opacity)
            }
            if composing {
                let frame = sheetFrame
                ComposeCard(draft: $draft, focus: $composeFocus, editing: $editing,
                            isEdited: draft != draftOrigin,
                            visibleHeight: design.height - (editing ? keyboardHeight : 0) - frame.minY,
                            onClose: closeCompose)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                    .transition(.move(edge: .bottom))
            }
            if composing && editing {
                keyboard
                    .offset(y: design.height - keyboardHeight)
                    .transition(.move(edge: .bottom).animation(presentSpring.delay(0.05)))
            }

            // The fold frost on the screen surface, following the tilt.
            MailFoldFrost(motion: motion, simTilt: simTilt, switchFrost: switchFrost, size: design)

            // Dev controls, Simulator builds only: the tilt slider (no hinge or gyro
            // there) and the Figma reference overlay. Never shipped in the mini OS.
            #if targetEnvironment(simulator)
            tiltSlider.position(x: 850, y: 810)
            referenceButton.offset(x: 1120, y: 720)
            #endif
        }
        .frame(width: design.width, height: design.height, alignment: .topLeading)
    }

    /// A soft dark band centered on the moving divider, communicating the fold.
    private func creaseOverlay(fold: Double) -> some View {
        let f = CGFloat(min(max(fold, 0), 1))
        let lead = openRatio + (0.5 - openRatio) * f
        let x = design.width * lead
        return LinearGradient(
            stops: [.init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.38 * Double(f)), location: 0.5),
                    .init(color: .clear, location: 1)],
            startPoint: .leading, endPoint: .trailing)
            .frame(width: 90 * f, height: design.height)
            .position(x: x, y: design.height / 2)
            .allowsHitTesting(false)
            .opacity(f > 0.01 ? 1 : 0)
    }

    /// Sim-only stand-in for tilting the device (see `SimTiltSlider`).
    private var tiltSlider: some View {
        SimTiltSlider(tilt: $simTilt, switchAngle: switchAngle)
    }

    private var referenceButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) { showReference.toggle() }
        } label: {
            Image(systemName: showReference ? "square.on.square.fill" : "square.on.square")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(showReference ? DS.Accent.blue : DS.Label.primary)
                .frame(width: 40, height: 40)
                .liquidGlass(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Toggle Figma reference overlay")
    }

    // MARK: - Leading pane: the inbox list

    /// Fills the pane `DuoArrangement` gives it; vertical rhythm is fixed, widths
    /// flex to the pane so the split can rebalance.
    private var listPane: some View {
        GeometryReader { pane in
            let W = pane.size.width
            ZStack(alignment: .topLeading) {
                // Leading-pane controls, at the TOP of the pane (they act on the list).
                Button(action: onClose) { glassCircle("sidebar.leading") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to Home")
                    .offset(x: 47, y: 46)
                listPill.offset(x: W - 128 - 9, y: 46)            // trailing-aligned

                titleBlock.offset(x: 48, y: 116)
                listScroll(width: W).offset(x: 0, y: 210)          // rows fill W
                searchBar(width: W - 62).offset(x: 48, y: 729)

                // "Undo Send" window, floating just above Search (§3f).
                if sent != nil {
                    undoSendPill(width: W - 62)
                        .offset(x: 48, y: 729 - 12 - 52)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: W, height: pane.size.height, alignment: .topLeading)
        }
    }

    private func listScroll(width: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(inbox) { item in
                    // Row + its divider move as one, so a deleted row collapses cleanly.
                    VStack(spacing: 0) {
                        Button {
                            withAnimation(switchAnimation) { selectedID = item.id }
                        } label: {
                            emailRow(item, selected: selectedID == item.id, width: width)
                        }
                        .buttonStyle(.plain)

                        if item.id != inbox.last?.id {
                            lineColor.frame(height: 1)
                                .padding(.leading, 64).padding(.trailing, 24)
                        }
                    }
                    .transition(.opacity)
                }
            }
            .padding(.top, 14)
        }
        .frame(width: width, height: 519)
    }

    private func undoSendPill(width: CGFloat) -> some View {
        HStack {
            Text("Sending…")
                .font(.system(size: DS.TypeScale.body))
                .foregroundStyle(DS.Label.secondary)
            Spacer()
            Button("Undo Send", action: undoSend)
                .font(.system(size: DS.TypeScale.body, weight: .semibold))
                .foregroundStyle(DS.Accent.blue)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 22)
        .frame(width: width, height: 52)
        .liquidGlass(Capsule())
    }

    private func emailRow(_ mail: MailItem, selected: Bool, width: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(Self.monogram)
                .frame(width: 54, height: 54)
                .overlay(
                    Text(mail.initials)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(DS.Label.primary)
                )
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(mail.sender)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(DS.Label.primary)
                    Spacer(minLength: 8)
                    Text(mail.date)
                        .font(.system(size: 16))
                        .foregroundStyle(dateGray)
                }
                HStack(spacing: 5) {
                    Text(mail.subject)
                        .font(.system(size: 17))
                        .foregroundStyle(subjectGray)
                    if mail.hasAttachment {
                        Image(systemName: "paperclip")
                            .font(.system(size: 13))
                            .foregroundStyle(previewGray)
                    }
                }
                Text(mail.preview)
                    .font(.system(size: 16))
                    .foregroundStyle(previewGray)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(.leading, 64)      // list indented 16pt right of the "Inbox" title (x=48)
        .padding(.trailing, 28)
        .padding(.vertical, 14)
        .frame(width: width, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(selected ? Color.white.opacity(0.07) : .clear)
                .padding(.leading, 48).padding(.trailing, 12)
        )
        .contentShape(Rectangle())
    }

    // MARK: - Trailing pane: the message + control rail

    /// Message content flexes to the pane width; the vertical control rail stays
    /// pinned to the pane's (screen's) trailing edge.
    private func detailPaneBody(W: CGFloat, H: CGFloat) -> some View {
        // Message column from Figma 98:97: divider at x=399.74, header/body at
        // x=433.32 → 33.58 into this pane; message width 655.86; the trailing 104.82
        // is the reserved rail band.
        let msgLeading: CGFloat = 33.58
        let railZone: CGFloat = 104.82
        let msgW = max(240, W - msgLeading - railZone)
        // Delete flies the message into the trash button: 4th of 5 rail cells.
        let trash = UnitPoint(x: (W - 91.17 + 58.77 / 2) / W,
                              y: (239.36 + 321.11 / 5 * 3.5) / H)
        return ZStack(alignment: .topLeading) {
            // Message: fixed header + scrolling body region, flexing to msgW.
            if let item = shown {
                ZStack(alignment: .topLeading) {
                    lineColor.frame(width: msgW, height: 2).offset(x: msgLeading, y: 31.58)
                    header(item, width: msgW).offset(x: msgLeading, y: 47.32)
                    lineColor.frame(width: msgW, height: 2).offset(x: msgLeading, y: 118.68)
                    messageScroll(item, width: msgW).offset(x: msgLeading, y: 133.37)
                }
                .frame(width: W, height: H, alignment: .topLeading)
                .scaleEffect(binning ? 0.1 : 1, anchor: trash)
                .opacity(binning ? 0 : messageOpacity)
            } else {
                Text("No Mail")
                    .font(.system(size: DS.TypeScale.title3))
                    .foregroundStyle(DS.Label.secondary)
                    .frame(width: msgW, height: H)
                    .offset(x: msgLeading)
                    .transition(.opacity)
            }

            // Trailing vertical control axis, pinned to the trailing edge — compose
            // at (1102.83, 157.51), rail at (1102.83, 239.36), 58.77 wide (98:97).
            // (The status bar is a fixed reserved-region element — see `mailCanvas`.)
            composeButton.offset(x: W - 91.17, y: 157.51)
            actionRail.offset(x: W - 91.17, y: 239.36)

            // "Moved to Trash · Undo", bottom-center of the message column (§5).
            if trashed != nil {
                trashToast
                    .offset(x: msgLeading + (msgW - 300) / 2, y: H - 44 - 52)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: W, height: H, alignment: .topLeading)
    }

    private var detailPane: some View {
        GeometryReader { pane in
            detailPaneBody(W: pane.size.width, H: pane.size.height)
        }
    }

    private func messageScroll(_ detail: MailItem, width: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text(detail.subject)
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(DS.Label.primary)
                    .contentTransition(.numericText())
                    .padding(.bottom, 21)

                // The body cross-fades between emails; the lines above roll.
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 34) {
                        ForEach(detail.body, id: \.self) { line in
                            Text(line)
                        }
                    }
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(bodyColor)
                    .lineSpacing(4)

                    if detail.hasPhoto {
                        hikingPhoto
                            .frame(width: width, height: width * 397.72 / 656.91)   // 98:97 photo ratio
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .padding(.top, 58)
                    }
                }
                .id(detail.id)
                .transition(.opacity)
            }
            .frame(width: width, alignment: .leading)
            .padding(.bottom, 24)
        }
        .frame(width: width, height: design.height - 133.37 - 44)
    }

    // MARK: - Fixed list chrome

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Inbox")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(DS.Label.primary)
            Text("Updated Just Now")
                .font(.system(size: 15))
                .foregroundStyle(subtitleGray)
        }
    }

    private var listPill: some View {
        HStack(spacing: 0) {
            pillButton("line.3.horizontal.decrease")
            pillButton("ellipsis")
        }
        .frame(width: 128, height: 56)
        .liquidGlass(Capsule())
    }

    private func searchBar(width: CGFloat) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(DS.Label.secondary)
            Text("Search")
                .font(.system(size: 17))
                .foregroundStyle(DS.Label.secondary)
            Spacer()
            Image(systemName: "mic.fill")
                .font(.system(size: 16))
                .foregroundStyle(DS.Label.secondary)
        }
        .padding(.horizontal, 18)
        .frame(width: width, height: 61)
        .liquidGlass(Capsule())
    }

    // MARK: - Fixed message header (reflects the selected thread)

    private func header(_ detail: MailItem, width: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(Self.monogram)
                .frame(width: 54, height: 54)
                .overlay(
                    Text(detail.initials)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(DS.Label.primary)
                        .contentTransition(.numericText())
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(detail.sender)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(DS.Label.primary)
                    .contentTransition(.numericText())
                HStack(spacing: 5) {
                    Text("To:")
                        .foregroundStyle(subjectGray)
                    Text(detail.recipient)
                        .foregroundStyle(dateGray)
                        .contentTransition(.numericText())
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DS.Label.tertiary)
                }
                .font(.system(size: 17))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                Text(detail.date)
                    .font(.system(size: 18))
                    .foregroundStyle(headerDate)
                    .contentTransition(.numericText())
                if detail.hasAttachment {
                    Image(systemName: "paperclip")
                        .font(.system(size: 15))
                        .foregroundStyle(headerDate)
                }
            }
        }
        .frame(width: width, alignment: .leading)
    }

    /// The email's photo. Uses the real `mail-photo` asset if present; otherwise
    /// a canopy-toned placeholder.
    private var hikingPhoto: some View {
        Group {
            if UIImage(named: "mail-photo") != nil {
                Image("mail-photo")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(
                    colors: [Color(hex: "16301F"), Color(hex: "2E6B4F"), Color(hex: "7FB2CE")],
                    startPoint: .bottom, endPoint: .top
                )
                .overlay(
                    Image(systemName: "tree.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.white.opacity(0.22))
                )
            }
        }
    }

    // MARK: - Trailing vertical control axis

    private var composeButton: some View {
        railButton("square.and.pencil", enabled: true) { openCompose(.new) }
            .frame(width: 58.77, height: 58.77)   // 98:97 Frame 41
            .liquidGlass(Circle())
            .accessibilityLabel("Compose")
    }

    private var actionRail: some View {
        VStack(spacing: 0) {
            ForEach(RailAction.allCases, id: \.self) { action in
                railButton(action.symbol, enabled: current != nil) { perform(action) }
                    .frame(width: 58.77, height: 321.11 / 5.0)
                    .accessibilityLabel(action.label)
            }
        }
        .frame(width: 58.77, height: 321.11)   // 98:97 Frame 42/45
        .liquidGlass(Capsule())
    }

    private enum RailAction: CaseIterable {
        case reply, replyAll, forward, trash, move

        var symbol: String {
            switch self {
            case .reply:    "arrowshape.turn.up.left"
            case .replyAll: "arrowshape.turn.up.left.2"
            case .forward:  "arrowshape.turn.up.right"
            case .trash:    "trash"
            case .move:     "folder"
            }
        }

        var label: String {
            switch self {
            case .reply:    "Reply"
            case .replyAll: "Reply All"
            case .forward:  "Forward"
            case .trash:    "Delete"
            case .move:     "Move"
            }
        }
    }

    private func perform(_ action: RailAction) {
        switch action {
        case .reply:    openCompose(.reply)
        case .replyAll: openCompose(.replyAll)
        case .forward:  openCompose(.forward)
        case .trash:    deleteSelected()
        case .move:     break   // Folder / Move isn't designed yet (§7)
        }
    }

    // MARK: - Small shared pieces

    /// A rail control: presses in, then its glyph bounces as the action fires (§2).
    private func railButton(_ symbol: String, enabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button {
            taps[symbol, default: 0] += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(enabled ? DS.Label.primary : DS.Label.tertiary)
                .symbolEffect(.bounce, value: taps[symbol, default: 0])
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(RailPressStyle())
        .disabled(!enabled)
    }

    private func glassCircle(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(DS.Label.primary)
            .frame(width: 56, height: 56)
            .liquidGlass(Circle())
    }

    private func pillButton(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(DS.Label.primary)
            .frame(width: 64, height: 56)
    }

    // MARK: - Posture switch from the gyro — same tilt axis as `iPadDuoView`.

    /// Tilt in degrees (+ = right edge down) from the gyro or the sim slider.
    /// Past `switchAngle` the posture switches in three beats: the left half blurs
    /// fully, the layout shifts under the blur (the divider only moves within the
    /// left half), then the blur clears back to what the tilt calls for.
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

    // MARK: - Compose (docs/Mail-Interactions.md §3–4)

    private func openCompose(_ kind: ComposeKind) {
        draft = makeDraft(kind, from: current)
        draftOrigin = draft
        composeFocus = kind.initialFocus
        withAnimation(presentSpring) {
            composing = true
            editing = kind.opensKeyboard
        }
    }

    private func closeCompose(_ how: ComposeClose) {
        if how == .send {
            draft.commitRecipients()
            showUndoSend(draft, origin: draftOrigin)
        }
        withAnimation(presentSpring) {
            composing = false
            editing = false
        }
    }

    private func showUndoSend(_ outgoing: MailDraft, origin: MailDraft) {
        sentTask?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { sent = (outgoing, origin) }
        sentTask = Task {
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { sent = nil }
        }
    }

    /// Undo Send reopens the sheet with the message as it was sent.
    private func undoSend() {
        guard let window = sent else { return }
        let (outgoing, origin) = (window.draft, window.origin)
        sentTask?.cancel()
        composeFocus = .body
        withAnimation(.easeOut(duration: 0.2)) { sent = nil }
        draft = outgoing
        draftOrigin = origin
        withAnimation(presentSpring) {
            composing = true
            editing = true
        }
    }

    /// The prefill for each action (§4). The user is Danny Rico, so they're left out
    /// of Reply All.
    private func makeDraft(_ kind: ComposeKind, from item: MailItem?) -> MailDraft {
        guard let item, kind != .new else { return MailDraft(kind: .new, title: "New Message") }
        let subject = item.subject
        switch kind {
        case .new:
            return MailDraft(kind: .new, title: "New Message")
        case .reply, .replyAll:
            let re = subject.hasPrefix("Re: ") ? subject : "Re: \(subject)"
            return MailDraft(
                kind: kind, title: re,
                to: [item.sender],
                cc: kind == .replyAll ? item.cc.filter { $0 != "Danny Rico" } : [],
                subject: re,
                quote: MailQuote(header: ["On \(item.date), \(item.sender) wrote:"],
                                 lines: item.body))
        case .forward:
            let fwd = "Fwd: \(subject)"
            return MailDraft(
                kind: .forward, title: fwd,
                subject: fwd,
                quote: MailQuote(header: ["Begin forwarded message:",
                                          "From: \(item.sender)",
                                          "Subject: \(subject)",
                                          "Date: \(item.date)",
                                          "To: \(item.recipient)"],
                                 lines: item.body),
                attachPhoto: item.hasPhoto)
        }
    }

    /// `DuoKeyboard` at native size scaled by k, on a bed that runs edge to edge. Keys
    /// edit whichever compose field has focus.
    private var keyboard: some View {
        ZStack(alignment: .topLeading) {
            DuoKeyboard.bedColor
            DuoKeyboard(
                onKey: { draft.type($0, in: composeFocus) },
                onReturn: { composeFocus = draft.returnKey(in: composeFocus) },
                onDelete: { draft.deleteBackward(in: composeFocus) }
            )
            .frame(width: DuoKeyboard.size.width, height: DuoKeyboard.size.height)
            .scaleEffect(k, anchor: .topLeading)
            .offset(x: 4.25)
        }
        .frame(width: design.width, height: keyboardHeight, alignment: .topLeading)
    }

    // MARK: - Delete (§5)

    private func deleteSelected() {
        guard let item = current,
              let index = inbox.firstIndex(where: { $0.id == item.id }) else { return }
        binningItem = item
        withAnimation(.easeIn(duration: 0.35)) { binning = true }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            inbox.remove(at: index)
            trashed = (item, index)
        }
        // The row below takes its place; the row above if it was the last.
        let next = index < inbox.count ? inbox[index] : inbox.last
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            messageOpacity = 0          // swap to the next email while it's invisible
            binningItem = nil
            binning = false
            selectedID = next?.id
            try? await Task.sleep(for: .milliseconds(16))
            withAnimation(.easeOut(duration: 0.2)) { messageOpacity = 1 }
        }
        trashTask?.cancel()
        trashTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { trashed = nil }
        }
    }

    /// Undo puts the row back and zooms the message back out of the trash button.
    private func undoDelete() {
        guard let window = trashed else { return }
        let (item, index) = (window.item, window.index)
        trashTask?.cancel()
        binning = true
        selectedID = item.id
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            inbox.insert(item, at: min(index, inbox.count))
            trashed = nil
        }
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { binning = false }
        }
    }

    private var trashToast: some View {
        HStack {
            Text("Moved to Trash")
                .font(.system(size: DS.TypeScale.body))
                .foregroundStyle(DS.Label.primary)
            Spacer()
            Button("Undo", action: undoDelete)
                .font(.system(size: DS.TypeScale.body, weight: .semibold))
                .foregroundStyle(DS.Accent.blue)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 22)
        .frame(width: 300, height: 52)
        .liquidGlass(Capsule())
    }
}

/// Rail press feedback (§2): the control sinks to 0.92 with a soft highlight behind
/// its glyph.
struct RailPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Circle()
                    .fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0))
                    .frame(width: 46, height: 46)
            )
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

// MARK: - Sample data

private struct MailItem: Identifiable {
    let id = UUID()
    let initials: String
    let sender: String
    let date: String
    let subject: String
    let preview: String
    let hasAttachment: Bool
    let recipient: String
    var cc: [String] = []
    let body: [String]
    let hasPhoto: Bool
}

/// The inbox, newest first. The first email is the reference screenshot's (Orkun's
/// note with the redwood photo), selected on launch. It's dated 9/8/26 rather than the
/// Figma's 8/28/26 so it sorts first, and Cc's Xiaomeng so Reply All differs from Reply.
private let seedInbox: [MailItem] = [
    MailItem(initials: "OK", sender: "Orkun Kucuksevim", date: "9/8/26",
             subject: "New hiking trail",
             preview: "Hello Danny, We found a new trail when we were exploring…",
             hasAttachment: true, recipient: "Danny Rico", cc: ["Xiaomeng Zhong"],
             body: [
                "Hello Danny,",
                "We found a new trail when we were exploring Muir. It wasn't crowded and had a great view.",
                "Have you been on any good hikes lately? Looking for recommendations!",
             ], hasPhoto: true),
    MailItem(initials: "LI", sender: "Leticia Ibarra", date: "9/7/26",
             subject: "Next episode's guest",
             preview: "Morning! I was put in touch with Tania by a mutual…",
             hasAttachment: false, recipient: "Danny Rico",
             body: [
                "Morning!",
                "I was put in touch with Tania by a mutual friend, and she'd be perfect for the next episode. Want me to set up an intro call this week?",
             ], hasPhoto: false),
    MailItem(initials: "AW", sender: "Anthony Wu", date: "9/7/26",
             subject: "Invite edits",
             preview: "Hey Danny, We're loving the invite! A few questions:…",
             hasAttachment: true, recipient: "Danny Rico",
             body: [
                "Hey Danny,",
                "We're loving the invite! A few questions: can we bump the start time to 7, and should we add a plus-one line? Happy to make the edits on our end.",
             ], hasPhoto: false),
    MailItem(initials: "JC", sender: "Jenny Court", date: "9/6/26",
             subject: "Reunion road trip pics",
             preview: "Hey, y'all! Here are my selects (that's what pro…",
             hasAttachment: true, recipient: "Danny Rico",
             body: [
                "Hey, y'all!",
                "Here are my selects (that's what pros call them). Took forever to narrow down — the coast stretch was unreal. Full album to follow!",
             ], hasPhoto: false),
    MailItem(initials: "XZ", sender: "Xiaomeng Zhong", date: "9/5/26",
             subject: "Fun memories",
             preview: "Hi Danny, Found this photo! Can you believe it's been…",
             hasAttachment: true, recipient: "Danny Rico",
             body: [
                "Hi Danny,",
                "Found this photo! Can you believe it's been ten years since the trip? We should do it again soon. Miss you all.",
             ], hasPhoto: false),
]

#Preview {
    MailDuoView()
}

// MARK: - Fold frost

/// The home's fold frost, driven by Mail's tilt. Tilting either way (right toward
/// 50/50, left toward the default split) frosts the left half from its outer edge,
/// the folding side. It deepens with the tilt angle and clears when level, while
/// the layout itself snaps at the switch angle.
///
/// Its own view so only it re-renders with the 60 Hz gyro, not all of Mail. On
/// the Simulator (no gyro) it follows `simTilt`, animating its spring back to level.
struct MailFoldFrost: View, Animatable {
    let motion: MotionManager
    /// Sim tilt in degrees (+ = right edge down).
    var simTilt: Double
    /// The posture switch's frost, 0…1 of full; the frost shows whichever is heavier.
    var switchFrost: Double
    let size: CGSize

    /// Same cap, gain and deadzone as `iPadDuoView`: fold = |tilt| / 90° × 1.6.
    static let maxFold: Double = 0.85
    private static let gain: Double = 1.6
    private static let deadzone: Double = 0.03
    /// Slider travel each way: just past the tilt where the frost maxes out.
    static let simRange: Double = 50

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(simTilt, switchFrost) }
        set { simTilt = newValue.first; switchFrost = newValue.second }
    }

    var body: some View {
        let tilt = motion.isUsingGyro ? Self.rightTilt(motion) : simTilt
        let fold = max(abs(tilt) / 90 * Self.gain - Self.deadzone, 0)
        FoldFrost(fold: min(max(fold, switchFrost * Self.maxFold), Self.maxFold), size: size)
    }

    /// Screen-space tilt in degrees from the gyro: + = right edge down, − = left
    /// edge down, 0 = level. `gy` is the long-axis tilt as a fraction of 90°; the
    /// orientation flip makes it screen-relative, where a negative roll is right-down.
    static func rightTilt(_ motion: MotionManager) -> Double {
        let orientation = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.effectiveGeometry.interfaceOrientation ?? .landscapeRight
        let roll = (orientation == .landscapeLeft) ? -motion.gy : motion.gy
        return -roll * 90
    }
}

// MARK: - Sim tilt slider

/// Sim-only stand-in for tilting the device, shared by the Duo apps that switch
/// posture on tilt (Mail, Notes): drag the thumb left or right and the app reacts as
/// it would to the gyro. The frost tracks the angle, and the posture switches past
/// `switchAngle`. Let go and it springs back to level, which keeps the pose, like
/// setting the device down.
struct SimTiltSlider: View {
    @Binding var tilt: Double
    let switchAngle: Double

    var body: some View {
        let track: CGFloat = 220, range = MailFoldFrost.simRange
        let x = CGFloat(tilt / range) * track / 2
        return HStack(spacing: 12) {
            Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(DS.Label.secondary)
            ZStack {
                Capsule().fill(.white.opacity(0.18)).frame(width: track, height: 4)
                // Switch-angle ticks: past these the posture flips.
                ForEach([-1.0, 1.0], id: \.self) { side in
                    Capsule().fill(.white.opacity(0.45))
                        .frame(width: 2, height: 12)
                        .offset(x: CGFloat(side * switchAngle / range) * track / 2)
                }
                Circle().fill(.white)
                    .frame(width: 22, height: 22)
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
                    .offset(x: x)
            }
            .frame(width: track + 22, height: 32)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        let v = (g.location.x - (track + 22) / 2) / (track / 2)
                        tilt = Double(min(max(v, -1), 1)) * range
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { tilt = 0 }
                    }
            )
            Text("\(Int(tilt.rounded()))°")
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(DS.Label.primary)
                .frame(width: 36, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .frame(height: 40)
        .liquidGlass(Capsule())
        .accessibilityLabel("Tilt (sim)")
    }
}
