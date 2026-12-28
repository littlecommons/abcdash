/// The two ways to type the alphabet. Raw values are saved on the phone, so don't rename them.
public enum Mode: String, CaseIterable, Codable, Sendable, Identifiable {
    case noSpaces
    case spaces

    public var id: Self { self }

    public static let letters: [Character] = Array("abcdefghijklmnopqrstuvwxyz")

    /// Every key the player must press, in order. No space is needed after Z.
    public var keys: [Character] {
        switch self {
        case .noSpaces: Self.letters
        case .spaces: Array(Self.letters.map(String.init).joined(separator: " "))
        }
    }

    /// Must match the IDs created in App Store Connect. They can't be edited there later.
    public var leaderboardID: String {
        switch self {
        case .noSpaces: "alphabet.best.nospaces"
        case .spaces: "alphabet.best.spaces"
        }
    }

    /// Times outside this range (hundredths of a second) aren't believable for a touch keyboard.
    /// The same limits go into App Store Connect as the score range.
    public var believableTimes: ClosedRange<Int> {
        switch self {
        case .noSpaces: 150...60_000
        case .spaces: 250...60_000
        }
    }
}
