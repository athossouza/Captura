// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Captura",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Captura", path: "Sources/Captura")
    ]
)
