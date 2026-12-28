import Foundation
import Testing
@testable import AlphabetCore

/// A run whose letters all take `wait` milliseconds, except the ones listed.
private func record(_ hundredths: Int = 500, mode: Mode = .noSpaces, wait: Int = 200, slow: [Int: Int] = [:], missed: [Int] = []) -> RunRecord {
    RunRecord(RunResult(
        mode: mode, hundredths: hundredths, mistakes: missed.count, slowestLetters: [],
        letterWaits: (1..<26).map { slow[$0] ?? wait }, letterMisses: (0..<26).map { missed.contains($0) ? 1 : 0 }
    ), date: Date(timeIntervalSince1970: 0))
}

@Suite final class RunHistoryTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private lazy var file = folder.appending(path: "runs.jsonl")

    deinit { try? FileManager.default.removeItem(at: folder) }

    @Test func keepsEveryRunInOrderAcrossLaunches() async throws {
        #expect(RunHistory(file: file).runs().isEmpty)
        let runs = [record(500), record(900, mode: .spaces), record(450, slow: [3: 700], missed: [3])]
        for run in runs { try RunHistory(file: file).add(run) }
        #expect(RunHistory(file: file).runs() == runs)
        let stats = await RunHistory(file: file).stats()
        #expect(stats[.noSpaces]?.trend == [500, 450] && stats[.spaces]?.trend == [900])
    }

    @Test func damagedLinesCostOnlyThemselves() throws {
        let history = RunHistory(file: file)
        try history.add(record(500))
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("\n{\"mode\":\"noSpaces\",\"hundr".utf8))
        try handle.close()
        try history.add(record(3)) // not a believable time
        try history.add(record(450))
        #expect(history.runs().map(\.hundredths) == [500, 450])
    }
}

@Suite struct StatsTests {
    @Test func noRunsIsEmpty() {
        let stats = Stats(runs: [])
        #expect(stats.runCount == 0 && stats.recentAverage == nil && stats.trend.isEmpty && stats.letters.isEmpty)
    }

    @Test func averageCoversTheLastTenAndTheTrendTheLastFifty() {
        let few = Stats(runs: [record(400), record(500)])
        #expect(few.recentAverage == 450 && few.averagedRuns == 2)
        let many = Stats(runs: (1...60).map { record($0 * 10 + 200) })
        #expect(many.runCount == 60 && many.trend.count == 50 && many.trend.last == 800)
        #expect(many.recentAverage == 755 && many.averagedRuns == 10)
    }

    @Test func lettersNeedFiveRuns() {
        #expect(Stats(runs: Array(repeating: record(), count: 4)).letters.isEmpty)
        let letters = Stats(runs: Array(repeating: record(), count: 5)).letters
        #expect(letters.count == 26 && letters[0].wait == nil && letters[1].wait == 200)
        #expect(letters.allSatisfy { $0.pace == .usual && $0.missedRuns == 0 })
    }

    @Test func onePauseDoesNotMakeALetterSlow() {
        let runs = Array(repeating: record(), count: 4) + [record(slow: [16: 9000])]
        #expect(Stats(runs: runs).letters[16].wait == 200)
    }

    @Test func paceIsComparedWithThePlayersOwnUsualLetter() {
        let run = record(slow: [1: 239, 2: 240, 3: 300, 4: 400, 5: 90], missed: [4])
        let letters = Stats(runs: Array(repeating: run, count: 5)).letters
        #expect(letters[1...6].map(\.pace) == [.usual, .slow, .slower, .slowest, .usual, .usual])
        #expect(letters[4].missedRuns == 5 && letters[5].missedRuns == 0)
    }

    @Test func oldRunsStopCountingForLetters() {
        let runs = Array(repeating: record(slow: [2: 900], missed: [2]), count: 30) + Array(repeating: record(), count: 20)
        let stats = Stats(runs: runs)
        #expect(stats.letters[2].wait == 200 && stats.letters[2].missedRuns == 0 && stats.letterRunCount == 20)
    }

    @Test(arguments: Mode.allCases) func aRunRecordsWaitsAndMissesPerLetter(mode: Mode) throws {
        var run = AlphabetRun(mode: mode)
        var now = ContinuousClock.now
        var last = AlphabetRun.Outcome.ignored
        for key in mode.keys {
            if key == "c" { _ = run.type("x", at: now) }
            now += .milliseconds(key == "c" ? 350 : 100)
            last = run.type(String(key), at: now)
        }
        guard case .finished(let result) = last else { Issue.record("not finished"); return }
        let step = mode == .spaces ? 200 : 100
        #expect(result.letterWaits == (1..<26).map { $0 == 2 ? step + 250 : step })
        #expect(result.letterMisses == (0..<26).map { $0 == 2 ? 1 : 0 })
    }
}
