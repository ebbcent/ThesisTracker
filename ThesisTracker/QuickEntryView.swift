import SwiftUI
import AppKit

// MARK: - Quick Entry Panel Manager

final class QuickEntryPanelManager {
    static let shared = QuickEntryPanelManager()
    private var panel: NSPanel?
    private var hostingView: NSView?
    /// 5.41 — numéro du panneau courant : une ancienne vue encore en mémoire ne redimensionne pas le nouveau.
    private var generation: Int = 0

    private init() {}

    func show(store: DataStore) {
        if let existing = panel, existing.isVisible {
            existing.orderOut(nil)
            return
        }

        generation += 1
        let currentGeneration: Int = generation
        let contentView = QuickEntryView(
            store: store,
            onDismiss: { [weak self] in
                self?.panel?.orderOut(nil)
            },
            onContentHeightChange: { [weak self] (height: CGFloat) in
                guard let self, self.generation == currentGeneration else { return }
                self.fitPanel(toContentHeight: height)
            }
        )

        // 5.41 — hauteur réglée sur le contenu (plus de 360×380 figé qui coupait le bas quand les
        // cases Import et Correction s'affichent) ; la largeur de 360 pt est conservée.
        let hosting = NSHostingView(rootView: contentView)
        let fitting: NSSize = hosting.fittingSize
        let initialHeight: CGFloat = fitting.height > 120 ? ceil(fitting.height) : 380
        hosting.sizingOptions = []   // la taille du panneau est pilotée par fitPanel(toContentHeight:)
        hosting.frame = NSRect(x: 0, y: 0, width: Self.panelWidth, height: initialHeight)

        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.panelWidth, height: initialHeight),
            styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.title = ""
        p.isFloatingPanel = true
        p.level = .floating
        p.titlebarAppearsTransparent = true
        p.isMovableByWindowBackground = true
        p.backgroundColor = .clear
        p.hasShadow = true
        p.contentView = hosting
        p.center()

        // Position slightly above center
        if let screen = NSScreen.main {
            let screenFrame = screen.visibleFrame
            let panelFrame = p.frame
            p.setFrameOrigin(NSPoint(
                x: screenFrame.midX - panelFrame.width / 2,
                y: screenFrame.midY - panelFrame.height / 2 + 60
            ))
        }

        self.panel = p
        self.hostingView = hosting
        p.makeKeyAndOrderFront(nil)
    }

    /// 5.41 — largeur fixe du panneau de saisie rapide.
    private static let panelWidth: CGFloat = 360

    /// 5.41 — ajuste la hauteur du panneau au contenu en gardant son bord supérieur en place.
    private func fitPanel(toContentHeight height: CGFloat) {
        guard let p = panel, height > 1 else { return }
        let target: CGFloat = ceil(height)
        let current: CGFloat = p.contentRect(forFrameRect: p.frame).height
        guard abs(current - target) > 0.5 else { return }
        let top: CGFloat = p.frame.maxY
        p.setContentSize(NSSize(width: Self.panelWidth, height: target))
        p.setFrameOrigin(NSPoint(x: p.frame.minX, y: top - p.frame.height))
    }
}

// MARK: - Quick Entry View

struct QuickEntryView: View {
    @ObservedObject var store: DataStore
    let onDismiss: () -> Void
    /// 5.41 — signale la hauteur naturelle du contenu, pour que le panneau s'y ajuste.
    var onContentHeightChange: ((CGFloat) -> Void)? = nil

    @State private var inputText: String = ""
    @State private var savedConfirmation = false
    @State private var selectedProjectId: UUID? = nil
    @State private var selectedChapterId: UUID? = nil
    /// 5.40 — nil = aujourd'hui ; sinon un jour passé quelconque (comme l'accueil).
    @State private var pastDate: Date? = nil
    @State private var markImport = false
    @State private var markCorrection = false
    @FocusState private var inputFocused: Bool

    private static var yesterday: Date {
        Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: Date()) ?? Date()
    }
    private var targetIsYesterday: Bool {
        pastDate.map { Calendar.current.isDateInYesterday($0) } ?? false
    }

    private var targetDate: String {
        pastDate.map(DataStore.dateString(from:)) ?? DataStore.today
    }

    private var selectedProject: Project? {
        let id = selectedProjectId ?? store.data.activeProjectId
        return store.data.projects.first(where: { $0.id == id })
    }

    private var selectedChapter: Chapter? {
        let id = selectedChapterId ?? selectedProject?.activeChapterId
        return selectedProject?.chapters.first(where: { $0.id == id })
    }

    private var inputInt: Int? {
        Int(inputText
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: ""))
    }

    /// 5.40 — total de référence : la saisie du jour choisi, sinon le dernier total d'avant
    /// (le matin, le champ ne part plus de 0).
    private var currentTotal: Int {
        guard let chapter = selectedChapter else { return 0 }
        return chapter.entryForDate(targetDate)?.totalCount ?? chapter.previousTotal(before: targetDate)
    }

    /// Différence entre l'input et le total actuel : combien sera ajouté/retiré au save.
    private var pendingDelta: Int? {
        guard let n = inputInt else { return nil }
        let delta = store.charsFromInput(n) - currentTotal
        return delta == 0 ? nil : delta
    }

    private func deltaLabel(_ delta: Int) -> String {
        if delta >= 0 {
            return "+\(store.formatCountShort(delta)) à ajouter"
        } else {
            return "−\(store.formatCountShort(abs(delta))) à retirer"
        }
    }

    private func goalContextLabel(total: Int, goal: Int) -> String {
        if total >= goal {
            return "Objectif atteint · +\(store.formatCountShort(total - goal)) au-delà"
        }
        let remaining = goal - total
        let pct = Int(Double(total) / Double(goal) * 100)
        return "\(pct)% · encore \(store.formatCountShort(remaining)) pour l'objectif"
    }

    var body: some View {
        ZStack {
            FloatingSurface(radius: 16)   // 5.27 : verre en Tuiles
                .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 4)
                .overlay(
                    RoundedRectangle(cornerRadius: AppLook.r(16, 22), style: .continuous)
                        .stroke(Color.cardBorder, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 14) {
                // Header
                HStack(spacing: 8) {
                    Image(systemName: "pencil.line")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.accent)
                    Text("Saisie rapide")
                        .font(.system(size: 14, weight: .bold, design: AppLook.fontDesign))
                        .foregroundColor(.primary)
                    Spacer()
                    Text("⎋ Fermer")
                        .font(.system(size: AppLook.fs(10)))
                        .foregroundColor(.labelMuted)
                    Button { onDismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: AppLook.fs(10), weight: .semibold))
                            .foregroundColor(.labelMuted)
                            .padding(5)
                            .background(Color.glassFill)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.pressable)
                    .keyboardShortcut(.escape, modifiers: [])
                    .accessibilityLabel("Fermer la saisie rapide")
                }

                Divider()

                // 5.41 — la ligne débordait (pastilles Aujourd'hui + Hier + sélecteur + « Saisie passée ») :
                // seul le sélecteur compact reste (ses flèches ‹ › mènent à Hier, ⌘Y bascule toujours),
                // « Aujourd'hui » n'apparaît qu'après un retour dans le passé, l'indication passe dessous.
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        // 5.40 — n'importe quel jour passé, comme sur l'accueil
                        CompactDatePicker(date: Binding(
                            get: { pastDate ?? Date() },
                            set: { pastDate = Calendar.current.isDateInToday($0) ? nil : $0; refreshInput() }
                        ), maxDate: Date(), compact: true)
                            .fixedSize()
                        Spacer(minLength: 0)
                        if pastDate != nil {
                            backToTodayButton
                        }
                        // Raccourci invisible ⌘Y → bascule la cible
                        Button("") {
                            pastDate = targetIsYesterday ? nil : Self.yesterday
                            refreshInput()
                        }
                        .keyboardShortcut("y", modifiers: [.command])
                        .opacity(0)
                        .frame(width: 0, height: 0)
                    }
                    if pastDate != nil {
                        Label("Saisie passée", systemImage: "clock.arrow.circlepath")
                            .font(.system(size: AppLook.fs(10), weight: .medium))
                            .foregroundColor(.semOrange)
                    }
                }
                .help("⌘Y : bascule Aujourd'hui / Hier")

                // Sélecteurs compacts
                if store.data.projects.count > 1 {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: AppLook.fs(10)))
                            .foregroundColor(.accent.opacity(0.8))
                        Picker("", selection: Binding(
                            get: { selectedProjectId ?? store.data.activeProjectId ?? store.data.projects.first?.id },
                            set: { newId in
                                selectedProjectId = newId
                                selectedChapterId = store.data.projects.first(where: { $0.id == newId })?.activeChapterId
                                refreshInput()
                            }
                        )) {
                            ForEach(store.data.projects.filter { !$0.isArchived }) { project in
                                Text(project.name).tag(Optional(project.id))
                            }
                        }
                        .labelsHidden()
                        .font(.system(size: 12))
                    }
                }

                Group {
                    if let project = selectedProject, project.chapters.filter({ !$0.isArchived }).count > 1 {
                        HStack(spacing: 8) {
                            Image(systemName: "book.closed.fill")
                                .font(.system(size: AppLook.fs(10)))
                                .foregroundColor(.accentWarm.opacity(0.8))
                            Picker("", selection: Binding(
                                get: { selectedChapterId ?? project.activeChapterId ?? project.chapters.first?.id },
                                set: { newId in
                                    selectedChapterId = newId
                                    refreshInput()
                                }
                            )) {
                                ForEach(project.chapters.filter { !$0.isArchived }) { chapter in
                                    Text(chapter.name).tag(Optional(chapter.id))
                                }
                            }
                            .labelsHidden()
                            .font(.system(size: 12))
                        }
                    } else if let chapter = selectedChapter {
                        HStack(spacing: 6) {
                            Image(systemName: "book.closed.fill")
                                .font(.system(size: AppLook.fs(10)))
                                .foregroundColor(.accentWarm.opacity(0.8))
                            Text(chapter.name)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                // Drop d'un chapitre depuis la sidebar → pré-sélection
                .dropDestination(for: String.self) { items, _ in
                    guard let raw = items.first, raw.hasPrefix("ch:"),
                          let id = UUID(uuidString: String(raw.dropFirst(3))),
                          let projId = store.projectId(containingChapter: id) else { return false }
                    store.data.activeProjectId = projId
                    selectedChapterId = id
                    refreshInput()
                    return true
                }

                // Champ de saisie principal
                HStack(spacing: 10) {
                    TextField(
                        "\(store.inputFromChars(currentTotal))",
                        text: $inputText
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 28, weight: .bold, design: AppLook.fontDesign))
                    .foregroundColor(.primary)
                    .focused($inputFocused)
                    .onSubmit { saveEntry() }
                    .accessibilityLabel(store.data.useWordCount ? "Total de mots pour \(selectedChapter?.name ?? "ce chapitre")" : "Total de caractères pour \(selectedChapter?.name ?? "ce chapitre")")
                    .accessibilityValue("Actuel \(currentTotal)")

                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.data.useWordCount ? "mots" : "signes")
                            .font(.system(size: 12))
                            .foregroundColor(.labelMuted)
                        if currentTotal > 0 {
                            Text("actuel : \(store.formatCountShort(currentTotal))")
                                .font(.system(size: AppLook.fs(10)))
                                .foregroundColor(.labelFaint)
                        }
                        if let delta = pendingDelta {
                            Text(deltaLabel(delta))
                                .font(.system(size: AppLook.fs(10), weight: .semibold))
                                .foregroundColor(delta >= 0 ? .accentGreen : .accentWarm)
                        }
                    }

                    Spacer()

                    Button(action: saveEntry) {
                        Image(systemName: savedConfirmation ? "checkmark.circle.fill" : "arrow.down.circle.fill")
                            .font(.system(size: 26))
                            .foregroundColor(savedConfirmation ? .accentGreen : .accent)
                    }
                    .buttonStyle(.pressable)
                    .disabled(inputInt == nil)
                    .help("Enregistrer (↩)")
                    .accessibilityLabel(savedConfirmation ? "Saisie enregistrée" : "Enregistrer la saisie")
                    .accessibilityHint("Appuyez pour enregistrer la nouvelle valeur du chapitre")
                }
                .padding(.vertical, 4)

                // 5.40 — mêmes cases que l'accueil : import (ajout venu d'ailleurs), correction (baisse en relisant)
                // 5.41 — libellés courts, explication complète au survol
                if markImport || (pendingDelta ?? 0) > 0 {
                    Toggle("Import", isOn: $markImport)
                        .toggleStyle(.checkbox)
                        .font(.system(size: AppLook.fs(10)))
                        .help("Import : texte déjà écrit ailleurs, ne compte pas comme écriture du jour")
                }
                if (pendingDelta ?? 0) < 0 {
                    Toggle("Correction", isOn: $markCorrection)
                        .toggleStyle(.checkbox)
                        .font(.system(size: AppLook.fs(10)))
                        .help("Correction : texte retiré en relisant, le jour compte pour la série")
                }

                // Progress bar si objectif défini
                if store.effectiveDailyGoal > 0 {
                    let total = store.dailyProgress
                    let ratio = min(1.0, Double(total) / Double(store.effectiveDailyGoal))
                    let color: Color = ratio >= 1 ? .accentGreen : .accent
                    VStack(alignment: .leading, spacing: 3) {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color.opacity(0.15)).frame(height: 4)
                                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color)
                                    .frame(width: geo.size.width * ratio, height: 4)
                                    .appAnimation(Motion.progress, value: ratio)
                            }
                        }
                        .frame(height: 4)
                        Text(goalContextLabel(total: total, goal: store.effectiveDailyGoal))
                            .font(.system(size: AppLook.fs(10)))
                            .foregroundColor(.labelFaint)
                    }
                }

                // Contexte : moyenne 7 jours
                HStack(spacing: 4) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: AppLook.fs(10)))
                    Text("Moy. 7j : \(store.formatCountShort(store.sevenDayAverage)) / jour")
                        .font(.system(size: AppLook.fs(10)))
                }
                .foregroundColor(.labelFaint)
            }
            .padding(18)
            // 5.41 — hauteur naturelle du contenu (jamais tassée), mesurée et transmise au panneau ;
            // le fond (FloatingSurface) remplit toujours toute la hauteur du panneau.
            .fixedSize(horizontal: false, vertical: true)
            .background(contentHeightReader)
        }
        .frame(width: 360)
        .onAppear {
            selectedProjectId = store.data.activeProjectId
            selectedChapterId = store.activeProject?.activeChapterId
            refreshInput()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                inputFocused = true
            }
        }
    }

    private func saveEntry() {
        guard let typed = inputInt,
              let chapter = selectedChapter,
              let project = selectedProject else { return }
        let count = store.charsFromInput(typed)   // 5.40 : mode mots → signes
        let isCorrection = markCorrection && count < currentTotal
        store.setTotalForDate(count, for: chapter.id, in: project.id, date: targetDate, isCorrection: isCorrection)
        store.setEntryImport(markImport, chapterId: chapter.id, date: targetDate)
        // Sync active project/chapter
        store.data.activeProjectId = project.id
        if let idx = store.data.projects.firstIndex(where: { $0.id == project.id }) {
            store.data.projects[idx].activeChapterId = chapter.id
        }
        store.save()
        withAppAnimation { savedConfirmation = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            onDismiss()
        }
    }

    private func refreshInput() {
        let entry = selectedChapter?.entryForDate(targetDate)
        inputText = entry.map { "\(store.inputFromChars($0.totalCount))" } ?? ""
        markImport = entry?.isImport ?? false
        markCorrection = entry?.isCorrection ?? false
    }

    /// 5.41 — retour discret à aujourd'hui, visible seulement quand une date passée est choisie.
    private var backToTodayButton: some View {
        Button {
            pastDate = nil
            refreshInput()
        } label: {
            Label("Aujourd'hui", systemImage: "arrow.uturn.forward")
                .font(.system(size: AppLook.fs(10), weight: .medium))
                .foregroundColor(.accent)
                .lineLimit(1)
        }
        .buttonStyle(.pressable)
        .help("Revenir à aujourd'hui")
        .accessibilityLabel("Cible : revenir à aujourd'hui")
    }

    /// 5.41 — lit la hauteur du contenu et la signale au panneau (à l'apparition puis à chaque changement).
    private var contentHeightReader: some View {
        GeometryReader { (geo: GeometryProxy) in
            Color.clear
                .onAppear { onContentHeightChange?(geo.size.height) }
                .onChange(of: geo.size.height) { _, newHeight in
                    onContentHeightChange?(newHeight)
                }
        }
    }
}
