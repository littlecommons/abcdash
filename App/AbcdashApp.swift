import AlphabetCore
import Network
import SwiftUI

@main
struct AbcdashApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @AppStorage("mode") private var savedMode = Mode.noSpaces
    @Environment(\.scenePhase) private var scenePhase
    @State private var services = Services()

    var body: some Scene {
        WindowGroup {
            GameScreen(game: services.game, sync: services.sync, gameCenter: services.gameCenter)
                #if DEBUG
                .task { await Snapshots.saveIfAsked() }
                #endif
                .task {
                    services.gameCenter.start { services.sync.sendWaiting() }
                    for await path in NWPathMonitor() {
                        services.sync.isOnline = path.status == .satisfied
                    }
                }
                .onChange(of: services.game.mode) { savedMode = services.game.mode }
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
    let game: Game

    init() {
        let store = ScoreStore(signingKey: DeviceKey.load)
        let sync = LeaderboardSync(store: store, sender: gameCenter)
        let mode = UserDefaults.standard.string(forKey: "mode").flatMap(Mode.init) ?? .noSpaces
        self.sync = sync
        game = Game(mode: mode, store: store) { sync.sendWaiting() }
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
