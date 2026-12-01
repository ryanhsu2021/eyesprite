// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "EyeSprite",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "EyeSprite",
            path: "Sources/EyeSprite"
        )
    ]
)
