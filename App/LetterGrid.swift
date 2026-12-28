import AlphabetCore
import SwiftUI

/// The whole alphabet. It fills in as you type and shows where you were slow at the end.
struct LetterGrid: View {
    let typed: Int
    let waitsForSpace: Bool
    let slowest: [Character]
    /// Shorter rows, for screens with little room above the keyboard.
    var isCompact = false

    private static let rows = stride(from: 0, to: 26, by: 7).map { Array($0..<min($0 + 7, 26)) }

    var body: some View {
        VStack(spacing: isCompact ? 2 : 4) {
            ForEach(Self.rows, id: \.first) { row in
                HStack(spacing: 4) {
                    ForEach(row, id: \.self) { index in
                        LetterKey(letter: Mode.letters[index], state: state(of: index), isCompact: isCompact)
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Alphabet")
        .accessibilityValue(spokenProgress)
    }

    private func state(of index: Int) -> LetterKey.State {
        if index < typed { return slowest.contains(Mode.letters[index]) ? .slow : .typed }
        if index == typed { return waitsForSpace ? .afterSpace : .next }
        return .upcoming
    }

    private var spokenProgress: Text {
        guard typed < 26 else { return Text("All 26 letters typed") }
        let next = Mode.letters[typed].uppercased()
        return waitsForSpace ? Text("\(typed) of 26 typed. Next: space, then \(next)") : Text("\(typed) of 26 typed. Next: \(next)")
    }
}

private struct LetterKey: View {
    enum State {
        case typed, slow, next, upcoming
        /// This letter is next, but a space has to come first.
        case afterSpace
    }

    let letter: Character
    let state: State
    let isCompact: Bool

    var body: some View {
        Text(String(letter))
            .font(.system(size: isCompact ? 25 : 30, weight: state == .upcoming ? .medium : .bold, design: .rounded))
            .foregroundStyle(color)
            .frame(width: 44)
            .frame(minHeight: isCompact ? 30 : 38, idealHeight: isCompact ? 30 : 38, maxHeight: isCompact ? 38 : 54)
            .background {
                if state == .next {
                    RoundedRectangle(cornerRadius: 12).fill(.accent)
                } else if state == .afterSpace {
                    RoundedRectangle(cornerRadius: 12).strokeBorder(.accent, lineWidth: 2)
                }
            }
            .overlay(alignment: .bottom) {
                if state == .slow {
                    Capsule().fill(.accent).frame(width: 18, height: 3).padding(.bottom, 2)
                }
            }
    }

    private var color: Color {
        switch state {
        case .typed: .ink
        case .slow, .afterSpace: .accent
        case .next: .onAccent
        case .upcoming: .faint
        }
    }
}
