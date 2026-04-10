import SwiftUI
import UIKit

struct GameContainerView: View {
    @ObservedObject var store: GameStore
    let showHUDBelowBoard: Bool

    var body: some View {
        GeometryReader { geometry in
            let horizontalPadding = max(12, geometry.size.width * 0.035)
            let verticalPadding = max(12, geometry.size.height * 0.025)
            let verticalSpacing = max(14, geometry.size.height * 0.024)
            let boardHeightRatio = showHUDBelowBoard ? 0.68 : 0.92

            let boardSide = max(
                180,
                min(
                    geometry.size.width - (horizontalPadding * 2),
                    geometry.size.height * boardHeightRatio
                )
            )

            VStack(spacing: verticalSpacing) {
                boardContainer(boardSide: boardSide)

                if showHUDBelowBoard {
                    GameHUDView(store: store)
                }

                Button("Deselect") {
                    store.deselect()
                }
                .keyboardShortcut(.cancelAction)
                .opacity(0.001)
                .frame(width: 1, height: 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
        }
        .background(FuturisticBackground())
    }

    @ViewBuilder
    private func boardContainer(boardSide: CGFloat) -> some View {
        let cornerRadius = max(16, boardSide * 0.045)

        ZStack {
            ChessSceneContainer(store: store)
                .frame(width: boardSide, height: boardSide)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: max(1.0, boardSide * 0.003))
                        .allowsHitTesting(false)
                }

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            DesignSystem.neonBlue.opacity(0.45),
                            DesignSystem.accentPurple.opacity(0.30),
                            DesignSystem.glowPink.opacity(0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(1.6, boardSide * 0.004)
                )
                .blur(radius: 1.0)
                .allowsHitTesting(false)
        }
        .padding(10)
        .glassPanel(cornerRadius: cornerRadius + 8)
        .shadow(color: DesignSystem.neonBlue.opacity(0.18), radius: 30, x: 0, y: 12)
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
    }
}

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

struct GameHUDView: View {
    @ObservedObject var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Status")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(DesignSystem.textPrimary)

            Text("Turn: \(store.state.turn == .white ? "White" : "Black")")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(DesignSystem.textPrimary)

            Text(statusText)
                .font(.system(size: DesignSystem.minimumBodyFont, weight: .medium, design: .rounded))
                .foregroundStyle(statusColor)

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

            if store.mode == .online {
                Text(store.isLocalPlayersTurn ? "Your move" : "Opponent move")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(DesignSystem.neonBlue)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassPanel(cornerRadius: 18)
    }

    private var statusText: String {
        switch store.state.status {
        case .ongoing:
            return "Game in progress"
        case .check:
            guard let checked = store.state.checkedKing else {
                return "Check"
            }
            return "\(checked == .white ? "White" : "Black") is in check"
        case .checkmate:
            if let winner = store.state.winner {
                return "Checkmate. \(winner == .white ? "White" : "Black") wins"
            }
            return "Checkmate"
        case .stalemate:
            return "Stalemate — draw"
        case .fiftyMoveRule:
            return "Draw — 50-move rule"
        case .insufficientMaterial:
            return "Draw — insufficient material"
        case .threefoldRepetition:
            return "Draw — threefold repetition"
        case .resigned:
            if let winner = store.state.winner {
                return "\(winner == .white ? "White" : "Black") wins by resignation"
            }
            return "Resigned"
        }
    }

    private var statusColor: Color {
        switch store.state.status {
        case .ongoing:
            return DesignSystem.textSecondary
        case .check:
            return DesignSystem.glowPink
        case .checkmate, .resigned:
            return DesignSystem.gold
        case .stalemate, .fiftyMoveRule, .insufficientMaterial, .threefoldRepetition:
            return DesignSystem.accentPurple
        }
    }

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

    private func unicodeSymbol(for type: PieceType, color: PieceColor) -> String {
        switch (type, color) {
        case (.king, .white):   return "\u{2654}"
        case (.queen, .white):  return "\u{2655}"
        case (.rook, .white):   return "\u{2656}"
        case (.bishop, .white): return "\u{2657}"
        case (.knight, .white): return "\u{2658}"
        case (.pawn, .white):   return "\u{2659}"
        case (.king, .black):   return "\u{265A}"
        case (.queen, .black):  return "\u{265B}"
        case (.rook, .black):   return "\u{265C}"
        case (.bishop, .black): return "\u{265D}"
        case (.knight, .black): return "\u{265E}"
        case (.pawn, .black):   return "\u{265F}"
        }
    }
}

private struct ChessSceneContainer: UIViewControllerRepresentable {
    @ObservedObject var store: GameStore

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIViewController(context: Context) -> ChessSceneViewController {
        let controller = ChessSceneViewController()
        controller.onSquareTapped = { square in
            Task { @MainActor in
                store.tap(square: square)
            }
        }
        controller.onSquareHovered = { square in
            Task { @MainActor in
                store.hover(square: square)
            }
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: ChessSceneViewController, context: Context) {
        uiViewController.onSquareTapped = { square in
            Task { @MainActor in
                store.tap(square: square)
            }
        }
        uiViewController.onSquareHovered = { square in
            Task { @MainActor in
                store.hover(square: square)
            }
        }

        let animatedMove: Move?
        if let animation = store.moveAnimation,
           context.coordinator.lastRenderedMoveSequence != animation.sequence {
            animatedMove = animation.move
            context.coordinator.lastRenderedMoveSequence = animation.sequence
        } else {
            animatedMove = nil
        }

        let perspectiveColor: PieceColor
        switch store.mode {
        case .hotSeat:
            perspectiveColor = store.state.turn
        case .localAI:
            perspectiveColor = .white
        case .online:
            perspectiveColor = store.localOnlineColor
        }

        uiViewController.render(
            state: store.state,
            animatedMove: animatedMove,
            selectedSquare: store.selectedSquare,
            legalSquares: store.legalTargetSquares,
            hoveredSquare: store.hoveredSquare,
            perspective: perspectiveColor
        )
    }

    final class Coordinator {
        var lastRenderedMoveSequence = -1
    }
}
