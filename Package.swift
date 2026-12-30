// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RestPanel",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "RestPanel", targets: ["RestPanel"])
    ],
    targets: [
        .target(name: "RestCore"),
        .executableTarget(name: "RestPanel", dependencies: ["RestCore"]),
        .testTarget(name: "RestCoreTests", dependencies: ["RestCore"])
    ]
)
