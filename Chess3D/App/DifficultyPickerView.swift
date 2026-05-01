import SwiftUI

struct DifficultyPickerView: View {
    @Binding var isPresented: Bool
    @ObservedObject var store: GameStore

    var body: some View {
        NavigationStack {
            ZStack {
                FuturisticBackground()
                    .ignoresSafeArea()

                VStack(spacing: 14) {
                    ForEach(AIDifficulty.allCases, id: \.self) { difficulty in
                        DifficultyCard(difficulty: difficulty) {
                            store.setAIDifficulty(difficulty)
                            store.startNewGame(mode: .localAI)
                            isPresented = false
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .navigationTitle("vs AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { isPresented = false }
                        .foregroundStyle(DesignSystem.neonBlue)
                }
            }
        }
        .presentationDetents([.height(320)])
        .presentationDragIndicator(.visible)
        .presentationBackground(.ultraThinMaterial)
    }
}

private struct DifficultyCard: View {
    let difficulty: AIDifficulty
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 14) {
                Text(icon)
                    .font(.system(size: 32))
                    .frame(width: 44)

                VStack(alignment: .leading, spacing: 3) {
                    Text(difficulty.rawValue)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(DesignSystem.textPrimary)

                    Text(tagline)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(DesignSystem.textSecondary)
                }

                Spacer()

                // Depth pips
                HStack(spacing: 4) {
                    ForEach(0..<3) { i in
                        Circle()
                            .fill(i < difficulty.depth ? accent : Color.white.opacity(0.15))
                            .frame(width: 7, height: 7)
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accent.opacity(0.5))
                    .padding(.leading, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background {
                ZStack {
                    UltraThinDarkMaterialView()
                    LinearGradient(
                        colors: [accent.opacity(0.12), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(accent.opacity(0.30), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private var icon: String {
        switch difficulty {
        case .easy:   return "🌱"
        case .medium: return "⚔️"
        case .hard:   return "🔥"
        }
    }

    private var tagline: String {
        switch difficulty {
        case .easy:   return "Relaxed · 1 move ahead"
        case .medium: return "Balanced · 2 moves ahead"
        case .hard:   return "Challenging · 3 moves ahead"
        }
    }

    private var accent: Color {
        switch difficulty {
        case .easy:   return Color(uiColor: .systemGreen)
        case .medium: return DesignSystem.neonBlue
        case .hard:   return DesignSystem.glowPink
        }
    }
}
