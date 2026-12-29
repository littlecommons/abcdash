import SwiftUI

extension View {
    /// The filled orange button, used once per screen.
    func mainAction() -> some View {
        font(.headline)
            .foregroundStyle(.onAccent)
            .padding(.horizontal, 22)
            .frame(minHeight: 48)
            .background(.accent, in: .capsule)
            .contentShape(.capsule)
    }

    /// For a label that only shows its icon, in a circle. VoiceOver still reads the name.
    /// The icon doesn't grow, so give its button or link `accessibilityShowsLargeContentViewer()`.
    func roundIcon() -> some View {
        labelStyle(.iconOnly)
            .font(.system(size: 22, weight: .semibold)) // fixed, like its circle
            .frame(width: 60, height: 60)
            .background(Color.ink.opacity(0.06), in: .circle)
            .contentShape(.circle)
    }
}

/// A time in seconds, such as 4.32.
func secondsText(_ hundredths: Int) -> String {
    (Double(hundredths) / 100).formatted(.number.precision(.fractionLength(2)))
}

/// The little commons bird in the current colour, next to text of the given style and growing with it.
struct BirdLogo: View {
    @ScaledMetric private var height: CGFloat

    init(height: CGFloat, relativeTo style: Font.TextStyle) {
        _height = ScaledMetric(wrappedValue: height, relativeTo: style)
    }

    var body: some View {
        LittleCommonsBird()
            .stroke(style: StrokeStyle(lineWidth: height * LittleCommonsBird.line, lineCap: .round, lineJoin: .round))
            .frame(width: height * LittleCommonsBird.aspect, height: height)
            .environment(\.layoutDirection, .leftToRight) // it never flips
            .accessibilityHidden(true)
    }
}
