import Foundation

final class ChessAI {
    let maxDepth: Int

    init(maxDepth: Int = 2) {
        self.maxDepth = max(1, maxDepth)
    }

    func bestMove(in state: GameState) -> Move? {
        let legalMoves = Rules.allLegalMoves(in: state)
        guard !legalMoves.isEmpty else {
            return nil
        }

        let ordered = orderMoves(legalMoves, in: state)
        let maximizingColor = state.turn
        var bestScore = Int.min
        var bestMove: Move?
        var alpha = Int.min / 2
        let beta = Int.max / 2

        for move in ordered {
            var next = state
            guard Rules.makeMove(move, in: &next) else {
                continue
            }

            let score = minimax(
                state: next,
                depth: maxDepth - 1,
                maximizingColor: maximizingColor,
                alpha: alpha,
                beta: beta
            )

            if score > bestScore {
                bestScore = score
                bestMove = move
            }
            alpha = max(alpha, score)
        }

        return bestMove
    }

    private static let mvvLvaVictim: [PieceType: Int] = [
        .queen: 50, .rook: 40, .bishop: 30, .knight: 30, .pawn: 10, .king: 0,
    ]

    private static let mvvLvaAttacker: [PieceType: Int] = [
        .pawn: 6, .knight: 5, .bishop: 4, .rook: 3, .queen: 2, .king: 1,
    ]

    private func orderMoves(_ moves: [Move], in state: GameState) -> [Move] {
        moves.sorted { lhs, rhs in
            moveOrderScore(lhs, in: state) > moveOrderScore(rhs, in: state)
        }
    }

    private func moveOrderScore(_ move: Move, in state: GameState) -> Int {
        var score = 0

        if let captured = state.board.piece(at: move.to) {
            let victimValue = ChessAI.mvvLvaVictim[captured.type] ?? 0
            let attackerBonus: Int
            if let attacker = state.board.piece(at: move.from) {
                attackerBonus = ChessAI.mvvLvaAttacker[attacker.type] ?? 0
            } else {
                attackerBonus = 0
            }
            score += 1000 + victimValue * 10 + attackerBonus
        }

        if move.isEnPassant {
            score += 1050
        }

        if move.promotion != nil {
            score += 900
        }

        return score
    }

    private func minimax(
        state: GameState,
        depth: Int,
        maximizingColor: PieceColor,
        alpha: Int,
        beta: Int
    ) -> Int {
        if depth == 0 || isTerminal(state.status) {
            return Evaluator.evaluate(state, perspective: maximizingColor)
        }

        let legalMoves = Rules.allLegalMoves(in: state)
        if legalMoves.isEmpty {
            return Evaluator.evaluate(state, perspective: maximizingColor)
        }

        let ordered = orderMoves(legalMoves, in: state)
        var alpha = alpha
        var beta = beta

        if state.turn == maximizingColor {
            var best = Int.min
            for move in ordered {
                var next = state
                guard Rules.makeMove(move, in: &next) else { continue }
                let score = minimax(
                    state: next, depth: depth - 1,
                    maximizingColor: maximizingColor, alpha: alpha, beta: beta
                )
                best = max(best, score)
                alpha = max(alpha, score)
                if beta <= alpha { break }
            }
            return best
        }

        var best = Int.max
        for move in ordered {
            var next = state
            guard Rules.makeMove(move, in: &next) else { continue }
            let score = minimax(
                state: next, depth: depth - 1,
                maximizingColor: maximizingColor, alpha: alpha, beta: beta
            )
            best = min(best, score)
            beta = min(beta, score)
            if beta <= alpha { break }
        }
        return best
    }

    private func isTerminal(_ status: GameStatus) -> Bool {
        switch status {
        case .checkmate, .stalemate, .fiftyMoveRule,
             .insufficientMaterial, .threefoldRepetition, .resigned:
            return true
        case .ongoing, .check:
            return false
        }
    }
}
