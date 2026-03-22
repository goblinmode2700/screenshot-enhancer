// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ScreenshotEnhancer",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "ScreenshotEnhancer",
            path: "ScreenshotEnhancer",
            exclude: ["Info.plist", "AppIcon.icns"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist", "-Xlinker", "ScreenshotEnhancer/Info.plist"])
            ]
        )
    ]
)
