// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PetaCore",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "PetaCore", targets: ["PetaCore"]),
    ],
    targets: [
        .target(name: "PetaCore"),
        .testTarget(name: "PetaCoreTests", dependencies: ["PetaCore"]),
    ]
)
