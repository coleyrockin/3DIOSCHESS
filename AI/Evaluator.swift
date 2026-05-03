import Foundation

enum Evaluator {
    private static let materialValues: [PieceType: Int] = [
        .pawn: 100,
        .knight: 320,
        .bishop: 330,
        .rook: 500,
        .queen: 900,
        .king: 20_000,
    ]

    // Piece-square tables from white's perspective (rank 0 = white's back rank).
    // Values in centipawns added to the base material value for positional scoring.

    private static let pawnPST: [Int] = [
         0,   0,   0,   0,   0,   0,   0,   0,
         5,  10,  10, -20, -20,  10,  10,   5,
         5,  -5, -10,   0,   0, -10,  -5,   5,
         0,   0,   0,  20,  20,   0,   0,   0,
         5,   5,  10,  25,  25,  10,   5,   5,
        10,  10,  20,  30,  30,  20,  10,  10,
        50,  50,  50,  50,  50,  50,  50,  50,
         0,   0,   0,   0,   0,   0,   0,   0,
    ]

    private static let knightPST: [Int] = [
        -50, -40, -30, -30, -30, -30, -40, -50,
        -40, -20,   0,   5,   5,   0, -20, -40,
        -30,   5,  10,  15,  15,  10,   5, -30,
        -30,   0,  15,  20,  20,  15,   0, -30,
        -30,   5,  15,  20,  20,  15,   5, -30,
        -30,   0,  10,  15,  15,  10,   0, -30,
        -40, -20,   0,   0,   0,   0, -20, -40,
        -50, -40, -30, -30, -30, -30, -40, -50,
    ]

    private static let bishopPST: [Int] = [
        -20, -10, -10, -10, -10, -10, -10, -20,
        -10,   5,   0,   0,   0,   0,   5, -10,
        -10,  10,  10,  10,  10,  10,  10, -10,
        -10,   0,  10,  10,  10,  10,   0, -10,
        -10,   5,   5,  10,  10,   5,   5, -10,
        -10,   0,   5,  10,  10,   5,   0, -10,
        -10,   0,   0,   0,   0,   0,   0, -10,
        -20, -10, -10, -10, -10, -10, -10, -20,
    ]

    private static let rookPST: [Int] = [
         0,   0,   0,   5,   5,   0,   0,   0,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
        -5,   0,   0,   0,   0,   0,   0,  -5,
         5,  10,  10,  10,  10,  10,  10,   5,
         0,   0,   0,   0,   0,   0,   0,   0,
    ]

    private static let queenPST: [Int] = [
        -20, -10, -10,  -5,  -5, -10, -10, -20,
        -10,   0,   5,   0,   0,   0,   0, -10,
        -10,   5,   5,   5,   5,   5,   0, -10,
          0,   0,   5,   5,   5,   5,   0,  -5,
         -5,   0,   5,   5,   5,   5,   0,  -5,
        -10,   0,   5,   5,   5,   5,   0, -10,
        -10,   0,   0,   0,   0,   0,   0, -10,
        -20, -10, -10,  -5,  -5, -10, -10, -20,
    ]

    private static let kingMiddlegamePST: [Int] = [
         20,  30,  10,   0,   0,  10,  30,  20,
         20,  20,   0,   0,   0,   0,  20,  20,
        -10, -20, -20, -20, -20, -20, -20, -10,
        -20, -30, -30, -40, -40, -30, -30, -20,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
    ]

    private static func pstTable(for pieceType: PieceType) -> [Int] {
        switch pieceType {
        case .pawn:   return pawnPST
        case .knight: return knightPST
        case .bishop: return bishopPST
        case .rook:   return rookPST
        case .queen:  return queenPST
        case .king:   return kingMiddlegamePST
        }
    }

    private static func pstValue(for piece: Piece, at square: Square) -> Int {
        let table = pstTable(for: piece.type)
        let index: Int
        if piece.color == .white {
            index = square.rank * 8 + square.file
        } else {
            index = (7 - square.rank) * 8 + square.file
        }
        return table[index]
    }

    static func evaluate(_ state: GameState, perspective: PieceColor) -> Int {
        switch state.status {
        case .checkmate:
            return state.winner == perspective ? 100_000 : -100_000
        case .resigned:
            return state.winner == perspective ? 100_000 : -100_000
        case .stalemate, .fiftyMoveRule, .insufficientMaterial, .threefoldRepetition:
            return 0
        case .check, .ongoing:
            break
        }

        let whitePieces = state.board.pieces(for: .white)
        let blackPieces = state.board.pieces(for: .black)

        let whiteScore = pieceScore(whitePieces)
        let blackScore = pieceScore(blackPieces)

        let whiteMobility = MoveGenerator.pseudoLegalMoves(for: .white, in: state).count
        let blackMobility = MoveGenerator.pseudoLegalMoves(for: .black, in: state).count

        let signed = perspective == .white
            ? (whiteScore - blackScore) + (whiteMobility - blackMobility)
            : (blackScore - whiteScore) + (blackMobility - whiteMobility)

        return signed
    }

    private static func pieceScore(_ pieces: [(Square, Piece)]) -> Int {
        pieces.reduce(0) { partial, item in
            let material = materialValues[item.1.type] ?? 0
            let positional = pstValue(for: item.1, at: item.0)
            return partial + material + positional
        }
    }
}
