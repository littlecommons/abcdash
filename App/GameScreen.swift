import AlphabetCore
import SwiftUI

struct GameScreen: View {
    let game: Game
    let sync: LeaderboardSync
    let gameCenter: GameCenter
    let goToMenu: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var showsLeaderboard = false
    @State private var focusRequest = 0

    var body: some View {
        // Only the space that is really there decides, never the kind of iPhone. That way it also
        // works when the screen changes size, such as when a folding iPhone opens.
        ViewThatFits(in: .horizontal) {
            layout(.wide, orElse: .wide)
                .frame(minWidth: 700, idealWidth: 700, maxWidth: 900)
            layout(.regular, orElse: .compact)
                .frame(maxWidth: 560)
        }
        // Text grows a lot, but stops before it would push the letters behind the keyboard.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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

    private func layout(_ first: GameLayout.Arrangement, orElse second: GameLayout.Arrangement) -> some View {
        ViewThatFits(in: .vertical) {
            arranged(first)
            arranged(second)
            // Only for the largest text sizes, where everything can't fit above the keyboard.
            ScrollView { arranged(second) }
                .scrollDismissesKeyboard(.never)
        }
    }

    private func arranged(_ arrangement: GameLayout.Arrangement) -> some View {
        GameLayout(
            arrangement: arrangement, game: game, sync: sync,
            openLeaderboard: {
                if game.run.isRunning { game.restart() }
                showsLeaderboard = true
            },
            goToMenu: goToMenu
        )
    }
}

/// The same parts, arranged for the room above the keyboard.
private struct GameLayout: View {
    enum Arrangement { case regular, compact, wide }

    let arrangement: Arrangement
    let game: Game
    let sync: LeaderboardSync
    let openLeaderboard: () -> Void
    let goToMenu: () -> Void

    var body: some View {
        switch arrangement {
        case .regular:
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 4)
                timer(size: 68)
                score(.center)
                Spacer(minLength: 8)
                letters
                Spacer(minLength: 8)
                bottomLine
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        case .compact:
            VStack(spacing: 0) {
                topBar
                // Two equal halves, so nothing moves when the time gets longer.
                HStack(spacing: 16) {
                    timer(size: 44).frame(maxWidth: .infinity, alignment: .trailing)
                    score(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 52)
                Spacer(minLength: 0)
                letters
                Spacer(minLength: 0)
                bottomLine
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        case .wide:
            // Two equal halves put the gap in the middle, where a folding iPhone folds.
            HStack(spacing: 48) {
                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 4)
                    timer(size: 68)
                    score(.center)
                    Spacer(minLength: 4)
                    bottomLine
                }
                .frame(maxWidth: .infinity)
                letters.frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .frame(maxHeight: 420)
        }
    }

    private var topBar: some View {
        TopBar(mode: game.mode, goToMenu: goToMenu, openLeaderboard: openLeaderboard)
    }

    private func timer(size: CGFloat) -> some View {
        RunTimer(
            startedAt: game.run.isRunning ? game.run.startedAt : nil,
            finalTime: game.finish?.result.hundredths ?? 0,
            size: size
        )
    }

    private func score(_ alignment: HorizontalAlignment) -> some View {
        ScoreLine(best: game.best, finish: game.finish, status: sync.status(for: game.mode), alignment: alignment)
    }

    private var letters: some View {
        LetterGrid(
            typed: game.run.lettersTyped,
            waitsForSpace: game.run.nextKey == " ",
            slowest: game.finish?.result.slowestLetters ?? [],
            isCompact: arrangement == .compact
        )
        .modifier(Shake(trigger: game.totalMistakes))
    }

    private var bottomLine: some View {
        BottomLine(
            mode: game.mode,
            isRunning: game.run.isRunning,
            mistakes: game.run.mistakes,
            slowest: game.finish?.result.slowestLetters,
            restart: game.restart,
            startOver: { game.startOver(at: .now) }
        )
    }
}

private struct TopBar: View {
    let mode: Mode
    let goToMenu: () -> Void
    let openLeaderboard: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            icon("Menu", "chevron.backward", goToMenu)
            Text(mode.name)
                .font(.headline)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            icon("Leaderboard", "trophy", openLeaderboard)
        }
        .foregroundStyle(.ink)
    }

    private func icon(_ name: LocalizedStringKey, _ image: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(name, systemImage: image)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Used in the leaderboard and the stats. A game's mode is chosen in the main menu.
struct ModePicker: View {
    @Binding var mode: Mode

    var body: some View {
        Picker("Mode", selection: $mode) {
            ForEach(Mode.allCases, id: \.self) { Text($0.name).tag($0) }
        }
        .pickerStyle(.segmented)
    }
}

private struct RunTimer: View {
    /// Set only while the clock is running.
    let startedAt: ContinuousClock.Instant?
    let finalTime: Int

    @ScaledMetric private var size: CGFloat
    private let largestSize: CGFloat

    init(startedAt: ContinuousClock.Instant?, finalTime: Int, size: CGFloat) {
        self.startedAt = startedAt
        self.finalTime = finalTime
        _size = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
        largestSize = size + 6
    }

    var body: some View {
        TimelineView(.animation(paused: startedAt == nil)) { _ in
            let time = startedAt.map { (ContinuousClock.now - $0).wholeHundredths } ?? finalTime
            Text(secondsText(time))
                .font(.system(size: min(size, largestSize), weight: .bold, design: .rounded))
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
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            headline
                .font(.headline)
                .foregroundStyle(finish?.isNewBest == true ? .accent : .ink)
            // Always takes up its line, so finishing a run doesn't move the letters.
            detail
                .font(.footnote)
                .foregroundStyle(.quiet)
        }
        .multilineTextAlignment(alignment == .leading ? .leading : .center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var headline: Text {
        guard let finish else {
            return best.map { Text("best \(secondsText($0))") } ?? Text("no best time yet")
        }
        switch finish.rejection {
        case .externalKeyboard: return Text("practice run")
        case .tooFast, .tooSlow, .tooEven: return Text("this run doesn’t count")
        case nil: break
        }
        let time = finish.result.hundredths
        guard let previous = finish.previousBest else { return Text("your first best time") }
        if finish.isNewBest { return Text("new best, \(secondsText(previous - time)) faster") }
        if time == previous { return Text("same as your best") }
        return Text("best \(secondsText(previous)), \(secondsText(time - previous)) away")
    }

    private var detail: Text {
        switch finish?.rejection {
        case .externalKeyboard: return Text("only the on-screen keyboard counts")
        case .tooFast: return Text("too fast to be typed by hand")
        case .tooSlow: return Text("runs over 10 minutes aren’t saved")
        case .tooEven: return Text("the rhythm was too even to be typed by hand")
        case nil: break
        }
        guard finish != nil else { return Text(verbatim: " ") }
        return switch status {
        case .nothingWaiting: Text("sent to the leaderboard")
        case .sending: Text("sending to the leaderboard…")
        case .offline: Text("waiting for a connection to send")
        case .signedOut: Text("sign in from the leaderboard to rank")
        case .failed: Text("couldn’t send yet. it will try again later")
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
                Text(mode == .spaces ? "type a to start, with a space between letters" : "type a to start")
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
            Text("slowest: \(slowest.map(String.init).formatted(.list(type: .and, width: .narrow)))")
            MistakeCount(mistakes: mistakes)
        }
    }
}

private struct GoAgainButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) { Text("go again").mainAction() }
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityHint("You can also type A")
    }
}

/// Quieter than "go again", but in the same place, so the thumb learns one spot.
private struct StartOverButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("start over", systemImage: "arrow.counterclockwise")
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
        Text(mistakes == 0 ? "no mistakes" : mistakes == 1 ? "1 mistake" : "\(mistakes) mistakes")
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
