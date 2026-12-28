/// What the stats screen shows for one mode.
public struct Stats: Equatable, Sendable {
    public struct Letter: Equatable, Sendable, Identifiable {
        public enum Pace: Int, Sendable { case usual, slow, slower, slowest }

        /// 0 for A, 25 for Z.
        public let id: Int
        /// Usual milliseconds from the letter before. Nil for A, because the clock starts on it.
        public let wait: Int?
        /// How many of the recent runs had a wrong key on the way to this letter.
        public let missedRuns: Int
        /// Compared with this player's own usual letter, so an even typist sees an even grid.
        public let pace: Pace
    }

    /// Letters need a few runs before "usual" means anything.
    public static let runsForLetters = 5
    private static let letterRuns = 20, averageRuns = 10, trendRuns = 50

    public let runCount: Int
    /// The average of the last 10 runs, or of all of them when there are fewer.
    public let recentAverage: Int?
    /// How many runs that average covers.
    public let averagedRuns: Int
    /// The last 50 times, oldest first.
    public let trend: [Int]
    /// All 26, or empty until there are enough runs.
    public let letters: [Letter]
    /// How many runs `letters` is based on.
    public let letterRunCount: Int

    /// `runs` are of one mode, oldest first.
    public init(runs: [RunRecord]) {
        runCount = runs.count
        trend = runs.suffix(Self.trendRuns).map(\.hundredths)
        let averaged = trend.suffix(Self.averageRuns)
        averagedRuns = averaged.count
        recentAverage = averaged.isEmpty ? nil : averaged.reduce(0, +) / averaged.count

        let recent = runs.suffix(Self.letterRuns)
        letterRunCount = recent.count
        guard recent.count >= Self.runsForLetters else {
            letters = []
            return
        }
        // The middle value, so one long pause doesn't make a letter look slow.
        let waits = (0..<25).map { index in Self.middle(recent.map { $0.waits[index] }) }
        let usual = Self.middle(waits)
        letters = (0..<26).map { index in
            let wait = index == 0 ? nil : waits[index - 1]
            return Letter(
                id: index, wait: wait,
                missedRuns: recent.count { $0.misses[index] > 0 },
                pace: Self.pace(of: wait ?? usual, comparedWith: usual)
            )
        }
    }

    private static func pace(of wait: Int, comparedWith usual: Int) -> Letter.Pace {
        switch wait * 100 {
        case ..<(usual * 120): .usual
        case ..<(usual * 150): .slow
        case ..<(usual * 200): .slower
        default: wait > usual ? .slowest : .usual
        }
    }

    private static func middle(_ values: [Int]) -> Int {
        let sorted = values.sorted()
        return (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
    }
}
