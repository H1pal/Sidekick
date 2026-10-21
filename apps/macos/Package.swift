// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Sidekick",
  platforms: [.macOS(.v14)],
  products: [.library(name: "SidekickCore", targets: ["SidekickCore"])],
  targets: [
    .target(name: "SidekickCore"),
    .testTarget(name: "SidekickCoreTests", dependencies: ["SidekickCore"]),
  ]
)
