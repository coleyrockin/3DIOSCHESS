# AGENTS.md

## Cursor Cloud specific instructions

### Environment

This is an iOS app (SwiftUI + SceneKit) that normally requires macOS + Xcode. On the Linux Cloud Agent VM, only the **Engine**, **AI**, and **Persistence** modules compile because they depend solely on `Foundation`. The **Rendering**, **App**, and **Online** modules require iOS-only frameworks (SceneKit, SwiftUI, GameKit, UIKit) and cannot build here.

A `Package.swift` at the repo root enables `swift build` and `swift test` on Linux for the Engine/AI/Persistence code and the full XCTest suite (36 tests).

### Build, test, and lint

| Task | Command |
|------|---------|
| Build (Engine/AI/Persistence) | `swift build` |
| Run all tests | `swift test` |
| Run a specific test | `swift test --filter "testScholarsMateCheckmate"` |
| Lint (all files) | `swiftlint lint` |
| Lint (core modules only) | `swiftlint lint Engine/ AI/ Persistence/ Tests/` |

SwiftLint is installed at `/usr/local/bin/swiftlint` (v0.57.1). There is no `.swiftlint.yml` config; it uses defaults.

### What cannot be tested on Linux

- UI rendering (SceneKit, SwiftUI views)
- Game Center / online multiplayer (GameKit)
- `GameStore`, `RootView`, `GameContainerView` and other `App/` SwiftUI code
- `Rendering/` 3D scene code
- Full `xcodebuild` builds (requires macOS + Xcode 15+)

### Key gotchas

- The `Package.swift` excludes `App/`, `Chess3D/`, `Online/`, `Rendering/` and doc files. If new source directories are added to the repo, they may need to be added to the exclude list or as a new target.
- Swift 6.0.3 is installed on the VM. The project specifies `SWIFT_VERSION: 5.0` in `project.yml` but compiles cleanly under Swift 6 on Linux.
- The project has **zero external dependencies** — no package managers to run beyond `swift build` itself.
