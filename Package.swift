// swift-tools-version: 5.10
import PackageDescription

let package = Package(name: "miniGem", platforms: [.macOS(.v14)], targets: [
    .executableTarget(name: "miniGem"),
    .testTarget(name: "miniGemTests", dependencies: ["miniGem"]),
])
