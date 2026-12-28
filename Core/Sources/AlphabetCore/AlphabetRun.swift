/// One attempt, from A to Z. Pure logic: the caller supplies the time of each key press.
public struct AlphabetRun: Sendable {
    public enum Outcome: Equatable, Sendable {
        /// Typed before the run started, or after it ended.
        case ignored
        case correct
        case mistake
        case finished(RunResult)
    }

    public let mode: Mode
    public private(set) var mistakes = 0
    public private(set) var startedAt: ContinuousClock.Instant?
    public private(set) var isFinished = false

    private let keys: [Character]
    private var position = 0
    private var letterTimes: [ContinuousClock.Instant] = []
    /// Wrong keys on the way to each letter. A wrong key instead of a space counts for the letter after it.
    private var letterMisses = Array(repeating: 0, count: Mode.letters.count)
    /// Every correct key, spaces included.
    private var keyTimes: [ContinuousClock.Instant] = []

    public init(mode: Mode) {
        self.mode = mode
        keys = mode.keys
    }

    /// The key that has to come next, or nil once the run is over.
    public var nextKey: Character? { position < keys.count ? keys[position] : nil }

    /// How many of the 26 letters have been typed.
    public var lettersTyped: Int { letterTimes.count }

    public var isRunning: Bool { startedAt != nil && !isFinished }

    /// Handles whatever one keyboard event produced. Only a single correct character moves the run
    /// on, so pasted, dictated, swiped or autocompleted text can never fill in letters.
    public mutating func type(_ text: String, at now: ContinuousClock.Instant) -> Outcome {
        guard let nextKey else { return .ignored }
        guard Self.isKey(text, nextKey) else {
            guard isRunning else { return .ignored }
            mistakes += 1
            letterMisses[lettersTyped] += 1
            return .mistake
        }

        let start = startedAt ?? now
        startedAt = start
        position += 1
        keyTimes.append(now)
        if nextKey != " " { letterTimes.append(now) }
        guard position == keys.count else { return .correct }

        isFinished = true
        return .finished(RunResult(
            mode: mode,
            hundredths: (now - start).wholeHundredths,
            mistakes: mistakes,
            slowestLetters: slowestLetters(),
            letterWaits: zip(letterTimes, letterTimes.dropFirst()).map { ($1 - $0).wholeMilliseconds },
            letterMisses: letterMisses,
            isTooEven: Rhythm.isTooEven(keyTimes)
        ))
    }

    private static func isKey(_ text: String, _ key: Character) -> Bool {
        text.count == 1 && text.lowercased() == String(key)
    }

    /// The three letters that took longest to reach from the letter before, in alphabet order.
    private func slowestLetters() -> [Character] {
        zip(letterTimes, letterTimes.dropFirst()).enumerated()
            .map { (letter: $0.offset + 1, wait: $0.element.1 - $0.element.0) }
            .sorted { ($1.wait, $0.letter) < ($0.wait, $1.letter) }
            .prefix(3)
            .map(\.letter)
            .sorted()
            .map { Mode.letters[$0] }
    }
}

public struct RunResult: Equatable, Sendable {
    public let mode: Mode
    /// Hundredths of a second, rounded down. This exact number is shown, saved and ranked.
    public let hundredths: Int
    public let mistakes: Int
    public let slowestLetters: [Character]
    /// Milliseconds from each letter to the next, 25 in all.
    public let letterWaits: [Int]
    /// Wrong keys on the way to each of the 26 letters.
    public let letterMisses: [Int]
    /// More regular than a hand can be at that speed.
    public let isTooEven: Bool

    public init(
        mode: Mode, hundredths: Int, mistakes: Int, slowestLetters: [Character],
        letterWaits: [Int] = [], letterMisses: [Int] = [], isTooEven: Bool = false
    ) {
        self.mode = mode
        self.hundredths = hundredths
        self.mistakes = mistakes
        self.slowestLetters = slowestLetters
        self.letterWaits = letterWaits
        self.letterMisses = letterMisses
        self.isTooEven = isTooEven
    }

    /// Why a run isn't saved or ranked, or nil when it counts.
    public func rejection(usedExternalKeyboard: Bool) -> Rejection? {
        if usedExternalKeyboard { return .externalKeyboard }
        if hundredths < mode.believableTimes.lowerBound { return .tooFast }
        if hundredths > mode.believableTimes.upperBound { return .tooSlow }
        if isTooEven { return .tooEven }
        return nil
    }

    public enum Rejection: Sendable {
        case externalKeyboard, tooFast, tooSlow, tooEven
    }
}

extension Duration {
    public var wholeHundredths: Int { wholeMilliseconds / 10 }

    var wholeMilliseconds: Int {
        let (seconds, attoseconds) = components
        return Int(seconds) * 1000 + Int(attoseconds / 1_000_000_000_000_000)
    }
}
