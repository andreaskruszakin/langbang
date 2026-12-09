// swift-tools-version:5.9
// Runs the study flow's engine tests without Xcode: `swift test` from the repo root, on a Mac or on
// Linux. It covers the Foundation-only code (LangBang/Domain and LangBang/Core/Models); the app
// itself builds from LangBang.xcodeproj.
import PackageDescription

let package = Package(
    name: "LangBangEngine",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(name: "StudyEngine", path: "LangBang",
                exclude: ["App", "Core/Services", "Data", "DesignSystem", "Presentation", "Resources"],
                sources: ["Domain", "Core/Models"]),
        .testTarget(name: "LangBangTests", dependencies: ["StudyEngine"], path: "LangBangTests",
                    resources: [.copy("Fixtures")]),
    ]
)
