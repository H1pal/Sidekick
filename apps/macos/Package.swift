// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Sidekick",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "SidekickCore", targets: ["SidekickCore"]),
    .library(name: "SidekickBridge", targets: ["SidekickBridge"]),
    .executable(name: "SidekickApp", targets: ["SidekickApp"]),
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-nio.git", exact: "2.104.0"),
    // Keep the transitive collection implementation compatible with the Swift 6.1 CI toolchain.
    .package(url: "https://github.com/apple/swift-collections.git", exact: "1.2.1"),
  ],
  targets: [
    .target(name: "SidekickCore"),
    .systemLibrary(name: "SystemSQLite3"),
    .target(
      name: "SidekickBridge",
      dependencies: [
        "SidekickCore",
        "SystemSQLite3",
        .product(name: "NIOHTTP1", package: "swift-nio"),
        .product(name: "NIOPosix", package: "swift-nio"),
        .product(name: "DequeModule", package: "swift-collections"),
      ]),
    .target(name: "SidekickUI", dependencies: ["SidekickCore", "SidekickBridge"]),
    .executableTarget(name: "SidekickApp", dependencies: ["SidekickUI", "SidekickBridge"]),
    .testTarget(name: "SidekickCoreTests", dependencies: ["SidekickCore"]),
    .testTarget(name: "SidekickBridgeTests", dependencies: ["SidekickBridge", "SystemSQLite3"]),
    .testTarget(name: "SidekickUITests", dependencies: ["SidekickUI", "SidekickBridge"]),
  ]
)
