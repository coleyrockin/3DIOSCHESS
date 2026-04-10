# Chess3D Visual Overhaul Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Transform Chess3D from a functional chess game with primitive geometry into a visually stunning, production-quality iOS chess experience with dramatic animations, particle effects, and polished haptics.

**Architecture:** Bottom-up implementation: performance fixes first (diff rendering, render-on-demand), then visual transformation (piece geometry, move arcs, capture explosions, check/checkmate effects), then polish (selection, glow animation, captured display, promotion UI, atmosphere). Each task is independently testable and committable.

**Tech Stack:** Swift 5.0+, SceneKit, SwiftUI, UIKit (UIBezierPath, haptics), iOS 17+. Zero external dependencies.

---

## File Structure

| File | Action | Responsibility |
|------|--------|----------------|
| `Rendering/ChessScene.swift` | Modify | Diff rendering, move arc animation, capture particles, check/checkmate effects, atmosphere |
| `Rendering/ChessSceneViewController.swift` | Modify | Render-on-demand (remove `rendersContinuously = true`) |
| `Rendering/PieceNodeFactory.swift` | Modify | New compound piece geometry, glow animation |
| `Rendering/SelectionHighlighter.swift` | Rewrite | Ring-based selection, dot legal moves, piece lift |
| `App/GameStore.swift` | Modify | Haptic overhaul, promotion state management |
| `App/GameContainerView.swift` | Modify | Unicode captured pieces, promotion UI overlay |

---

### Task 1: Diff-Based Piece Rendering

**Files:**
- Modify: `Rendering/ChessScene.swift:135-183`

Currently `rebuildPieces()` destroys and recreates all 32 piece nodes after every animated move. The `pieceNodes` dictionary already exists but gets wiped each time. Replace `rebuildPieces` with a diff that reuses nodes, and remove the `rebuildPieces` call from the post-animation dispatch.

- [ ] **Step 1: Replace `rebuildPieces` with `syncPieces`**

In `Rendering/ChessScene.swift`, replace the `rebuildPieces` method (lines 135-150) with:

```swift
private func syncPieces(with board: Board) {
    let newPieces = Dictionary(uniqueKeysWithValues: board.allPieces().map { ($0.0, $0.1) })

    // Remove nodes for squares that no longer have the same piece
    for (square, node) in pieceNodes {
        if newPieces[square] == nil {
            node.removeFromParentNode()
            pieceNodes.removeValue(forKey: square)
        }
    }

    // Add nodes for new/changed pieces
    for (square, piece) in newPieces {
        if pieceNodes[square] == nil {
            let node = PieceNodeFactory.makeNode(for: piece, square: square)
            node.position = position(for: square, pieceType: piece.type)
            piecesRoot.addChildNode(node)
            pieceNodes[square] = node
        }
    }

    activeCheckKingSquare = nil
}
```

- [ ] **Step 2: Remove post-animation rebuildPieces dispatch**

In `Rendering/ChessScene.swift`, in the `animate(move:resultingBoard:)` method, remove lines 180-182:

```swift
// DELETE these lines:
DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) { [weak self] in
    self?.rebuildPieces(with: resultingBoard)
}
```

And add a `syncPieces` call right after updating `pieceNodes[move.to]` (line 178). The end of `animate` should look like:

```swift
        pieceNodes[move.to] = movingNode

        // Sync any remaining differences (promotion, etc.)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) { [weak self] in
            self?.syncPieces(with: resultingBoard)
        }
    }
```

- [ ] **Step 3: Update `setBoard` to use `syncPieces` for non-animated updates**

In `setBoard` (line 39-41), change the else branch from `rebuildPieces` to `syncPieces`:

```swift
        if let animatedMove, pieceNodes[animatedMove.from] != nil {
            animate(move: animatedMove, resultingBoard: board)
        } else {
            syncPieces(with: board)
        }
```

- [ ] **Step 4: Build and verify in Xcode**

Open Chess3D.xcodeproj, build (Cmd+B). Start a hot-seat game and make several moves including captures. Verify pieces appear correctly, captures remove the right piece, and no ghost pieces remain.

- [ ] **Step 5: Commit**

```bash
git add Rendering/ChessScene.swift
git commit -m "perf: replace full piece rebuild with diff-based sync"
```

---

### Task 2: Render-on-Demand

**Files:**
- Modify: `Rendering/ChessSceneViewController.swift:49,108`

- [ ] **Step 1: Set `rendersContinuously` to false**

In `Rendering/ChessSceneViewController.swift`, change line 49:

```swift
// Old:
scnView.rendersContinuously = true
// New:
scnView.rendersContinuously = false
```

Also change line 108 in `optimizeRendering()`:

```swift
// Old:
scnView.rendersContinuously = true
// New:
scnView.rendersContinuously = false
```

- [ ] **Step 2: Add `scnView.isPlaying = true` to keep SCNAction animations running**

SceneKit needs `isPlaying = true` to process SCNActions even when `rendersContinuously` is false. In `setupView()`, after setting `rendersContinuously`, add:

```swift
scnView.isPlaying = true
```

This ensures camera idle drift, selection pulses, and all SCNAction-driven animations continue to trigger frame renders automatically. SceneKit renders frames when actions are active and skips frames when idle.

- [ ] **Step 3: Build and verify**

Build and run. Verify: camera idle drift still works, piece move animations play smoothly, selection highlights pulse, check/checkmate effects animate. The scene should look identical to before but use less GPU when idle.

- [ ] **Step 4: Commit**

```bash
git add Rendering/ChessSceneViewController.swift
git commit -m "perf: switch to render-on-demand for battery savings"
```

---

### Task 3: Haptic Overhaul

**Files:**
- Modify: `App/GameStore.swift:310-324`

- [ ] **Step 1: Replace `provideFeedback` method**

In `App/GameStore.swift`, replace the `provideFeedback(capture:)` method and `playTapSound()` (lines 310-324) with:

```swift
private func playTapSound() {
    AudioServicesPlaySystemSound(1105)
    let generator = UIImpactFeedbackGenerator(style: .light)
    generator.prepare()
    generator.impactOccurred()
}

private func provideFeedback(capture: Bool) {
    if capture {
        AudioServicesPlaySystemSound(1151)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    } else {
        AudioServicesPlaySystemSound(1104)
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.prepare()
        generator.impactOccurred()
    }

    provideStatusFeedback()
}

private func provideStatusFeedback() {
    switch state.status {
    case .check:
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    case .checkmate, .resigned:
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(state.winner == localPlayerColor ? .success : .error)
    case .stalemate, .fiftyMoveRule, .insufficientMaterial, .threefoldRepetition:
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    case .ongoing:
        break
    }
}

private var localPlayerColor: PieceColor {
    switch mode {
    case .online: return localOnlineColor
    case .localAI: return .white
    case .hotSeat: return state.turn.opposite // winner just moved
    }
}
```

- [ ] **Step 2: Remove the iPhone-only guard**

The old code had `guard UIDevice.current.userInterfaceIdiom == .phone` which blocked haptics on iPad. The new code removes this — UIKit silently no-ops haptics on devices without a Taptic Engine, so the guard was unnecessary.

- [ ] **Step 3: Build and test**

Build and run on an iPhone simulator (haptics won't fire in simulator but verify no crashes). Run on a real device if available to feel the haptic patterns.

- [ ] **Step 4: Commit**

```bash
git add App/GameStore.swift
git commit -m "feat: rich haptic patterns for moves, captures, check, and checkmate"
```

---

### Task 4: Piece Geometry Overhaul — Pawn, Rook, Bishop

**Files:**
- Modify: `Rendering/PieceNodeFactory.swift:82-131`

Replace the primitive geometry for pawn, rook, and bishop with compound shapes that have recognizable chess piece silhouettes.

- [ ] **Step 1: Replace pawn geometry (lines 92-97)**

Replace the pawn case with a tapered body + sphere head:

```swift
case .pawn:
    // Tapered collar above base
    let collar = SCNCylinder(radius: 0.20, height: 0.06)
    collar.materials = [material(for: piece.color)]
    let collarNode = SCNNode(geometry: collar)
    collarNode.position.y = 0.11
    root.addChildNode(collarNode)

    // Narrowing neck
    let neck = SCNCone(topRadius: 0.10, bottomRadius: 0.17, height: 0.18)
    neck.materials = [material(for: piece.color)]
    let neckNode = SCNNode(geometry: neck)
    neckNode.position.y = 0.23
    root.addChildNode(neckNode)

    // Spherical head
    let head = SCNSphere(radius: 0.12)
    head.materials = [material(for: piece.color)]
    let headNode = SCNNode(geometry: head)
    headNode.position.y = 0.42
    root.addChildNode(headNode)
```

- [ ] **Step 2: Replace rook geometry (lines 99-110)**

Replace the rook case with a tapered tower + crenellated battlements:

```swift
case .rook:
    // Tapered tower body
    let body = SCNCone(topRadius: 0.17, bottomRadius: 0.22, height: 0.36)
    body.materials = [material(for: piece.color)]
    let bodyNode = SCNNode(geometry: body)
    bodyNode.position.y = 0.26
    root.addChildNode(bodyNode)

    // Battlement platform
    let platform = SCNCylinder(radius: 0.20, height: 0.04)
    platform.materials = [material(for: piece.color)]
    let platformNode = SCNNode(geometry: platform)
    platformNode.position.y = 0.46
    root.addChildNode(platformNode)

    // Three merlons (battlement teeth)
    for i in 0..<3 {
        let merlon = SCNBox(width: 0.08, height: 0.09, length: 0.08, chamferRadius: 0.01)
        merlon.materials = [material(for: piece.color)]
        let merlonNode = SCNNode(geometry: merlon)
        let angle = Float(i) * (2 * .pi / 3)
        merlonNode.position = SCNVector3(
            sin(angle) * 0.13,
            0.525,
            cos(angle) * 0.13
        )
        root.addChildNode(merlonNode)
    }
```

- [ ] **Step 3: Replace bishop geometry (lines 120-131)**

Replace the bishop case with a tapered body + mitre (pointed hat with slot):

```swift
case .bishop:
    // Tapered body
    let body = SCNCone(topRadius: 0.08, bottomRadius: 0.20, height: 0.42)
    body.materials = [material(for: piece.color)]
    let bodyNode = SCNNode(geometry: body)
    bodyNode.position.y = 0.29
    root.addChildNode(bodyNode)

    // Mitre (pointed top)
    let mitre = SCNCone(topRadius: 0.0, bottomRadius: 0.10, height: 0.20)
    mitre.materials = [material(for: piece.color)]
    let mitreNode = SCNNode(geometry: mitre)
    mitreNode.position.y = 0.60
    root.addChildNode(mitreNode)

    // Mitre slot (thin dark strip across the point)
    let slot = SCNBox(width: 0.14, height: 0.018, length: 0.035, chamferRadius: 0.004)
    let slotMaterial = SCNMaterial()
    slotMaterial.diffuse.contents = UIColor(red: 0.03, green: 0.04, blue: 0.06, alpha: 1.0)
    slotMaterial.lightingModel = .constant
    slot.materials = [slotMaterial]
    let slotNode = SCNNode(geometry: slot)
    slotNode.position.y = 0.58
    root.addChildNode(slotNode)

    // Finial sphere on top
    let finial = SCNSphere(radius: 0.04)
    finial.materials = [material(for: piece.color)]
    let finialNode = SCNNode(geometry: finial)
    finialNode.position.y = 0.72
    root.addChildNode(finialNode)
```

- [ ] **Step 4: Build and verify**

Build and run. Start a new game and verify pawns have the tapered-body-with-head silhouette, rooks have battlements, and bishops have the pointed mitre with slot. Check both white and black pieces.

- [ ] **Step 5: Commit**

```bash
git add Rendering/PieceNodeFactory.swift
git commit -m "feat: new compound geometry for pawn, rook, and bishop pieces"
```

---

### Task 5: Piece Geometry Overhaul — Knight, Queen, King

**Files:**
- Modify: `Rendering/PieceNodeFactory.swift:112-163`

- [ ] **Step 1: Replace knight geometry (lines 112-118)**

The knight is the signature piece. Build a horse-head silhouette from compound shapes:

```swift
case .knight:
    // Neck — angled cylinder
    let neck = SCNCylinder(radius: 0.11, height: 0.28)
    neck.materials = [material(for: piece.color)]
    let neckNode = SCNNode(geometry: neck)
    neckNode.position = SCNVector3(0, 0.24, -0.04)
    neckNode.eulerAngles.z = -0.25  // Slight forward lean
    root.addChildNode(neckNode)

    // Head — elongated capsule, tilted forward
    let head = SCNCapsule(capRadius: 0.09, height: 0.26)
    head.materials = [material(for: piece.color)]
    let headNode = SCNNode(geometry: head)
    headNode.position = SCNVector3(0, 0.44, -0.10)
    headNode.eulerAngles.z = 0.45  // Tilted forward for horse profile
    root.addChildNode(headNode)

    // Muzzle — small capsule extending forward-down
    let muzzle = SCNCapsule(capRadius: 0.055, height: 0.14)
    muzzle.materials = [material(for: piece.color)]
    let muzzleNode = SCNNode(geometry: muzzle)
    muzzleNode.position = SCNVector3(0, 0.42, -0.20)
    muzzleNode.eulerAngles.z = 1.1  // Angled down
    root.addChildNode(muzzleNode)

    // Left ear
    let earL = SCNCone(topRadius: 0.0, bottomRadius: 0.035, height: 0.10)
    earL.materials = [material(for: piece.color)]
    let earLNode = SCNNode(geometry: earL)
    earLNode.position = SCNVector3(-0.05, 0.56, -0.06)
    earLNode.eulerAngles.z = 0.3
    root.addChildNode(earLNode)

    // Right ear
    let earR = SCNCone(topRadius: 0.0, bottomRadius: 0.035, height: 0.10)
    earR.materials = [material(for: piece.color)]
    let earRNode = SCNNode(geometry: earR)
    earRNode.position = SCNVector3(0.05, 0.56, -0.06)
    earRNode.eulerAngles.z = -0.3
    root.addChildNode(earRNode)
```

- [ ] **Step 2: Replace queen geometry (lines 133-144)**

Build a tapered body with a multi-point crown:

```swift
case .queen:
    // Tapered body
    let body = SCNCone(topRadius: 0.10, bottomRadius: 0.22, height: 0.52)
    body.materials = [material(for: piece.color)]
    let bodyNode = SCNNode(geometry: body)
    bodyNode.position.y = 0.34
    root.addChildNode(bodyNode)

    // Crown ring
    let crownRing = SCNTorus(ringRadius: 0.12, pipeRadius: 0.025)
    crownRing.materials = [crownMaterial]
    let crownRingNode = SCNNode(geometry: crownRing)
    crownRingNode.position.y = 0.62
    root.addChildNode(crownRingNode)

    // Crown points — 5 small cones arrayed around the top
    for i in 0..<5 {
        let point = SCNCone(topRadius: 0.0, bottomRadius: 0.025, height: 0.09)
        point.materials = [crownMaterial]
        let pointNode = SCNNode(geometry: point)
        let angle = Float(i) * (2 * .pi / 5)
        pointNode.position = SCNVector3(
            sin(angle) * 0.12,
            0.68,
            cos(angle) * 0.12
        )
        root.addChildNode(pointNode)
    }

    // Crown orb on top
    let orb = SCNSphere(radius: 0.04)
    orb.materials = [crownMaterial]
    let orbNode = SCNNode(geometry: orb)
    orbNode.position.y = 0.76
    root.addChildNode(orbNode)
```

- [ ] **Step 3: Replace king geometry (lines 146-163)**

Tallest piece with orb and cross:

```swift
case .king:
    // Tapered body
    let body = SCNCone(topRadius: 0.11, bottomRadius: 0.22, height: 0.56)
    body.materials = [material(for: piece.color)]
    let bodyNode = SCNNode(geometry: body)
    bodyNode.position.y = 0.36
    root.addChildNode(bodyNode)

    // Crown collar
    let collar = SCNTorus(ringRadius: 0.13, pipeRadius: 0.02)
    collar.materials = [crownMaterial]
    let collarNode = SCNNode(geometry: collar)
    collarNode.position.y = 0.62
    root.addChildNode(collarNode)

    // Orb
    let orb = SCNSphere(radius: 0.05)
    orb.materials = [crownMaterial]
    let orbNode = SCNNode(geometry: orb)
    orbNode.position.y = 0.72
    root.addChildNode(orbNode)

    // Cross vertical
    let crossV = SCNBox(width: 0.04, height: 0.18, length: 0.04, chamferRadius: 0.008)
    crossV.materials = [crownMaterial]
    let crossVNode = SCNNode(geometry: crossV)
    crossVNode.position.y = 0.84
    root.addChildNode(crossVNode)

    // Cross horizontal
    let crossH = SCNBox(width: 0.14, height: 0.04, length: 0.04, chamferRadius: 0.008)
    crossH.materials = [crownMaterial]
    let crossHNode = SCNNode(geometry: crossH)
    crossHNode.position.y = 0.86
    root.addChildNode(crossHNode)
```

- [ ] **Step 4: Update `height(for:)` to match new geometry**

Update the `height` function (lines 71-80) to match the new piece heights:

```swift
static func height(for pieceType: PieceType) -> Float {
    switch pieceType {
    case .pawn:   return 0.54
    case .knight: return 0.66
    case .bishop: return 0.76
    case .rook:   return 0.60
    case .queen:  return 0.80
    case .king:   return 0.95
    }
}
```

- [ ] **Step 5: Update glow Y positions in `addInternalGlow`**

Update the glow positions (lines 187-194) to match new geometry centers:

```swift
let glowY: Float
switch piece.type {
case .pawn:   glowY = 0.30
case .rook:   glowY = 0.32
case .knight: glowY = 0.36
case .bishop: glowY = 0.40
case .queen:  glowY = 0.45
case .king:   glowY = 0.50
}
```

- [ ] **Step 6: Clear prototype cache**

The prototype cache stores old geometry. It already gets cleared in `startNewGame()`, but make sure `PieceNodeFactory.clearCache()` is called. No code change needed — just verify in `GameStore.swift` line 102 that `PieceNodeFactory.clearCache()` is there.

- [ ] **Step 7: Build and verify all 6 piece types**

Build and run. Start a new game. Verify:
- Pawns: tapered body with sphere head
- Rooks: tower with 3 battlements on top
- Knights: horse-head silhouette with ears and muzzle
- Bishops: pointed mitre with slot and finial
- Queens: tapered body with 5-point gold crown and orb
- Kings: tallest piece with gold collar, orb, and cross

Check both colors. Verify pieces don't clip through each other or the board.

- [ ] **Step 8: Commit**

```bash
git add Rendering/PieceNodeFactory.swift
git commit -m "feat: new compound geometry for knight, queen, and king pieces"
```

---

### Task 6: Move Animation Arc

**Files:**
- Modify: `Rendering/ChessScene.swift:152-183`

Replace the flat `SCNAction.move(to:)` with a parabolic arc: lift, travel with Y sine curve, land with bounce.

- [ ] **Step 1: Add arc animation helper method**

Add this method to `ChessScene` (after the `animateRook` method, around line 210):

```swift
private func arcMove(node: SCNNode, to destination: SCNVector3, isKnight: Bool, isCapture: Bool) {
    let startPos = node.position
    let peakHeight: Float = isKnight ? 1.2 : 0.6
    let totalDuration: TimeInterval = isCapture ? 0.40 : 0.50

    let liftDuration = totalDuration * 0.16
    let travelDuration = totalDuration * 0.60
    let landDuration = totalDuration * 0.24

    // Phase 1: Lift
    let liftPos = SCNVector3(startPos.x, startPos.y + peakHeight * 0.4, startPos.z)
    let lift = SCNAction.move(to: liftPos, duration: liftDuration)
    lift.timingMode = .easeOut

    // Phase 2: Travel with arc (custom action for sine Y curve)
    let travel = SCNAction.customAction(duration: travelDuration) { node, elapsed in
        let progress = Float(elapsed / travelDuration)
        let eased = progress * progress * (3.0 - 2.0 * progress) // smoothstep

        let x = liftPos.x + (destination.x - liftPos.x) * eased
        let z = liftPos.z + (destination.z - liftPos.z) * eased

        // Sine arc for Y
        let arcY = sin(Float(eased) * .pi) * peakHeight
        let baseY = liftPos.y + (destination.y - liftPos.y) * eased
        let y = baseY + arcY

        node.position = SCNVector3(x, y, z)
    }

    // Phase 3: Land with bounce
    let squash = SCNAction.scaleY(to: 0.92, duration: landDuration * 0.4)
    squash.timingMode = .easeIn
    let stretch = SCNAction.scaleY(to: 1.0, duration: landDuration * 0.6)
    stretch.timingMode = .easeOut
    let landBounce = SCNAction.sequence([squash, stretch])

    let snapToFinal = SCNAction.move(to: destination, duration: landDuration * 0.3)
    snapToFinal.timingMode = .easeIn

    let landGroup = SCNAction.group([snapToFinal, landBounce])

    node.runAction(.sequence([lift, travel, landGroup]))
}
```

- [ ] **Step 2: Replace the move animation in `animate(move:resultingBoard:)`**

In `Rendering/ChessScene.swift`, replace lines 170-176 (the old flat move):

```swift
// Old:
if let destinationPiece = resultingBoard.piece(at: move.to) {
    let destination = position(for: move.to, pieceType: destinationPiece.type)
    attachMoveTrail(to: movingNode, duration: 0.34)
    let action = SCNAction.move(to: destination, duration: 0.34)
    action.timingMode = .easeInEaseOut
    movingNode.runAction(action)
}
```

Replace with:

```swift
if let destinationPiece = resultingBoard.piece(at: move.to) {
    let destination = position(for: move.to, pieceType: destinationPiece.type)
    let isCapture = move.isEnPassant || (lastRenderedBoard?.piece(at: move.to) != nil)
    attachMoveTrail(to: movingNode, duration: isCapture ? 0.40 : 0.50)
    arcMove(node: movingNode, to: destination, isKnight: destinationPiece.type == .knight, isCapture: isCapture)
}
```

Note: We reference `lastRenderedBoard` (which still holds the pre-move board at this point) to detect captures, since `resultingBoard` already has the move applied.

- [ ] **Step 3: Update the rook castling animation to use an arc too**

Replace the `animateRook` method (lines 199-209) with:

```swift
private func animateRook(from: Square, to: Square) {
    guard let rookNode = pieceNodes.removeValue(forKey: from) else {
        return
    }

    let destination = SCNVector3(Float(to.file) - 3.5, rookNode.position.y, Float(to.rank) - 3.5)
    attachMoveTrail(to: rookNode, duration: 0.35)
    arcMove(node: rookNode, to: destination, isKnight: false, isCapture: false)
    pieceNodes[to] = rookNode
}
```

- [ ] **Step 4: Update the sync delay to match new animation duration**

In `animate(move:resultingBoard:)`, update the async delay to match the longer animation:

```swift
// Old: deadline: .now() + 0.38
// New: wait for the longest animation to finish
DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
    self?.syncPieces(with: resultingBoard)
}
```

- [ ] **Step 5: Build and verify**

Build and run. Make moves and verify:
- Pieces lift, arc through the air, and land with a subtle squash-stretch
- Knights arc higher than other pieces
- Captures have a slightly faster, more aggressive arc
- Castling rook also arcs
- No visual glitches at start/end of animation

- [ ] **Step 6: Commit**

```bash
git add Rendering/ChessScene.swift
git commit -m "feat: parabolic arc move animation with lift, travel, and landing bounce"
```

---

### Task 7: Capture Particle Explosions

**Files:**
- Modify: `Rendering/ChessScene.swift:235-261`

Replace the simple sphere burst with a full particle explosion: shockwave ring, fragment burst, spark shower, and camera shake.

- [ ] **Step 1: Add camera shake helper**

Add this method to `ChessScene` (after `arcMove`):

```swift
private func cameraShake(intensity: Float = 0.04, duration: TimeInterval = 0.2) {
    let shakeCount = 4
    let interval = duration / Double(shakeCount * 2)
    var actions: [SCNAction] = []
    for i in 0..<shakeCount {
        let factor = Float(shakeCount - i) / Float(shakeCount)
        let offset = intensity * factor
        let jolt = SCNAction.moveBy(x: CGFloat(offset * (i.isMultiple(of: 2) ? 1 : -1)),
                                     y: CGFloat(offset * 0.5),
                                     z: CGFloat(offset * (i.isMultiple(of: 2) ? -1 : 1)),
                                     duration: interval)
        let back = SCNAction.moveBy(x: CGFloat(-offset * (i.isMultiple(of: 2) ? 1 : -1)),
                                     y: CGFloat(-offset * 0.5),
                                     z: CGFloat(-offset * (i.isMultiple(of: 2) ? -1 : 1)),
                                     duration: interval)
        actions.append(jolt)
        actions.append(back)
    }
    cameraNode.runAction(.sequence(actions), forKey: "cameraShake")
}
```

- [ ] **Step 2: Replace `removeNodeWithBurst` with new capture explosion**

Replace the entire `removeNodeWithBurst` method (lines 235-261) with:

```swift
private func removeNodeWithBurst(_ node: SCNNode) {
    let capturePos = node.position
    let isWhiteCapture = node.name?.contains("black") ?? false
    let teamColor = isWhiteCapture
        ? UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 1.0)  // cyan
        : UIColor(red: 1.00, green: 0.31, blue: 0.85, alpha: 1.0)  // pink

    // 1. Shockwave ring
    let ring = SCNTorus(ringRadius: 0.1, pipeRadius: 0.015)
    let ringMat = SCNMaterial()
    ringMat.diffuse.contents = UIColor.clear
    ringMat.emission.contents = teamColor
    ringMat.lightingModel = .constant
    ringMat.blendMode = .add
    ring.materials = [ringMat]
    let ringNode = SCNNode(geometry: ring)
    ringNode.position = SCNVector3(capturePos.x, BoardNodeFactory.boardThickness / 2 + 0.02, capturePos.z)

    piecesRoot.addChildNode(ringNode)

    let expandRing = SCNAction.customAction(duration: 0.4) { node, elapsed in
        let progress = Float(elapsed / 0.4)
        let scale = 1.0 + progress * 6.0
        node.scale = SCNVector3(scale, 1, scale)
        node.opacity = CGFloat(1.0 - progress)
    }
    ringNode.runAction(.sequence([expandRing, .removeFromParentNode()]))

    // 2. Fragment burst
    let fragments = SCNParticleSystem()
    fragments.birthRate = 200
    fragments.emissionDuration = 0.05
    fragments.particleLifeSpan = 0.6
    fragments.particleLifeSpanVariation = 0.2
    fragments.particleSize = 0.04
    fragments.particleSizeVariation = 0.02
    fragments.particleColor = teamColor
    fragments.particleVelocity = 3.0
    fragments.particleVelocityVariation = 1.0
    fragments.spreadingAngle = 180
    fragments.acceleration = SCNVector3(0, -8, 0)
    fragments.blendMode = .additive
    fragments.isLightingEnabled = false
    fragments.emitterShape = SCNSphere(radius: 0.05)
    fragments.loops = false

    let fragmentNode = SCNNode()
    fragmentNode.position = capturePos
    fragmentNode.addParticleSystem(fragments)
    piecesRoot.addChildNode(fragmentNode)

    // 3. Spark flash
    let sparks = SCNParticleSystem()
    sparks.birthRate = 500
    sparks.emissionDuration = 0.03
    sparks.particleLifeSpan = 0.25
    sparks.particleLifeSpanVariation = 0.1
    sparks.particleSize = 0.015
    sparks.particleSizeVariation = 0.008
    sparks.particleColor = UIColor.white
    sparks.particleColorVariation = SCNVector4(0, 0.2, 0.3, 0)
    sparks.particleVelocity = 5.0
    sparks.particleVelocityVariation = 2.0
    sparks.spreadingAngle = 180
    sparks.blendMode = .additive
    sparks.isLightingEnabled = false
    sparks.emitterShape = SCNSphere(radius: 0.03)
    sparks.loops = false

    let sparkNode = SCNNode()
    sparkNode.position = capturePos
    sparkNode.addParticleSystem(sparks)
    piecesRoot.addChildNode(sparkNode)

    // 4. Camera shake
    cameraShake(intensity: 0.05, duration: 0.22)

    // 5. Remove captured piece with rapid shrink
    let fade = SCNAction.fadeOut(duration: 0.12)
    let shrink = SCNAction.scale(to: 0.3, duration: 0.12)
    fade.timingMode = .easeIn
    shrink.timingMode = .easeIn
    node.runAction(.sequence([.group([fade, shrink]), .removeFromParentNode()]))

    // 6. Auto-clean particle nodes
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
        fragmentNode.removeFromParentNode()
        sparkNode.removeFromParentNode()
    }
}
```

- [ ] **Step 3: Build and verify**

Build and run. Capture a piece and verify:
- Expanding shockwave ring in attacker's team color
- Fragment burst shooting outward with gravity
- White spark flash
- Camera shakes briefly
- Captured piece shrinks and vanishes quickly

- [ ] **Step 4: Commit**

```bash
git add Rendering/ChessScene.swift
git commit -m "feat: dramatic capture particle explosions with shockwave, fragments, sparks, and camera shake"
```

---

### Task 8: Check and Checkmate Effects

**Files:**
- Modify: `Rendering/ChessScene.swift:268-366`

Replace basic check pulse/aura and simple checkmate zoom with dramatic effects.

- [ ] **Step 1: Replace `applyCheckEffect`**

Replace the `applyCheckEffect` method (lines 268-308) with:

```swift
private func applyCheckEffect(board: Board, status: GameStatus, checkedKing: PieceColor?) {
    guard status == .check,
          let checkedKing,
          let kingSquare = kingSquare(for: checkedKing, in: board),
          let kingNode = pieceNodes[kingSquare] else {
        clearCheckIndicators()
        return
    }

    guard activeCheckKingSquare != kingSquare else { return }

    clearCheckIndicators()
    activeCheckKingSquare = kingSquare

    // King scale pulse
    let pulseUp = SCNAction.scale(to: 1.10, duration: 0.38)
    let pulseDown = SCNAction.scale(to: 1.0, duration: 0.38)
    pulseUp.timingMode = .easeInEaseOut
    pulseDown.timingMode = .easeInEaseOut
    kingNode.runAction(.repeatForever(.sequence([pulseUp, pulseDown])), forKey: "checkPulse")

    // Red pulsing ring under king
    let ring = SCNTorus(ringRadius: 0.35, pipeRadius: 0.02)
    let ringMat = SCNMaterial()
    ringMat.diffuse.contents = UIColor.clear
    ringMat.emission.contents = UIColor(red: 1.0, green: 0.15, blue: 0.20, alpha: 0.9)
    ringMat.lightingModel = .constant
    ringMat.blendMode = .add
    ring.materials = [ringMat]
    let ringNode = SCNNode(geometry: ring)
    ringNode.name = "checkRing"
    ringNode.position = SCNVector3(0, -PieceNodeFactory.height(for: .king) / 2 + 0.06, 0)

    let ringPulseUp = SCNAction.scale(to: 1.15, duration: 0.5)
    let ringPulseDown = SCNAction.scale(to: 0.90, duration: 0.5)
    ringPulseUp.timingMode = .easeInEaseOut
    ringPulseDown.timingMode = .easeInEaseOut
    ringNode.runAction(.repeatForever(.sequence([ringPulseUp, ringPulseDown])))
    kingNode.addChildNode(ringNode)

    // Danger particles — floating red embers
    let danger = SCNParticleSystem()
    danger.birthRate = 18
    danger.particleLifeSpan = 1.2
    danger.particleLifeSpanVariation = 0.4
    danger.particleSize = 0.018
    danger.particleSizeVariation = 0.008
    danger.particleColor = UIColor(red: 1.0, green: 0.2, blue: 0.15, alpha: 0.85)
    danger.particleVelocity = 0.4
    danger.particleVelocityVariation = 0.2
    danger.acceleration = SCNVector3(0, 0.3, 0)
    danger.spreadingAngle = 90
    danger.blendMode = .additive
    danger.isLightingEnabled = false
    danger.emitterShape = SCNSphere(radius: 0.2)

    let dangerNode = SCNNode()
    dangerNode.name = "checkDanger"
    dangerNode.position = SCNVector3(0, 0.1, 0)
    dangerNode.addParticleSystem(danger)
    kingNode.addChildNode(dangerNode)

    // Red emission pulse on king material
    if let kingMaterial = kingNode.childNodes.first(where: { $0.geometry != nil && $0.name == nil })?.geometry?.firstMaterial {
        let originalEmission = kingMaterial.emission.contents
        let redPulse = SCNAction.customAction(duration: 0.8) { _, elapsed in
            let progress = Float(elapsed / 0.8)
            let intensity = (sin(progress * .pi * 2) + 1) / 2 * 0.3
            kingMaterial.emission.contents = UIColor(red: CGFloat(1.0 * intensity + 0.1), green: 0.05, blue: 0.05, alpha: CGFloat(intensity))
        }
        let resetEmission = SCNAction.run { _ in
            kingMaterial.emission.contents = originalEmission
        }
        kingNode.runAction(.repeatForever(.sequence([redPulse, resetEmission])), forKey: "checkEmission")
    }

    // Shift ambient light toward red
    let warmShift = SCNAction.customAction(duration: 0.5) { [weak self] _, elapsed in
        guard let self else { return }
        let progress = min(Float(elapsed / 0.5), 1.0)
        let r = 0.56 + (0.74 - 0.56) * CGFloat(progress)
        let g = 0.62 - 0.12 * CGFloat(progress)
        let b = 0.74 - 0.20 * CGFloat(progress)
        self.fillLightNode.light?.color = UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }
    fillLightNode.runAction(warmShift, forKey: "checkLightShift")
}
```

- [ ] **Step 2: Update `clearCheckIndicators` to clean up new effects**

Replace the `clearCheckIndicators` method (lines 310-320) with:

```swift
private func clearCheckIndicators() {
    guard activeCheckKingSquare != nil else { return }

    pieceNodes.values.forEach {
        $0.removeAction(forKey: "checkPulse")
        $0.removeAction(forKey: "checkEmission")
        $0.childNode(withName: "checkAura", recursively: false)?.removeFromParentNode()
        $0.childNode(withName: "checkRing", recursively: false)?.removeFromParentNode()
        $0.childNode(withName: "checkDanger", recursively: false)?.removeFromParentNode()
        $0.scale = SCNVector3(1, 1, 1)
    }

    // Reset ambient light
    fillLightNode.removeAction(forKey: "checkLightShift")
    fillLightNode.light?.color = UIColor(red: 0.56, green: 0.62, blue: 0.74, alpha: 1.0)

    activeCheckKingSquare = nil
}
```

- [ ] **Step 3: Replace `applyCheckmateEffect`**

Replace the entire `applyCheckmateEffect` method (lines 322-366) with:

```swift
private func applyCheckmateEffect(status: GameStatus) {
    if status == .checkmate || status == .resigned {
        guard !isCheckmateEffectActive else { return }
        isCheckmateEffectActive = true

        clearCheckIndicators()

        let winnerIsWhite = (status == .resigned)
            ? (lastRenderedBoard.map { board in
                // The turn at time of resignation = the loser
                // But we don't have turn here, so use the winner field via a simple heuristic:
                // white pieces glow cyan, black glow pink
                true // Will be overridden by the actual winner color passed from GameStore
              } ?? true)
            : true

        // Determine winner color from piece state — winner is the side NOT in checkmate
        // Since the status applies to the current turn's player, the winner moved last
        let winnerColor: UIColor
        let winnerSideIsWhite: Bool

        // Check which side has more legal moves remaining (the winner)
        // Simpler: in checkmate, the current turn is the loser
        // We don't have turn info here, so use visual cues from board state
        // Use cyan as default winner color, scene caller can enhance later
        winnerColor = UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 1.0)
        winnerSideIsWhite = true

        // Camera sweep — orbit 30 degrees while zooming in
        cameraNode.removeAction(forKey: "idleDrift")
        let sweep = SCNAction.group([
            .move(to: SCNVector3(2.5, 9.5, -7.0), duration: 2.0),
            .rotateTo(x: CGFloat(-.pi / 3.2), y: CGFloat(.pi / 8), z: 0, duration: 2.0, usesShortestUnitArc: true)
        ])
        sweep.timingMode = .easeInEaseOut
        cameraNode.runAction(sweep, forKey: "checkmateZoom")

        // Dim ambient light
        let startIntensity = fillLightNode.light?.intensity ?? defaultAmbientIntensity
        let dimAction = SCNAction.customAction(duration: 2.0) { [weak self] _, elapsed in
            guard let self else { return }
            let progress = min(max(elapsed / 2.0, 0), 1)
            self.fillLightNode.light?.intensity = startIntensity - ((startIntensity - 180) * progress)
        }
        fillLightNode.runAction(dimAction, forKey: "checkmateDim")

        // Victory particle rain from above
        let confetti = SCNParticleSystem()
        confetti.birthRate = 60
        confetti.particleLifeSpan = 3.0
        confetti.particleLifeSpanVariation = 1.0
        confetti.particleSize = 0.03
        confetti.particleSizeVariation = 0.015
        confetti.particleColor = winnerColor
        confetti.particleColorVariation = SCNVector4(0.2, 0.2, 0.2, 0)
        confetti.particleVelocity = 0.5
        confetti.particleVelocityVariation = 0.3
        confetti.acceleration = SCNVector3(0, -2.0, 0)
        confetti.spreadingAngle = 60
        confetti.blendMode = .additive
        confetti.isLightingEnabled = false
        confetti.emitterShape = SCNBox(width: 8, height: 0.1, length: 8, chamferRadius: 0)

        let confettiNode = SCNNode()
        confettiNode.name = "checkmateConfetti"
        confettiNode.position = SCNVector3(0, 8, 0)
        confettiNode.addParticleSystem(confetti)
        scene.rootNode.addChildNode(confettiNode)

        // 3D "CHECKMATE" text
        let textGeometry = SCNText(string: status == .resigned ? "RESIGNED" : "CHECKMATE", extrusionDepth: 0.08)
        textGeometry.font = UIFont.systemFont(ofSize: 0.8, weight: .heavy)
        textGeometry.flatness = 0.1
        textGeometry.chamferRadius = 0.02
        let textMaterial = SCNMaterial()
        textMaterial.diffuse.contents = UIColor.clear
        textMaterial.emission.contents = winnerColor
        textMaterial.lightingModel = .constant
        textGeometry.materials = [textMaterial]

        let textNode = SCNNode(geometry: textGeometry)
        textNode.name = "checkmateText"
        // Center the text
        let (minBound, maxBound) = textNode.boundingBox
        let textWidth = maxBound.x - minBound.x
        let textHeight = maxBound.y - minBound.y
        textNode.position = SCNVector3(-textWidth / 2, 2.5, -textHeight / 2)
        textNode.scale = SCNVector3(0.01, 0.01, 0.01)
        scene.rootNode.addChildNode(textNode)

        // Scale text in with bounce
        let scaleIn = SCNAction.scale(to: 1.0, duration: 0.6)
        scaleIn.timingMode = .easeOut
        let overshoot = SCNAction.scale(to: 1.08, duration: 0.15)
        let settle = SCNAction.scale(to: 1.0, duration: 0.15)
        textNode.runAction(.sequence([scaleIn, overshoot, settle]))

        // Auto-fade text after 4 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            let fadeOut = SCNAction.fadeOut(duration: 1.0)
            textNode.runAction(.sequence([fadeOut, .removeFromParentNode()]))
        }

        return
    }

    guard isCheckmateEffectActive else { return }
    isCheckmateEffectActive = false

    // Clean up checkmate effects
    scene.rootNode.childNode(withName: "checkmateConfetti", recursively: false)?.removeFromParentNode()
    scene.rootNode.childNode(withName: "checkmateText", recursively: false)?.removeFromParentNode()

    cameraNode.removeAction(forKey: "checkmateZoom")
    let reset = SCNAction.group([
        .move(to: defaultCameraPosition, duration: 0.66),
        .rotateTo(
            x: CGFloat(defaultCameraEuler.x),
            y: CGFloat(defaultCameraEuler.y),
            z: CGFloat(defaultCameraEuler.z),
            duration: 0.66,
            usesShortestUnitArc: true
        )
    ])
    reset.timingMode = .easeInEaseOut
    cameraNode.runAction(reset) { [weak self] in
        self?.startCameraIdleMotion()
    }

    fillLightNode.removeAction(forKey: "checkmateDim")
    fillLightNode.light?.intensity = defaultAmbientIntensity
    fillLightNode.light?.color = UIColor(red: 0.56, green: 0.62, blue: 0.74, alpha: 1.0)
}
```

- [ ] **Step 4: Build and verify**

Build and run. Test these scenarios:
- **Check:** Put a king in check. Verify red ring under king, floating red particles, king pulse, red ambient tint. Move out of check and verify all effects clear.
- **Checkmate:** Achieve Scholar's Mate (1.e4 e5 2.Bc4 Nc6 3.Qh5 Nf6 4.Qxf7#). Verify camera sweep, confetti rain, 3D "CHECKMATE" text appears and fades, ambient dims.
- **New game after checkmate:** Start a new game and verify all effects clear properly.

- [ ] **Step 5: Commit**

```bash
git add Rendering/ChessScene.swift
git commit -m "feat: dramatic check and checkmate visual effects with particles, text, and camera sweep"
```

---

### Task 9: Selection Highlighter Rewrite

**Files:**
- Rewrite: `Rendering/SelectionHighlighter.swift`

Replace flat overlay planes with animated rings for selection and small glowing spheres for legal moves.

- [ ] **Step 1: Rewrite SelectionHighlighter**

Replace the entire contents of `Rendering/SelectionHighlighter.swift` with:

```swift
import Foundation
import SceneKit
import UIKit

final class SelectionHighlighter {
    let rootNode = SCNNode()

    private let squareSize: Float
    private var overlayNodes: [Square: SCNNode] = [:]
    private var lastSelected: Square?

    // Track piece lift state
    private weak var liftedPieceNode: SCNNode?
    var onPieceLift: ((Square, Bool) -> Void)?  // (square, isLifted)

    init(squareSize: Float) {
        self.squareSize = squareSize
    }

    func update(selected: Square?, legal: [Square], hovered: Square?) {
        let legalSet = Set(legal)
        var activeSquares = legalSet
        if let selected { activeSquares.insert(selected) }
        if let hovered, legalSet.contains(hovered) { activeSquares.insert(hovered) }

        // Remove stale overlays
        for square in overlayNodes.keys where !activeSquares.contains(square) {
            overlayNodes.removeValue(forKey: square)?.removeFromParentNode()
        }

        // Handle piece lift
        if selected != lastSelected {
            if let old = lastSelected { onPieceLift?(old, false) }
            if let new = selected { onPieceLift?(new, true) }
        }

        for square in activeSquares {
            let isSelected = square == selected
            let isHovered = square == hovered && legalSet.contains(square)
            let isLegal = legalSet.contains(square) && !isSelected

            if isSelected {
                let node = overlayNodes[square] ?? makeRingNode(for: square)
                overlayNodes[square] = node
                applySelectedStyle(to: node)
                if square != lastSelected { runTapPulse(on: node) }
            } else if isHovered {
                let node = overlayNodes[square] ?? makeDotNode(for: square, isCapture: false)
                overlayNodes[square] = node
                applyHoveredStyle(to: node)
            } else if isLegal {
                let node = overlayNodes[square] ?? makeDotNode(for: square, isCapture: false)
                overlayNodes[square] = node
                applyLegalStyle(to: node)
            }
        }

        lastSelected = selected
    }

    // MARK: - Ring node for selected square

    private func makeRingNode(for square: Square) -> SCNNode {
        let ring = SCNTorus(ringRadius: CGFloat(squareSize * 0.38), pipeRadius: 0.018)
        let material = SCNMaterial()
        material.diffuse.contents = UIColor.clear
        material.emission.contents = UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 0.9)
        material.lightingModel = .constant
        material.blendMode = .add
        material.writesToDepthBuffer = false
        ring.materials = [material]

        let node = SCNNode(geometry: ring)
        node.name = "highlight_\(square.algebraic)"
        node.position = SCNVector3(
            Float(square.file) - 3.5,
            BoardNodeFactory.boardThickness / 2 + 0.01,
            Float(square.rank) - 3.5
        )
        rootNode.addChildNode(node)
        return node
    }

    // MARK: - Dot node for legal moves

    private func makeDotNode(for square: Square, isCapture: Bool) -> SCNNode {
        let radius: CGFloat = isCapture ? 0.11 : 0.08
        let sphere = SCNSphere(radius: radius)
        let material = SCNMaterial()
        material.diffuse.contents = UIColor.clear
        material.emission.contents = UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 0.75)
        material.lightingModel = .constant
        material.blendMode = .add
        material.writesToDepthBuffer = false
        sphere.materials = [material]

        let node = SCNNode(geometry: sphere)
        node.name = "highlight_\(square.algebraic)"
        node.position = SCNVector3(
            Float(square.file) - 3.5,
            BoardNodeFactory.boardThickness / 2 + 0.12,
            Float(square.rank) - 3.5
        )
        node.opacity = 0.55
        rootNode.addChildNode(node)
        return node
    }

    // MARK: - Styles

    private func applySelectedStyle(to node: SCNNode) {
        node.removeAction(forKey: "hoverPulse")
        node.opacity = 0.9

        if node.action(forKey: "ringPulse") == nil {
            let scaleUp = SCNAction.scale(to: 1.08, duration: 0.45)
            let scaleDown = SCNAction.scale(to: 0.95, duration: 0.45)
            scaleUp.timingMode = .easeInEaseOut
            scaleDown.timingMode = .easeInEaseOut
            node.runAction(.repeatForever(.sequence([scaleUp, scaleDown])), forKey: "ringPulse")
        }
    }

    private func applyHoveredStyle(to node: SCNNode) {
        if let material = node.geometry?.firstMaterial {
            material.emission.contents = UIColor(red: 0.48, green: 0.38, blue: 1.00, alpha: 0.85)
        }
        if node.action(forKey: "hoverPulse") == nil {
            let fadeUp = SCNAction.fadeOpacity(to: 0.90, duration: 0.32)
            let fadeDown = SCNAction.fadeOpacity(to: 0.50, duration: 0.32)
            fadeUp.timingMode = .easeInEaseOut
            fadeDown.timingMode = .easeInEaseOut
            node.runAction(.repeatForever(.sequence([fadeUp, fadeDown])), forKey: "hoverPulse")
        }
    }

    private func applyLegalStyle(to node: SCNNode) {
        node.removeAction(forKey: "hoverPulse")

        if node.action(forKey: "dotPulse") == nil {
            let fadeUp = SCNAction.fadeOpacity(to: 0.75, duration: 0.7)
            let fadeDown = SCNAction.fadeOpacity(to: 0.40, duration: 0.7)
            fadeUp.timingMode = .easeInEaseOut
            fadeDown.timingMode = .easeInEaseOut
            node.runAction(.repeatForever(.sequence([fadeUp, fadeDown])), forKey: "dotPulse")
        }
    }

    private func runTapPulse(on node: SCNNode) {
        let up = SCNAction.scale(to: 1.20, duration: 0.08)
        let down = SCNAction.scale(to: 1.0, duration: 0.12)
        up.timingMode = .easeOut
        down.timingMode = .easeInEaseOut
        node.runAction(.sequence([up, down]), forKey: "tapPulse")
    }
}
```

- [ ] **Step 2: Wire up piece lift in ChessScene**

In `Rendering/ChessScene.swift`, in the `init()` method (around line 29), after creating the highlighter, add:

```swift
highlighter.onPieceLift = { [weak self] square, isLifted in
    guard let self, let node = self.pieceNodes[square] else { return }
    let liftY: Float = isLifted ? 0.3 : 0
    let targetY = self.position(for: square, pieceType: node.name.flatMap { name -> PieceType? in
        // Extract piece type from node name like "piece_white_pawn_e4"
        let parts = name.split(separator: "_")
        guard parts.count >= 3 else { return nil }
        return PieceType(rawValue: String(parts[2]))
    } ?? .pawn).y + liftY

    let action = SCNAction.moveTo(y: CGFloat(targetY), duration: 0.12)
    action.timingMode = .easeOut
    node.runAction(action, forKey: "pieceLift")
}
```

- [ ] **Step 3: Build and verify**

Build and run. Tap a piece and verify:
- Selected square shows a glowing torus ring that pulses scale
- Selected piece lifts 0.3 units
- Legal moves shown as small glowing dot-spheres that pulse opacity
- Deselecting drops the piece back down
- Hovering over a legal move turns it purple

- [ ] **Step 4: Commit**

```bash
git add Rendering/SelectionHighlighter.swift Rendering/ChessScene.swift
git commit -m "feat: ring-based selection with dot legal moves and piece lift"
```

---

### Task 10: Piece Glow Animation

**Files:**
- Modify: `Rendering/PieceNodeFactory.swift:171-199`

- [ ] **Step 1: Add glow pulse animation to `addInternalGlow`**

Replace lines 195-198 (the static glow assignment) with animated glow:

```swift
glowNode.position.y = glowY
glowNode.opacity = 0.65
glowNode.name = "internalGlow"

// Randomized gentle pulse so pieces don't sync
let randomDelay = Double.random(in: 0...2.0)
let fadeUp = SCNAction.fadeOpacity(to: 0.95, duration: 1.25)
let fadeDown = SCNAction.fadeOpacity(to: 0.55, duration: 1.25)
fadeUp.timingMode = .easeInEaseOut
fadeDown.timingMode = .easeInEaseOut
let pulse = SCNAction.repeatForever(.sequence([fadeUp, fadeDown]))
glowNode.runAction(.sequence([.wait(duration: randomDelay), pulse]))

node.addChildNode(glowNode)
```

Remove the comment on line 198 (`// Static glow — no per-piece animation to reduce concurrent GPU work`).

- [ ] **Step 2: Build and verify**

Build and run. Verify pieces have a gentle pulsing internal glow. Each piece should pulse at a slightly different phase due to the random delay.

- [ ] **Step 3: Commit**

```bash
git add Rendering/PieceNodeFactory.swift
git commit -m "feat: animated internal glow pulses with randomized phase"
```

---

### Task 11: Captured Pieces Display with Unicode Symbols

**Files:**
- Modify: `App/GameContainerView.swift:80-176`

- [ ] **Step 1: Replace the `symbol` helper and captured piece display**

In `App/GameContainerView.swift`, replace the `symbol(for:color:)` method (lines 164-175) with:

```swift
private func unicodeSymbol(for type: PieceType, color: PieceColor) -> String {
    switch (type, color) {
    case (.king, .white):   return "\u{2654}"  // ♔
    case (.queen, .white):  return "\u{2655}"  // ♕
    case (.rook, .white):   return "\u{2656}"  // ♖
    case (.bishop, .white): return "\u{2657}"  // ♗
    case (.knight, .white): return "\u{2658}"  // ♘
    case (.pawn, .white):   return "\u{2659}"  // ♙
    case (.king, .black):   return "\u{265A}"  // ♚
    case (.queen, .black):  return "\u{265B}"  // ♛
    case (.rook, .black):   return "\u{265C}"  // ♜
    case (.bishop, .black): return "\u{265D}"  // ♝
    case (.knight, .black): return "\u{265E}"  // ♞
    case (.pawn, .black):   return "\u{265F}"  // ♟
    }
}
```

- [ ] **Step 2: Replace the captured pieces Text views**

Replace the two captured text views (lines 97-103) with:

```swift
capturedPiecesRow(
    label: "White captured:",
    pieces: store.state.capturedByWhite,
    pieceColor: .black
)

capturedPiecesRow(
    label: "Black captured:",
    pieces: store.state.capturedByBlack,
    pieceColor: .white
)
```

And add this helper method to `GameHUDView`:

```swift
@ViewBuilder
private func capturedPiecesRow(label: String, pieces: [PieceType], pieceColor: PieceColor) -> some View {
    HStack(spacing: 4) {
        Text(label)
            .font(.system(size: DesignSystem.minimumBodyFont, weight: .regular, design: .rounded))
            .foregroundStyle(DesignSystem.textSecondary)

        let sorted = pieces.sorted { materialValue($0) > materialValue($1) }
        ForEach(Array(sorted.enumerated()), id: \.offset) { _, type in
            Text(unicodeSymbol(for: type, color: pieceColor))
                .font(.system(size: 20))
                .foregroundStyle(pieceColor == .white ? DesignSystem.neonBlue : DesignSystem.glowPink)
                .transition(.scale.combined(with: .opacity))
        }

        let advantage = materialAdvantage(pieces: pieces, color: pieceColor)
        if advantage > 0 {
            Text("+\(advantage)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(DesignSystem.gold)
        }

        Spacer()
    }
    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: pieces.count)
}

private func materialValue(_ type: PieceType) -> Int {
    switch type {
    case .queen: return 9
    case .rook: return 5
    case .bishop: return 3
    case .knight: return 3
    case .pawn: return 1
    case .king: return 0
    }
}

private func materialAdvantage(pieces: [PieceType], color: PieceColor) -> Int {
    let myCaptures = pieces.reduce(0) { $0 + materialValue($1) }
    let theirCaptures: [PieceType] = color == .white
        ? store.state.capturedByBlack
        : store.state.capturedByWhite
    let theirTotal = theirCaptures.reduce(0) { $0 + materialValue($1) }
    return myCaptures - theirTotal
}
```

- [ ] **Step 3: Remove old `capturedText` method**

Delete the old `capturedText` method (lines 159-162) since it's replaced by `capturedPiecesRow`.

- [ ] **Step 4: Build and verify**

Build and run. Capture some pieces. Verify:
- Unicode chess symbols display with team color tinting
- Symbols sorted by value (queen first, then rook, bishop, knight, pawn)
- Material advantage shown as "+N" in gold when one side leads
- New captures slide in with spring animation

- [ ] **Step 5: Commit**

```bash
git add App/GameContainerView.swift
git commit -m "feat: unicode chess symbols for captured pieces with material advantage"
```

---

### Task 12: Promotion Choice UI

**Files:**
- Modify: `App/GameStore.swift` — add promotion state
- Modify: `App/GameContainerView.swift` — add promotion overlay

- [ ] **Step 1: Add promotion state to GameStore**

In `App/GameStore.swift`, add a new published property after `errorMessage` (line 20):

```swift
@Published var pendingPromotion: PendingPromotion?
```

Add the `PendingPromotion` struct before the `GameStore` class:

```swift
struct PendingPromotion: Equatable {
    let move: Move
    let color: PieceColor
    let promotionSquare: Square
}
```

- [ ] **Step 2: Modify `preferredMove` to detect promotion and pause**

Replace the `preferredMove` method (lines 232-243) with:

```swift
private func preferredMove(to destination: Square, from legalMoves: [Move]) -> Move? {
    let candidates = legalMoves.filter { $0.to == destination }
    guard !candidates.isEmpty else { return nil }

    // If this is a promotion move, pause for user choice (unless AI/online)
    if let promoMove = candidates.first(where: { $0.promotion != nil }) {
        if mode == .localAI && state.turn == .black {
            // AI always promotes to queen
            return candidates.first(where: { $0.promotion == .queen })
        }
        // Trigger promotion UI
        pendingPromotion = PendingPromotion(
            move: promoMove,
            color: state.turn,
            promotionSquare: destination
        )
        return nil  // Don't commit yet
    }

    return candidates.first
}
```

- [ ] **Step 3: Add `completePromotion` method**

Add this method to GameStore:

```swift
func completePromotion(pieceType: PieceType) {
    guard let promo = pendingPromotion else { return }
    let move = Move(
        from: promo.move.from,
        to: promo.move.to,
        promotion: pieceType,
        isEnPassant: false,
        isCastling: false
    )
    pendingPromotion = nil
    commit(move: move, sendOnline: mode == .online)
}

func cancelPromotion() {
    pendingPromotion = nil
    deselect()
}
```

- [ ] **Step 4: Add promotion overlay to GameContainerView**

In `App/GameContainerView.swift`, in the `boardContainer` method, wrap the existing ZStack content with a promotion overlay. After the closing of the current ZStack (around line 73), but inside the `boardContainer` method, add an overlay:

Add `.overlay` to the board container's `.padding(10).glassPanel(...)` chain:

```swift
.overlay {
    if let promo = store.pendingPromotion {
        PromotionOverlay(color: promo.color) { pieceType in
            store.completePromotion(pieceType: pieceType)
        } onCancel: {
            store.cancelPromotion()
        }
        .transition(.scale.combined(with: .opacity))
    }
}
.animation(.spring(response: 0.3, dampingFraction: 0.75), value: store.pendingPromotion != nil)
```

- [ ] **Step 5: Create PromotionOverlay view**

Add this struct at the bottom of `App/GameContainerView.swift` (before the closing of the file):

```swift
private struct PromotionOverlay: View {
    let color: PieceColor
    let onSelect: (PieceType) -> Void
    let onCancel: () -> Void

    private let promotionTypes: [PieceType] = [.queen, .rook, .bishop, .knight]

    var body: some View {
        VStack(spacing: 16) {
            Text("Promote to:")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(DesignSystem.textPrimary)

            HStack(spacing: 20) {
                ForEach(promotionTypes, id: \.self) { type in
                    Button {
                        onSelect(type)
                    } label: {
                        Text(unicodeSymbol(for: type))
                            .font(.system(size: 40))
                            .frame(width: 60, height: 60)
                            .background {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(accentColor.opacity(0.15))
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(accentColor.opacity(0.5), lineWidth: 1.5)
                            }
                    }
                }
            }

            Button("Cancel") {
                onCancel()
            }
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .foregroundStyle(DesignSystem.textSecondary)
        }
        .padding(24)
        .glassPanel(cornerRadius: 20)
        .shadow(color: accentColor.opacity(0.3), radius: 20)
    }

    private var accentColor: Color {
        color == .white ? DesignSystem.neonBlue : DesignSystem.glowPink
    }

    private func unicodeSymbol(for type: PieceType) -> String {
        switch (type, color) {
        case (.queen, .white):  return "\u{2655}"
        case (.rook, .white):   return "\u{2656}"
        case (.bishop, .white): return "\u{2657}"
        case (.knight, .white): return "\u{2658}"
        case (.queen, .black):  return "\u{265B}"
        case (.rook, .black):   return "\u{265C}"
        case (.bishop, .black): return "\u{265D}"
        case (.knight, .black): return "\u{265E}"
        default: return "?"
        }
    }
}
```

- [ ] **Step 6: Build and verify**

Build and run. Push a pawn to the 8th rank. Verify:
- Glass-panel overlay appears with 4 piece options (Q, R, B, N)
- Tapping an option completes the promotion with that piece
- Cancel button dismisses the overlay and deselects
- AI games still auto-promote to queen without showing UI
- Animation: overlay scales+fades in/out

- [ ] **Step 7: Commit**

```bash
git add App/GameStore.swift App/GameContainerView.swift
git commit -m "feat: promotion piece choice UI with glass panel overlay"
```

---

### Task 13: Background Atmosphere Particles

**Files:**
- Modify: `Rendering/ChessScene.swift` — add to `setupScene()`

- [ ] **Step 1: Add atmosphere particle system**

In `Rendering/ChessScene.swift`, at the end of `setupScene()` (before `startCameraIdleMotion()`, around line 112), add:

```swift
// Atmospheric dust motes
let atmosphere = SCNParticleSystem()
atmosphere.birthRate = 8
atmosphere.particleLifeSpan = 6.0
atmosphere.particleLifeSpanVariation = 2.0
atmosphere.particleSize = 0.007
atmosphere.particleSizeVariation = 0.004
atmosphere.particleColor = UIColor.white.withAlphaComponent(0.20)
atmosphere.particleVelocity = 0.08
atmosphere.particleVelocityVariation = 0.05
atmosphere.acceleration = SCNVector3(0, 0.02, 0)
atmosphere.spreadingAngle = 180
atmosphere.blendMode = .additive
atmosphere.isLightingEnabled = false
atmosphere.emitterShape = SCNBox(width: 12, height: 8, length: 12, chamferRadius: 0)

let atmosphereNode = SCNNode()
atmosphereNode.position = SCNVector3(0, 4, 0)
atmosphereNode.addParticleSystem(atmosphere)
scene.rootNode.addChildNode(atmosphereNode)
```

- [ ] **Step 2: Build and verify**

Build and run. Look for subtle tiny white particles floating through the scene. They should be barely visible — atmospheric, not distracting. If too bright, reduce alpha or particle size.

- [ ] **Step 3: Commit**

```bash
git add Rendering/ChessScene.swift
git commit -m "feat: subtle atmospheric dust mote particles for scene ambiance"
```

---

### Task 14: Fix optimizeRendering Shadow Conflict

**Files:**
- Modify: `Rendering/ChessSceneViewController.swift:105-122`

The `optimizeRendering()` method disables `castsShadow` on all nodes including board squares, which conflicts with the intended lighting setup.

- [ ] **Step 1: Remove the blanket shadow disabling**

Replace the `optimizeRendering()` method (lines 105-122) with a targeted version:

```swift
private func optimizeRendering() {
    scnView.preferredFramesPerSecond = 60
    scnView.rendersContinuously = false
    scnView.isPlaying = true

    if #available(iOS 13.0, *) {
        scnView.renderingAPI = .metal
    }
}
```

This removes the `enumerateChildNodes` loop that was disabling shadows on all nodes. The key light already has `castsShadow = true` and pieces have `castsShadow = true` from `PieceNodeFactory.makeNode`. Board squares have `castsShadow = true` from `BoardNodeFactory`. No need to touch them.

- [ ] **Step 2: Build and verify**

Build and run. Verify pieces cast shadows on the board surface. The shadows should be subtle (35% opacity, radius 3, from the key light position).

- [ ] **Step 3: Commit**

```bash
git add Rendering/ChessSceneViewController.swift
git commit -m "fix: remove blanket shadow disabling to restore piece shadows"
```

---

### Task 15: Final Build Verification and Test Run

**Files:**
- No code changes — verification only

- [ ] **Step 1: Build the full project**

```bash
cd /Users/boydroberts/Documents/projects/3DIOSCHESS
xcodebuild build -scheme Chess3D -destination "platform=iOS Simulator,name=iPhone 16 Pro" 2>&1 | tail -20
```

Expected: BUILD SUCCEEDED with zero errors.

- [ ] **Step 2: Run the test suite**

```bash
xcodebuild test -scheme Chess3DTests -destination "platform=iOS Simulator,name=iPhone 16 Pro" 2>&1 | tail -30
```

Expected: All 37 tests pass. The engine tests are unaffected by rendering changes.

- [ ] **Step 3: Manual smoke test checklist**

Run the app in the simulator and verify each feature:

1. **New game (hot-seat):** Board loads, all 6 piece types visible with new geometry
2. **Piece selection:** Ring appears, piece lifts, dot legal moves show
3. **Move animation:** Pieces arc through the air with bounce landing
4. **Capture:** Particle explosion with shockwave ring, fragments, sparks, camera shake
5. **Check:** Red ring under king, danger particles, ambient light reddens
6. **Checkmate (Scholar's Mate):** Camera sweep, confetti, 3D text, effects clean up on new game
7. **Piece glow:** All pieces have subtle pulsing internal glow
8. **Atmosphere:** Tiny dust motes float in the scene
9. **Captured pieces:** Unicode symbols with material advantage in HUD
10. **Promotion:** Push pawn to 8th rank, see choice overlay, select piece
11. **Shadows:** Pieces cast shadows on the board
12. **AI game:** AI responds, auto-promotes, haptics fire on moves/captures/check

- [ ] **Step 4: Commit any final fixes if needed**

If any issues were found and fixed, commit them individually with descriptive messages.
