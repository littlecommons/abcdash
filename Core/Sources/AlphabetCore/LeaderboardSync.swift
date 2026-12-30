import Observation

/// The part of Game Center that sending scores needs. Tests use a stand-in.
@MainActor
public protocol ScoreSender {
    var isSignedIn: Bool { get }
    func send(_ hundredths: Int, for mode: Mode) async throws
    /// The player's best time as the leaderboard shows it to everyone.
    func shownTime(for mode: Mode) async throws -> Int?
}

/// Sends waiting times whenever it can. Nothing in the game ever waits for it.
///
/// Game Center can accept a time and deliver it later, for example when a VPN blocks it while the phone
/// has a connection. So a time is kept, and sent again, until the leaderboard shows it or a faster one.
@MainActor
@Observable
public final class LeaderboardSync {
    public enum Status: Equatable, Sendable {
        case nothingWaiting, sending, signedOut, offline, failed
    }

    /// Kept up to date by the app's network monitor.
    public var isOnline = false {
        didSet { if isOnline && !oldValue { sendWaiting() } }
    }

    private var sending: Set<Mode> = []
    private var failed: Set<Mode> = []
    /// Modes that got a new reason to send while a send was already on its way.
    @ObservationIgnored private var sendAgain: Set<Mode> = []
    /// Times Game Center accepted that the leaderboard may not show yet. The player sees them as sent.
    @ObservationIgnored private var accepted: [Mode: Int] = [:]
    /// `ScoreStore` isn't observable, so this mirrors which modes have a time that wasn't accepted yet.
    private var waiting: Set<Mode>
    @ObservationIgnored private let store: ScoreStore
    @ObservationIgnored private let sender: any ScoreSender

    public init(store: ScoreStore, sender: any ScoreSender) {
        self.store = store
        self.sender = sender
        waiting = Set(Mode.allCases.filter { store.pending(for: $0) != nil })
    }

    public func status(for mode: Mode) -> Status {
        if !waiting.contains(mode) { return .nothingWaiting }
        if !isOnline { return .offline }
        if sending.contains(mode) { return .sending }
        if !sender.isSignedIn { return .signedOut }
        return failed.contains(mode) ? .failed : .sending
    }

    /// Starts sending in the background and returns straight away. Safe to call at any time.
    public func sendWaiting() {
        for mode in Mode.allCases {
            let time = store.pending(for: mode)
            if time != nil && time != accepted[mode] { waiting.insert(mode) }
            guard time != nil || waiting.contains(mode), sender.isSignedIn else { continue }
            guard !sending.contains(mode) else {
                sendAgain.insert(mode)
                continue
            }
            sending.insert(mode)
            failed.remove(mode)
            Task { await send(mode) }
        }
    }

    private func send(_ mode: Mode) async {
        // Loops because a better run can finish, or the connection can return, during a send.
        while let time = store.pending(for: mode) {
            sendAgain.remove(mode)
            let startedOnline = isOnline
            var wasAccepted = true
            do {
                try await sender.send(time, for: mode)
            } catch {
                wasAccepted = false
            }
            if startedOnline && isOnline && wasAccepted {
                accepted[mode] = time
                if store.pending(for: mode) == time { waiting.remove(mode) }
                if let shown = try? await sender.shownTime(for: mode), shown <= time {
                    store.markSent(time, for: mode)
                }
                // Not shown yet: leave it for the next time there is a reason to send. Sending a time
                // twice is harmless.
                if store.pending(for: mode) == time && !sendAgain.contains(mode) { break }
            } else if !sendAgain.contains(mode) {
                if !wasAccepted { failed.insert(mode) }
                break
            }
        }
        if store.pending(for: mode) == nil { waiting.remove(mode) }
        sending.remove(mode)
    }
}
