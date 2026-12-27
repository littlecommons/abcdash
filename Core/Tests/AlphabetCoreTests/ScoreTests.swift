import Foundation
import Testing
@testable import AlphabetCore

/// Settings that live only in memory, so test runs leave no files behind.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    override func object(forKey key: String) -> Any? { values[key] }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Int, forKey key: String) { values[key] = value }
    override func removeObject(forKey key: String) { values[key] = nil }
}

private func emptyDefaults() -> UserDefaults { MemoryDefaults() }

@Suite struct ScoreStoreTests {
    @Test func keepsTheFastestTimePerMode() {
        let store = ScoreStore(defaults: emptyDefaults())
        #expect(store.best(for: .noSpaces) == nil)
        for time in [500, 420, 460] { store.save(time, for: .noSpaces) }
        store.save(900, for: .spaces)
        #expect(store.best(for: .noSpaces) == 420 && store.pending(for: .noSpaces) == 420)
        #expect(store.best(for: .spaces) == 900 && store.pending(for: .spaces) == 900)
    }

    @Test func survivesARelaunch() {
        let defaults = emptyDefaults()
        ScoreStore(defaults: defaults).save(420, for: .noSpaces)
        #expect(ScoreStore(defaults: defaults).best(for: .noSpaces) == 420)
        #expect(ScoreStore(defaults: defaults).pending(for: .noSpaces) == 420)
    }

    @Test func sendingKeepsTheBestAndABetterUnsentTime() {
        let store = ScoreStore(defaults: emptyDefaults())
        store.save(500, for: .noSpaces)
        store.save(420, for: .noSpaces)
        store.markSent(500, for: .noSpaces)
        #expect(store.pending(for: .noSpaces) == 420)
        store.markSent(420, for: .noSpaces)
        #expect(store.pending(for: .noSpaces) == nil && store.best(for: .noSpaces) == 420)
    }

    @Test func impossibleOrDamagedTimesAreNeverUsed() {
        let defaults = emptyDefaults()
        let store = ScoreStore(defaults: defaults)
        store.save(3, for: .noSpaces)
        #expect(store.best(for: .noSpaces) == nil && store.pending(for: .noSpaces) == nil)
        defaults.set("fast", forKey: "best.noSpaces")
        defaults.set(-5, forKey: "pending.noSpaces")
        #expect(store.best(for: .noSpaces) == nil && store.pending(for: .noSpaces) == nil)
        store.save(420, for: .noSpaces)
        #expect(store.best(for: .noSpaces) == 420)
    }
}

@MainActor
private final class FakeGameCenter: ScoreSender {
    struct Refused: Error {}
    var isSignedIn = true
    var refuses = false
    var sent: [Int] = []
    /// Runs while a send is on its way.
    var duringSend: (() async -> Void)?

    func send(_ hundredths: Int, for mode: Mode) async throws {
        sent.append(hundredths)
        let hook = duringSend
        duringSend = nil
        await hook?()
        if refuses { throw Refused() }
    }
}

@MainActor
@Suite struct LeaderboardSyncTests {
    private let store = ScoreStore(defaults: emptyDefaults())
    private let gameCenter = FakeGameCenter()

    private func settle() async { for _ in 0..<50 { await Task.yield() } }

    @Test func sendsWhenOnlineAndSignedIn() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(420, for: .noSpaces)
        sync.sendWaiting()
        #expect(sync.status(for: .noSpaces) == .sending)
        await settle()
        #expect(gameCenter.sent == [420])
        #expect(store.pending(for: .noSpaces) == nil && sync.status(for: .noSpaces) == .nothingWaiting)
    }

    @Test func nothingIsSentWhenNothingIsWaiting() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent.isEmpty)
    }

    @Test func offlineTimesGoOutWhenTheConnectionReturns() async {
        gameCenter.refuses = true
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        for time in [500, 420, 460] {
            store.save(time, for: .noSpaces)
            sync.sendWaiting()
            await settle()
        }
        #expect(store.pending(for: .noSpaces) == 420 && sync.status(for: .noSpaces) == .offline)

        gameCenter.refuses = false
        gameCenter.sent = []
        sync.isOnline = true
        await settle()
        #expect(gameCenter.sent == [420] && store.pending(for: .noSpaces) == nil)
    }

    @Test func aScoreAcceptedWhileOfflineIsKeptAndSentAgain() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        store.save(420, for: .spaces)
        sync.sendWaiting()
        await settle()
        #expect(store.pending(for: .spaces) == 420)
        sync.isOnline = true
        await settle()
        #expect(gameCenter.sent == [420, 420] && store.pending(for: .spaces) == nil)
    }

    @Test func connectionReturningDuringASendIsNotMissed() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        store.save(420, for: .noSpaces)
        gameCenter.duringSend = { sync.isOnline = true }
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [420, 420] && store.pending(for: .noSpaces) == nil)
    }

    @Test func connectionDroppingAndReturningDuringAFailedSendIsNotMissed() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(420, for: .noSpaces)
        gameCenter.refuses = true
        gameCenter.duringSend = { [gameCenter] in
            sync.isOnline = false
            #expect(sync.status(for: .noSpaces) == .offline)
            sync.isOnline = true
            // The first send still fails. The one after it works.
            gameCenter.duringSend = { gameCenter.refuses = false }
        }
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [420, 420] && store.pending(for: .noSpaces) == nil)
    }

    @Test func waitsForSignInAndSurvivesARelaunch() async {
        gameCenter.isSignedIn = false
        store.save(420, for: .noSpaces)
        var sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        await settle()
        #expect(gameCenter.sent.isEmpty && sync.status(for: .noSpaces) == .signedOut)

        sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        gameCenter.isSignedIn = true
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [420] && store.pending(for: .noSpaces) == nil)
    }

    @Test func aRefusedScoreIsKeptAndRetriedLater() async {
        gameCenter.refuses = true
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(420, for: .noSpaces)
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [420]) // no endless retrying
        #expect(store.pending(for: .noSpaces) == 420 && sync.status(for: .noSpaces) == .failed)

        gameCenter.refuses = false
        sync.sendWaiting()
        await settle()
        #expect(store.pending(for: .noSpaces) == nil)
    }

    @Test func aBetterRunDuringASendAlsoGoesOut() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(500, for: .noSpaces)
        gameCenter.duringSend = { [store] in
            store.save(420, for: .noSpaces)
            sync.sendWaiting()
        }
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [500, 420] && store.pending(for: .noSpaces) == nil)
    }

    @Test func modesAreSentSeparately() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        store.save(420, for: .noSpaces)
        store.save(900, for: .spaces)
        sync.isOnline = true
        await settle()
        #expect(gameCenter.sent.sorted() == [420, 900])
        #expect(Mode.allCases.allSatisfy { store.pending(for: $0) == nil })
    }
}
