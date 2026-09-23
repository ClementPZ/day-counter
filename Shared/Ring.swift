import SwiftUI

/// Thin track with a progress arc from the top, or a single dot when there is no progress.
struct Ring: View {
    enum Style { case color, vibrant }

    var progress: Double?
    var lineWidth: CGFloat = 3
    var trackWidth: CGFloat = 1.5
    var dotSize: CGFloat = 6
    var style: Style = .color

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let inset = max(lineWidth, dotSize) / 2
            ZStack {
                Circle()
                    .inset(by: inset)
                    .stroke(trackColor, lineWidth: trackWidth)
                if let p = progress, p > 0 {
                    Circle()
                        .inset(by: inset)
                        .trim(from: 0, to: min(p, 1))
                        .stroke(arcStyle(min(p, 1)), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                } else {
                    Circle()
                        .fill(dotColor)
                        .frame(width: dotSize, height: dotSize)
                        .position(x: side / 2, y: inset)
                }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var trackColor: Color {
        style == .vibrant ? .white.opacity(0.3) : Theme.track
    }

    private var dotColor: Color {
        style == .vibrant ? .white : Theme.ringEnd
    }

    private func arcStyle(_ p: Double) -> AnyShapeStyle {
        switch style {
        case .vibrant:
            AnyShapeStyle(Color.white)
        case .color:
            AnyShapeStyle(AngularGradient(
                colors: [Theme.ringStart, Theme.ringEnd],
                center: .center,
                startAngle: .degrees(0),
                endAngle: .degrees(360 * p)
            ))
        }
    }
}
