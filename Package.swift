// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "OrchestratorHUDMenuBar",
  platforms: [.macOS(.v13)],
  products: [
    .executable(name: "OrchestratorHUDMenuBar", targets: ["OrchestratorHUDMenuBar"])
  ],
  targets: [
    .executableTarget(
      name: "OrchestratorHUDMenuBar",
      path: "Sources/OrchestratorHUDMenuBar",
      swiftSettings: [.defaultIsolation(MainActor.self)]
    )
  ]
)
