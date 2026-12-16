// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "UnpackFox",
    platforms: [.macOS(.v14)],
    targets: [
        // macOS'te hazır gelen libarchive (BSD lisanslı) için ince bir C köprüsü.
        .target(
            name: "CArchive",
            path: "Sources/CArchive",
            linkerSettings: [.linkedLibrary("archive")]
        ),
        .executableTarget(
            name: "UnpackFox",
            dependencies: ["CArchive"],
            path: "Sources/UnpackFox"
        ),
        // Finder Quick Look eklentisi (boşluk tuşu): arşivin içindekileri listeler.
        // build-app.sh bunu UnpackFox.app/Contents/PlugIns/UnpackFoxQuickLook.appex olarak paketler.
        .executableTarget(
            name: "UnpackFoxQuickLook",
            dependencies: ["CArchive"],
            path: "Sources/UnpackFoxQuickLook",
            swiftSettings: [.unsafeFlags(["-application-extension"])],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain", "-Xlinker", "-application_extension"]),
                .linkedFramework("QuickLookUI"),
            ]
        ),
    ]
)

package.targets.append(
    .testTarget(name: "UnpackFoxTests", dependencies: ["UnpackFox"], path: "Tests/UnpackFoxTests",
                resources: [.copy("Fixtures")])
)
