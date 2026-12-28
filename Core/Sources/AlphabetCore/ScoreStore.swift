import CryptoKit
import Foundation

/// Personal bests and times still waiting for the leaderboard. Lives only on this phone.
///
/// A waiting time is saved with a signature, because it is the only saved value that reaches other
/// players. The personal best is never sent, so changing it only fools the person who changed it.
public struct ScoreStore {
    private let defaults: UserDefaults
    private let signingKey: () -> SymmetricKey?

    /// `signingKey` returns nil while the key can't be read. Waiting times are then left untouched.
    public init(defaults: UserDefaults = .standard, signingKey: @escaping () -> SymmetricKey?) {
        self.defaults = defaults
        self.signingKey = signingKey
    }

    public func best(for mode: Mode) -> Int? {
        believable(defaults.object(forKey: bestKey(mode)) as? Int, mode)
    }

    /// The best time the leaderboard hasn't accepted yet. Anything not signed by this phone, for this
    /// mode, reads as "no time".
    public func pending(for mode: Mode) -> Int? {
        signingKey().flatMap { pending(for: mode, key: $0) }
    }

    private func pending(for mode: Mode, key: SymmetricKey) -> Int? {
        guard let saved = defaults.object(forKey: pendingKey(mode)) as? String else { return nil }
        let parts = saved.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, let time = Int(parts[0]), let signature = Data(base64Encoded: String(parts[1])),
              HMAC<SHA256>.isValidAuthenticationCode(signature, authenticating: message(time, mode), using: key)
        else { return nil }
        return believable(time, mode)
    }

    /// Saves a counted run in both places, before anything touches the network.
    public func save(_ hundredths: Int, for mode: Mode) {
        guard believable(hundredths, mode) != nil else { return }
        if hundredths < best(for: mode) ?? .max {
            defaults.set(hundredths, forKey: bestKey(mode))
        }
        if let key = signingKey(), hundredths < pending(for: mode, key: key) ?? .max {
            let signature = HMAC<SHA256>.authenticationCode(for: message(hundredths, mode), using: key)
            defaults.set("\(hundredths).\(Data(signature).base64EncodedString())", forKey: pendingKey(mode))
        }
    }

    /// Clears the queue entry, unless a better time arrived while this one was being sent.
    public func markSent(_ hundredths: Int, for mode: Mode) {
        guard pending(for: mode) == hundredths else { return }
        defaults.removeObject(forKey: pendingKey(mode))
    }

    private func believable(_ time: Int?, _ mode: Mode) -> Int? {
        time.flatMap { mode.believableTimes.contains($0) ? $0 : nil }
    }

    private func message(_ time: Int, _ mode: Mode) -> Data { Data("pending.\(mode.rawValue).\(time)".utf8) }
    private func bestKey(_ mode: Mode) -> String { "best.\(mode.rawValue)" }
    private func pendingKey(_ mode: Mode) -> String { "pending.\(mode.rawValue)" }
}
