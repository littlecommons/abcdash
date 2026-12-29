import AlphabetCore
import SwiftUI

/// Switches between the menu and the game. There is no swipe to go back, because a thumb typing near
/// the edge of the screen could trigger it in the middle of a run.
struct RootView: View {
    let game: Game
    let history: RunHistory
    let sync: LeaderboardSync
    let gameCenter: GameCenter

    @AppStorage("appearance") private var appearance = Appearance.system
    @Environment(\.scenePhase) private var scenePhase
    @State private var isPlaying = false

    var body: some View {
        ZStack {
            if isPlaying {
                GameScreen(game: game, sync: sync, gameCenter: gameCenter) {
                    game.restart()
                    withAnimation(.snappy) { isPlaying = false }
                }
                .transition(.opacity)
            } else {
                MainMenu(game: game, history: history, sync: sync, gameCenter: gameCenter, appearance: $appearance) { mode in
                    game.start(in: mode)
                    withAnimation(.snappy) { isPlaying = true }
                }
                .transition(.opacity)
            }
        }
        // Also behind the keyboard, which has rounded corners. A plain `.background(.canvas)` stops above it.
        .background { Color.canvas.ignoresSafeArea() }
        .appearance(appearance)
        // Opening a game cancels this, so it can't take the keyboard away from one.
        .task(id: scenePhase == .active && !isPlaying) {
            guard scenePhase == .active, !isPlaying else { return }
            // Right after the app becomes active, the keyboard would only load halfway.
            guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
            KeyCatcher.preloadKeyboard()
        }
    }
}

struct MainMenu: View {
    let game: Game
    let history: RunHistory
    let sync: LeaderboardSync
    let gameCenter: GameCenter
    @Binding var appearance: Appearance
    let play: (Mode) -> Void

    @State private var showsLeaderboard = false
    @State private var showsStats = false
    @State private var showsSettings = false

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom) {
            Text("by littlecommons")
                .font(.footnote)
                .foregroundStyle(.quiet)
                // It always shows, so at the largest text sizes it must not take room from the menu.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(.canvas)
        }
        .background(.canvas)
        // Coming back from a game, the keyboard is still leaving. Without this the menu would jump.
        .ignoresSafeArea(.keyboard)
        .sheet(isPresented: $showsLeaderboard) {
            LeaderboardSheet(mode: game.mode, sync: sync, gameCenter: gameCenter)
        }
        .sheet(isPresented: $showsStats) {
            StatsSheet(mode: game.mode, best: game.best(in:), history: history)
        }
        .sheet(isPresented: $showsSettings) { SettingsSheet(appearance: $appearance) }
    }

    private var content: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(verbatim: "abcdash")
                    .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                Text("type the alphabet as fast as you can")
                    .font(.subheadline)
                    .foregroundStyle(.quiet)
                    .multilineTextAlignment(.center)
            }
            .padding(.bottom, 20)

            ForEach(Mode.allCases, id: \.self) { mode in
                ModeCard(mode: mode, best: game.best(in: mode)) { play(mode) }
            }

            HStack(spacing: 20) {
                link("leaderboard", "trophy") { showsLeaderboard = true }
                link("stats", "chart.xyaxis.line") { showsStats = true }
                link("settings", "gearshape") { showsSettings = true }
            }
            .padding(.top, 12)
        }
        .foregroundStyle(.ink)
        .padding(20)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
    }

    /// Only the icon shows. VoiceOver reads the name, and holding the icon shows it large at big text sizes.
    private func link(_ name: LocalizedStringKey, _ image: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(name, systemImage: image)
                .labelStyle(.iconOnly)
                .font(.system(size: 22, weight: .semibold)) // fixed, like its circle
                .frame(width: 60, height: 60)
                .background(Color.ink.opacity(0.06), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer()
    }
}

private struct ModeCard: View {
    let mode: Mode
    let best: Int?
    let play: () -> Void

    var body: some View {
        Button(action: play) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.name).font(.title2.bold())
                    Text(verbatim: mode == .spaces ? "a b c d e" : "abcde")
                        .font(.system(.title3, design: .rounded, weight: .semibold))
                        .foregroundStyle(.accent)
                        .accessibilityHidden(true)
                    (best.map { Text("best \(secondsText($0))") } ?? Text("no best time yet"))
                        .font(.subheadline)
                        .foregroundStyle(.quiet)
                }
                Spacer(minLength: 8)
                Image(systemName: "play.fill")
                    .font(.system(size: 20)) // fixed, like its circle
                    .foregroundStyle(.onAccent)
                    .frame(width: 52, height: 52)
                    .background(.accent, in: .circle)
                    .accessibilityHidden(true)
            }
            .padding(20)
            .background(Color.ink.opacity(0.06), in: .rect(cornerRadius: 24))
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Starts a game")
    }
}

extension Mode {
    var name: LocalizedStringKey {
        switch self {
        case .noSpaces: "no spaces"
        case .spaces: "spaces"
        }
    }
}
