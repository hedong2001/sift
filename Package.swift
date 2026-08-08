// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PhotoCleanCore",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "PhotoCleanCore", targets: ["PhotoCleanCore"]),
        .executable(name: "PhotoCleanCoreVerifier", targets: ["PhotoCleanCoreVerifier"])
    ],
    targets: [
        .target(name: "PhotoCleanCore", path: "PhotoClean/Domain", swiftSettings: [.unsafeFlags(["-enable-testing"])]),
        .executableTarget(name: "PhotoCleanCoreVerifier", dependencies: ["PhotoCleanCore"], path: "PhotoCleanCoreVerifier"),
        .testTarget(name: "PhotoCleanCoreTests", dependencies: ["PhotoCleanCore"], path: "PhotoCleanCoreTests")
    ]
)
