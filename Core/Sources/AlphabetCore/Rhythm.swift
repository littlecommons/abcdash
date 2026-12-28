/// Tells a script or a tapping machine from a hand. Hands are never this regular at speed, because
/// some letters are much further apart than others. When in doubt, a run counts: turning away an
/// honest player is worse than missing a cheater.
enum Rhythm {
    static func isTooEven(_ keyTimes: [ContinuousClock.Instant]) -> Bool {
        let waits = zip(keyTimes, keyTimes.dropFirst()).map { $1 - $0 }.sorted()
        guard waits.count >= 20 else { return false }
        let middle = waits[waits.count / 2]
        return middle < .milliseconds(120) && mostWaitsMatch(waits, middle)
            || middle < .milliseconds(200) && staysOnTheBeat(keyTimes)
    }

    /// At least 80% of the waits are within 10% of the middle one. Catches a machine that also pauses.
    /// Only for very fast runs, because at normal speeds a steady hand can come close to this.
    private static func mostWaitsMatch(_ waits: [Duration], _ middle: Duration) -> Bool {
        let close = (middle * 9 / 10)...(middle * 11 / 10)
        return waits.count(where: close.contains) * 10 >= waits.count * 8
    }

    /// Every key lands within 20 ms of a perfectly steady beat. A hand drifts away from the beat, while
    /// a machine doesn't, even when the screen rounds each touch to its own refresh.
    private static func staysOnTheBeat(_ keyTimes: [ContinuousClock.Instant]) -> Bool {
        let total = keyTimes[keyTimes.count - 1] - keyTimes[0]
        return keyTimes.enumerated().allSatisfy { index, time in
            let beat = total * index / (keyTimes.count - 1)
            let drift = time - keyTimes[0] - beat
            return drift > .milliseconds(-20) && drift < .milliseconds(20)
        }
    }
}
