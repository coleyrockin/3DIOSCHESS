# Chess3D Visual Overhaul — Design Spec

**Date:** 2026-04-09
**Status:** Approved
**Scope:** 12 upgrades across 3 tiers, all pure Swift/SceneKit code, zero external dependencies

---

## Tier 3: Performance Foundation

### 10. Diff-Based Piece Rendering
**File:** `Rendering/ChessScene.swift` — replace `rebuildPieces()` (lines 135-150)

Current behavior: after every animated move, all 32 piece nodes are destroyed and recreated from scratch 0.38s after the move animation completes.

New behavior:
- Maintain a `[Square: SCNNode]` dictionary mapping board positions to live piece nodes
- On state change, diff current dict against new board state
- Only add new nodes, remove captured nodes, and reposition moved nodes
- Reuse existing SCNNode instances (already cloned from cached prototypes)

### 11. Render-on-Demand
**File:** `Rendering/ChessSceneViewController.swift` — line 49

Current: `rendersContinuously = true` burns GPU/battery even when idle.

New behavior:
- Set `rendersContinuously = false`
- Add `setNeedsDisplay()` calls in ChessScene after: piece moves, selection changes, particle effects start, camera animations
- Camera idle drift keeps scene alive during idle (SCNAction-driven, doesn't need continuous rendering)
- Orbit/zoom camera control already handled by allowsCameraControl

### 12. Haptic Patterns
**File:** `App/GameStore.swift` — lines 310-324

Current: `UIImpactFeedbackGenerator` light/medium only.

New haptic map:
- **Piece select:** `UIImpactFeedbackGenerator(style: .light)`
- **Legal move tap:** `UIImpactFeedbackGenerator(style: .medium)`
- **Piece drop (move complete):** `UIImpactFeedbackGenerator(style: .rigid)`
- **Capture:** `UINotificationFeedbackGenerator().notificationOccurred(.success)`
- **Check:** `UINotificationFeedbackGenerator().notificationOccurred(.warning)`
- **Checkmate (win):** `UINotificationFeedbackGenerator().notificationOccurred(.success)` followed by 3 rapid light impacts
- **Checkmate (lose):** `UINotificationFeedbackGenerator().notificationOccurred(.error)`
- **Draw:** `UINotificationFeedbackGenerator().notificationOccurred(.warning)`

---

## Tier 1: Visual Transformation

### 1. Piece Geometry Overhaul
**File:** `Rendering/PieceNodeFactory.swift` — replace lines 82-168

All pieces keep the cylindrical base (radius 0.25, height 0.08) for visual consistency. New bodies built from compound SCNShape (UIBezierPath extrusions) and primitives:

**Pawn:** Tapered body (wider at base, narrow at neck) + spherical head. Clean, classic silhouette.

**Rook:** Rectangular tower body tapering slightly inward + crenellated top (3 merlons cut from a wider top block using boolean or overlapping boxes with gaps).

**Knight:** The signature piece. UIBezierPath profile of a horse head (curved neck, pointed ears, muzzle) extruded to 0.12 depth. Mounted on a slightly wider base than other pieces. If bezier extrusion proves too complex, use layered/sculpted approach: elongated capsule for neck, cone for head, small triangles for ears.

**Bishop:** Tapered oval body + diagonal slot cut (thin box subtracted or overlaid with background-colored strip) + small sphere finial on top.

**Queen:** Tall tapered body + crown ring (SCNTorus) with 5-6 small spheres or points arrayed around the top.

**King:** Tallest piece. Tapered body + orb (sphere) + cross on top (two intersecting boxes, taller than current). Clearly distinguishable from queen by height and cross vs crown.

All pieces retain existing PBR materials (white: near-white with cyan emission, black: dark blue-grey with pink emission). Crown/cross keep gold material.

### 2. Move Animation Arc
**File:** `Rendering/ChessScene.swift` — replace line 173

Current: `SCNAction.move(to: targetPos, duration: 0.34)`

New animation sequence (total ~0.5s):
1. **Lift** (0.08s): Ease-out rise to Y+0.6 (knights Y+1.0)
2. **Travel** (0.30s): Ease-in-out horizontal move while maintaining arc height via `SCNAction.customAction` that adds `sin(progress * .pi) * peakHeight` to Y
3. **Land** (0.12s): Ease-in drop to board surface with overshoot — scale Y to 0.92 then spring back to 1.0 over 0.08s

Capture moves: faster overall (0.4s), more aggressive trajectory, lower arc.

Castling: king and rook animate simultaneously, rook with a lower arc.

### 3. Capture Particle Explosions
**File:** `Rendering/ChessScene.swift` — replace lines 235-261

New capture sequence:
1. **Shockwave ring:** SCNTorus at capture square, starts small, expands to 1.5x square size while fading over 0.4s. Team-colored (cyan for white capture, pink for black capture). Additive blend.
2. **Fragment burst:** SCNParticleSystem — 40 particles, lifespan 0.6s, initial velocity 3.0 with spread angle 180, acceleration Y=-8 (gravity), size 0.03-0.06, team-colored emissive material, additive blend. Attached at capture position, auto-removed.
3. **Spark shower:** Second SCNParticleSystem — 80 particles, lifespan 0.3s, smaller (0.01-0.02), higher velocity (5.0), wide spread, white-to-team-color gradient. Creates a "flash" feel.
4. **Camera shake:** 4 rapid position offsets (+-0.04) over 0.2s on the camera node, settling back to original position.
5. **Captured piece:** Rapid shrink to 0 + fade over 0.15s (faster than current 0.2s).

### 4. Check/Checkmate Effects
**File:** `Rendering/ChessScene.swift` — replace lines 268-366

**Check effect (new):**
- Red pulsing ring (SCNTorus, radius 0.4) under the checked king, opacity cycles 0.5-1.0 over 0.5s
- Danger particles: SCNParticleSystem on king, 20 particles/sec, red-orange, floating upward slowly (velocity 0.5, Y acceleration 0.3), lifespan 1.2s, size 0.015. Creates "heat shimmer" effect.
- Board ambient light shifts to warm red tint (blend 30% red into fill light color) during check
- King scale pulse remains (1.0-1.08) but add red emission pulse on king material
- Haptic: `.warning` notification

**Checkmate effect (new):**
- All effects from check are cleared first
- **Camera sweep:** Orbit 45 degrees around the board over 2s while zooming in on the mated king
- **Winner particle shower:** SCNParticleSystem on scene root, 200 particles, winner's team color, falling from Y+8 with slight horizontal spread, lifespan 3s, size 0.02-0.04. Creates confetti/rain effect.
- **Loser dimming:** Losing side's pieces reduce emission to 0 over 1s (glow dies)
- **Light color shift:** Ambient light shifts to winner's color (cyan or pink) over 1s
- **3D text:** SCNText "CHECKMATE" with winner's color material, positioned above board center at Y+2, scales from 0 to 1 with bounce over 0.6s. Auto-removed after 4s with fade.
- **Board edge glow intensifies:** Winner's side aura brightness doubles over 0.5s
- Haptic: `.success` for winner, `.error` for loser (in online/AI context, always from player's perspective)

---

## Tier 2: Polish & Feel

### 5. Selection & Legal Moves
**File:** `Rendering/SelectionHighlighter.swift` — full rewrite

**Selected square:**
- Animated concentric ring (SCNTorus, minor radius 0.015, major radius 0.42) instead of flat plane
- Ring pulses scale 0.95-1.05 over 0.4s
- Team-colored (cyan for white's turn, pink for black's)
- Emissive + additive blend

**Selected piece lift:**
- When selected, piece animates up 0.3 units on Y axis over 0.12s (ease-out)
- Internal glow intensifies to 2x brightness
- On deselection, piece settles back down

**Legal move indicators:**
- Small glowing spheres (radius 0.08) centered on each legal destination square
- Positioned just above board surface (Y=0.12)
- Team-colored, additive blend, subtle pulse (opacity 0.5-0.9 over 0.6s)
- For capture moves: slightly larger sphere (radius 0.11) with a ring around it

### 6. Piece Glow Animation
**File:** `Rendering/PieceNodeFactory.swift` — lines 171-199

Current: static glow sphere inside each piece.

New behavior:
- Gentle opacity pulse: 0.6-1.0 over 2.5s cycle, randomized phase per piece so they don't sync
- Use `SCNAction.repeatForever(SCNAction.sequence([fadeIn, fadeOut]))` with randomized starting delay
- When piece is selected: glow intensifies to opacity 1.5 (over-bright via emission multiplier) and pulse speed doubles
- On capture: glow sphere detaches, expands rapidly to 3x while fading over 0.3s (the "soul escaping" effect), feeds into the capture particle system

### 7. Captured Pieces Display
**File:** `App/GameContainerView.swift` — GameHUDView (lines 80-176)

Replace plain text letters with:
- Unicode chess symbols: ♔♕♖♗♘♙ (white), ♚♛♜♝♞♟ (black)
- Displayed in a horizontal scroll with team color tinting
- Each piece slides in from the right with a 0.3s spring animation when captured
- Material advantage shown as "+N" badge in gold color when one side leads
- Sort order: Q, R, B, N, P (highest value first)

### 8. Promotion UI
**Files:** `App/GameStore.swift`, `App/GameContainerView.swift`, `Rendering/ChessScene.swift`

When a pawn reaches the back rank:
1. GameStore enters `.awaitingPromotion(square:color:move:)` state (new enum case on a published property)
2. In the 3D scene: four piece options (Queen, Rook, Bishop, Knight) rise from the promotion square, arranged in a 2x2 grid offset above the board, each with a glowing selection ring
3. SwiftUI overlay with glass-panel buttons as fallback/alternative (for accessibility)
4. Tapping a piece in 3D or a button in UI completes the promotion
5. Selected piece gets a "chosen" particle burst, others fade away
6. Move is then applied through the normal Rules pipeline

### 9. Background Atmosphere
**File:** `Rendering/ChessScene.swift` — add in setupScene()

Single SCNParticleSystem attached to scene root:
- Birth rate: 8 particles/sec
- Lifespan: 6s
- Size: 0.005-0.01 (tiny)
- Color: white with very low opacity (0.15-0.25)
- Velocity: 0.1 upward with 0.05 horizontal spread
- Emitter shape: large box (12x8x12) encompassing the scene
- Additive blend, no shadows, no lighting
- Creates subtle floating dust motes / light specks for atmosphere
- Very low GPU cost due to tiny particle count and size

---

## Files Modified Summary

| File | Changes |
|------|---------|
| `Rendering/PieceNodeFactory.swift` | Complete piece geometry rewrite + glow animation |
| `Rendering/ChessScene.swift` | Move arc, capture particles, check/checkmate effects, atmosphere, diff rendering |
| `Rendering/ChessSceneViewController.swift` | Render-on-demand |
| `Rendering/SelectionHighlighter.swift` | Full rewrite: rings, dots, piece lift |
| `App/GameStore.swift` | Haptics overhaul, promotion state, sound timing |
| `App/GameContainerView.swift` | Captured pieces display, promotion UI overlay |
| `Engine/GameState.swift` | No changes needed (promotion already in Move struct) |

## Files NOT Modified

- All Engine files (pure logic, already solid)
- Online module (transport layer, unrelated)
- Persistence module (serialization, unrelated)
- Tests (engine tests unaffected; could add rendering smoke tests later)
- DesignSystem.swift (palette already good)
- RootView.swift (layout already good)

## Dependencies

Zero new dependencies. Everything uses:
- SceneKit (geometry, particles, actions, materials)
- UIKit (haptics, bezier paths)
- SwiftUI (captured pieces display, promotion overlay)

## Risk Areas

1. **Piece bezier extrusion** — SCNShape with complex UIBezierPath can be finicky. Fallback: compound primitives.
2. **Particle system performance** — Multiple simultaneous particle systems (atmosphere + capture + check) on older iPhones. Mitigation: low particle counts, short lifespans, auto-removal.
3. **Render-on-demand timing** — Must ensure all animation triggers call `setNeedsDisplay()`. SCNAction-driven animations auto-trigger rendering in SceneKit even with `rendersContinuously = false`, so this should work naturally.
4. **Promotion state management** — New async state in GameStore. Must handle: player deselects, online opponent promotes, AI promotes. AI/online auto-promote to queen (no UI shown).
