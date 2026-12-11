import SwiftUI

/// An icon from MonitorIcons/Assets.xcassets. Template images: they take the foreground style
/// of their context. Decorative, so hidden from VoiceOver (the text beside it says the same).
struct GlyphImage: View {
    let name: String
    var size: CGFloat = 16

    var body: some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
