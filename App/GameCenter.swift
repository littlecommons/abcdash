import AlphabetCore
import GameKit

/// The only file that talks to Game Center.
@MainActor
@Observable
final class GameCenter: ScoreSender {
    private(set) var isSignedIn = false
    /// Apple's sign-in screen. Kept here until the player asks for it, so it never interrupts a run.
    private(set) var signInScreen: UIViewController?

    func start(onSignIn: @escaping @MainActor () -> Void) {
        GKLocalPlayer.local.authenticateHandler = { @Sendable [weak self] screen, _ in
            Task { @MainActor in
                guard let self else { return }
                self.signInScreen = screen
                self.isSignedIn = GKLocalPlayer.local.isAuthenticated
                if self.isSignedIn { onSignIn() }
            }
        }
    }

    func send(_ hundredths: Int, for mode: Mode) async throws {
        try await GKLeaderboard.submitScore(
            hundredths, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [mode.leaderboardID]
        )
    }

    func shownTime(for mode: Mode) async throws -> Int? {
        let (mine, _) = try await leaderboard(for: mode).loadEntries(for: [GKLocalPlayer.local], timeScope: .allTime)
        return mine?.score
    }

    struct Entry: Identifiable, Equatable {
        let id: String
        let rank: Int
        let name: String
        let hundredths: Int
        let isMe: Bool
    }

    struct LeaderboardMissing: Error {}

    private func leaderboard(for mode: Mode) async throws -> GKLeaderboard {
        guard let board = try await GKLeaderboard.loadLeaderboards(IDs: [mode.leaderboardID]).first else {
            throw LeaderboardMissing()
        }
        return board
    }

    /// The 50 fastest players, plus the local player when they rank lower.
    func topTimes(for mode: Mode) async throws -> [Entry] {
        let (mine, top, _) = try await leaderboard(for: mode).loadEntries(
            for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 50)
        )
        // Match on more than the player ID, which Game Center doesn't always report the same way.
        let myIndex = mine.flatMap { mine in
            top.firstIndex { $0.player == mine.player || $0.player.gamePlayerID == mine.player.gamePlayerID }
                ?? top.firstIndex { $0.rank == mine.rank && $0.score == mine.score }
        }
        var entries = top.enumerated().map { entry($0.element, isMe: $0.offset == myIndex) }
        if let mine, myIndex == nil { entries.append(entry(mine, isMe: true)) }
        return entries
    }

    private func entry(_ entry: GKLeaderboard.Entry, isMe: Bool) -> Entry {
        Entry(
            id: isMe ? "me" : entry.player.gamePlayerID,
            rank: entry.rank,
            name: entry.player.displayName,
            hundredths: entry.score,
            isMe: isMe
        )
    }

    func openInGameCenter(_ mode: Mode) {
        GKAccessPoint.shared.trigger(leaderboardID: mode.leaderboardID, playerScope: .global, timeScope: .allTime)
    }
}
