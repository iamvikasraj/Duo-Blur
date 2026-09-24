import SwiftUI

/// A **design catalog** for browsing everything picked up from Figma so far — the
/// screens (Home, Mail, Keyboard, the fold Arrangement) and the foundations
/// (status bar, type scale, colours). A left sidebar lists the entries; the stage
/// on the right renders the selected one, so only a single live instance exists at
/// a time. Screen entries are shown *fit* (whole design visible, letter-boxed) on a
/// rounded "device" plate; foundation entries are their own specimen sheets.
struct DuoSampleAppView: View {
    @State private var selected: Sample = .home

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(DS.Separator.opaque).frame(width: 1).ignoresSafeArea()
            stage
        }
        .background(DS.Background.primary.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    // MARK: Sidebar
    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Duo")
                        .font(.system(size: DS.TypeScale.largeTitle, weight: .bold))
                        .foregroundStyle(DS.Label.primary)
                    Text("Design Catalog")
                        .font(.system(size: DS.TypeScale.subheadline))
                        .foregroundStyle(DS.Label.secondary)
                    Text("Components picked up from Figma")
                        .font(.system(size: DS.TypeScale.caption1))
                        .foregroundStyle(DS.Label.tertiary)
                }
                .padding(.bottom, 28)

                section("SCREENS", Sample.screens)
                section("FOUNDATIONS", Sample.foundations)
                Spacer(minLength: 0)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 300)
        .background(DS.Background.secondary.ignoresSafeArea())
    }

    private func section(_ title: String, _ items: [Sample]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: DS.TypeScale.caption2, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(DS.Label.tertiary)
                .padding(.leading, 12)
                .padding(.bottom, 6)
            ForEach(items) { row($0) }
        }
        .padding(.bottom, 22)
    }

    private func row(_ sample: Sample) -> some View {
        let isOn = selected == sample
        return Button {
            withAnimation(.easeOut(duration: 0.2)) { selected = sample }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: sample.icon)
                    .font(.system(size: DS.TypeScale.callout))
                    .frame(width: 26)
                    .foregroundStyle(isOn ? .white : DS.Gray.gray2)
                Text(sample.title)
                    .font(.system(size: DS.TypeScale.body, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? .white : DS.Label.secondary)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isOn ? DS.Accent.blue : .clear)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Stage
    private var stage: some View {
        Group {
            if selected.isScreen {
                screenStage(selected)
            } else {
                foundationStage(selected)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.Background.primary)
    }

    /// A screen entry, fit-scaled onto a rounded device plate with a caption.
    private func screenStage(_ sample: Sample) -> some View {
        GeometryReader { g in
            let a = sample.canvasAspect
            let maxW = g.size.width - 96
            let maxH = g.size.height - 96 - 56          // reserve room for the caption
            let w = min(maxW, maxH * a)
            let h = w / a
            VStack(spacing: 20) {
                screenBody(sample)
                    .frame(width: w, height: h)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(.white.opacity(0.08), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.55), radius: 34, y: 16)
                caption(title: sample.title, spec: sample.spec)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }

    @ViewBuilder private func screenBody(_ sample: Sample) -> some View {
        switch sample {
        case .home:        iPadDuoView()
        case .mail:        MailDuoView()
        case .keyboard:    KeyboardDemoView()
        case .arrangement: ArrangementDuoView()
        default:           EmptyView()
        }
    }

    @ViewBuilder private func foundationStage(_ sample: Sample) -> some View {
        switch sample {
        case .statusBar: StatusBarSpecimen()
        case .typeScale: TypeScaleSpecimen()
        case .colors:    ColorSpecimen()
        default:         EmptyView()
        }
    }

    private func caption(title: String, spec: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: DS.TypeScale.body, weight: .semibold))
                .foregroundStyle(DS.Label.primary)
            Text(spec)
                .font(.system(size: DS.TypeScale.footnote))
                .foregroundStyle(DS.Label.tertiary)
        }
    }
}

// MARK: - Catalog model

private enum Sample: String, CaseIterable, Identifiable {
    case home, mail, keyboard, arrangement
    case statusBar, typeScale, colors

    var id: String { rawValue }
    static let screens: [Sample] = [.home, .mail, .keyboard, .arrangement]
    static let foundations: [Sample] = [.statusBar, .typeScale, .colors]

    var isScreen: Bool { Sample.screens.contains(self) }

    var title: String {
        switch self {
        case .home: "Home"
        case .mail: "Mail"
        case .keyboard: "Keyboard"
        case .arrangement: "Arrangement"
        case .statusBar: "Status Bar"
        case .typeScale: "Type Scale"
        case .colors: "Colors"
        }
    }

    var icon: String {
        switch self {
        case .home: "square.grid.2x2"
        case .mail: "envelope"
        case .keyboard: "keyboard"
        case .arrangement: "rectangle.split.2x1"
        case .statusBar: "wifi"
        case .typeScale: "textformat.size"
        case .colors: "paintpalette"
        }
    }

    var spec: String {
        switch self {
        case .home: "1194 × 834 · iPad canvas"
        case .mail: "Fold-responsive split · Figma 98:97"
        case .keyboard: "951 × 275 · Duo native"
        case .arrangement: "Fold-driven split · gyro / tap"
        default: ""
        }
    }

    /// Design aspect (w/h) used to fit-scale screen entries without cropping.
    var canvasAspect: CGFloat {
        switch self {
        case .keyboard: 951.0 / 669.0
        default:        1194.0 / 834.0
        }
    }
}

// MARK: - Foundation specimens

/// The shared live status cluster on its reserved-region plate.
private struct StatusBarSpecimen: View {
    var body: some View {
        VStack(spacing: 30) {
            VStack(spacing: 8) {
                Text("Status Bar")
                    .font(.system(size: DS.TypeScale.title1, weight: .bold))
                    .foregroundStyle(DS.Label.primary)
                Text("One live clock over the Wi-Fi glyph, in the top-of-trailing reserved (camera) region — the same component on the home, Mail, and every screen.")
                    .font(.system(size: DS.TypeScale.callout))
                    .foregroundStyle(DS.Label.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(DS.Background.secondary)
                    .frame(width: 320, height: 200)
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(.white.opacity(0.08))
                    )
                DuoStatusBar()
                    .padding(.top, 18)
                    .padding(.trailing, 22)
            }
            Text("live · updates every second · 12/24-hour aware")
                .font(.system(size: DS.TypeScale.footnote))
                .foregroundStyle(DS.Label.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(48)
    }
}

/// The standard SF Pro type scale (`DS.TypeScale`) as a specimen sheet.
private struct TypeScaleSpecimen: View {
    private let styles: [(String, CGFloat, Font.Weight)] = [
        ("Large Title", 34, .bold),
        ("Title 1", 28, .bold),
        ("Title 2", 22, .bold),
        ("Title 3", 20, .regular),
        ("Body", 17, .regular),
        ("Callout", 16, .regular),
        ("Subheadline", 15, .regular),
        ("Footnote", 13, .regular),
        ("Caption 1", 12, .regular),
        ("Caption 2", 11, .regular),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Type Scale")
                        .font(.system(size: DS.TypeScale.title1, weight: .bold))
                        .foregroundStyle(DS.Label.primary)
                    Text("SF Pro · the ten standard sizes. Any measured value snaps to the nearest via DS.TypeScale.nearest(_:).")
                        .font(.system(size: DS.TypeScale.callout))
                        .foregroundStyle(DS.Label.secondary)
                }
                .padding(.bottom, 4)

                ForEach(styles, id: \.0) { name, size, weight in
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        Text("\(Int(size))")
                            .font(.system(size: DS.TypeScale.footnote, weight: .semibold).monospacedDigit())
                            .foregroundStyle(DS.Accent.blue)
                            .frame(width: 30, alignment: .trailing)
                        Text(name)
                            .font(.system(size: DS.TypeScale.footnote))
                            .foregroundStyle(DS.Label.tertiary)
                            .frame(width: 108, alignment: .leading)
                        Text("The quick brown fox")
                            .font(.system(size: size, weight: weight))
                            .foregroundStyle(DS.Label.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    Divider().overlay(DS.Separator.nonOpaque)
                }
            }
            .padding(48)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The dark palette (`DS`), grouped by role.
private struct ColorSpecimen: View {
    private let backgrounds: [(String, String)] = [
        ("primary", "000000"), ("secondary", "1C1C1E"), ("tertiary", "2C2C2E"),
        ("secElevated", "2C2C2E"), ("terElevated", "3A3A3C"),
    ]
    private let grays: [(String, String)] = [
        ("gray", "8E8E93"), ("gray2", "AEAEB2"), ("gray3", "48484A"),
        ("gray4", "3A3A3C"), ("gray5", "2C2C2E"), ("gray6", "1C1C1E"),
    ]
    private let accents: [(String, String)] = [
        ("red", "FF4245"), ("orange", "FF9230"), ("yellow", "FFD600"), ("green", "30D158"),
        ("mint", "00DAC3"), ("teal", "00D2E0"), ("cyan", "3CD3FE"), ("blue", "0091FF"),
        ("indigo", "6D7CFF"), ("purple", "DB34F2"), ("pink", "FF375F"), ("brown", "B78A66"),
    ]

    private let cols = [GridItem(.adaptive(minimum: 116), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Colors")
                        .font(.system(size: DS.TypeScale.title1, weight: .bold))
                        .foregroundStyle(DS.Label.primary)
                    Text("Dark palette from the Figma Colors collection (mode-aware; dark mode shown).")
                        .font(.system(size: DS.TypeScale.callout))
                        .foregroundStyle(DS.Label.secondary)
                }
                group("Accents", accents)
                group("Grays", grays)
                group("Backgrounds", backgrounds)
            }
            .padding(48)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func group(_ title: String, _ items: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: DS.TypeScale.body, weight: .semibold))
                .foregroundStyle(DS.Label.secondary)
            LazyVGrid(columns: cols, spacing: 14) {
                ForEach(items, id: \.0) { swatch($0.0, $0.1) }
            }
        }
    }

    private func swatch(_ name: String, _ hex: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(hex: hex))
                .frame(height: 62)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.12))
                )
            Text(name)
                .font(.system(size: DS.TypeScale.footnote, weight: .medium))
                .foregroundStyle(DS.Label.primary)
            Text("#\(hex)")
                .font(.system(size: DS.TypeScale.caption2).monospaced())
                .foregroundStyle(DS.Label.tertiary)
        }
    }
}

#Preview { DuoSampleAppView() }
