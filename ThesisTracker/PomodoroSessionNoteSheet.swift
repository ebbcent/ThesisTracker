import SwiftUI

struct PomodoroSessionNoteSheet: View {
    @EnvironmentObject private var controller: PomodoroAppController
    @ObservedObject var store: DataStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // En-tête avec delta d'écriture (#43)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Session terminée")
                        .font(.title2.bold())
                    Text("Ajoute une note et le nombre de mots écrits pendant cette session.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                // #43 — badge delta écriture
                if let delta = controller.sessionWritingDelta, delta > 0 {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("+" + store.formatCount(delta))
                            .font(TypeScale.pageTitle)
                            .foregroundColor(.accentGreen)
                        Text("pendant cette session")
                            .font(.system(size: AppLook.fs(10)))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.accentGreen.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: AppLook.r(10, 14), style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppLook.r(10, 14), style: .continuous).stroke(Color.accentGreen.opacity(0.25), lineWidth: 1))
                }
            }

            TextEditor(text: $controller.noteDraft)
                .frame(minHeight: 120)
                .overlay(
                    RoundedRectangle(cornerRadius: AppLook.r(12, 18), style: .continuous)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )

            HStack(spacing: 10) {
                Image(systemName: "text.word.spacing")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 14))
                TextField(store.data.useWordCount ? "Mots écrits (optionnel)" : "Signes écrits (optionnel)", text: $controller.wordCountDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: AppLook.r(8, 12), style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppLook.r(8, 12), style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
            }

            FocusQualityPicker(quality: $controller.focusQualityDraft)

            HStack {
                Spacer()
                Button("Enregistrer") {
                    controller.saveNoteForLastCompletedSession()
                }
                .buttonStyle(CockpitButtonStyle(prominent: true))
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}
