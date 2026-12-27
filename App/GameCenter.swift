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

    struct Entry: Identifiable, Equatable {
        let id: String
        let rank: Int
        let name: String
        let hundredths: Int
        let isMe: Bool
    }

    struct LeaderboardMissing: Error {}

    /// The 50 fastest players, plus the local player when they rank lower.
    func topTimes(for mode: Mode) async throws -> [Entry] {
        guard let board = try await GKLeaderboard.loadLeaderboards(IDs: [mode.leaderboardID]).first else {
            throw LeaderboardMissing()
        }
        let (mine, top, _) = try await board.loadEntries(
            for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 50)
        )
        var entries = top.map(entry)
        if let mine, !entries.contains(where: \.isMe) { entries.append(entry(mine)) }
        return entries
    }

    private func entry(_ entry: GKLeaderboard.Entry) -> Entry {
        Entry(
            id: entry.player.gamePlayerID,
            rank: entry.rank,
            name: entry.player.displayName,
            hundredths: entry.score,
            isMe: entry.player == GKLocalPlayer.local
        )
    }

    func openInGameCenter(_ mode: Mode) {
        GKAccessPoint.shared.trigger(leaderboardID: mode.leaderboardID, playerScope: .global, timeScope: .allTime)
    }
}
