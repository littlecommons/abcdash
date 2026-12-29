import AlphabetCore
import Network
import SwiftUI

@main
struct AbcdashApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var services = Services()
    @State private var introEnded = false

    var body: some Scene {
        WindowGroup {
            RootView(
                game: services.game, history: services.history, sync: services.sync, gameCenter: services.gameCenter,
                introEnded: introEnded
            )
            .littleCommonsIntro { introEnded = true }
            #if DEBUG
            .task { await Snapshots.saveIfAsked() }
            #endif
            // Its welcome banner would cover the intro.
            .onChange(of: introEnded) { services.gameCenter.start { services.sync.sendWaiting() } }
            .task {
                for await path in NWPathMonitor() {
                    services.sync.isOnline = path.status == .satisfied
                }
            }
            .onChange(of: scenePhase) {
                switch scenePhase {
                case .background: services.game.leftApp()
                case .active: services.sync.sendWaiting()
                default: break
                }
            }
        }
    }
}

/// The objects that live as long as the app.
@MainActor
final class Services {
    let gameCenter = GameCenter()
    let sync: LeaderboardSync
    let history = RunHistory(file: .applicationSupportDirectory.appending(path: "runs.jsonl"))
    let game: Game

    init() {
        let store = ScoreStore(signingKey: DeviceKey.load)
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        self.sync = sync
        game = Game(mode: .noSpaces, store: store, history: history) { sync.sendWaiting() }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    /// Third-party keyboards can have a key that types the whole alphabet, so the game doesn't allow them.
    func application(
        _ application: UIApplication,
        shouldAllowExtensionPointIdentifier identifier: UIApplication.ExtensionPointIdentifier
    ) -> Bool {
        identifier != .keyboard
    }
}
