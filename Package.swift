// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LookaSign",
    defaultLocalization: "en",
    platforms: [.iOS(.v14), .macOS(.v12)],
    products: [
        .library(name: "LookaSign", targets: ["LookaSign"]),
    ],
    targets: [
        .target(name: "LookaSign", path: "ios/Sources/LookaSign", resources: [.process("Resources")]),
        .testTarget(name: "LookaSignTests", dependencies: ["LookaSign"], path: "ios/Tests/LookaSignTests"),
    ]
)
