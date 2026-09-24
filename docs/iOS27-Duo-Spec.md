# iOS / iPadOS 27 — Duo Layout Spec

Canonical, Figma-sourced reference for the **iPhone Duo** layout system we emulate on
iPad. Everything here is pulled from the *iOS and iPadOS 27 (Community)* kit —
file `df6HrKQt8npjGiFRdxielY`, published as the subscribed library
**"iOS and iPadOS 27"** (`libraryKey lk-3167e7e1…c039a567`). Numbers are Figma
point values read via `get_metadata` / `get_variable_defs`; nothing here is eyeballed.

> **Why this exists:** so we build from source instead of guess-and-check against
> screenshots. When a value is implemented in code it lives in
> [`DesignSystem.swift`](../Duo-Blur/DesignSystem.swift) (`DS` enum); this doc is
> the human-readable spec that code realizes. See the *Code mapping* section for
> current coverage and gaps.

---

## 1. How to pull the spec (for future updates)

The kit is a **published design-system library**, so tokens/components are queryable
by name even though the desktop app only exposes the "Cover" page:

| Need | Tool | Notes |
|---|---|---|
| Token / component **inventory** (names + stable keys) | `search_design_system` | Scope with `includeLibraryKeys: ["lk-3167e7e1…c039a567"]` or you get junk from other libs. Server **clamps to 1 query per call** — fan out. |
| Token **values** (hex / numbers) | `get_variable_defs` | Resolves per **node id** (top-level only; nested `a:b;c:d` ids are rejected). Returns the tokens *used in that node*, in the node's active **mode** (light by default). |
| Component **geometry / slots** | `get_metadata` | Positions + sizes, no radii/fills. |
| Component **pixels / code / assets** | `get_design_context`, `get_screenshot` | Heaviest; use per-component when implementing. |

**Reference node ids** (verified addressable):
- `12408:1120` — iPhone Duo / Vertical Bar / **Inner – Landscape** (base app layout)
- `12409:1294` — iPhone Duo / **Sheets** / Inner – Landscape (sheet + pushed nav)
- `12887:20935` — **Tab Bar - iPhone Duo** (component set)

---

## 2. Device & canvas geometry

| Surface | Size (pt) | Notes |
|---|---|---|
| Inner display, **landscape** | **1031 × 749** | The unfolded flat panel. Live content after bleed: **951 × 669**. |
| Inner display, **portrait** | 749 × 1031 | Controls return to horizontal bars in portrait. |
| Content bleed | **40 pt** each edge | Device frame sits at `(-40, -40)`; 951×669 is the drawable region inside. |

Our sim target (iPad Pro 11" M4, iOS 27, landscape) maps onto **Inner – Landscape**.
The fold is gyro-only, so the sim renders the flat (inner) panel.

### iPad-scaled mapping (node `12410:2772`)
Figma ships the Inner-Landscape template **pre-scaled to iPad size**. The Duo is fit
onto the iPad by a **single uniform (aspect-preserving) factor — not an x/y stretch**.
The 951×669 Duo content is fit to the iPad's **834 pt height** → **1185.55 × 834**
(≈8 pt narrower than the iPad's 1194 width, since the Duo aspect 1.4215 < iPad 1.4317).

**Scale factor `k = 834 / 669 = 1.2466`.** Every guide/metric scales by the same k:

| Guide / metric | Duo | iPad-scaled (× 1.2466) |
|---|---|---|
| Safe-area rail | 84 | **104.72** |
| Layout margin | 20 | **24.93** |
| Reserved region | 84 × 119 | **104.72 × 148.35** |
| Toolbar height | 84 | **104.72** |
| Rail item | 48 | **59.84** |
| Button-group glyph | 36 | **44.88** |
| Tab-bar (5 + search) | 270 | **336.59** |

`DuoGuidelines(canvas:)` ([Mail-Duo.swift](../Duo-Blur/Mail-Duo.swift)) applies this k
(`min(w/951, h/669)`) and anchors the insets to the canvas edges.

### Fold / orientation variants (in the library)
Four `Vertical Bar` components exist — we currently only have geometry for Inner-Landscape:

| Component | `componentKey` | Have geometry? |
|---|---|---|
| Vertical Bar / **Inner – Landscape** | `28f968a8b6483d552ccf90cce38925300f61ad54` | ✅ (node `12408:1120`) |
| Vertical Bar / **Outer – Landscape** | `9a15af012d7d9d4ef2c9cbe4eb4c7b1350643a76` | ⛳️ needs node URL |
| Vertical Bar / **Inner – Portrait** | `96567a69226e5aee807547c913719a0e78c22d4e` | ⛳️ needs node URL |
| Vertical Bar / **Outer – Portrait** | `90917f6fad609a6f4743f64a9de49354e9bb503b` | ⛳️ needs node URL |

> **Outer – Landscape** is the high-value gap for our fold work (the folded-away
> leaf with blur + scrim). To extract it, open that variant in Figma and share the
> `?node-id=…` URL, same as the two templates.

---

## 3. Layout guides & safe areas

Measured on **Inner – Landscape** (951 × 669 content):

| Guide | Value | Region |
|---|---|---|
| **Leading layout margin** | **20 pt** | Left edge, full height (`0,0 → 20×669`). |
| **Trailing safe-area inset** | **84 pt** | Right edge, full height (`867,0 → 84×669`) — the vertical-bar zone. |
| **Reserved region — camera** | **84 × 119** | Top-right corner (`867,0`). No controls here. |
| **Top toolbar band** | **84 pt** tall | Full width, top edge. |

Inside a **sheet** the margins tighten: **16 pt** left & right, top safe-area inset
**76 pt** (see §7).

---

## 4. The Vertical Bar (trailing control rail)

The Duo signature: primary controls live vertically on the **trailing** edge, not the
bottom. Composition changes by navigation state.

### 4a. Base app screen — `12408:1120`
Rail frame `x867 · w84 · h669`, split into **Top** and **Bottom** groups:

```
Vertical Bar (84 wide)
├─ Top group           (12,24)  48×343
│  └─ Frame            48×262
│     ├─ Status bar    48×86     ← "9:41" + connectivity, rotated vertical
│     └─ Button Group  48×164 @ y98   ← nav / prominent accessories
│        · BG: Liquid-Glass capsule, fully rounded
│        · Buttons slot inset (6,10), 36×144
│        · 3 symbols 36×36 at y = 0 / 54 / 108   (54 pitch → 18 gap)
└─ Bottom group        (12,375) 48×270
   └─ Tab Bar - iPhone Duo   48×270   ← 5 tabs + detached search (see §5)
```

Note the two capsules are **separate**, with a gap between them — HIG placement
order: *nav / prominent group → gap → toolbar group*. The top **Button Group** uses
**36 pt** glyphs; the bottom **Tab Bar** uses **48 pt** items.

### 4b. Pushed / detail screen — background of `12409:1294`
Navigating in collapses the rail:

```
Top group  48×146
├─ Status bar   48×86
└─ Back         48×48 @ y98      ← chevron replaces the Button Group
Bottom group  48×86              ← reserved / empty
```

…and the **Top Toolbar** now shows a visible **Title** (hidden on the base screen).

---

## 5. Tab Bar - iPhone Duo — `12887:20935`

A component **set** with three variant axes:

- **Minimized:** `False` (expanded stack) · `True` (collapsed)
- **Tabs:** `2 · 3 · 4 · 5`
- **Type:** `Default` · `Search Role` · `Prominent Tab`

### Metrics (verified — matches `DS.Rail`)
| Token | Value |
|---|---|
| Item module | **48 pt** |
| Capsule inner inset | **6 pt** |
| Gap between items | **2 pt** |
| Detached-element gap | **12 pt** |
| Corner | Fully rounded (capsule) |

The geometry is self-checking: **Minimized + Search/Prominent = 108 pt** =
`48 (pill) + 12 (gap) + 48 (detached circle)`. Minimized + Default = a single
**48 pt** button. Expanded height grows with tab count (`n·48 + gaps + insets`, plus
`+12+48` when a detached Search/Prominent element is present).

### Tokens used
| Role | Token | Value |
|---|---|---|
| Capsule fill | `Component Fill` | `#0000001A` (black 10%) over Liquid Glass Regular |
| Glyph (inactive) | `Labels - Vibrant - Controls/Primary` | `#1A1A1A` |
| Active tab tint | `Accents/Blue` | `#0088FF` |
| Selection stroke | `Component Stroke` | `#C399FF` |
| Secondary fill | `Fills - Vibrant/Tertiary` | `#EDEDED` |

---

## 6. Top Toolbar — `Toolbar - Top - iPhone Duo`

Full-width band, **951 × 84**:

| Slot | Position | Size |
|---|---|---|
| Leading | `20,24` | 48×48 (hidden on base screen) |
| Title | `20,37` | 851×22 (text 36×22, SF Pro Semibold 17/22) |
| Trailing | `240,24` | 164×48 (hidden on base screen) |
| Status bar (inline) | `416,24` | 104×48 (hidden — shown in rail instead) |
| Reserved — camera | `883,24` | **44×48** (top-right, keep clear) |

---

## 7. Sheets / modals — `12409:1294`

A presented card over a dimmed background screen.

| Element | Value |
|---|---|
| **Scrim** (`Overlay`) | full-screen, `Overlays/Default` `#00000033` |
| **Sheet card** | **653 × 356**, positioned `(149, 305)` — inset ~149 pt from each side |
| Sheet corner radius | rounded (continuous) — exact value ⛳️ `get_design_context` pending |
| **Grabber** | **60 × 4**, centered top (`x297, y10`) |
| Side margins | **16 pt** (vs 20 on full screen) |
| Top safe-area inset | **76 pt** |

The sheet carries its **own** chrome:

```
Sheet (653×356)
├─ Toolbar - Top   653×76
│  ├─ Leading slot   (16,16) 48×48   ← ✕ close button
│  ├─ Title          (76,29) 561×22
│  ├─ Trailing slot  (476,16) 108×48 (hidden)
│  └─ Grabber        60×4 centered
└─ Vertical Bar   (577,0) 76 wide
   ├─ Top → Share   48×48 @ (12,16)
   └─ Bottom        48×86 (reserved)
```

---

## 8. Design tokens

### 8a. Colors — the `Colors` collection is **mode-aware**
`get_variable_defs` resolves **light** mode. `DesignSystem.swift` currently encodes
**dark**. Both are the same tokens in different modes.

**Neutrals & system fills**
| Token | Light (Figma) | Dark (current `DS`) |
|---|---|---|
| `Backgrounds/Primary` | `#FFFFFF` | `#000000` |
| `Labels/Primary` | `#000000` | `#FFFFFF` |
| `Labels - Vibrant/Primary` | `#1A1A1A` | — |
| `Fills - Vibrant/Primary` | `#CCCCCC` | — |
| `Fills - Vibrant/Tertiary` | `#EDEDED` | — |
| `Overlays/Default` (scrim) | `#00000033` | `#00000033` |

**Accent ramp** — full name set: Blue · Purple · Pink · Brown · Orange · Mint · Red ·
Yellow · Green · Cyan · Teal · Indigo. Light values are confirmed only for the four
resolved so far; the rest need a swatch-node pull (⛳️).

| Accent | Light (Figma) | Dark (current `DS`) |
|---|---|---|
| Blue | **`#0088FF`** | `#0091FF` |
| Red | **`#FF383C`** | `#FF4245` |
| Cyan | **`#00C0E8`** | `#3CD3FE` |
| Purple | **`#CB30E0`** | `#DB34F2` |
| Pink | ⛳️ | `#FF375F` |
| Brown | ⛳️ | `#B78A66` |
| Orange | ⛳️ | `#FF9230` |
| Mint | ⛳️ | `#00DAC3` |
| Yellow | ⛳️ | `#FFD600` |
| Green | ⛳️ | `#30D158` |
| Teal | ⛳️ | `#00D2E0` |
| Indigo | ⛳️ | `#6D7CFF` |

### 8b. Liquid Glass materials
| Parameter | Regular | Medium / Large |
|---|---|---|
| Frost | **6** | **16** (Medium) |
| Opacity | **25** | 25 |
| Depth | **30** | 30 |
| Splay | **20** | 20 |
| Refraction | 70 | 70 |
| Dispersion | 20 | 20 |
| Light Angle | 0 | 0 |

SwiftUI mapping: `.glassEffect(.regular, in:)` (Regular) / `.glassEffect(.clear …)`.

### 8c. Typography — SF Pro
| Style | Size / Leading | Weight | Tracking |
|---|---|---|---|
| Headline | **17 / 22** | Semibold (**590**) | **−0.43** |

Other text styles follow SwiftUI's semantic `Font` ramp (realized natively with
correct size/leading/tracking) — see `DesignSystem.swift` note.

### 8d. Metrics
| Token | Value |
|---|---|
| Grabber | **60 × 4** |
| Rail item | 48 · inset 6 · gap 2 · detached gap 12 |
| Layout margin | 20 (screen) / 16 (sheet) |

---

## 9. Component inventory (library, for future extraction)

Duo / iPad-relevant components in the kit, with `componentKey`:

| Component | Key |
|---|---|
| iPhone Duo / Vertical Bar (4 fold×orientation variants) | see §2 |
| Tab Bar - iPhone Duo (set) | `b7c1d56972c8b30931710183e6d7583ca1d4e00f` |
| Tab Bar - iPad | `03f34d762e5ba24c2a0e48583701fa1ecea5ddf9` |
| Toolbar - Top - iPad (set) | `8779b21f2426ae2e7111445563fc74c4d146f9bb` |
| iPad - Leading Accessories | `f1c2915530096947a81f3d6eafb8802506bc4919` |
| iPad - Trailing Accessories | `a3cdc7e9ef6088b497c9311f59b0300de03bb1b2` |
| Context Menu (set) | `ee88c78643c8bffe0f91ed336c77a2fd9f555b4d` |
| Index Bar (set) | `506fd6a6ea3f4c13ef45bde45728dfd0a6e139f2` |
| Accessory Bar - iPhone (Toolbar/Find/Web Form) | `ddc4a2ba…` / `890cc5bb…` / `400d7882…` |
| Progress Bar (Linear / Circular) | `2c3f3d32…` / `13cb29b2…` |

> The kit separates **iPhone Duo** components (vertical-bar fold layout we mimic)
> from **native iPad** components (`Tab Bar - iPad`, `Toolbar - Top - iPad`,
> `iPad - Leading/Trailing Accessories`). We use the Duo layout on iPad geometry.

---

## 10. Code mapping & gaps

**Covered in [`DesignSystem.swift`](../Duo-Blur/DesignSystem.swift):**
- Dark color ramp (Backgrounds, Labels, Separators, Grays, 12 Accents)
- `Rail` metrics (48 / 6 / 2 / 12) ✅ matches §5
- `Layout` (margin 20, inner landscape/portrait sizes) ✅ matches §2–3
- Liquid Glass / Typography documented as SwiftUI-native

**Gaps to close:**
1. **Light-mode palette** — `DS` is dark-only; add a light variant (or mode-aware
   colors) using the §8a light values.
2. **Confirm 8 light accents** (Pink/Brown/Orange/Mint/Yellow/Green/Teal/Indigo) —
   needs a swatch-node URL.
3. **Outer – Landscape vertical bar** geometry — the fold's folded-leaf state.
4. **Sheet corner radius** — `get_design_context` on `12409:1294`.
5. Formalize **Toolbar** + **Sheet** structures as reusable views
   (`DuoVerticalBar`, `DuoToolbar`, `DuoSheet`).

---

*Generated from Figma file `df6HrKQt8npjGiFRdxielY` (iOS and iPadOS 27, Community).
Values verified via the Figma MCP; ⛳️ marks a value pending a node URL.*
