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
        // 5.41 — en-tête et pied de feuille communs (SheetHeader, SheetFooter), champs sur fond adaptatif.
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader(title: "Notes du chapitre",
                        subtitle: chapter?.name ?? "Aucun chapitre actif",
                        onClose: { dismiss() })

            if chapter != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Prochaine étape")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.labelMuted)
                    TextField("Ex. : reprendre la section 4.2 à partir des sources de police", text: $nextStep)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .padding(8)
                        .background(Color.fieldBg, in: RoundedRectangle(cornerRadius: AppLook.r(8, 12), style: .continuous))
                }

                // 5.41 — onglets en pastilles, comme dans les pages.
                CapsuleTabs(tabs: Tab.allCases, selection: $tab, title: { (t: Tab) -> String in t.rawValue })

                SheetTextEditor(text: binding(for: tab), minHeight: 220)
                    .frame(maxHeight: .infinity)
            } else {
                Text("Choisis un chapitre dans la barre latérale pour écrire ses notes.")
                    .font(.system(size: 13))
                    .foregroundColor(.labelMuted)
                Spacer(minLength: 0)
            }

            SheetFooter(primaryTitle: "Enregistrer",
                        primaryDisabled: chapter == nil,
                        onCancel: { dismiss() },
                        onPrimary: { save(); dismiss() })
        }
        .padding(22)
        .sheetFrame(width: 540, height: 520)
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
