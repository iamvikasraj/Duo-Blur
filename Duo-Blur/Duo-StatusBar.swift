import SwiftUI

/// The device **status cluster** — a **live clock** over the Duo Wi-Fi glyph — shown
/// in the top-of-trailing **reserved (camera) region**.
///
/// The clock refreshes each second and follows the device's 12/24-hour setting
/// (AM/PM omitted to match the status-bar mockup style). This is the single source
/// for the status bar **everywhere it appears** (the home, Mail, and any future
/// screen), so the time is one consistent live clock across screens rather than a
/// live clock in one place and a frozen "9:41" in another. Being one component also
/// lets it become a `matchedGeometryEffect` shared element across the home↔Mail
/// transition later.
struct DuoStatusBar: View {
    /// Glyph tint. White by default for the dark screens (home, Mail); pass a dark
    /// tone for a light surface such as the app template's reserved region.
    var tint: Color = .white

    /// A fixed time, for design comparison and previews (e.g. Figma's 9:41). `nil`
    /// — the default everywhere in the app — keeps the live clock.
    var time: Date? = nil

    /// Native spec (Figma 12413:19431): a 48×86 cluster with the time centred at
    /// y20 and the Wi-Fi glyph (42×42) centred at y58 — measured off the export.
    var body: some View {
        ZStack(alignment: .top) {
            Group {
                if let time {
                    clock(time)
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { clock($0.date) }
                }
            }
            .frame(height: 40)                       // centre lands at y20

            Image("wifi-glyph")
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 42, height: 42)
                .foregroundStyle(tint)
                .offset(y: 37)                       // centre lands at y58
        }
        .frame(width: 48, height: 86, alignment: .top)
    }

    private func clock(_ date: Date) -> some View {
        Text(date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute(.twoDigits))
            .font(.system(size: DS.TypeScale.body, weight: .semibold))
            .foregroundStyle(tint)
    }
}
