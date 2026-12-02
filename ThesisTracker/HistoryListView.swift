import SwiftUI

struct HistoryListView: View {
    @ObservedObject var store: DataStore
    @Binding var showSidebar: Bool

    @State private var selectedProjectId: UUID? = nil
    @State private var selectedChapterId: UUID? = nil
    @State private var entryToDelete: DailyEntry? = nil

    private var selectedProject: Project? {
        let id = selectedProjectId ?? store.data.activeProjectId
        return store.data.projects.first(where: { $0.id == id }) ?? store.data.projects.first
    }

    private var selectedChapter: Chapter? {
        guard let project = selectedProject else { return nil }
        let id = selectedChapterId ?? project.activeChapterId
        return project.chapters.first(where: { $0.id == id }) ?? project.chapters.first
    }

    private var sortedEntries: [DailyEntry] {
        selectedChapter?.entries.sorted { $0.date > $1.date } ?? []
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                headerView

                if store.data.projects.isEmpty {
                    noProjectState
                } else {
                    projectPicker
                    if let project = selectedProject {
                        if project.chapters.isEmpty {
                            noChapterState
                        } else {
                            chapterPicker(project: project)
                            if sortedEntries.isEmpty {
                                emptyState
                            } else {
                                entriesList
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .onAppear {
            if selectedProjectId == nil {
                selectedProjectId = store.data.activeProjectId ?? store.data.projects.first?.id
            }
        }
        .onChange(of: selectedProjectId) { _, _ in
            selectedChapterId = nil
        }
        .alert("Supprimer cette entrée ?", isPresented: Binding(
            get: { entryToDelete != nil },
            set: { if !$0 { entryToDelete = nil } }
        )) {
            Button("Supprimer", role: .destructive) {
                if let entry = entryToDelete,
                   let chapter = selectedChapter,
                   let project = selectedProject {
                    withAppAnimation { store.deleteEntry(for: chapter.id, in: project.id, date: entry.date) }
                    entryToDelete = nil
                }
            }
            Button("Annuler", role: .cancel) { entryToDelete = nil }
        } message: {
            if let entry = entryToDelete {
                Text("L'entrée du \(formattedDate(entry.date)) sera supprimée définitivement.")
            }
        }
    }

    // MARK: - Header

    /// 5.41 — en-tête de page commun (bouton rond de barre latérale, titre `TypeScale.pageTitle`).
    private var headerSubtitle: String? {
        guard let project = selectedProject, let chapter = selectedChapter else { return nil }
        return "\(project.name) · \(chapter.name)"
    }

    private var headerView: some View {
        PageHeader(title: "Historique", subtitle: headerSubtitle,
                   leading: { SidebarToggleButton(isShown: $showSidebar) },
                   trailing: { EmptyView() })
    }

    // MARK: - Project picker

    private var projectPicker: some View {
        GlassCard {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(store.data.projects) { project in
                        let isSelected = selectedProjectId == project.id
                        Button {
                            withAppAnimation(.easeInOut(duration: 0.15)) {
                                selectedProjectId = project.id
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "folder.fill").font(.system(size: AppLook.fs(10)))
                                Text(project.name)
                                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                                    .lineLimit(1)
                            }
                            .filterChip(selected: isSelected)   // 5.41 — pastille de filtre commune
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    // MARK: - Chapter picker

    private func chapterPicker(project: Project) -> some View {
        GlassCard {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(project.chapters) { chapter in
                        let isSelected = selectedChapterId == chapter.id
                            || (selectedChapterId == nil && project.chapters.first?.id == chapter.id)
                        Button {
                            withAppAnimation(.easeInOut(duration: 0.15)) {
                                selectedChapterId = chapter.id
                            }
                        } label: {
                            // 5.41 — étiquette courte (« Ch. 4 »), titre complet en infobulle ; pastille commune
                            Text(chapter.shortLabel)
                                .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                                .lineLimit(1)
                                .filterChip(selected: isSelected)
                        }
                        .buttonStyle(.pressable)
                        .help(chapter.name)
                        .accessibilityLabel(chapter.name)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    // MARK: - Entries list

    private var entriesList: some View {
        VStack(spacing: 8) {
            SectionHeader("Entrées (\(sortedEntries.count))")
            ForEach(sortedEntries) { entry in
                HistoryRow(
                    entry: entry,
                    chapter: selectedChapter,
                    onDelete: { entryToDelete = entry },
                    onToggleImport: { store.setEntryImport(!entry.isImport, entryId: entry.id) }
                )
            }
        }
    }

    // MARK: - Empty states (#23)

    private var emptyState: some View {
        GlassCard {   // 5.15 : état vide commun
            EmptyStateView(icon: "tray", title: "Aucune entrée pour ce chapitre",
                           message: "Saisie du tableau de bord ou via ⌃⌥N.")
        }
    }

    private var noChapterState: some View {
        GlassCard {   // 5.15 : état vide commun
            EmptyStateView(icon: "book.closed", title: "Aucun chapitre dans ce projet",
                           message: "Ajoute des chapitres depuis la barre latérale.", iconColor: .accent,
                           action: { withAppAnimation(Motion.quick) { showSidebar = true } }, actionLabel: "Ouvrir la barre latérale")
        }
    }

    private var noProjectState: some View {
        GlassCard {   // 5.15 : état vide commun
            EmptyStateView(icon: "folder.badge.plus", title: "Aucun projet créé",
                           message: "Crée ton premier projet depuis la barre latérale.", iconColor: .accent,
                           action: { withAppAnimation(Motion.quick) { showSidebar = true } }, actionLabel: "Créer un projet")
        }
    }

    // MARK: - Helpers

    private func formattedDate(_ dateStr: String) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        guard let date = fmt.date(from: dateStr) else { return dateStr }
        let out = DateFormatter()
        out.locale = Locale(identifier: "fr_FR")
        out.dateFormat = "d MMMM yyyy"
        return out.string(from: date)
    }
}
