import Foundation
import Testing
@testable import AlphabetCore

/// Repeatable random numbers, so a run of the tests never differs from the last one.
private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    /// Normally distributed around 0, with a spread of 1.
    mutating func normal() -> Double {
        let (u, v) = (Double.random(in: 1e-9..<1, using: &self), Double.random(in: 0..<1, using: &self))
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}

private func times(_ waits: [Double]) -> [ContinuousClock.Instant] {
    waits.reduce(into: [ContinuousClock.now]) { $0.append($0.last! + .seconds($1)) }
}

/// How many of 5,000 made-up runs are rejected.
private func rejected(spread: Double, wait: Double, keys: Int) -> Int {
    var random = Seeded(state: 1)
    return (0..<5_000).count { _ in
        Rhythm.isTooEven(times((1..<keys).map { _ in wait * max(0.1, 1 + spread * random.normal()) }))
    }
}

@Suite struct RhythmTests {
    @Test(arguments: [26, 51])
    func steadyMachinesAreCaught(keys: Int) {
        #expect(rejected(spread: 0, wait: 0.08, keys: keys) == 5_000)
        #expect(rejected(spread: 0.04, wait: 0.08, keys: keys) > 4_950)
    }

    @Test func aFewPausesDoNotHideAMachine() {
        var waits = Array(repeating: 0.07, count: 25)
        for index in [3, 9, 14, 20] { waits[index] = 0.3 }
        #expect(Rhythm.isTooEven(times(waits)))
    }

    /// Screens round touches to a 60 or 120 Hz refresh, which makes a machine's waits look uneven.
    @Test(arguments: [60.0, 120.0], [0.062, 0.07, 0.075, 0.09, 0.11, 0.15, 0.19])
    func machinesRoundedToTheScreenRefreshAreCaught(refresh: Double, wait: Double) {
        for keys in [26, 51] {
            let start = ContinuousClock.now
            let rounded = (0..<keys).map { start + .seconds((Double($0) * wait * refresh).rounded(.up) / refresh) }
            #expect(Rhythm.isTooEven(rounded))
        }
    }

    /// 12% is far steadier than typing across a whole keyboard is expected to be.
    @Test(arguments: [26, 51], [(0.12, 0.13), (0.12, 0.17), (0.15, 0.19), (0.20, 0.08), (0.35, 0.15)])
    func evenVerySteadyHandsPass(keys: Int, hand: (spread: Double, wait: Double)) {
        #expect(rejected(spread: hand.spread, wait: hand.wait, keys: keys) <= 5) // of 5,000
    }

    @Test func slowTypingToABeatPasses() {
        #expect(!Rhythm.isTooEven(times(Array(repeating: 0.2, count: 25))))
        #expect(!Rhythm.isTooEven(times(Array(repeating: 0.5, count: 25))))
    }
}
