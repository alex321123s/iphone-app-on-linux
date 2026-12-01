// swift-tools-version: 6.0

import PackageDescription
import Foundation

// ETC: a small tile launcher app, built and tested on Linux with xtool (no Mac).
// ETCCore = Foundation-only logic (tested with `swift test` on Linux); Hello = the SwiftUI app.
// Linux unit tests: `ETC_CORE_ONLY=1 swift test` (SwiftUI/WebKit don't exist on Linux; xtool builds the full app).
let coreOnly = ProcessInfo.processInfo.environment["ETC_CORE_ONLY"] == "1"
let appTargets: [Target] = coreOnly ? [] : [.target(name: "Hello", dependencies: ["ETCCore"])]

let package = Package(
    name: "Hello",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: coreOnly ? [] : [
        // An xtool project should contain exactly one library product,
        // representing the main app.
        .library(
            name: "Hello",
            targets: ["Hello"]
        ),
    ],
    targets: [
        .target(name: "ETCCore"),
        .testTarget(
            name: "ETCCoreTests",
            dependencies: ["ETCCore"]
        ),
    ] + appTargets
)
