import SwiftUI

// MARK: - 5.40 Notes du chapitre actif (Plan, Idées, Blocages, Notes, Prochaine étape)
// Ces champs n'étaient modifiables que dans l'affichage Classique ; la feuille les rend
// accessibles partout (accueil Tuiles, menu Modes, palette ⌘K, Mode panne).

struct ChapterNotesSheet: View {
    @ObservedObject var store: DataStore
    @Environment(\.dismiss) private var dismiss

    private enum Tab: String, CaseIterable, Identifiable {
        case plan = "Plan", ideas = "Idées", blockers = "Blocages", general = "Notes"
        var id: String { rawValue }
    }

    @State private var tab: Tab = .plan
    @State private var plan = ""
    @State private var ideas = ""
    @State private var blockers = ""
    @State private var general = ""
    @State private var nextStep = ""
    @State private var loadedChapterId: UUID?

    private var project: Project? { store.activeProject }
    private var chapter: Chapter? { store.activeChapter }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notes du chapitre")
                        .font(.system(size: 18, weight: .bold))
                    Text(chapter?.name ?? "Aucun chapitre actif")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }

            if chapter != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Prochaine étape")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                    TextField("Ex. : reprendre la section 4.2 à partir des sources de police", text: $nextStep)
                        .textFieldStyle(.roundedBorder)
                }

                Picker("", selection: $tab) {
                    ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                TextEditor(text: binding(for: tab))
                    .font(.system(size: 13))
                    .frame(minHeight: 220)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.primary.opacity(0.12), lineWidth: 1))
            } else {
                Text("Choisis un chapitre dans la barre latérale pour écrire ses notes.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }

            HStack {
                Spacer()
                Button("Annuler") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Enregistrer") { save(); dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(chapter == nil)
            }
        }
        .padding(22)
        .frame(width: 520)
        .onAppear(perform: load)
    }

    private func binding(for tab: Tab) -> Binding<String> {
        switch tab {
        case .plan:     return $plan
        case .ideas:    return $ideas
        case .blockers: return $blockers
        case .general:  return $general
        }
    }

    private func load() {
        guard let chapter else { return }
        loadedChapterId = chapter.id
        plan = chapter.notesPlan ?? ""
        ideas = chapter.notesIdeas ?? ""
        blockers = chapter.notesBlockers ?? ""
        general = chapter.notes ?? ""
        nextStep = chapter.nextStep ?? ""
    }

    private func save() {
        guard let project, let chapterId = loadedChapterId else { return }
        store.updateChapterNotes(plan: plan, ideas: ideas, blockers: blockers, general: general,
                                 for: chapterId, in: project.id)
        store.updateNextStep(nextStep.trimmingCharacters(in: .whitespacesAndNewlines), for: chapterId, in: project.id)
    }
}
