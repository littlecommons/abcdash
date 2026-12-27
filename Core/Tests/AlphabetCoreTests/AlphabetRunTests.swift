import Testing
@testable import AlphabetCore

private let t0 = ContinuousClock.now

/// Types each string in order, `gap` apart, and returns the last outcome.
private func play(_ run: inout AlphabetRun, _ strokes: [String], gap: Duration = .milliseconds(100)) -> AlphabetRun.Outcome {
    var last = AlphabetRun.Outcome.ignored
    for (index, stroke) in strokes.enumerated() {
        last = run.type(stroke, at: t0 + gap * index)
    }
    return last
}

private func strokes(_ text: String) -> [String] { text.map(String.init) }

private let alphabet = "abcdefghijklmnopqrstuvwxyz"
private let spaced = "a b c d e f g h i j k l m n o p q r s t u v w x y z"

@Suite struct AlphabetRunTests {
    @Test func noSpacesFinishesOnZ() {
        var run = AlphabetRun(mode: .noSpaces)
        guard case .finished(let result) = play(&run, strokes(alphabet)) else { return #expect(Bool(false)) }
        #expect(result.hundredths == 250) // 25 gaps of 0.1 s: the clock starts on A, not before it
        #expect(result.mistakes == 0)
        #expect(run.isFinished && !run.isRunning && run.lettersTyped == 26 && run.nextKey == nil)
    }

    @Test func spacedFinishesOnZWithoutATrailingSpace() {
        var run = AlphabetRun(mode: .spaces)
        guard case .finished(let result) = play(&run, strokes(spaced)) else { return #expect(Bool(false)) }
        #expect(result.hundredths == 500) // 51 keys, 50 gaps
        #expect(run.type(" ", at: t0 + .seconds(9)) == .ignored)
    }

    @Test func spacedNeedsTheSpace() {
        var run = AlphabetRun(mode: .spaces)
        #expect(play(&run, ["a", "b"]) == .mistake)
        #expect(run.nextKey == " " && run.lettersTyped == 1 && run.mistakes == 1)
    }

    @Test func noSpacesRejectsASpace() {
        var run = AlphabetRun(mode: .noSpaces)
        #expect(play(&run, ["a", " "]) == .mistake)
        #expect(run.nextKey == "b")
    }

    @Test func nothingBeforeACountsOrStartsTheClock() {
        var run = AlphabetRun(mode: .noSpaces)
        #expect(play(&run, ["q", " ", "b", "abc", ""]) == .ignored)
        #expect(run.startedAt == nil && run.mistakes == 0 && !run.isRunning)
    }

    @Test func wrongKeysCostTimeButNotProgress() {
        var run = AlphabetRun(mode: .noSpaces)
        guard case .finished(let result) = play(&run, strokes("axxb" + alphabet.dropFirst(2))) else { return #expect(Bool(false)) }
        #expect(result.mistakes == 2)
        #expect(result.hundredths == 270)
    }

    @Test func capitalsCount() {
        var run = AlphabetRun(mode: .noSpaces)
        guard case .finished = play(&run, strokes(alphabet.uppercased())) else { return #expect(Bool(false)) }
    }

    @Test(arguments: ["bcdefghijklmnopqrstuvwxyz", "b c", "b ", "bb", "\n", "", "é", "б"])
    func onlyOneCorrectCharacterMovesOn(_ text: String) {
        var run = AlphabetRun(mode: .noSpaces)
        #expect(play(&run, ["a", text]) == .mistake)
        #expect(run.nextKey == "b")
    }

    @Test func aWholePastedAlphabetDoesNothing() {
        var run = AlphabetRun(mode: .noSpaces)
        #expect(run.type(alphabet, at: t0) == .ignored)
        #expect(run.lettersTyped == 0)
    }

    @Test func typingAfterTheEndChangesNothing() {
        var run = AlphabetRun(mode: .noSpaces)
        _ = play(&run, strokes(alphabet))
        #expect(run.type("a", at: t0 + .seconds(60)) == .ignored)
        #expect(run.mistakes == 0 && run.isFinished)
    }

    @Test func slowestLettersAreTheLongestWaits() {
        var run = AlphabetRun(mode: .noSpaces)
        var now = t0
        var last = AlphabetRun.Outcome.ignored
        for letter in alphabet {
            now += "dqz".contains(letter) ? .milliseconds(500) : .milliseconds(100)
            last = run.type(String(letter), at: now)
        }
        guard case .finished(let result) = last else { return #expect(Bool(false)) }
        #expect(result.slowestLetters == ["d", "q", "z"])
    }

    @Test func slowestLettersCountTheSpaceBeforeThem() {
        var run = AlphabetRun(mode: .spaces)
        var now = t0
        var last = AlphabetRun.Outcome.ignored
        for (index, key) in spaced.enumerated() {
            now += index == 3 ? .seconds(1) : .milliseconds(100) // the space after B
            last = run.type(String(key), at: now)
        }
        guard case .finished(let result) = last else { return #expect(Bool(false)) }
        #expect(result.slowestLetters.contains("c"))
    }

    @Test(arguments: [(1999, 199), (2000, 200), (2009, 200), (2010, 201), (61_239, 6123)])
    func timesRoundDownToHundredths(milliseconds: Int, expected: Int) {
        #expect(Duration.milliseconds(milliseconds).wholeHundredths == expected)
    }

    @Test(arguments: Mode.allCases)
    func believableTimes(_ mode: Mode) {
        func rejection(_ hundredths: Int, external: Bool = false) -> RunResult.Rejection? {
            RunResult(mode: mode, hundredths: hundredths, mistakes: 0, slowestLetters: [])
                .rejection(usedExternalKeyboard: external)
        }
        let range = mode.believableTimes
        #expect(rejection(range.lowerBound - 1) == .tooFast)
        #expect(rejection(range.lowerBound) == nil)
        #expect(rejection(range.upperBound) == nil)
        #expect(rejection(range.upperBound + 1) == .tooSlow)
        #expect(rejection(range.lowerBound, external: true) == .externalKeyboard)
    }

    @Test func modesHaveTheRightKeysAndDifferentLeaderboards() {
        #expect(String(Mode.noSpaces.keys) == alphabet)
        #expect(String(Mode.spaces.keys) == spaced)
        #expect(Mode.noSpaces.leaderboardID != Mode.spaces.leaderboardID)
    }
}
