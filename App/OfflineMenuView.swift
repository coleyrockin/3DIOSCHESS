import SwiftUI

struct OfflineMenuView: View {
    @ObservedObject var store: GameStore
    @State private var showDifficultyPicker = false
    @State private var showResignConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Offline")
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(DesignSystem.textPrimary)

            Button("New Hot-Seat") {
                store.startNewGame(mode: .hotSeat)
            }
            .keyboardShortcut("n", modifiers: .command)
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.neonBlue))

            Button("New vs Local AI") {
                showDifficultyPicker = true
            }
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.accentPurple))
            .sheet(isPresented: $showDifficultyPicker) {
                DifficultyPickerView(isPresented: $showDifficultyPicker, store: store)
            }

            Button("Undo") {
                store.undo()
            }
            .keyboardShortcut("z", modifiers: .command)
            .disabled(store.mode == .online)
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.neonBlue))

            Button("Deselect") {
                store.deselect()
            }
            .keyboardShortcut(.cancelAction)
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.accentPurple))

            Button("Resign") {
                showResignConfirmation = true
            }
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.glowPink))
            .confirmationDialog("Resign?", isPresented: $showResignConfirmation, titleVisibility: .visible) {
                Button("Resign", role: .destructive) { store.resignCurrentPlayer() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will end the game and give your opponent the win.")
            }

            Button("Save") {
                store.saveGame()
            }
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.gold))

            Button("Load") {
                store.loadGame()
            }
            .disabled(!store.hasSave())
            .buttonStyle(NeonButtonStyle(accent: DesignSystem.gold))
        }
        .padding(16)
        .glassPanel(cornerRadius: 20)
    }
}
