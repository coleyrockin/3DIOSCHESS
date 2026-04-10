import Foundation
import SceneKit
import UIKit

final class SelectionHighlighter {
    let rootNode = SCNNode()

    private let squareSize: Float
    private var overlayNodes: [Square: SCNNode] = [:]
    private var lastSelected: Square?

    // Track piece lift state
    var onPieceLift: ((Square, Bool) -> Void)?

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
                let node = overlayNodes[square] ?? makeDotNode(for: square)
                overlayNodes[square] = node
                applyHoveredStyle(to: node)
            } else if isLegal {
                let node = overlayNodes[square] ?? makeDotNode(for: square)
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

    private func makeDotNode(for square: Square) -> SCNNode {
        let sphere = SCNSphere(radius: 0.08)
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
