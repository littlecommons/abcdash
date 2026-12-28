#if DEBUG
import AlphabetCore
import CryptoKit
import SwiftUI

/// Saves pictures of the main states when launched with `-snapshots <folder>`. Debug builds only.
/// Add `-phone small` (or regular, large) to save one size, so sizes can run side by side.
/// Each game state is reached by sending key presses to the real `Game`, never by faking its fields.
@MainActor
enum Snapshots {
    private struct NoConnection: ScoreSender {
        let isSignedIn = false
        func send(_ hundredths: Int, for mode: Mode) async throws {}
    }

    private static let suite = "snapshots.\(ProcessInfo.processInfo.processIdentifier)"
    /// Its own, because the menu reads its times after the game states have cleared theirs.
    private static let menuSuite = suite + ".menu"
    private static let phones: [(name: String, size: CGSize, top: CGFloat, keyboard: CGFloat)] = [
        ("small", CGSize(width: 375, height: 667), 20, 260),
        ("regular", CGSize(width: 393, height: 852), 59, 336),
        ("large", CGSize(width: 440, height: 956), 62, 346),
        // iPhone Duo. Its keyboard heights are guesses.
        ("duo-closed", CGSize(width: 466, height: 678), 50, 300),
        ("duo-open", CGSize(width: 951, height: 669), 30, 320),
    ]

    static func saveIfAsked() async {
        guard let folder = UserDefaults.standard.string(forKey: "snapshots"),
              let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        let only = UserDefaults.standard.string(forKey: "phone")
        for phone in phones where only == nil || only == phone.name {
            for style in [UIUserInterfaceStyle.light, .dark] {
                for text in [DynamicTypeSize.large, .accessibility5] {
                    for (state, view) in states() {
                        let window = UIWindow(windowScene: scene)
                        window.frame = CGRect(origin: .zero, size: phone.size)
                        window.overrideUserInterfaceStyle = style
                        let host = UIHostingController(rootView: view.dynamicTypeSize(text))
                        host.safeAreaRegions = .container
                        let bottom = state.hasPrefix("board") || state.hasPrefix("menu") ? 34 : phone.keyboard
                        host.additionalSafeAreaInsets = UIEdgeInsets(top: phone.top, left: 0, bottom: bottom, right: 0)
                        window.rootViewController = host
                        window.isHidden = false
                        try? await Task.sleep(for: .milliseconds(250))
                        let image = UIGraphicsImageRenderer(size: phone.size).image { _ in
                            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                        }
                        let name = "\(phone.name)-\(style == .dark ? "dark" : "light")-\(text == .large ? "text" : "bigtext")-\(state).png"
                        try? image.pngData()?.write(to: URL(fileURLWithPath: folder).appending(path: name))
                        window.isHidden = true
                    }
                }
            }
        }
        UserDefaults.standard.removePersistentDomain(forName: suite)
        UserDefaults.standard.removePersistentDomain(forName: menuSuite)
        exit(0)
    }

    private static func states() -> [(String, AnyView)] {
        [
            ("menu", menu()),
            ("menu-settings", AnyView(SettingsSheet(appearance: .constant(.system)))),
            ("1-ready", screen(.noSpaces, runs: [])),
            ("2-running", screen(.noSpaces, runs: [0.2], partial: 11, wrong: 2)),
            ("3-space", screen(.spaces, runs: [], partial: 9)),
            ("4-best", screen(.noSpaces, runs: [0.21, 0.187])),
            ("5-slower", screen(.spaces, runs: [0.13, 0.145])),
            ("6-toofast", screen(.noSpaces, runs: [0.01])),
            ("board-1-signedout", board(.signedOut)),
            ("board-2-offline", board(.offline)),
            ("board-3-times", board(.times((1...12).map {
                .init(id: "\($0)", rank: $0, name: "Player \($0)", hundredths: 280 + $0 * 17, isMe: $0 == 4)
            }))),
        ]
    }

    private static func board(_ content: LeaderboardSheet.Content) -> AnyView {
        AnyView(LeaderboardContent(content: content, signInScreen: UIViewController()) {}
            .foregroundStyle(.ink, .quiet)
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(.canvas))
    }

    private static func menu() -> AnyView {
        let key = SymmetricKey(size: .bits256)
        let defaults = UserDefaults(suiteName: menuSuite)!
        defaults.removePersistentDomain(forName: menuSuite)
        let store = ScoreStore(defaults: defaults, signingKey: { key })
        store.save(487, for: .noSpaces)
        return AnyView(MainMenu(
            game: Game(mode: .noSpaces, store: store) {}, sync: LeaderboardSync(store: store, sender: NoConnection()),
            gameCenter: GameCenter(), appearance: .constant(.system)
        ) { _ in })
    }

    private static func screen(_ mode: Mode, runs: [Double], partial: Int = 0, wrong: Int = 0) -> AnyView {
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let key = SymmetricKey(size: .bits256)
        let store = ScoreStore(defaults: defaults, signingKey: { key })
        let game = Game(mode: mode, store: store) {}
        var now = ContinuousClock.now - .seconds(120)
        for gap in runs {
            now += .seconds(1)
            for (index, key) in mode.keys.enumerated() {
                now += .seconds(gap * ([9, 16, 24].contains(index) ? 2.5 : [0.8, 1, 1.2][index % 3]))
                game.type(String(key), at: now, externalKeyboard: false)
            }
        }
        now = .now - .seconds(2)
        for key in mode.keys.prefix(partial) { game.type(String(key), at: now, externalKeyboard: false) }
        for _ in 0..<wrong { game.type("?", at: now, externalKeyboard: false) }
        let sync = LeaderboardSync(store: store, sender: NoConnection())
        return AnyView(GameScreen(game: game, sync: sync, gameCenter: GameCenter()) {})
    }
}
#endif
