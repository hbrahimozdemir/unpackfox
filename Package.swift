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
        // Finder Quick Look eklentisi (boşluk tuşu): arşivin içindekileri listeler.
        // build-app.sh bunu Kesto.app/Contents/PlugIns/KestoQuickLook.appex olarak paketler.
        .executableTarget(
            name: "KestoQuickLook",
            dependencies: ["CArchive"],
            path: "Sources/KestoQuickLook",
            swiftSettings: [.unsafeFlags(["-application-extension"])],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain", "-Xlinker", "-application_extension"]),
                .linkedFramework("QuickLookUI"),
            ]
        ),
    ]
)

package.targets.append(
    .testTarget(name: "KestoTests", dependencies: ["Kesto"], path: "Tests/KestoTests")
)
