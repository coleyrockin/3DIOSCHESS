import SwiftUI

struct OfflineMenuView: View {
    @ObservedObject var store: GameStore
    @State private var showDifficultyPicker = false
    @State private var showResignConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {

            menuSectionLabel("Play Mode")

            HStack(spacing: 10) {
                ModeCard(
                    title: "Classic",
                    subtitle: "Standard chess",
                    icon: "♟",
                    accent: DesignSystem.neonBlue,
                    isCurrent: store.mode != .online,
                    comingSoon: false
                )
                ModeCard(
                    title: "Crazy",
                    subtitle: "Multi-army board",
                    icon: "⚡",
                    accent: DesignSystem.glowPink,
                    isCurrent: false,
                    comingSoon: true
                )
            }
            .frame(height: 82)

            menuSectionLabel("New Game")

            HStack(spacing: 10) {
                Button {
                    showDifficultyPicker = true
                } label: {
                    Label("vs AI", systemImage: "cpu")
                }
                .buttonStyle(CompactNeonButtonStyle(accent: DesignSystem.accentPurple))
                .sheet(isPresented: $showDifficultyPicker) {
                    DifficultyPickerView(isPresented: $showDifficultyPicker, store: store)
                }

                Button {
                    store.startNewGame(mode: .hotSeat)
                } label: {
                    Label("2 Players", systemImage: "person.2")
                }
                .keyboardShortcut("n", modifiers: .command)
                .buttonStyle(CompactNeonButtonStyle(accent: DesignSystem.neonBlue))
            }

            menuSectionLabel("Actions")

            HStack(spacing: 10) {
                Button {
                    store.undo()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(store.mode == .online)
                .buttonStyle(CompactNeonButtonStyle(accent: DesignSystem.neonBlue))

                Button {
                    store.deselect()
                } label: {
                    Label("Deselect", systemImage: "xmark")
                }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(CompactNeonButtonStyle(accent: DesignSystem.neonBlue))
            }

            HStack(spacing: 10) {
                Button {
                    store.saveGame()
                } label: {
                    Label("Save", systemImage: "arrow.down.circle")
                }
                .buttonStyle(CompactNeonButtonStyle(accent: DesignSystem.gold))

                Button {
                    store.loadGame()
                } label: {
                    Label("Load", systemImage: "arrow.up.circle")
                }
                .disabled(!store.hasSave())
                .buttonStyle(CompactNeonButtonStyle(accent: DesignSystem.gold))
            }

            Button {
                showResignConfirmation = true
            } label: {
                Label("Resign Game", systemImage: "flag.fill")
            }
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.glowPink))
            .confirmationDialog("Resign?", isPresented: $showResignConfirmation, titleVisibility: .visible) {
                Button("Resign", role: .destructive) { store.resignCurrentPlayer() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will end the game and give your opponent the win.")
            }
        }
        .padding(16)
        .glassPanel(cornerRadius: 20)
    }

    @ViewBuilder
    private func menuSectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(DesignSystem.textSecondary.opacity(0.55))
            .tracking(1.5)
    }
}

private struct ModeCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color
    let isCurrent: Bool
    let comingSoon: Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            HStack(spacing: 8) {
                Text(icon)
                    .font(.system(size: 24))
                    .opacity(comingSoon ? 0.30 : 1.0)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(comingSoon
                            ? DesignSystem.textSecondary.opacity(0.45)
                            : DesignSystem.textPrimary)

                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(DesignSystem.textSecondary.opacity(comingSoon ? 0.30 : 0.65))
                }

                Spacer()
            }
            .padding(12)

            if comingSoon {
                Text("SOON")
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(accent.opacity(0.18))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .padding(8)
            } else if isCurrent {
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
                    .shadow(color: accent, radius: 4)
                    .padding(10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                UltraThinDarkMaterialView()
                LinearGradient(
                    colors: [accent.opacity(comingSoon ? 0.03 : 0.13), Color.clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    accent.opacity(isCurrent && !comingSoon ? 0.50 : 0.16),
                    lineWidth: isCurrent && !comingSoon ? 1.5 : 1
                )
        }
    }
}
