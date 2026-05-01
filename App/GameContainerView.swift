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
            } else if store.isGameOver {
                GameOverOverlay(store: store)
                    .transition(.scale(scale: 0.88).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.78), value: store.pendingPromotion != nil)
        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: store.isGameOver)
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
        VStack(alignment: .leading, spacing: 10) {
            // Turn + status row
            HStack(spacing: 10) {
                // Animated color dot
                Circle()
                    .fill(store.state.turn == .white ? Color.white.opacity(0.92) : DesignSystem.background)
                    .overlay(
                        Circle().stroke(
                            store.state.turn == .white ? DesignSystem.neonBlue : DesignSystem.glowPink,
                            lineWidth: 2
                        )
                    )
                    .frame(width: 13, height: 13)
                    .shadow(
                        color: (store.state.turn == .white ? DesignSystem.neonBlue : DesignSystem.glowPink).opacity(0.8),
                        radius: 5
                    )
                    .animation(.easeInOut(duration: 0.25), value: store.state.turn)

                Text(store.state.turn == .white ? "White to move" : "Black to move")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(DesignSystem.textPrimary)
                    .animation(.easeInOut(duration: 0.2), value: store.state.turn)

                Spacer()

                statusBadge
            }

            if store.mode == .online {
                Text(store.isLocalPlayersTurn ? "Your move" : "Waiting for opponent…")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(store.isLocalPlayersTurn ? DesignSystem.neonBlue : DesignSystem.textSecondary)
                    .transition(.opacity)
            }

            Rectangle()
                .fill(Color.white.opacity(0.07))
                .frame(height: 1)

            capturedRow(capturingColor: .white)
            capturedRow(capturingColor: .black)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassPanel(cornerRadius: 18)
    }

    @ViewBuilder
    private var statusBadge: some View {
        let text = badgeText
        if !text.isEmpty {
            Text(text)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(statusColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(statusColor.opacity(0.14))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(statusColor.opacity(0.35), lineWidth: 1))
                .transition(.scale.combined(with: .opacity))
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: store.state.status)
        }
    }

    private var badgeText: String {
        switch store.state.status {
        case .ongoing:    return ""
        case .check:      return "CHECK"
        case .checkmate:  return "CHECKMATE"
        case .stalemate:  return "STALEMATE"
        case .fiftyMoveRule, .insufficientMaterial, .threefoldRepetition: return "DRAW"
        case .resigned:   return "RESIGNED"
        }
    }

    private var statusColor: Color {
        switch store.state.status {
        case .ongoing:    return DesignSystem.textSecondary
        case .check:      return DesignSystem.glowPink
        case .checkmate, .resigned: return DesignSystem.gold
        default:          return DesignSystem.accentPurple
        }
    }

    @ViewBuilder
    private func capturedRow(capturingColor: PieceColor) -> some View {
        let pieces = capturingColor == .white ? store.state.capturedByWhite : store.state.capturedByBlack
        let pieceColor: PieceColor = capturingColor == .white ? .black : .white
        let accent = capturingColor == .white ? DesignSystem.neonBlue : DesignSystem.glowPink
        let adv = advantage(for: capturingColor)

        HStack(spacing: 3) {
            Circle()
                .fill(capturingColor == .white ? Color.white.opacity(0.88) : DesignSystem.background)
                .overlay(Circle().stroke(accent.opacity(0.55), lineWidth: 1))
                .frame(width: 8, height: 8)

            let sorted = pieces.sorted { materialValue($0) > materialValue($1) }
            ForEach(Array(sorted.enumerated()), id: \.offset) { _, type in
                Text(unicodeSymbol(for: type, color: pieceColor))
                    .font(.system(size: 15))
                    .transition(.scale.combined(with: .opacity))
            }

            if pieces.isEmpty {
                Text("—")
                    .font(.system(size: 12))
                    .foregroundStyle(DesignSystem.textSecondary.opacity(0.35))
            }

            if adv > 0 {
                Text("+\(adv)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(accent.opacity(0.12))
                    .clipShape(Capsule())
            }

            Spacer()
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.7), value: pieces.count)
    }

    private func advantage(for capturingColor: PieceColor) -> Int {
        let mine = capturingColor == .white ? store.state.capturedByWhite : store.state.capturedByBlack
        let theirs = capturingColor == .white ? store.state.capturedByBlack : store.state.capturedByWhite
        let myScore = mine.reduce(0) { $0 + materialValue($1) }
        let theirScore = theirs.reduce(0) { $0 + materialValue($1) }
        return max(0, myScore - theirScore)
    }

    private func materialValue(_ type: PieceType) -> Int {
        switch type {
        case .queen: return 9; case .rook: return 5
        case .bishop: return 3; case .knight: return 3
        case .pawn: return 1; case .king: return 0
        }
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

private struct GameOverOverlay: View {
    @ObservedObject var store: GameStore

    var body: some View {
        VStack(spacing: 18) {
            Text(iconText)
                .font(.system(size: 56))

            Text(titleText)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(titleColor)
                .multilineTextAlignment(.center)

            Text(subtitleText)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(DesignSystem.textSecondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 10) {
                if store.mode != .online {
                    Button("Play Again") {
                        store.startNewGame(mode: store.mode)
                    }
                    .buttonStyle(NeonButtonStyle(accent: DesignSystem.neonBlue))
                }

                Button("New Hot-Seat") {
                    store.startNewGame(mode: .hotSeat)
                }
                .buttonStyle(NeonButtonStyle(accent: DesignSystem.accentPurple))
            }
            .padding(.top, 4)
        }
        .padding(30)
        .frame(maxWidth: 300)
        .glassPanel(cornerRadius: 26)
        .shadow(color: titleColor.opacity(0.28), radius: 36, x: 0, y: 8)
    }

    private var iconText: String {
        switch store.state.status {
        case .checkmate, .resigned: return "♟"
        default: return "🤝"
        }
    }

    private var titleText: String {
        switch store.state.status {
        case .checkmate, .resigned:
            let winner = store.state.winner == .white ? "White" : "Black"
            return "\(winner) Wins"
        case .stalemate: return "Stalemate"
        case .fiftyMoveRule, .insufficientMaterial, .threefoldRepetition: return "Draw"
        default: return ""
        }
    }

    private var subtitleText: String {
        switch store.state.status {
        case .checkmate: return "by checkmate"
        case .resigned: return "by resignation"
        case .stalemate: return "No legal moves remaining"
        case .fiftyMoveRule: return "50-move rule"
        case .insufficientMaterial: return "Insufficient material"
        case .threefoldRepetition: return "Threefold repetition"
        default: return ""
        }
    }

    private var titleColor: Color {
        switch store.state.status {
        case .checkmate, .resigned: return DesignSystem.gold
        default: return DesignSystem.accentPurple
        }
    }
}

struct MoveHistoryView: View {
    @ObservedObject var store: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Moves")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(DesignSystem.textPrimary)

            if store.moveHistory.isEmpty {
                Text("No moves yet")
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundStyle(DesignSystem.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(movePairs, id: \.number) { pair in
                                HStack(spacing: 0) {
                                    Text("\(pair.number).")
                                        .frame(width: 32, alignment: .leading)
                                        .foregroundStyle(DesignSystem.textSecondary)

                                    Text(pair.white ?? "")
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .foregroundStyle(DesignSystem.neonBlue)

                                    Text(pair.black ?? "…")
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .foregroundStyle(DesignSystem.glowPink)
                                }
                                .font(.system(size: 14, weight: .medium, design: .monospaced))
                                .padding(.vertical, 2)
                                .padding(.horizontal, 6)
                                .background(pair.number % 2 == 0 ? Color.white.opacity(0.04) : Color.clear)
                                .cornerRadius(4)
                                .id(pair.number)
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                    .frame(maxHeight: 200)
                    .onChange(of: store.moveHistory.count) { _, _ in
                        if let last = movePairs.last {
                            withAnimation { proxy.scrollTo(last.number, anchor: .bottom) }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassPanel(cornerRadius: 18)
    }

    private struct MovePair {
        let number: Int
        let white: String?
        let black: String?
    }

    private var movePairs: [MovePair] {
        var result: [MovePair] = []
        var i = 0
        while i < store.moveHistory.count {
            let w = store.moveHistory[i]
            let b = i + 1 < store.moveHistory.count ? store.moveHistory[i + 1] : nil
            result.append(MovePair(number: w.moveNumber, white: w.notation, black: b?.notation))
            i += 2
        }
        return result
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
