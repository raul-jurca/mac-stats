import SwiftUI

/// Colors from the C2 design (dark, iOS 27 style). The app is dark-only in v1 (plan, section 3).
enum Theme {
    static let accent = Color(red: 0, green: 0x91 / 255, blue: 1)              // #0091FF
    static let accentText = Color(red: 0x5C / 255, green: 0xB8 / 255, blue: 1) // #5CB8FF
    static let background = Color.black
    static let card = Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255)    // #1C1C1E
    static let raised = Color(red: 0x2C / 255, green: 0x2C / 255, blue: 0x2E / 255)  // #2C2C2E
    static let selected = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255) // #3A3A3C
    static let separator = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)
    static let secondaryText = Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.6)
    static let track = Color.white.opacity(0.18)
    static let green = Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)   // #30D158
    static let orange = Color(red: 1, green: 0x92 / 255, blue: 0x30 / 255)           // #FF9230
    static let red = Color(red: 1, green: 0x61 / 255, blue: 0x65 / 255)              // #FF6165
}

/// A thin percentage bar. Static: it redraws only when `fraction` changes.
struct PercentBar: View {
    var fraction: Double?
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(Theme.accent).frame(width: proxy.size.width * (fraction ?? 0))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
