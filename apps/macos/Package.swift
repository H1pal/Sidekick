// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Sidekick",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "SidekickCore", targets: ["SidekickCore"]),
    .executable(name: "SidekickApp", targets: ["SidekickApp"]),
  ],
  targets: [
    .target(name: "SidekickCore"),
    .target(name: "SidekickUI", dependencies: ["SidekickCore"]),
    .executableTarget(name: "SidekickApp", dependencies: ["SidekickUI"]),
    .testTarget(name: "SidekickCoreTests", dependencies: ["SidekickCore"]),
    .testTarget(name: "SidekickUITests", dependencies: ["SidekickUI"]),
  ]
)
