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
}

/// A time in seconds, such as 4.32.
func secondsText(_ hundredths: Int) -> String {
    (Double(hundredths) / 100).formatted(.number.precision(.fractionLength(2)))
}
