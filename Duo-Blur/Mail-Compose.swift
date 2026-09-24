import SwiftUI

// MARK: - Draft model

/// What opened the compose sheet. It decides the prefill and where the cursor starts
/// (docs/Mail-Interactions.md §4).
enum ComposeKind {
    case new, reply, replyAll, forward

    var initialFocus: ComposeField {
        switch self {
        case .new, .forward:    .to
        case .reply, .replyAll: .body
        }
    }

    /// Compose and Forward start by typing a recipient, so the keyboard comes up with
    /// the sheet. Replies open for reading; the first tap into a field brings it up.
    var opensKeyboard: Bool { self == .new || self == .forward }
}

enum ComposeField: Hashable { case to, cc, bcc, subject, body }

/// How the sheet was closed.
enum ComposeClose { case discard, save, send }

/// The original message, quoted under a reply or carried below a forward.
struct MailQuote: Equatable {
    var header: [String]
    var lines: [String]
}

/// Everything in the compose sheet. The keyboard edits it through `type`,
/// `deleteBackward` and `returnKey`, so the card and the keyboard can be separate views
/// with their own frames and entrance timing.
struct MailDraft: Equatable {
    var kind: ComposeKind
    var title: String
    var to: [String] = []
    var cc: [String] = []
    var bcc: [String] = []
    var toInput = ""
    var ccInput = ""
    var bccInput = ""
    var subject = ""
    var body = ""
    var quote: MailQuote?
    var attachPhoto = false

    /// Send needs at least one recipient; a half-typed name counts.
    var canSend: Bool { !to.isEmpty || !toInput.trimmingCharacters(in: .whitespaces).isEmpty }

    mutating func type(_ key: String, in field: ComposeField) {
        switch field {
        case .to:      toInput  += Self.cased(key, after: toInput, capitalizeWords: true)
        case .cc:      ccInput  += Self.cased(key, after: ccInput, capitalizeWords: true)
        case .bcc:     bccInput += Self.cased(key, after: bccInput, capitalizeWords: true)
        case .subject: subject  += Self.cased(key, after: subject)
        case .body:    body     += Self.cased(key, after: body)
        }
    }

    /// Delete removes a character; on an empty recipient field it removes the last token.
    mutating func deleteBackward(in field: ComposeField) {
        switch field {
        case .to:      Self.backspace(&to, &toInput)
        case .cc:      Self.backspace(&cc, &ccInput)
        case .bcc:     Self.backspace(&bcc, &bccInput)
        case .subject: if !subject.isEmpty { subject.removeLast() }
        case .body:    if !body.isEmpty { body.removeLast() }
        }
    }

    /// Return turns a typed name into a token (or, with nothing typed, moves on), moves
    /// from Subject to the body, and is a line break in the body. Returns the next focus.
    mutating func returnKey(in field: ComposeField) -> ComposeField {
        switch field {
        case .to:      return Self.commit(&to, &toInput) ? .to : .subject
        case .cc:      return Self.commit(&cc, &ccInput) ? .cc : .subject
        case .bcc:     return Self.commit(&bcc, &bccInput) ? .bcc : .subject
        case .subject: return .body
        case .body:
            body += "\n"
            return .body
        }
    }

    /// Turns any half-typed recipients into tokens, ready to send.
    mutating func commitRecipients() {
        Self.commit(&to, &toInput)
        Self.commit(&cc, &ccInput)
        Self.commit(&bcc, &bccInput)
    }

    @discardableResult
    private static func commit(_ tokens: inout [String], _ input: inout String) -> Bool {
        let name = input.trimmingCharacters(in: .whitespaces)
        input = ""
        guard !name.isEmpty else { return false }
        tokens.append(name)
        return true
    }

    private static func backspace(_ tokens: inout [String], _ input: inout String) {
        if input.isEmpty { _ = tokens.popLast() } else { input.removeLast() }
    }

    /// The keyboard sends capitals; lowercase them except at the start of a sentence
    /// (or of each word, for names).
    private static func cased(_ key: String, after text: String, capitalizeWords: Bool = false) -> String {
        guard key != " " else { return " " }
        let sentenceStart = text.isEmpty || text.hasSuffix("\n")
            || [". ", "! ", "? "].contains { text.hasSuffix($0) }
        let wordStart = capitalizeWords && text.hasSuffix(" ")
        return (sentenceStart || wordStart) ? key.uppercased() : key.lowercased()
    }
}

// MARK: - Compose card

/// The compose sheet card: the Duo kit's **Large Detent** sheet (Figma 12886:24188, and
/// 12886:24452 when folded), drawn on Mail's 1194×834 canvas. Kit values are native Duo
/// points × `k`. The caller positions the card and supplies the keyboard.
struct ComposeCard: View {
    @Binding var draft: MailDraft
    @Binding var focus: ComposeField
    /// The keyboard is up. Tapping a field sets it; the caret only shows while editing.
    @Binding var editing: Bool
    /// Whether the draft changed since the sheet opened; decides if ✕ asks first.
    var isEdited: Bool
    /// How much of the card shows above the keyboard.
    var visibleHeight: CGFloat
    var onClose: (ComposeClose) -> Void

    static let k: CGFloat = 834.0 / 669.0

    @State private var confirmClose = false
    @State private var showCc = false
    @State private var showBcc = false
    @GestureState private var drag: CGFloat = 0

    // Kit metrics (Figma 12887:20774), native × k.
    private let k = ComposeCard.k
    private var toolbarH: CGFloat { 76 * k }
    private var button: CGFloat { 48 * k }
    private var inset: CGFloat { 16 * k }
    private var titleX: CGFloat { 76 * k }
    private var corner: CGFloat { 40 * k }
    private var rowH: CGFloat { 44 * k }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .topLeading) {
                UnevenRoundedRectangle(topLeadingRadius: corner, topTrailingRadius: corner,
                                       style: .continuous)
                    .fill(DS.Background.secondary)

                VStack(spacing: 0) {
                    toolbar(width: w)
                    content
                }
                .frame(width: w, height: visibleHeight, alignment: .top)

                if confirmClose { closeMenu }
            }
        }
        .offset(y: drag)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: drag)
        .onAppear { showCc = !draft.cc.isEmpty }
    }

    private func requestClose() {
        if isEdited {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { confirmClose = true }
        } else {
            onClose(.discard)
        }
    }

    // MARK: Toolbar — ✕ · title · Send, with the grabber

    private func toolbar(width w: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            Capsule()
                .fill(DS.Label.tertiary)
                .frame(width: 60 * k, height: 4 * k)
                .offset(x: (w - 60 * k) / 2, y: 10 * k)

            Button(action: requestClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(DS.Label.primary)
                    .frame(width: button, height: button)
                    .liquidGlass(Circle())
            }
            .buttonStyle(.plain)
            .offset(x: inset, y: inset)
            .accessibilityLabel("Close")

            Text(draft.title)
                .font(.system(size: DS.TypeScale.title2, weight: .semibold))
                .tracking(-0.43 * k)
                .foregroundStyle(DS.Label.primary)
                .lineLimit(1)
                .frame(width: w - titleX - 2 * inset - button, height: button, alignment: .leading)
                .offset(x: titleX, y: inset)

            Button { onClose(.send) } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(draft.canSend ? Color.white : DS.Label.tertiary)
                    .frame(width: button, height: button)
                    .background(Circle().fill(draft.canSend ? DS.Accent.blue : DS.Gray.gray3))
            }
            .buttonStyle(.plain)
            .disabled(!draft.canSend)
            .offset(x: w - inset - button, y: inset)
            .accessibilityLabel("Send")
        }
        .frame(width: w, height: toolbarH)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 8)
                .updating($drag) { value, state, _ in state = max(0, value.translation.height) }
                .onEnded { if $0.translation.height > 120 { requestClose() } }
        )
    }

    // MARK: Fields + body, scrolling together like iOS Mail

    private var content: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    row("To:", tap: { edit(.to) }) { recipients(draft.to, draft.toInput, .to) }
                        .id(ComposeField.to)
                    if showCc {
                        row("Cc:", tap: { edit(.cc) }) { recipients(draft.cc, draft.ccInput, .cc) }
                            .id(ComposeField.cc)
                    }
                    if showBcc {
                        row("Bcc:", tap: { edit(.bcc) }) { recipients(draft.bcc, draft.bccInput, .bcc) }
                            .id(ComposeField.bcc)
                        row("From:", tap: {}) { fromAddress }
                    } else {
                        row(showCc ? "Bcc, From:" : "Cc/Bcc, From:", tap: expandCopies) { fromAddress }
                    }
                    row("Subject:", tap: { edit(.subject) }) { typed(draft.subject, .subject) }
                        .id(ComposeField.subject)
                    messageBody
                }
            }
            .onChange(of: focus) { _, field in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(field) }
            }
            .onAppear { proxy.scrollTo(focus) }
        }
    }

    private func edit(_ field: ComposeField) {
        focus = field
        if !editing {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) { editing = true }
        }
    }

    private func expandCopies() {
        withAnimation(.easeOut(duration: 0.2)) {
            if showCc { showBcc = true } else { showCc = true }
        }
        edit(showBcc ? .bcc : .cc)
    }

    private var fromAddress: some View {
        Text(verbatim: "danny@icloud.com")   // verbatim: no auto-linking
            .font(.system(size: DS.TypeScale.body))
            .foregroundStyle(DS.Label.secondary)
    }

    private func row<V: View>(_ label: String, tap: @escaping () -> Void,
                              @ViewBuilder value: () -> V) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: DS.TypeScale.body))
                .foregroundStyle(DS.Label.secondary)
            value()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, inset)
        .frame(height: rowH)
        .overlay(alignment: .bottom) {
            DS.Separator.opaque.frame(height: 1).padding(.leading, inset)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: tap)
    }

    private func recipients(_ tokens: [String], _ input: String, _ field: ComposeField) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { _, name in
                Text(name)
                    .font(.system(size: DS.TypeScale.body))
                    .foregroundStyle(DS.Accent.blue)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(DS.Background.tertiary))
            }
            typed(input, field)
        }
        .lineLimit(1)
    }

    /// Text with the blinking accent caret at its end when `field` has focus.
    private func typed(_ text: String, _ field: ComposeField,
                       size: CGFloat = DS.TypeScale.body, weight: Font.Weight = .regular) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let blinkOn = Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            let caret = Text("|").foregroundStyle(editing && focus == field && blinkOn ? DS.Accent.blue : .clear)
            Text("\(Text(text).foregroundStyle(DS.Label.primary))\(caret)")
                .font(.system(size: size, weight: weight))
        }
    }

    private var messageBody: some View {
        VStack(alignment: .leading, spacing: 18) {
            typed(draft.body, .body, size: 19, weight: .medium)
                .lineSpacing(4)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
                .contentShape(Rectangle())
                .onTapGesture { edit(.body) }
                .id(ComposeField.body)   // scroll to the typing line, not the whole quote

            if let quote = draft.quote { quoteBlock(quote) }

            if draft.attachPhoto, UIImage(named: "mail-photo") != nil {
                Image("mail-photo")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 240, height: 145)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(.horizontal, inset)
        .padding(.top, 14)
        .padding(.bottom, 24)
    }

    private func quoteBlock(_ quote: MailQuote) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(quote.header.enumerated()), id: \.offset) { _, line in
                Text(line).font(.system(size: DS.TypeScale.subheadline))
            }
            ForEach(Array(quote.lines.enumerated()), id: \.offset) { _, line in
                Text(line).font(.system(size: 19))
            }
        }
        .foregroundStyle(DS.Label.secondary)
        .padding(.leading, 15)
        .overlay(alignment: .leading) { Capsule().fill(DS.Accent.blue).frame(width: 3) }
    }

    // MARK: Close confirmation — anchored to ✕

    private var closeMenu: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.001)
                .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { confirmClose = false } }
            VStack(spacing: 0) {
                menuItem("Delete Draft", color: DS.Accent.red) { onClose(.discard) }
                DS.Separator.opaque.frame(height: 1)
                menuItem("Save Draft", color: DS.Label.primary) { onClose(.save) }
            }
            .frame(width: 240)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(DS.Background.tertiary))
            .shadow(color: .black.opacity(0.4), radius: 20, y: 8)
            .offset(x: inset, y: inset + button + 8)
            .transition(.scale(scale: 0.9, anchor: .topLeading).combined(with: .opacity))
        }
    }

    private func menuItem(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: DS.TypeScale.body))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
