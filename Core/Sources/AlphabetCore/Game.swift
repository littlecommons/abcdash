import Foundation
import Observation

/// The state behind the game screen.
@MainActor
@Observable
public final class Game {
    /// What to show after Z.
    public struct Finish: Equatable, Sendable {
        public let result: RunResult
        /// The best time before this run.
        public let previousBest: Int?
        /// Set when the run was timed but isn't saved or ranked.
        public let rejection: RunResult.Rejection?

        public var isNewBest: Bool {
            rejection == nil && result.hundredths < previousBest ?? .max
        }
    }

    public private(set) var run: AlphabetRun
    public private(set) var finish: Finish?
    public private(set) var best: Int?
    /// Only ever goes up, so the screen can react to each mistake and not to a reset.
    public private(set) var totalMistakes = 0

    @ObservationIgnored private let store: ScoreStore
    @ObservationIgnored private let history: RunHistory
    @ObservationIgnored private let onSaved: () -> Void
    @ObservationIgnored private var usedExternalKeyboard = false
    @ObservationIgnored private var finishedAt: ContinuousClock.Instant?
    @ObservationIgnored private var lastKeyAt: ContinuousClock.Instant?

    /// `onSaved` runs after a counted time is safely on the phone. It must not block.
    public init(mode: Mode, store: ScoreStore, history: RunHistory, onSaved: @escaping () -> Void) {
        run = AlphabetRun(mode: mode)
        best = store.best(for: mode)
        self.store = store
        self.history = history
        self.onSaved = onSaved
    }

    public var mode: Mode { run.mode }

    /// Opens a mode from the menu, always with a fresh run.
    public func start(in mode: Mode) {
        best = store.best(for: mode)
        restart(in: mode)
    }

    /// The saved best of any mode, for the menu.
    public func best(in mode: Mode) -> Int? { store.best(for: mode) }

    /// Handles one keyboard event. After a finished run, typing A goes straight into the next one.
    public func type(_ text: String, at now: ContinuousClock.Instant, externalKeyboard: Bool) {
        // The short pause keeps leftover key presses from wiping the result off the screen.
        if let finishedAt, now - finishedAt > .milliseconds(600), text.lowercased() == "a" { restart() }

        lastKeyAt = now
        let outcome = run.type(text, at: now)
        if run.startedAt != nil && externalKeyboard { usedExternalKeyboard = true }

        switch outcome {
        case .ignored, .correct:
            break
        case .mistake:
            totalMistakes += 1
        case .finished(let result):
            finishedAt = now
            let rejection = result.rejection(usedExternalKeyboard: usedExternalKeyboard)
            finish = Finish(result: result, previousBest: best, rejection: rejection)
            if rejection == nil {
                store.save(result.hundredths, for: mode)
                best = store.best(for: mode)
                // Stats are an extra. If the phone is full, the run still counts.
                try? history.add(RunRecord(result, date: .now))
                onSaved()
            }
        }
    }

    public func restart() { restart(in: mode) }

    /// The button shown during a run. It sits right above the keyboard, so a tap that lands within a
    /// moment of a key press is a thumb that missed its key, and must not throw the run away.
    public func startOver(at now: ContinuousClock.Instant) {
        guard run.isRunning else { return }
        if let lastKeyAt, now - lastKeyAt < .milliseconds(250) { return }
        restart()
    }

    /// Leaving the app cancels a run in progress. A finished result stays on screen.
    public func leftApp() {
        if run.isRunning { restart() }
    }

    private func restart(in mode: Mode) {
        run = AlphabetRun(mode: mode)
        finish = nil
        finishedAt = nil
        usedExternalKeyboard = false
    }
}
