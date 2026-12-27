import Foundation
import Testing
@testable import AlphabetCore

@MainActor
@Suite final class GameTests {
    private let store: ScoreStore
    private var saves = 0
    private var now = ContinuousClock.now
    private lazy var game = Game(mode: .noSpaces, store: store) { [unowned self] in saves += 1 }

    init() {
        let name = "GameTests.\(UUID().uuidString)"
        store = ScoreStore(defaults: UserDefaults(suiteName: name)!)
    }

    private func type(_ keys: [Character], gap: Duration, external: Bool = false) {
        for key in keys {
            now += gap
            game.type(String(key), at: now, externalKeyboard: external)
        }
    }

    private func playAll(gap: Duration = .milliseconds(200), external: Bool = false) {
        type(game.mode.keys, gap: gap, external: external)
    }

    @Test func firstRunIsANewBestAndIsSavedBeforeSending() {
        playAll()
        #expect(game.finish?.result.hundredths == 500)
        #expect(game.finish?.isNewBest == true && game.finish?.previousBest == nil)
        #expect(game.best == 500 && store.pending(for: .noSpaces) == 500 && saves == 1)
    }

    @Test func slowerAndEqualRunsAreNotNewBests() {
        playAll()
        for gap in [200, 300] {
            now += .seconds(1)
            playAll(gap: .milliseconds(gap))
            #expect(game.finish?.isNewBest == false && game.finish?.previousBest == 500)
        }
        #expect(game.best == 500)
    }

    @Test func typingAStartsAgainButNotStraightAfterZ() {
        playAll()
        now += .milliseconds(100)
        game.type("a", at: now, externalKeyboard: false)
        #expect(game.finish != nil)
        now += .seconds(1)
        game.type("b", at: now, externalKeyboard: false)
        #expect(game.finish != nil)
        game.type("a", at: now, externalKeyboard: false)
        #expect(game.finish == nil && game.run.isRunning && game.run.lettersTyped == 1)
    }

    @Test func impossiblyFastRunsAreShownButNotSaved() {
        playAll(gap: .milliseconds(10))
        #expect(game.finish?.rejection == .tooFast && game.finish?.isNewBest == false)
        #expect(game.best == nil && store.pending(for: .noSpaces) == nil && saves == 0)
    }

    @Test func oneExternalKeyPressIsEnoughAndTheNextRunIsClean() {
        type(Array("abc"), gap: .milliseconds(200), external: true)
        type(Array(Mode.letters.dropFirst(3)), gap: .milliseconds(200))
        #expect(game.finish?.rejection == .externalKeyboard && game.best == nil)
        now += .seconds(1)
        playAll()
        #expect(game.finish?.rejection == nil && game.best == 500)
    }

    @Test func modesKeepSeparateBests() {
        playAll()
        game.mode = .spaces
        #expect(game.best == nil && game.finish == nil)
        playAll()
        #expect(game.best == 1000)
        game.mode = .noSpaces
        #expect(game.best == 500)
    }

    @Test func leavingCancelsARunButKeepsAResult() {
        type(["a", "b"], gap: .milliseconds(200))
        game.leftApp()
        #expect(game.run.startedAt == nil)
        playAll()
        game.leftApp()
        #expect(game.finish != nil)
    }

    @Test func totalMistakesNeverGoesDown() {
        type(["a", "x", "x"], gap: .milliseconds(200))
        game.restart()
        #expect(game.totalMistakes == 2 && game.run.mistakes == 0)
    }
}
