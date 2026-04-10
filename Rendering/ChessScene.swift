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
    }

    func setBoard(_ board: Board, animatedMove: Move?, status: GameStatus, checkedKing: PieceColor?) {
        let boardChanged = lastRenderedBoard != board

        if boardChanged {
            if let animatedMove, pieceNodes[animatedMove.from] != nil {
                animate(move: animatedMove, resultingBoard: board)
            } else {
                syncPieces(with: board)
            }
            lastRenderedBoard = board
        }

        updateGameEffects(board: board, status: status, checkedKing: checkedKing)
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
        scene.lightingEnvironment.intensity = 1.25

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
        camera.bloomIntensity = 0.32
        camera.bloomThreshold = 0.4
        camera.bloomBlurRadius = 6
        cameraNode.camera = camera
        cameraNode.position = defaultCameraPosition
        cameraNode.eulerAngles = defaultCameraEuler
        scene.rootNode.addChildNode(cameraNode)

        let keyLight = SCNLight()
        keyLight.type = .omni
        keyLight.color = UIColor(red: 0.82, green: 0.92, blue: 1.0, alpha: 1.0)
        keyLight.intensity = 1180
        keyLight.castsShadow = true
        keyLight.shadowRadius = 3
        keyLight.shadowColor = UIColor.black.withAlphaComponent(0.35)
        keyLightNode.light = keyLight
        keyLightNode.position = SCNVector3(-2.2, 12.8, -6.4)
        scene.rootNode.addChildNode(keyLightNode)

        let fillLight = SCNLight()
        fillLight.type = .ambient
        fillLight.color = UIColor(red: 0.56, green: 0.62, blue: 0.74, alpha: 1.0)
        fillLight.intensity = defaultAmbientIntensity
        fillLightNode.light = fillLight
        scene.rootNode.addChildNode(fillLightNode)

        let rimLight = SCNLight()
        rimLight.type = .omni
        rimLight.color = UIColor(red: 1.0, green: 0.39, blue: 0.86, alpha: 1.0)
        rimLight.intensity = 380
        rimLightNode.light = rimLight
        rimLightNode.position = SCNVector3(2.6, 8.8, 5.8)
        scene.rootNode.addChildNode(rimLightNode)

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

    private func updateGameEffects(board: Board, status: GameStatus, checkedKing: PieceColor?) {
        applyCheckEffect(board: board, status: status, checkedKing: checkedKing)
        applyCheckmateEffect(status: status)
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

        let pulseUp = SCNAction.scale(to: 1.08, duration: 0.42)
        let pulseDown = SCNAction.scale(to: 1.0, duration: 0.42)
        pulseUp.timingMode = .easeInEaseOut
        pulseDown.timingMode = .easeInEaseOut
        kingNode.runAction(.repeatForever(.sequence([pulseUp, pulseDown])), forKey: "checkPulse")

        let auraGeometry = SCNSphere(radius: 0.23)
        let auraMaterial = SCNMaterial()
        auraMaterial.diffuse.contents = UIColor.clear
        auraMaterial.emission.contents = UIColor(red: 1.0, green: 0.22, blue: 0.33, alpha: 0.75)
        auraMaterial.blendMode = .add
        auraMaterial.lightingModel = .constant
        auraGeometry.materials = [auraMaterial]

        let auraNode = SCNNode(geometry: auraGeometry)
        auraNode.name = "checkAura"
        auraNode.position = SCNVector3(0, 0.38, 0)
        auraNode.opacity = 0.58

        let auraUp = SCNAction.fadeOpacity(to: 1.0, duration: 0.42)
        let auraDown = SCNAction.fadeOpacity(to: 0.38, duration: 0.42)
        auraUp.timingMode = .easeInEaseOut
        auraDown.timingMode = .easeInEaseOut
        auraNode.runAction(.repeatForever(.sequence([auraUp, auraDown])))

        kingNode.addChildNode(auraNode)
    }

    private func clearCheckIndicators() {
        guard activeCheckKingSquare != nil else { return }

        pieceNodes.values.forEach {
            $0.removeAction(forKey: "checkPulse")
            $0.childNode(withName: "checkAura", recursively: false)?.removeFromParentNode()
            $0.scale = SCNVector3(1, 1, 1)
        }

        activeCheckKingSquare = nil
    }

    private func applyCheckmateEffect(status: GameStatus) {
        if status == .checkmate || status == .resigned {
            guard !isCheckmateEffectActive else { return }
            isCheckmateEffectActive = true

            cameraNode.removeAction(forKey: "idleDrift")
            let zoom = SCNAction.group([
                .move(to: SCNVector3(0, 10.0, -7.3), duration: 1.8),
                .rotateTo(x: CGFloat(-.pi / 3.45), y: 0, z: 0, duration: 1.8, usesShortestUnitArc: true)
            ])
            zoom.timingMode = .easeInEaseOut
            cameraNode.runAction(zoom, forKey: "checkmateZoom")

            let startIntensity = fillLightNode.light?.intensity ?? defaultAmbientIntensity
            let dimAction = SCNAction.customAction(duration: 1.8) { [weak self] _, elapsed in
                guard let self else { return }
                let progress = min(max(elapsed / 1.8, 0), 1)
                self.fillLightNode.light?.intensity = startIntensity - ((startIntensity - 170) * progress)
            }
            fillLightNode.runAction(dimAction, forKey: "checkmateDim")
            return
        }

        guard isCheckmateEffectActive else { return }
        isCheckmateEffectActive = false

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
