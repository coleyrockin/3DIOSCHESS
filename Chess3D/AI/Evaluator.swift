import Foundation

enum Evaluator {
    private static let materialValues: [PieceType: Int] = [
        .pawn: 100,
        .knight: 320,
        .bishop: 330,
        .rook: 500,
        .queen: 900,
        .king: 20_000
    ]

    // Piece-square tables from white's perspective: index = rank * 8 + file, rank 0 = a1 (white home).
    // For black pieces mirror vertically: index = (7 - rank) * 8 + file.
    // Values from the Simplified Evaluation Function (chessprogramming.org).

    private static let pawnTable: [Int] = [
         0,  0,  0,  0,  0,  0,  0,  0,  // rank 1 (home – pawns never really here)
         5, 10, 10,-20,-20, 10, 10,  5,  // rank 2 (starting squares)
         5, -5,-10,  0,  0,-10, -5,  5,
         0,  0,  0, 20, 20,  0,  0,  0,  // rank 4 – center
         5,  5, 10, 25, 25, 10,  5,  5,
        10, 10, 20, 30, 30, 20, 10, 10,
        50, 50, 50, 50, 50, 50, 50, 50,  // rank 7 – pre-promotion
         0,  0,  0,  0,  0,  0,  0,  0   // rank 8 (promotion rank)
    ]

    private static let knightTable: [Int] = [
        -50,-40,-30,-30,-30,-30,-40,-50,
        -40,-20,  0,  5,  5,  0,-20,-40,
        -30,  5, 10, 15, 15, 10,  5,-30,
        -30,  0, 15, 20, 20, 15,  0,-30,
        -30,  5, 15, 20, 20, 15,  5,-30,
        -30,  0, 10, 15, 15, 10,  0,-30,
        -40,-20,  0,  0,  0,  0,-20,-40,
        -50,-40,-30,-30,-30,-30,-40,-50
    ]

    private static let bishopTable: [Int] = [
        -20,-10,-10,-10,-10,-10,-10,-20,
        -10,  5,  0,  0,  0,  0,  5,-10,
        -10, 10, 10, 10, 10, 10, 10,-10,
        -10,  0, 10, 10, 10, 10,  0,-10,
        -10,  5,  5, 10, 10,  5,  5,-10,
        -10,  0,  5, 10, 10,  5,  0,-10,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -20,-10,-10,-10,-10,-10,-10,-20
    ]

    private static let rookTable: [Int] = [
         0,  0,  0,  5,  5,  0,  0,  0,  // rank 1 – slight bonus for central files
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
         5, 10, 10, 10, 10, 10, 10,  5,  // rank 7 – dominant rook
         0,  0,  0,  0,  0,  0,  0,  0
    ]

    private static let queenTable: [Int] = [
        -20,-10,-10, -5, -5,-10,-10,-20,
        -10,  0,  5,  0,  0,  0,  0,-10,
        -10,  5,  5,  5,  5,  5,  0,-10,
          0,  0,  5,  5,  5,  5,  0, -5,
         -5,  0,  5,  5,  5,  5,  0, -5,
        -10,  0,  5,  5,  5,  5,  0,-10,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -20,-10,-10, -5, -5,-10,-10,-20
    ]

    // Encourages castling (g1/b1 area) and discourages center exposure in middlegame.
    private static let kingMiddlegameTable: [Int] = [
         20, 30, 10,  0,  0, 10, 30, 20,  // rank 1 – castled positions score high
         20, 20,  0,  0,  0,  0, 20, 20,
        -10,-20,-20,-20,-20,-20,-20,-10,
        -20,-30,-30,-40,-40,-30,-30,-20,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30
    ]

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

        let whiteScore = pieceScore(for: .white, in: state)
        let blackScore = pieceScore(for: .black, in: state)

        let signedScore = perspective == .white
            ? (whiteScore - blackScore)
            : (blackScore - whiteScore)

        let whiteMobility = MoveGenerator.pseudoLegalMoves(for: .white, in: state).count
        let blackMobility = MoveGenerator.pseudoLegalMoves(for: .black, in: state).count
        let signedMobility = perspective == .white
            ? (whiteMobility - blackMobility)
            : (blackMobility - whiteMobility)

        return signedScore + signedMobility
    }

    private static func pieceScore(for color: PieceColor, in state: GameState) -> Int {
        state.board.pieces(for: color).reduce(0) { partial, item in
            let (square, piece) = item
            let material = materialValues[piece.type] ?? 0
            let pst = positionalBonus(for: piece.type, at: square, color: color)
            return partial + material + pst
        }
    }

    private static func positionalBonus(for type: PieceType, at square: Square, color: PieceColor) -> Int {
        let idx = color == .white
            ? square.rank * 8 + square.file
            : (7 - square.rank) * 8 + square.file
        switch type {
        case .pawn:   return pawnTable[idx]
        case .knight: return knightTable[idx]
        case .bishop: return bishopTable[idx]
        case .rook:   return rookTable[idx]
        case .queen:  return queenTable[idx]
        case .king:   return kingMiddlegameTable[idx]
        }
    }
}
