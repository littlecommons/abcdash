// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AlphabetCore",
    platforms: [.iOS(.v18), .macOS(.v15), .macCatalyst(.v18)],
    products: [.library(name: "AlphabetCore", targets: ["AlphabetCore"])],
    targets: [
        .target(name: "AlphabetCore"),
        .testTarget(name: "AlphabetCoreTests", dependencies: ["AlphabetCore"]),
    ]
)
