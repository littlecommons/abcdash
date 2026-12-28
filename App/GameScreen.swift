import AlphabetCore
import SwiftUI

struct GameScreen: View {
    let game: Game
    let sync: LeaderboardSync
    let gameCenter: GameCenter

    @Environment(\.scenePhase) private var scenePhase
    @State private var showsLeaderboard = false
    @State private var focusRequest = 0

    var body: some View {
        ViewThatFits(in: .vertical) {
            GameLayout(game: game, sync: sync, showsLeaderboard: $showsLeaderboard)
            // Only for the largest text sizes, where everything can't fit above the keyboard.
            ScrollView {
                GameLayout(game: game, sync: sync, showsLeaderboard: $showsLeaderboard)
            }
            .scrollDismissesKeyboard(.never)
        }
        // Text grows a lot, but stops before it would push the letters behind the keyboard.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            KeyCatcher(
                isActive: !showsLeaderboard && scenePhase != .background, focusRequest: focusRequest
            ) { text, time, external in
                game.type(text, at: time, externalKeyboard: external)
            }
            .accessibilityHidden(true)
        }
        .background(.canvas)
        // Tapping anywhere brings the keyboard back if it ever goes away.
        .contentShape(.rect)
        .simultaneousGesture(TapGesture().onEnded { focusRequest += 1 })
        .onChange(of: scenePhase) { focusRequest += 1 }
        .sheet(isPresented: $showsLeaderboard, onDismiss: { focusRequest += 1 }) {
            LeaderboardSheet(mode: game.mode, sync: sync, gameCenter: gameCenter)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: game.totalMistakes)
        .sensoryFeedback(trigger: game.finish) { _, finish in
            finish == nil ? nil : .success
        }
        .onChange(of: game.finish) { _, finish in
            guard let finish else { return }
            AccessibilityNotification.Announcement("Finished in \(secondsText(finish.result.hundredths)) seconds").post()
        }
    }
}

private struct GameLayout: View {
    let game: Game
    let sync: LeaderboardSync
    @Binding var showsLeaderboard: Bool

    var body: some View {
        VStack(spacing: 0) {
            TopBar(game: game) {
                if game.run.isRunning { game.restart() }
                showsLeaderboard = true
            }
            Spacer(minLength: 4)
            RunTimer(
                startedAt: game.run.isRunning ? game.run.startedAt : nil,
                finalTime: game.finish?.result.hundredths ?? 0
            )
            ScoreLine(best: game.best, finish: game.finish, status: sync.status(for: game.mode))
            Spacer(minLength: 8)
            LetterGrid(
                typed: game.run.lettersTyped,
                waitsForSpace: game.run.nextKey == " ",
                slowest: game.finish?.result.slowestLetters ?? []
            )
            .modifier(Shake(trigger: game.totalMistakes))
            Spacer(minLength: 8)
            BottomLine(
                mode: game.mode,
                isRunning: game.run.isRunning,
                mistakes: game.run.mistakes,
                slowest: game.finish?.result.slowestLetters,
                restart: game.restart,
                startOver: { game.startOver(at: .now) }
            )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}

private struct TopBar: View {
    @Bindable var game: Game
    let openLeaderboard: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            ModePicker(mode: $game.mode)
            Button("Leaderboard", systemImage: "trophy", action: openLeaderboard)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.ink)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
    }
}

struct ModePicker: View {
    @Binding var mode: Mode

    var body: some View {
        Picker("Mode", selection: $mode) {
            Text("No spaces").tag(Mode.noSpaces)
            Text("Spaces").tag(Mode.spaces)
        }
        .pickerStyle(.segmented)
    }
}

private struct RunTimer: View {
    /// Set only while the clock is running.
    let startedAt: ContinuousClock.Instant?
    let finalTime: Int

    @ScaledMetric(relativeTo: .largeTitle) private var size = 68

    var body: some View {
        TimelineView(.animation(paused: startedAt == nil)) { _ in
            let time = startedAt.map { (ContinuousClock.now - $0).wholeHundredths } ?? finalTime
            Text(secondsText(time))
                .font(.system(size: min(size, 74), weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.ink)
        }
        .accessibilityElement()
        .accessibilityLabel("Time")
        .accessibilityValue(startedAt == nil ? "\(secondsText(finalTime)) seconds" : "Running")
    }
}

/// The personal best, and how the last run compares to it.
private struct ScoreLine: View {
    let best: Int?
    let finish: Game.Finish?
    let status: LeaderboardSync.Status

    var body: some View {
        VStack(spacing: 2) {
            headline
                .font(.headline)
                .foregroundStyle(finish?.isNewBest == true ? .accent : .ink)
            // Always takes up its line, so finishing a run doesn't move the letters.
            detail
                .font(.footnote)
                .foregroundStyle(.quiet)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var headline: Text {
        guard let finish else {
            return best.map { Text("Best \(secondsText($0))") } ?? Text("No best time yet")
        }
        switch finish.rejection {
        case .externalKeyboard: return Text("Practice run")
        case .tooFast, .tooSlow, .tooEven: return Text("This run doesn’t count")
        case nil: break
        }
        let time = finish.result.hundredths
        guard let previous = finish.previousBest else { return Text("Your first best time") }
        if finish.isNewBest { return Text("New best, \(secondsText(previous - time)) faster") }
        if time == previous { return Text("Same as your best") }
        return Text("Best \(secondsText(previous)), \(secondsText(time - previous)) away")
    }

    private var detail: Text {
        switch finish?.rejection {
        case .externalKeyboard: return Text("Only the on-screen keyboard counts")
        case .tooFast: return Text("Too fast to be typed by hand")
        case .tooSlow: return Text("Runs over 10 minutes aren’t saved")
        case .tooEven: return Text("The rhythm was too even to be typed by hand")
        case nil: break
        }
        guard finish != nil else { return Text(verbatim: " ") }
        return switch status {
        case .nothingWaiting: Text("Sent to the leaderboard")
        case .sending: Text("Sending to the leaderboard…")
        case .offline: Text("Waiting for a connection to send")
        case .signedOut: Text("Sign in from the leaderboard to rank")
        case .failed: Text("Couldn’t send yet. It will try again later")
        }
    }
}

private struct BottomLine: View {
    let mode: Mode
    let isRunning: Bool
    let mistakes: Int
    /// Set once the run is finished.
    let slowest: [Character]?
    let restart: () -> Void
    let startOver: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let slowest {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        RunFacts(slowest: slowest, mistakes: mistakes, alignment: .leading)
                            .fixedSize()
                        Spacer(minLength: 0)
                        GoAgainButton(action: restart)
                    }
                    VStack(spacing: 12) {
                        GoAgainButton(action: restart)
                        RunFacts(slowest: slowest, mistakes: mistakes, alignment: .center)
                    }
                }
            } else if isRunning {
                if mistakes > 0 { MistakeCount(mistakes: mistakes) }
                Spacer(minLength: 0)
                StartOverButton(action: startOver)
            } else {
                Text(mode == .spaces ? "Type A to start, with a space between letters" : "Type A to start")
                    .multilineTextAlignment(.center)
            }
        }
        .font(.subheadline)
        .foregroundStyle(.quiet)
        .frame(maxWidth: .infinity, minHeight: 48)
    }
}

private struct RunFacts: View {
    let slowest: [Character]
    let mistakes: Int
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text("Slowest: \(slowest.map { $0.uppercased() }.formatted(.list(type: .and, width: .narrow)))")
            MistakeCount(mistakes: mistakes)
        }
    }
}

private struct GoAgainButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) { Text("Go again").mainAction() }
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityHint("You can also type A")
    }
}

/// Quieter than "Go again", but in the same place, so the thumb learns one spot.
private struct StartOverButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Start over", systemImage: "arrow.counterclockwise")
                .font(.headline)
                .foregroundStyle(.ink)
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .background(.quaternary, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

private struct MistakeCount: View {
    let mistakes: Int

    var body: some View {
        Text(mistakes == 0 ? "No mistakes" : mistakes == 1 ? "1 mistake" : "\(mistakes) mistakes")
    }
}

private struct Shake: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: trigger) { [reduceMotion] view, offset in
            view.offset(x: reduceMotion ? 0 : offset)
        } keyframes: { _ in
            CubicKeyframe(-5, duration: 0.04)
            CubicKeyframe(4, duration: 0.06)
            CubicKeyframe(0, duration: 0.06)
        }
    }
}
