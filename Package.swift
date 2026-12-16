// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Kesto",
    platforms: [.macOS(.v14)],
    targets: [
        // macOS'te hazır gelen libarchive (BSD lisanslı) için ince bir C köprüsü.
        .target(
            name: "CArchive",
            path: "Sources/CArchive",
            linkerSettings: [.linkedLibrary("archive")]
        ),
        .executableTarget(
            name: "Kesto",
            dependencies: ["CArchive"],
            path: "Sources/Kesto"
        ),
    ]
)

package.targets.append(
    .testTarget(name: "KestoTests", dependencies: ["Kesto"], path: "Tests/KestoTests")
)
