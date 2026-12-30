import CryptoKit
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

let testKey = SymmetricKey(size: .bits256)

private func emptyDefaults() -> UserDefaults { MemoryDefaults() }

@Suite struct ScoreStoreTests {
    @Test func keepsTheFastestTimePerMode() {
        let store = ScoreStore(defaults: emptyDefaults(), signingKey: { testKey })
        #expect(store.best(for: .noSpaces) == nil)
        for time in [500, 420, 460] { store.save(time, for: .noSpaces) }
        store.save(900, for: .spaces)
        #expect(store.best(for: .noSpaces) == 420 && store.pending(for: .noSpaces) == 420)
        #expect(store.best(for: .spaces) == 900 && store.pending(for: .spaces) == 900)
    }

    @Test func survivesARelaunch() {
        let defaults = emptyDefaults()
        ScoreStore(defaults: defaults, signingKey: { testKey }).save(420, for: .noSpaces)
        #expect(ScoreStore(defaults: defaults, signingKey: { testKey }).best(for: .noSpaces) == 420)
        #expect(ScoreStore(defaults: defaults, signingKey: { testKey }).pending(for: .noSpaces) == 420)
    }

    @Test func sendingKeepsTheBestAndABetterUnsentTime() {
        let store = ScoreStore(defaults: emptyDefaults(), signingKey: { testKey })
        store.save(500, for: .noSpaces)
        store.save(420, for: .noSpaces)
        store.markSent(500, for: .noSpaces)
        #expect(store.pending(for: .noSpaces) == 420)
        store.markSent(420, for: .noSpaces)
        #expect(store.pending(for: .noSpaces) == nil && store.best(for: .noSpaces) == 420)
    }

    @Test func impossibleOrDamagedTimesAreNeverUsed() {
        let defaults = emptyDefaults()
        let store = ScoreStore(defaults: defaults, signingKey: { testKey })
        store.save(3, for: .noSpaces)
        #expect(store.best(for: .noSpaces) == nil && store.pending(for: .noSpaces) == nil)
        defaults.set("fast", forKey: "best.noSpaces")
        defaults.set(-5, forKey: "pending.noSpaces")
        #expect(store.best(for: .noSpaces) == nil && store.pending(for: .noSpaces) == nil)
        store.save(420, for: .noSpaces)
        #expect(store.best(for: .noSpaces) == 420)
    }

    @Test func aWaitingTimeCanNotBeEditedCopiedOrMovedToAnotherPhone() throws {
        let defaults = emptyDefaults()
        let store = ScoreStore(defaults: defaults, signingKey: { testKey })
        store.save(420, for: .noSpaces)
        let saved = try #require(defaults.object(forKey: "pending.noSpaces") as? String)
        let signature = try #require(saved.split(separator: ".").last)

        // A better time with the old signature, and every unsigned way to write one.
        for forged: Any in ["160.\(signature)", "160.", "160", "0420.\(signature)x", ".\(signature)", 160, ["160"]] {
            defaults.set(forged, forKey: "pending.noSpaces")
            #expect(store.pending(for: .noSpaces) == nil)
        }
        // The time from one mode moved to the other.
        defaults.set(saved, forKey: "pending.spaces")
        #expect(store.pending(for: .spaces) == nil)
        // The untouched value on a phone with another key, and then where it belongs.
        defaults.set(saved, forKey: "pending.noSpaces")
        let otherKey = SymmetricKey(size: .bits256)
        let otherPhone = ScoreStore(defaults: defaults, signingKey: { otherKey })
        #expect(otherPhone.pending(for: .noSpaces) == nil && otherPhone.best(for: .noSpaces) == 420)
        #expect(store.pending(for: .noSpaces) == 420)
        // A forged value doesn't stop the next real run from being queued.
        defaults.set(160, forKey: "pending.noSpaces")
        store.save(500, for: .noSpaces)
        #expect(store.pending(for: .noSpaces) == 500 && store.best(for: .noSpaces) == 420)
    }

    @Test func aWaitingTimeSurvivesAKeyThatCanNotBeReadForAWhile() {
        let defaults = emptyDefaults()
        let store = ScoreStore(defaults: defaults, signingKey: { testKey })
        store.save(300, for: .noSpaces)
        let locked = ScoreStore(defaults: defaults, signingKey: { nil })
        #expect(locked.pending(for: .noSpaces) == nil)
        locked.save(500, for: .noSpaces)
        locked.markSent(300, for: .noSpaces)
        #expect(store.pending(for: .noSpaces) == 300 && store.best(for: .noSpaces) == 300)
    }
}

@MainActor
private final class FakeGameCenter: ScoreSender {
    struct Refused: Error {}
    var isSignedIn = true
    var refuses = false
    /// False imitates Game Center accepting a time to deliver later.
    var delivers = true
    var canLoad = true
    var shown: [Mode: Int] = [:]
    var sent: [Int] = []
    /// Runs while a send is on its way.
    var duringSend: (() async -> Void)?
    /// Runs while the leaderboard is being read.
    var duringLoad: (() async -> Void)?

    func send(_ hundredths: Int, for mode: Mode) async throws {
        sent.append(hundredths)
        let hook = duringSend
        duringSend = nil
        await hook?()
        if refuses { throw Refused() }
        if delivers { shown[mode] = min(hundredths, shown[mode] ?? .max) }
    }

    func shownTime(for mode: Mode) async throws -> Int? {
        let hook = duringLoad
        duringLoad = nil
        await hook?()
        if !canLoad { throw Refused() }
        return shown[mode]
    }
}

@MainActor
@Suite struct LeaderboardSyncTests {
    private let store = ScoreStore(defaults: emptyDefaults(), signingKey: { testKey })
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

    @Test func aForgedTimeIsNeverSent() async {
        let defaults = emptyDefaults()
        defaults.set(160, forKey: "pending.noSpaces")
        defaults.set(160, forKey: "best.noSpaces")
        defaults.set("260.AAAA", forKey: "pending.spaces")
        let sync = LeaderboardSync(store: ScoreStore(defaults: defaults, signingKey: { testKey }), sender: gameCenter)
        sync.isOnline = true
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent.isEmpty)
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

    @Test func aTimeTheLeaderboardDoesNotShowIsKeptAndSentAgain() async {
        gameCenter.delivers = false
        var sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(420, for: .noSpaces)
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [420]) // no endless retrying
        #expect(store.pending(for: .noSpaces) == 420 && sync.status(for: .noSpaces) == .nothingWaiting)

        // Trying again stays quiet, because the player was already told it was sent.
        gameCenter.refuses = true
        sync.sendWaiting()
        #expect(sync.status(for: .noSpaces) == .nothingWaiting)
        await settle()
        #expect(store.pending(for: .noSpaces) == 420 && sync.status(for: .noSpaces) == .nothingWaiting)

        gameCenter.refuses = false
        gameCenter.delivers = true
        sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        await settle()
        #expect(gameCenter.sent == [420, 420, 420] && store.pending(for: .noSpaces) == nil)
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent.count == 3)
    }

    @Test func aTimeIsKeptWhileTheLeaderboardCanNotBeRead() async {
        gameCenter.canLoad = false
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(420, for: .noSpaces)
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [420] && store.pending(for: .noSpaces) == 420)

        gameCenter.canLoad = true
        sync.sendWaiting()
        await settle()
        #expect(store.pending(for: .noSpaces) == nil)
    }

    @Test(arguments: [(400, nil), (420, nil), (500, 420)])
    func onlyTheSameOrAFasterTimeOnTheLeaderboardCounts(shown: Int, kept: Int?) async {
        gameCenter.delivers = false
        gameCenter.shown[.noSpaces] = shown
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(420, for: .noSpaces)
        sync.sendWaiting()
        await settle()
        #expect(store.pending(for: .noSpaces) == kept)
    }

    @Test func aBetterRunWhileTheLeaderboardIsReadAlsoGoesOut() async {
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        sync.isOnline = true
        store.save(500, for: .noSpaces)
        gameCenter.duringLoad = { [store] in
            store.save(420, for: .noSpaces)
            sync.sendWaiting()
            #expect(sync.status(for: .noSpaces) == .sending)
        }
        sync.sendWaiting()
        await settle()
        #expect(gameCenter.sent == [500, 420] && store.pending(for: .noSpaces) == nil)
        #expect(sync.status(for: .noSpaces) == .nothingWaiting)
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
