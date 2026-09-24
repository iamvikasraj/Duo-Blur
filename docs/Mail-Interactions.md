# Mail — tap interactions (design)

The design for Mail's action taps: **Compose, Reply, Reply All, Forward, Delete**. It
follows the iPad Duo Mini OS rules (`CLAUDE.md`), Apple's iPhone Duo HIG, and the Duo
kit's sheet and keyboard examples (Figma `df6HrKQt8npjGiFRdxielY`, section `12886:17523`).

Coordinates are given two ways: **native** Duo points (951×669), and the **Mail canvas**
(1194×834, the Figma `98:97` frame Mail is built on). To convert, multiply native by
`k = 834/669 = 1.2466` and add a 4.25 pt x-offset, which centers the 1185.5-wide scaled
display in 1194.

---

## 1. Principles

- **One compose sheet for four actions.** Compose, Reply, Reply All and Forward open the
  same sheet. Only what's prefilled and where the cursor starts are different.
- **Sheets respect the fold.** Flat: the sheet is a centered card. In a partial fold
  it moves to the **leading half**, which leaves the original message readable on the
  trailing half. That's the Duo's reason to exist.
- **Controls stay near what they affect.** The sheet has its own ✕ and Send. The rail
  behind it dims and stops responding.
- **Nothing destructive needs a confirmation.** Delete moves to Trash, which is
  recoverable, so it acts immediately and offers **Undo**, as iOS Mail does.
- **Every rail control is a real button with press feedback.** Today they're static
  glyphs.

---

## 2. Rail buttons — press feedback (all taps)

| State | Treatment |
|---|---|
| Pressed | Glyph and its hit area scale to **0.92**, with a subtle glass highlight behind the glyph. Spring (response 0.25, damping 0.8). |
| Released → action | The glyph plays a **bounce** symbol effect once. |
| Disabled | Glyph at `DS.Label.tertiary`, no press effect. Not used yet. |

Hit area: the full 58.77 × 64.2 cell in the action capsule, and the full 58.77 circle for
Compose.

---

## 3. The compose sheet (shared)

### 3a. Geometry — from the kit

| | Native (Figma) | Mail canvas |
|---|---|---|
| **Flat** card — Large Detent `12886:24188` | `(149, 82)` 653 × 587 | `(190, 102)` 814 × 732 |
| **Partial fold** card — Large Detent (Folded) `12886:24452` | `(8, 82)` 468 × 587 | `(14, 102)` 583 × 732, right edge = the fold |
| Card toolbar | 76 tall | 94.7 tall |
| ✕ Close (leading) | `(16, 16)` 48 × 48 | `(20, 20)` 59.8 |
| Title | `(76, 29)`, 17 semibold | `(95, 36)`, 22 semibold (17 × k, snapped) |
| **Send** (trailing) | `(589, 16)` open, `(404, 16)` folded, 48 × 48 | `(734, 20)` / `(504, 20)`, 59.8 |
| Grabber | 60 × 4, top-center, y 10 | 75 × 5, y 12.5 |
| Side margins | 16 | 20 |
| Keyboard — `DuoKeyboard`, `12409:2388` | 951 × 275, bottom | 1185.5 × 343, `y = 491` |

The card runs off the bottom edge, like the kit. The keyboard sits over the card's lower
part. With the keyboard up, the visible area of the card runs from y 197 to 491, which
fits the header fields plus the first lines of the body.

### 3b. Look (dark mode)

| Element | Token |
|---|---|
| Card fill | `DS.Background.secondary` `#1C1C1E` (one step lighter than Mail's black) |
| Scrim | Kit value `Overlays/Default` `#00000033` is the light-mode value. On black Mail it's invisible, so dark mode uses **black 45%** (proposal). |
| Close ✕ | Glass circle, `xmark`, `DS.Label.primary`. Same component as Mail's other glass circles. |
| Send | Filled circle `DS.Accent.blue`, `arrow.up` semibold white. Disabled: `DS.Gray.gray3` fill, `DS.Label.tertiary` glyph. |
| Field labels ("To:", "Cc:", "Subject:") | 17, `DS.Label.secondary` |
| Field values | 17, `DS.Label.primary`. Recipients are tokens: capsule, `DS.Accent.blue` text on `DS.Background.tertiary`. |
| Field separators | 1 pt `DS.Separator.opaque`, inset 20 |
| Body | 19 medium, matching the message body in the reading pane |
| Quoted text | 19 regular, `DS.Label.secondary`, with a 3 pt `DS.Accent.blue` bar on the leading edge |
| Card corner | Concentric with the display corner. ⛳️ exact radius from `get_design_context` on `12886:24188` at build time. |

### 3c. Fields, top to bottom

1. **To:** recipient tokens, then the text cursor.
2. **Cc/Bcc, From:** collapsed into one row. Tapping it expands to Cc, Bcc and From
   (`danny@icloud.com`).
3. **Subject:**
4. **Body:** free text, then the quoted or forwarded block if there is one.

### 3d. Typing

- `DuoKeyboard.onKey` types into the **focused field**, which shows a blinking caret in
  `DS.Accent.blue`.
- **Return** in To makes the typed name a token. In Subject it moves focus to the body.
  In the body it inserts a line break.
- **Delete** removes a character. On an empty To field it removes the last token.
- Tapping a field focuses it.

### 3e. States and rules

- **Send is enabled** once To has at least one recipient.
- **Dismiss with ✕**, or by dragging the grabber down more than 120 pt:
  - If the draft is unchanged from how it opened, it closes immediately.
  - If it was edited, a menu anchored to ✕ offers **Delete Draft** (`DS.Accent.red`) or
    **Save Draft**. Save Draft just closes for now, since there's no Drafts mailbox yet.
- **Folding while the sheet is open**: the card animates between its flat and partial-fold frames
  with Mail's posture spring (response 0.5, damping 0.85), in step with the split behind it.

### 3f. Motion

| Moment | Motion |
|---|---|
| Open | Card rises from below its final frame. Spring (response 0.42, damping 0.9). Scrim fades in over 0.25 s. The keyboard rises with the card, 0.05 s behind. |
| Close / Delete Draft | Reverse of Open. |
| **Send** | Card and keyboard slide down and away (as Close). Then an **"Sending… · Undo Send"** glass capsule appears at the bottom of the list pane, above Search, for **10 s** (iOS default). Undo reopens the sheet with the draft. |

---

## 4. Per-action prefill

The open email in the running app is **Orkun Kucuksevim**'s "New hiking trail" (sent
8/28/26, to Danny Rico, with the redwood photo).

| Tap | Sheet title | To | Cc | Subject | Body | Cursor starts in |
|---|---|---|---|---|---|---|
| **Compose** `square.and.pencil` | New Message | — | — | — | empty | **To** |
| **Reply** `arrowshape.turn.up.left` | Re: New hiking trail | Orkun Kucuksevim | — | Re: New hiking trail | blank line, then quote: "On 8/28/26, Orkun Kucuksevim wrote:" + original text. Photo **not** included. | **Body**, top |
| **Reply All** `arrowshape.turn.up.left.2` | Re: New hiking trail | Orkun Kucuksevim | everyone else on the original (Danny, the user, excluded) | Re: New hiking trail | same as Reply | **Body**, top |
| **Forward** `arrowshape.turn.up.right` | Fwd: New hiking trail | — | — | Fwd: New hiking trail | blank line, then "Begin forwarded message:" header (From / Subject / Date / To) + original text + the **photo** as an attachment | **To** |

Reply All only differs from Reply when the original has other recipients. The sample
email gets **Cc: Xiaomeng Zhong** so the difference is visible.

---

## 5. Delete — `trash`

No sheet and no confirmation.

1. **Tap:** the trash glyph bounces.
2. **Into the bin:** the reading pane's content (header, body, photo) scales down toward
   the trash button, to 0.1, and fades out. 0.35 s ease-in.
3. **At the same time**, the email's row in the list collapses (height and opacity to 0)
   and the rows below slide up. Spring (response 0.35, damping 0.9).
4. **Next email:** the row **below** becomes selected and its message fades in (0.2 s).
   If it was the last row, the row **above** is used. If the inbox is now empty, the
   reading pane shows **"No Mail"** (20, `DS.Label.secondary`, centered).
5. **Undo:** a glass capsule **"Moved to Trash · Undo"**, with Undo in `DS.Accent.blue`,
   sits at the bottom-center of the reading pane for **4 s**. Undo puts the row back at its
   old position, selects it, and zooms the message back out of the trash button (step 2
   reversed).

---

## 6. Changes these interactions need

- **The open email must be in the list.** Today the showcase email (Orkun) isn't an inbox
  row, so nothing is selected and it can't be deleted. Make it the **first row, selected on
  launch**.
- `MailItem` gets `cc` and a sender address. The inbox becomes mutable state (delete and
  undo), and a `Draft` model is added (kind, to, cc, subject, body, quote, attachment).
- The rail glyphs become `Button`s with the shared press style (§2).
- The compose sheet is a new view, which can live in its own file. It uses `DuoKeyboard`
  scaled by k.

## 7. Not in this pass (open)

- **Folder / Move** — the last rail button. It would be a mailbox-picker sheet, same
  frame as §3a.
- **Keyboard in the folded posture:** the kit has no folded keyboard example. The default
  is full-width. ⛳️ Check with the design.
- **Drafts and Sent mailboxes:** Save Draft and Send have nowhere to put mail yet.
- **The dark-mode scrim value** (§3b) is a proposal, not a kit token.
