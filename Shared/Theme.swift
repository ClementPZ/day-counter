import SwiftUI

/// Design tokens, from design/html. Dark only.
enum Theme {
    static let background = Color(hex: 0x0B0E17)
    static let surface = Color(hex: 0x131722)
    static let raised = Color(hex: 0x1F2537)
    static let muted = Color(hex: 0x8A93A6)
    static let hairline = Color.white.opacity(0.07)
    static let hairlineStrong = Color.white.opacity(0.09)
    static let track = Color.white.opacity(0.10)
    static let ringStart = Color(hex: 0x7178FF)
    static let ringEnd = Color(hex: 0xB08CFF)
    static let accent = LinearGradient(
        colors: [Color(hex: 0x4F52E6), Color(hex: 0x7B45E8)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    /// The big thin numeral.
    static func numeral(_ size: CGFloat, weight: Font.Weight = .ultraLight) -> Font {
        .system(size: size, weight: weight)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Uppercase tracked label. Tracking is given in em, as in the design.
struct Caption: View {
    let text: String
    var size: CGFloat = 11
    var tracking: CGFloat = 0.14
    var color: Color = Theme.muted

    init(_ text: String, size: CGFloat = 11, tracking: CGFloat = 0.14, color: Color = Theme.muted) {
        self.text = text
        self.size = size
        self.tracking = tracking
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: size, weight: .medium))
            .tracking(size * tracking)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}
