// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Chess3D",
    targets: [
        .target(
            name: "Chess3D",
            dependencies: [],
            path: ".",
            exclude: [
                "App",
                "Chess3D",
                "Online",
                "Rendering",
                "Tests",
                "Chess3D.xcodeproj",
                "docs",
                "README.md",
                "CLAUDE.md",
                "CONTRIBUTING.md",
                "CHANGELOG.md",
                "ROADMAP.md",
                "SECURITY.md",
                "DEVELOPMENT_ACTION_PLAN.md",
                "LICENSE",
                "project.yml",
                ".gitignore",
            ]
        ),
        .testTarget(
            name: "Chess3DTests",
            dependencies: ["Chess3D"],
            path: "Tests"
        ),
    ]
)
