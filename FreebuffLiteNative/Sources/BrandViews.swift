import SwiftUI

/// The "F" brand tile, drawn with plain shapes (no image needed).
struct BrandMark: View {
    var size: CGFloat = 32

    var body: some View {
        let s = size
        ZStack {
            RoundedRectangle(cornerRadius: s * 0.24, style: .continuous)
                .fill(Theme.brandTile)
            RoundedRectangle(cornerRadius: s * 0.055, style: .continuous)
                .fill(Theme.brandGlyph)
                .frame(width: s * 0.52, height: s * 0.12)
                .position(x: s * 0.5025, y: s * 0.346)
            RoundedRectangle(cornerRadius: s * 0.055, style: .continuous)
                .fill(Theme.brandGlyph)
                .frame(width: s * 0.126, height: s * 0.492)
                .position(x: s * 0.306, y: s * 0.5315)
            RoundedRectangle(cornerRadius: s * 0.055, style: .continuous)
                .fill(Theme.brandGlyph)
                .frame(width: s * 0.25, height: s * 0.116)
                .position(x: s * 0.542, y: s * 0.507)
            RoundedRectangle(cornerRadius: s * 0.055, style: .continuous)
                .fill(Theme.brandGlyph)
                .frame(width: s * 0.124, height: s * 0.332)
                .position(x: s * 0.479, y: s * 0.615)
        }
        .frame(width: s, height: s)
    }
}

/// A small green mascot that lifts a barbell, in the style of the official
/// app's Buffy character. Drawn with shapes so it stays sharp at any size.
struct MascotView: View {
    var scale: CGFloat = 1

    var body: some View {
        ZStack {
            // Ground shadow
            Ellipse()
                .fill(Color.black.opacity(0.08))
                .frame(width: 96, height: 10)
                .position(x: 66, y: 111)

            // Feet
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Theme.mascotDark)
                .frame(width: 17, height: 12)
                .position(x: 54, y: 99)
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Theme.mascotDark)
                .frame(width: 17, height: 12)
                .position(x: 78, y: 99)

            // Body
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(Theme.mascotBody)
                .frame(width: 58, height: 40)
                .position(x: 66, y: 81)

            // Arms
            Capsule()
                .fill(Theme.mascotLight)
                .frame(width: 11, height: 27)
                .rotationEffect(.degrees(24))
                .position(x: 35, y: 76)
            Capsule()
                .fill(Theme.mascotLight)
                .frame(width: 11, height: 27)
                .rotationEffect(.degrees(-24))
                .position(x: 97, y: 76)

            // Barbell: bar, outer plates, inner plates
            Capsule()
                .fill(Theme.barbell)
                .frame(width: 106, height: 6)
                .position(x: 66, y: 88)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Theme.barbell)
                .frame(width: 11, height: 28)
                .position(x: 20, y: 88)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Theme.barbell)
                .frame(width: 11, height: 28)
                .position(x: 112, y: 88)
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color(white: 0.38))
                .frame(width: 8, height: 20)
                .position(x: 30, y: 88)
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color(white: 0.38))
                .frame(width: 8, height: 20)
                .position(x: 102, y: 88)

            // Head
            RoundedRectangle(cornerRadius: 23, style: .continuous)
                .fill(Theme.mascotBody)
                .frame(width: 74, height: 58)
                .position(x: 66, y: 40)

            // Headband
            Capsule()
                .fill(Theme.mascotDark)
                .frame(width: 74, height: 13)
                .position(x: 66, y: 24)

            // Eyes
            Ellipse()
                .fill(Color.white)
                .frame(width: 15, height: 18)
                .position(x: 51, y: 43)
            Ellipse()
                .fill(Color.white)
                .frame(width: 15, height: 18)
                .position(x: 81, y: 43)
            Circle()
                .fill(Theme.brandGlyph)
                .frame(width: 7, height: 7)
                .position(x: 53, y: 44)
            Circle()
                .fill(Theme.brandGlyph)
                .frame(width: 7, height: 7)
                .position(x: 83, y: 44)
            Circle()
                .fill(Color.white)
                .frame(width: 2.4, height: 2.4)
                .position(x: 54.6, y: 42)
            Circle()
                .fill(Color.white)
                .frame(width: 2.4, height: 2.4)
                .position(x: 84.6, y: 42)

            // Smile
            Capsule()
                .fill(Theme.mascotDark.opacity(0.85))
                .frame(width: 16, height: 4)
                .position(x: 66, y: 57)
        }
        .frame(width: 132, height: 118)
        .scaleEffect(scale)
        .frame(width: 132 * scale, height: 118 * scale)
    }
}

/// The two-line menu icon used by the official app's sidebar button.
struct MenuGlyph: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Capsule().fill(Theme.textPrimary).frame(width: 19, height: 2.4)
            Capsule().fill(Theme.textPrimary).frame(width: 13, height: 2.4)
        }
        .frame(width: 22, height: 16, alignment: .leading)
    }
}

/// Three pulsing dots shown while a reply starts.
struct TypingDots: View {
    @State private var on = false

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(Theme.textSecondary)
                    .frame(width: 6, height: 6)
                    .opacity(on ? 1.0 : 0.25)
                    .animation(
                        .easeInOut(duration: 0.55)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * 0.18),
                        value: on
                    )
            }
        }
        .frame(height: 18)
        .onAppear { on = true }
    }
}
