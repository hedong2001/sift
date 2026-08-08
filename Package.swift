// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SiftCore",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "SiftCore", targets: ["SiftCore"]),
        .executable(name: "SiftCoreVerifier", targets: ["SiftCoreVerifier"])
    ],
    targets: [
        .target(name: "SiftCore", path: "Sift/Domain", swiftSettings: [.unsafeFlags(["-enable-testing"])]),
        .executableTarget(name: "SiftCoreVerifier", dependencies: ["SiftCore"], path: "SiftCoreVerifier"),
        .testTarget(name: "SiftCoreTests", dependencies: ["SiftCore"], path: "SiftCoreTests")
    ]
)
