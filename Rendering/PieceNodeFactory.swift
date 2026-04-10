import Foundation
import SceneKit
import UIKit

enum PieceNodeFactory {
    private static var prototypeCache: [String: SCNNode] = [:]

    private static let whiteMaterial: SCNMaterial = {
        let material = SCNMaterial()
        material.diffuse.contents = UIColor(red: 0.92, green: 0.95, blue: 1.0, alpha: 1.0)
        material.emission.contents = UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 0.15)
        material.specular.contents = UIColor.white
        material.reflective.contents = UIColor.white
        material.reflective.intensity = 0.82
        material.transparent.contents = UIColor.white.withAlphaComponent(0.90)
        material.transparency = 0.90
        material.metalness.contents = 0.04
        material.roughness.contents = 0.12
        material.fresnelExponent = 1.6
        material.lightingModel = .physicallyBased
        return material
    }()

    private static let blackMaterial: SCNMaterial = {
        let material = SCNMaterial()
        material.diffuse.contents = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
        material.emission.contents = UIColor(red: 1.00, green: 0.31, blue: 0.85, alpha: 0.12)
        material.specular.contents = UIColor.white
        material.reflective.contents = UIColor.white
        material.reflective.intensity = 0.74
        material.transparent.contents = UIColor.white.withAlphaComponent(0.94)
        material.transparency = 0.94
        material.metalness.contents = 0.08
        material.roughness.contents = 0.16
        material.fresnelExponent = 1.6
        material.lightingModel = .physicallyBased
        return material
    }()

    private static let crownMaterial: SCNMaterial = {
        let material = SCNMaterial()
        material.diffuse.contents = UIColor(red: 0.78, green: 0.63, blue: 0.36, alpha: 1.0)
        material.emission.contents = UIColor(red: 0.78, green: 0.63, blue: 0.36, alpha: 0.16)
        material.specular.contents = UIColor.white
        material.reflective.contents = UIColor.white
        material.reflective.intensity = 0.40
        material.metalness.contents = 0.72
        material.roughness.contents = 0.24
        material.lightingModel = .physicallyBased
        return material
    }()

    static func clearCache() {
        prototypeCache.removeAll()
    }

    static func makeNode(for piece: Piece, square: Square) -> SCNNode {
        let key = "\(piece.color.rawValue)_\(piece.type.rawValue)"
        let prototype = prototypeCache[key] ?? {
            let created = buildPrototype(for: piece)
            prototypeCache[key] = created
            return created
        }()

        let node = prototype.clone()
        node.name = InputMapper.pieceNodeName(for: piece, square: square)
        node.castsShadow = true
        return node
    }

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

    private static func buildPrototype(for piece: Piece) -> SCNNode {
        let root = SCNNode()

        let base = SCNCylinder(radius: 0.25, height: 0.08)
        base.materials = [material(for: piece.color)]
        let baseNode = SCNNode(geometry: base)
        baseNode.position.y = 0.04
        root.addChildNode(baseNode)

        switch piece.type {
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

        case .knight:
            // Neck — angled cylinder
            let neck = SCNCylinder(radius: 0.11, height: 0.28)
            neck.materials = [material(for: piece.color)]
            let neckNode = SCNNode(geometry: neck)
            neckNode.position = SCNVector3(0, 0.24, -0.04)
            neckNode.eulerAngles.z = -0.25
            root.addChildNode(neckNode)

            // Head — elongated capsule, tilted forward
            let head = SCNCapsule(capRadius: 0.09, height: 0.26)
            head.materials = [material(for: piece.color)]
            let headNode = SCNNode(geometry: head)
            headNode.position = SCNVector3(0, 0.44, -0.10)
            headNode.eulerAngles.z = 0.45
            root.addChildNode(headNode)

            // Muzzle — small capsule extending forward-down
            let muzzle = SCNCapsule(capRadius: 0.055, height: 0.14)
            muzzle.materials = [material(for: piece.color)]
            let muzzleNode = SCNNode(geometry: muzzle)
            muzzleNode.position = SCNVector3(0, 0.42, -0.20)
            muzzleNode.eulerAngles.z = 1.1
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
        }

        addInternalGlow(to: root, for: piece)

        return root
    }

    private static func addInternalGlow(to node: SCNNode, for piece: Piece) {
        let glowSphere = SCNSphere(radius: 0.065)
        let glowMaterial = SCNMaterial()
        let glowColor = piece.color == .white
            ? UIColor(red: 0.00, green: 0.83, blue: 1.00, alpha: 1.0)
            : UIColor(red: 1.00, green: 0.31, blue: 0.85, alpha: 1.0)
        glowMaterial.diffuse.contents = UIColor.clear
        glowMaterial.emission.contents = glowColor.withAlphaComponent(0.55)
        glowMaterial.lightingModel = .constant
        glowMaterial.blendMode = .add
        glowMaterial.isDoubleSided = true
        glowSphere.materials = [glowMaterial]

        let glowNode = SCNNode(geometry: glowSphere)
        // Position glow at ~40% of piece height so it sits naturally inside each piece
        let glowY: Float
        switch piece.type {
        case .pawn:   glowY = 0.30
        case .rook:   glowY = 0.32
        case .knight: glowY = 0.36
        case .bishop: glowY = 0.40
        case .queen:  glowY = 0.45
        case .king:   glowY = 0.50
        }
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
    }

    private static func material(for color: PieceColor) -> SCNMaterial {
        color == .white ? whiteMaterial : blackMaterial
    }
}
