import Foundation
import SceneKit
import UIKit

final class ChessScene {
    let scene: SCNScene

    private let boardRoot = SCNNode()
    private let piecesRoot = SCNNode()
    private let highlighter: SelectionHighlighter
    private let cameraNode = SCNNode()
    private let keyLightNode = SCNNode()
    private let fillLightNode = SCNNode()
    private let rimLightNode = SCNNode()

    private var currentPerspective: PieceColor = .white

    private var pieceNodes: [Square: SCNNode] = [:]
    private var isCheckmateEffectActive = false
    private var activeCheckKingSquare: Square?
    private var lastRenderedBoard: Board?

    private let defaultCameraPosition = SCNVector3(0, 10.8, -9.1)
    private let defaultCameraEuler = SCNVector3(-.pi / 3.1, 0, 0)
    private let defaultAmbientIntensity: CGFloat = 340

    init() {
        scene = SCNScene()
        highlighter = SelectionHighlighter(squareSize: BoardNodeFactory.squareSize)
        setupScene()

        highlighter.onPieceLift = { [weak self] square, isLifted in
            guard let self, let node = self.pieceNodes[square] else { return }
            let liftY: Float = isLifted ? 0.3 : 0
            let pieceType: PieceType = {
                guard let name = node.name else { return .pawn }
                let parts = name.split(separator: "_")
                guard parts.count >= 3 else { return .pawn }
                return PieceType(rawValue: String(parts[2])) ?? .pawn
            }()
            let targetY = self.position(for: square, pieceType: pieceType).y + liftY
            let action = SCNAction.move(to: SCNVector3(node.position.x, targetY, node.position.z), duration: 0.12)
            action.timingMode = .easeOut
            node.runAction(action, forKey: "pieceLift")
        }
    }

    func setBoard(_ board: Board, animatedMove: Move?, status: GameStatus, checkedKing: PieceColor?, winner: PieceColor? = nil) {
        let boardChanged = lastRenderedBoard != board

        if boardChanged {
            if let animatedMove, pieceNodes[animatedMove.from] != nil {
                animate(move: animatedMove, resultingBoard: board)
            } else {
                syncPieces(with: board)
            }
            lastRenderedBoard = board
        }

        updateGameEffects(board: board, status: status, checkedKing: checkedKing, winner: winner)
    }

    func updateHighlights(selected: Square?, legal: [Square], hovered: Square?) {
        highlighter.update(selected: selected, legal: legal, hovered: hovered)
    }

    func applyPerspective(for color: PieceColor) {
        guard color != currentPerspective else { return }
        currentPerspective = color

        let angle: CGFloat = color == .white ? 0 : .pi
        rotateNode(boardRoot, to: angle)
        rotateNode(piecesRoot, to: angle)
        rotateNode(highlighter.rootNode, to: angle)
    }

    private func setupScene() {
        scene.background.contents = UIColor(red: 0.02, green: 0.03, blue: 0.05, alpha: 1.0)
        scene.lightingEnvironment.contents = makeEnvironmentTexture()
        scene.lightingEnvironment.intensity = 1.55

        let boardNode = BoardNodeFactory.makeBoardNode()
        boardRoot.addChildNode(boardNode)
        scene.rootNode.addChildNode(boardRoot)
        scene.rootNode.addChildNode(piecesRoot)
        scene.rootNode.addChildNode(highlighter.rootNode)

        let camera = SCNCamera()
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = true
        camera.zNear = 0.1
        camera.zFar = 120
        camera.bloomIntensity = 0.45
        camera.bloomThreshold = 0.36
        camera.bloomBlurRadius = 9
        cameraNode.camera = camera
        cameraNode.position = defaultCameraPosition
        cameraNode.eulerAngles = defaultCameraEuler
        scene.rootNode.addChildNode(cameraNode)

        let keyLight = SCNLight()
        keyLight.type = .omni
        keyLight.color = UIColor(red: 0.80, green: 0.92, blue: 1.0, alpha: 1.0)
        keyLight.intensity = 1350
        keyLight.castsShadow = true
        keyLight.shadowRadius = 4
        keyLight.shadowColor = UIColor.black.withAlphaComponent(0.45)
        keyLight.shadowSampleCount = 8
        keyLightNode.light = keyLight
        keyLightNode.position = SCNVector3(-2.2, 12.8, -6.4)
        scene.rootNode.addChildNode(keyLightNode)

        let fillLight = SCNLight()
        fillLight.type = .ambient
        fillLight.color = UIColor(red: 0.50, green: 0.56, blue: 0.72, alpha: 1.0)
        fillLight.intensity = defaultAmbientIntensity
        fillLightNode.light = fillLight
        scene.rootNode.addChildNode(fillLightNode)

        // Warm under-bounce — adds depth and separates pieces from board
        let underLightNode = SCNNode()
        let underLight = SCNLight()
        underLight.type = .omni
        underLight.color = UIColor(red: 0.60, green: 0.45, blue: 1.00, alpha: 1.0)
        underLight.intensity = 260
        underLightNode.light = underLight
        underLightNode.position = SCNVector3(0, -3.0, 0)
        scene.rootNode.addChildNode(underLightNode)

        let rimLight = SCNLight()
        rimLight.type = .omni
        rimLight.color = UIColor(red: 1.0, green: 0.35, blue: 0.85, alpha: 1.0)
        rimLight.intensity = 680
        rimLightNode.light = rimLight
        rimLightNode.position = SCNVector3(3.2, 9.5, 6.4)
        scene.rootNode.addChildNode(rimLightNode)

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

        startCameraIdleMotion()
    }

    private func rotateNode(_ node: SCNNode, to angle: CGFloat) {
        let rotate = SCNAction.rotateTo(x: 0, y: angle, z: 0, duration: 0.45, usesShortestUnitArc: true)
        rotate.timingMode = .easeInEaseOut
        node.runAction(rotate, forKey: "perspectiveRotate")
    }

    private func startCameraIdleMotion() {
        let driftA = SCNAction.group([
            .moveBy(x: 0.12, y: 0.08, z: 0.16, duration: 4.4),
            .rotateBy(x: 0.010, y: -0.008, z: 0.0, duration: 4.4)
        ])
        let driftB = SCNAction.group([
            .moveBy(x: -0.12, y: -0.08, z: -0.16, duration: 4.4),
            .rotateBy(x: -0.010, y: 0.008, z: 0.0, duration: 4.4)
        ])
        driftA.timingMode = .easeInEaseOut
        driftB.timingMode = .easeInEaseOut
        cameraNode.runAction(.repeatForever(.sequence([driftA, driftB])), forKey: "idleDrift")
    }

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

    private func animate(move: Move, resultingBoard: Board) {
        guard let movingNode = pieceNodes.removeValue(forKey: move.from) else {
            syncPieces(with: resultingBoard)
            return
        }

        if move.isEnPassant,
           let capturedSquare = Square(file: move.to.file, rank: move.from.rank),
           let capturedNode = pieceNodes.removeValue(forKey: capturedSquare) {
            removeNodeWithBurst(capturedNode)
        } else if let capturedNode = pieceNodes.removeValue(forKey: move.to) {
            removeNodeWithBurst(capturedNode)
        }

        if move.isCastling {
            animateCastlingRook(for: move)
        }

        if let destinationPiece = resultingBoard.piece(at: move.to) {
            let destination = position(for: move.to, pieceType: destinationPiece.type)
            let isCapture = move.isEnPassant || (lastRenderedBoard?.piece(at: move.to) != nil)
            attachMoveTrail(to: movingNode, duration: isCapture ? 0.40 : 0.50)
            arcMove(node: movingNode, to: destination, isKnight: destinationPiece.type == .knight, isCapture: isCapture)
        }

        pieceNodes[move.to] = movingNode

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
            self?.syncPieces(with: resultingBoard)
        }
    }

    private func animateCastlingRook(for move: Move) {
        let homeRank = move.from.rank

        if move.to.file == 6 {
            let rookFrom = Square(file: 7, rank: homeRank)!
            let rookTo = Square(file: 5, rank: homeRank)!
            animateRook(from: rookFrom, to: rookTo)
        } else if move.to.file == 2 {
            let rookFrom = Square(file: 0, rank: homeRank)!
            let rookTo = Square(file: 3, rank: homeRank)!
            animateRook(from: rookFrom, to: rookTo)
        }
    }

    private func animateRook(from: Square, to: Square) {
        guard let rookNode = pieceNodes.removeValue(forKey: from) else {
            return
        }

        let destination = SCNVector3(Float(to.file) - 3.5, rookNode.position.y, Float(to.rank) - 3.5)
        attachMoveTrail(to: rookNode, duration: 0.35)
        arcMove(node: rookNode, to: destination, isKnight: false, isCapture: false)
        pieceNodes[to] = rookNode
    }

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

        // Phase 3: Land with squash-stretch bounce
        let landSnap = SCNAction.move(to: destination, duration: landDuration * 0.3)
        landSnap.timingMode = .easeIn

        let squash = SCNAction.customAction(duration: landDuration * 0.4) { node, elapsed in
            let progress = Float(elapsed / (landDuration * 0.4))
            let yScale = 1.0 - 0.08 * progress
            node.scale = SCNVector3(1, yScale, 1)
        }
        let stretch = SCNAction.customAction(duration: landDuration * 0.6) { node, elapsed in
            let progress = Float(elapsed / (landDuration * 0.6))
            let yScale = 0.92 + 0.08 * progress
            node.scale = SCNVector3(1, yScale, 1)
        }

        let landGroup = SCNAction.group([landSnap, .sequence([squash, stretch])])

        node.runAction(.sequence([lift, travel, landGroup]))
    }

    private func attachMoveTrail(to node: SCNNode, duration: TimeInterval) {
        let trail = SCNParticleSystem()
        trail.birthRate = 260
        trail.particleLifeSpan = 0.24
        trail.particleLifeSpanVariation = 0.08
        trail.particleSize = 0.016
        trail.particleColor = UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 0.78)
        trail.particleVelocity = 0.12
        trail.particleVelocityVariation = 0.08
        trail.emitterShape = SCNSphere(radius: 0.02)
        trail.spreadingAngle = 36
        trail.isAffectedByGravity = false
        trail.blendMode = .additive
        trail.isLightingEnabled = false
        trail.emissionDuration = duration
        trail.loops = false

        node.addParticleSystem(trail)
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.35) { [weak node] in
            node?.removeParticleSystem(trail)
        }
    }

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

    private func removeNodeWithBurst(_ node: SCNNode) {
        let capturePos = node.position
        let isWhiteCapture = node.name?.contains("black") ?? false
        let teamColor = isWhiteCapture
            ? UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 1.0)
            : UIColor(red: 1.00, green: 0.31, blue: 0.85, alpha: 1.0)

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

    private func updateGameEffects(board: Board, status: GameStatus, checkedKing: PieceColor?, winner: PieceColor?) {
        applyCheckEffect(board: board, status: status, checkedKing: checkedKing)
        applyCheckmateEffect(status: status, winner: winner)
    }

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
        fillLightNode.light?.color = UIColor(red: 0.50, green: 0.56, blue: 0.72, alpha: 1.0)

        activeCheckKingSquare = nil
    }

    private func applyCheckmateEffect(status: GameStatus, winner: PieceColor?) {
        if status == .checkmate || status == .resigned {
            guard !isCheckmateEffectActive else { return }
            isCheckmateEffectActive = true

            clearCheckIndicators()

            let winnerColor = winner == .black
                ? UIColor(red: 1.00, green: 0.31, blue: 0.85, alpha: 1.0)
                : UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 1.0)

            // Camera sweep — orbit 30 degrees while zooming in
            cameraNode.removeAction(forKey: "idleDrift")
            let sweep = SCNAction.group([
                .move(to: SCNVector3(2.5, 9.5, -7.0), duration: 2.0),
                .rotateTo(x: CGFloat(-Double.pi / 3.2), y: CGFloat(Double.pi / 8), z: 0, duration: 2.0, usesShortestUnitArc: true)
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
            confetti.loops = false
            confetti.emissionDuration = 5.0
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
                guard textNode.parent != nil else { return }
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
        fillLightNode.light?.color = UIColor(red: 0.50, green: 0.56, blue: 0.72, alpha: 1.0)
    }

    private func kingSquare(for color: PieceColor, in board: Board) -> Square? {
        board.allPieces().first(where: { _, piece in
            piece.type == .king && piece.color == color
        })?.0
    }

    private func position(for square: Square, pieceType: PieceType) -> SCNVector3 {
        let x = Float(square.file) - 3.5
        let y = BoardNodeFactory.boardThickness / 2 + PieceNodeFactory.height(for: pieceType) / 2 + 0.01
        let z = Float(square.rank) - 3.5
        return SCNVector3(x, y, z)
    }

    private func makeEnvironmentTexture() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { context in
            let cgContext = context.cgContext
            let colors = [
                UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 0.30).cgColor,
                UIColor(red: 0.48, green: 0.38, blue: 1.00, alpha: 0.22).cgColor,
                UIColor(red: 0.04, green: 0.05, blue: 0.08, alpha: 1.0).cgColor
            ] as CFArray
            let locations: [CGFloat] = [0, 0.45, 1]

            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) else {
                return
            }

            let center = CGPoint(x: size.width * 0.75, y: size.height * 0.22)
            cgContext.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: size.width,
                options: .drawsAfterEndLocation
            )

            let centerTwo = CGPoint(x: size.width * 0.22, y: size.height * 0.82)
            let accentColors = [
                UIColor(red: 1.00, green: 0.31, blue: 0.85, alpha: 0.20).cgColor,
                UIColor.clear.cgColor
            ] as CFArray
            if let accentGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: accentColors, locations: [0, 1]) {
                cgContext.drawRadialGradient(
                    accentGradient,
                    startCenter: centerTwo,
                    startRadius: 0,
                    endCenter: centerTwo,
                    endRadius: size.width * 0.75,
                    options: .drawsAfterEndLocation
                )
            }
        }
    }
}
