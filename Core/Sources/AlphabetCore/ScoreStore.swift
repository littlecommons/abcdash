import Foundation

/// Personal bests and times still waiting for the leaderboard. Lives only on this phone.
public struct ScoreStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func best(for mode: Mode) -> Int? { time("best", mode) }

    /// The best time the leaderboard hasn't accepted yet.
    public func pending(for mode: Mode) -> Int? { time("pending", mode) }

    /// Saves a counted run in both places, before anything touches the network.
    public func save(_ hundredths: Int, for mode: Mode) {
        lower("best", mode, to: hundredths)
        lower("pending", mode, to: hundredths)
    }

    /// Clears the queue entry, unless a better time arrived while this one was being sent.
    public func markSent(_ hundredths: Int, for mode: Mode) {
        guard pending(for: mode) == hundredths else { return }
        defaults.removeObject(forKey: key("pending", mode))
    }

    /// Anything damaged or out of range reads as "no time".
    private func time(_ name: String, _ mode: Mode) -> Int? {
        guard let value = defaults.object(forKey: key(name, mode)) as? Int,
              mode.believableTimes.contains(value) else { return nil }
        return value
    }

    private func lower(_ name: String, _ mode: Mode, to hundredths: Int) {
        guard mode.believableTimes.contains(hundredths) else { return }
        if let current = time(name, mode), current <= hundredths { return }
        defaults.set(hundredths, forKey: key(name, mode))
    }

    private func key(_ name: String, _ mode: Mode) -> String { "\(name).\(mode.rawValue)" }
}
