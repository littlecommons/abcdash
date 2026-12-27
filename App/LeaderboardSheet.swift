import AlphabetCore
import SwiftUI

struct LeaderboardSheet: View {
    let sync: LeaderboardSync
    let gameCenter: GameCenter

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode
    @State private var content = Content.loading
    @State private var retries = 0

    init(mode: Mode, sync: LeaderboardSync, gameCenter: GameCenter) {
        _mode = State(initialValue: mode)
        self.sync = sync
        self.gameCenter = gameCenter
    }

    enum Content: Equatable {
        case loading, offline, signedOut, failed
        case times([GameCenter.Entry])
    }

    /// Anything that should make the list load again.
    private struct LoadKey: Equatable {
        let mode: Mode
        let isOnline, isSignedIn, hasUnsentTime: Bool
        let retries: Int
    }

    var body: some View {
        NavigationStack {
            LeaderboardContent(content: content, signInScreen: gameCenter.signInScreen) {
                retries += 1
            }
            .foregroundStyle(.ink, .quiet)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.canvas)
            .safeAreaInset(edge: .top) {
                ModePicker(mode: $mode).padding(.horizontal, 20).padding(.vertical, 8).background(.canvas)
            }
            .navigationTitle("Leaderboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                if gameCenter.isSignedIn {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Game Center") { gameCenter.openInGameCenter(mode) }
                    }
                }
            }
        }
        .tint(.accent)
        .task(id: loadKey) { await load() }
    }

    private var loadKey: LoadKey {
        LoadKey(
            mode: mode, isOnline: sync.isOnline, isSignedIn: gameCenter.isSignedIn,
            hasUnsentTime: sync.status(for: mode) != .nothingWaiting, retries: retries
        )
    }

    private func load() async {
        guard sync.isOnline else { content = .offline; return }
        guard gameCenter.isSignedIn else { content = .signedOut; return }
        content = .loading
        do {
            let times = try await gameCenter.topTimes(for: mode)
            if !Task.isCancelled { content = .times(times) }
        } catch {
            if !Task.isCancelled { content = .failed }
        }
    }
}

struct LeaderboardContent: View {
    let content: LeaderboardSheet.Content
    let signInScreen: UIViewController?
    let retry: () -> Void

    var body: some View {
        switch content {
        case .loading:
            ProgressView().controlSize(.large)
        case .offline:
            ContentUnavailableView(
                "You’re offline", systemImage: "wifi.slash",
                description: Text("Your times are saved on this iPhone. They’ll be sent when you’re back online.")
            )
        case .signedOut:
            ContentUnavailableView {
                Label("Join the leaderboard", systemImage: "trophy")
            } description: {
                Text(signInScreen == nil
                    ? "Sign in to Game Center in the Settings app. Your times are saved until then."
                    : "Sign in to Game Center to rank against everyone. Your times are saved until then.")
            } actions: {
                if let signInScreen {
                    Button { signInScreen.presentOnTop() } label: { Text("Sign in").mainAction() }
                        .buttonStyle(.plain)
                }
            }
        case .failed:
            ContentUnavailableView {
                Label("Couldn’t load the leaderboard", systemImage: "exclamationmark.triangle")
            } description: {
                Text("Your times are safe on this iPhone.")
            } actions: {
                Button(action: retry) { Text("Try again").mainAction() }
                    .buttonStyle(.plain)
            }
        case .times(let entries) where entries.isEmpty:
            ContentUnavailableView(
                "No times yet", systemImage: "trophy",
                description: Text("Finish a run to be the first. New times can take a few minutes to show up.")
            )
        case .times(let entries):
            List(entries) { entry in
                LeaderboardRow(entry: entry)
                    .listRowBackground(entry.isMe ? Color.accent.opacity(0.14) : .clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }
}

private struct LeaderboardRow: View {
    let entry: GameCenter.Entry

    var body: some View {
        HStack(spacing: 12) {
            Text(entry.rank, format: .number)
                .foregroundStyle(.quiet)
                .frame(minWidth: 32, alignment: .leading)
            VStack(alignment: .leading) {
                Text(entry.name).lineLimit(1)
                if entry.isMe { Text("You").font(.footnote).foregroundStyle(.quiet) }
            }
            Spacer(minLength: 8)
            Text(secondsText(entry.hundredths)).fontWeight(.semibold)
        }
        .foregroundStyle(.ink)
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}

private extension UIViewController {
    /// Shows this screen above whatever is open.
    func presentOnTop() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard presentingViewController == nil, var top = scenes.compactMap(\.keyWindow).first?.rootViewController else { return }
        while let next = top.presentedViewController { top = next }
        top.present(self, animated: true)
    }
}
