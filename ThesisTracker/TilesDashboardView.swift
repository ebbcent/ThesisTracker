import AppKit
import SwiftUI

// MARK: - 5.24 Tableau de bord « Tuiles » (VT)
//
// Troisième affichage du tableau de bord, à côté de la version actuelle (VA) et de la
// version papier (VD) : rien n'est retiré, le menu Affichage permet de revenir à l'une ou l'autre.
// Principe : une grande tuile pour le chapitre en cours, une tuile par chiffre, la saisie dans
// une capsule de verre qui flotte en bas (le contenu défile dessous).

// MARK: Couleurs (clair / sombre)

enum TilesTheme {
    static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        func ns(_ v: UInt32) -> NSColor {
            NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                    blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        }
        return Color(nsColor: NSColor(name: nil, dynamicProvider: { trait in
            trait.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? ns(dark) : ns(light)
        }))
    }

    // 5.25 — le fond, les cartes et l'accent suivent la palette de l'app (fond papier, accent choisi)
    static var bg: Color { .appBg }
    static var card: Color { .cardBg }
    static let ink    = dynamic(0x1B1A17, 0xF0EDE6)
    static var muted: Color { .labelMuted }
    static var line: Color { .trackBg }
    static var blue: Color { .accentWarm }
    /// 5.41 — texte sur l'accent : blanc, ou encre si l'accent choisi est clair.
    static var onBlue: Color { AppLook.onAccent }
    static let red    = dynamic(0xB3261E, 0xFF8A7A)
    static let green  = dynamic(0x1F6B45, 0x7FD3A5)
    static let gold   = dynamic(0x8A5A00, 0xF0C36A)
    /// 5.41 — texte sur `green` (« Enregistré ») : blanc en clair, vert très foncé en sombre (le blanc y tombait à 1,8:1).
    static let onGreen = dynamic(0xFFFFFF, 0x0E2A1C)
    /// 5.41 — aplat sombre de la tuile Soutenance, dans les deux modes (en sombre, l'encre donnait un pavé crème).
    static let inverse = dynamic(0x1B1A17, 0x34322D)
    static let onInverse = dynamic(0xF0EDE6, 0xF0EDE6)

    static let radius: CGFloat = 22
    /// 5.41 — grandes cartes (chapitre, état vide, liste des chapitres).
    static let radiusLarge: CGFloat = 26
    static let padLarge = EdgeInsets(top: 20, leading: 24, bottom: 20, trailing: 24)
    static let pad = EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18)

    // 5.41 — échelle des tuiles : un rôle, une taille
    static let tileLabel = Font.system(size: 13, weight: .semibold)
    static let tileFigure = Font.system(size: 26, weight: .heavy).monospacedDigit()
    static let tileFigureText = Font.system(size: 20, weight: .heavy)
    static let tileCaption = Font.system(size: 12)
    static let factValue = Font.system(size: 17, weight: .bold).monospacedDigit()
    static let sectionTitle = Font.system(size: 15, weight: .semibold)

    /// Remplace l'espace fine des milliers par une espace insécable normale (lisible en grand corps).
    static func spaced(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: "\u{00A0}")
    }
    /// Un feuillet = 1 500 signes.
    static let sheetSize = 1500
}

// MARK: Profondeur des cartes (5.33)

/// Fin reflet en haut d'une carte : elle se détache du fond, surtout en sombre.
struct TilesCardHighlight<S: InsettableShape>: View {
    @Environment(\.colorScheme) private var scheme
    let shape: S
    var body: some View {
        shape
            .strokeBorder(LinearGradient(colors: [Color.white.opacity(scheme == .dark ? 0.10 : 0.75), .clear],
                                         startPoint: .top, endPoint: .center), lineWidth: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Surface d'une tuile de l'accueil : fond plein, ombre douce, reflet en haut.
struct TilesSurface<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let shape: S
    var fill: Color = TilesTheme.card
    func body(content: Content) -> some View {
        content
            .background(shape.fill(fill).shadow(color: .black.opacity(scheme == .dark ? 0.38 : 0.09), radius: 12, x: 0, y: 6))
            .overlay(TilesCardHighlight(shape: shape))
    }
}

extension View {
    func tilesSurface<S: InsettableShape>(_ shape: S, fill: Color = TilesTheme.card) -> some View {
        modifier(TilesSurface(shape: shape, fill: fill))
    }
}

// MARK: Tuile de l'accueil (5.41)

/// 5.41 — cadre commun des tuiles : hauteur fixe, marges `TilesTheme.pad`, rayon `TilesTheme.radius`.
/// Une tuile cliquable (`interactive`) montre un chevron en haut à droite et réagit au survol
/// (ombre un peu plus marquée, léger grossissement), sans mouvement si « Réduire les animations » est activé.
struct TilesTileFrame: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let background: Color
    var interactive: Bool = false
    var chevron: Color = TilesTheme.muted
    /// 5.41 — voile sombre posé sur l'aplat (sous le texte), 0 = aucun.
    var veil: Double = 0
    @State private var hovering = false

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: TilesTheme.radius, style: .continuous) }

    func body(content: Content) -> some View {
        content
            .padding(.trailing, interactive ? 12 : 0)
            // 5.26 — hauteur fixe : toutes les tuiles s'alignent, rien ne déborde sur la voisine
            .frame(maxWidth: .infinity, minHeight: 104, maxHeight: 104, alignment: .leading)
            .padding(TilesTheme.pad)
            .clipped()
            .background(shape.fill(Color.black.opacity(veil)))
            .tilesSurface(shape, fill: background)
            .background(hoverShadow)
            .overlay(alignment: .topTrailing) { chevronMark }
            .scaleEffect(interactive && hovering && !Motion.reduce ? 1.01 : 1)
            .onHover { inside in
                guard interactive else { return }
                withAppAnimation(Motion.quick) { hovering = inside }
            }
    }

    /// 5.41 — ombre supplémentaire au survol, sous la surface.
    private var hoverShadow: some View {
        let strength: Double = scheme == .dark ? 0.30 : 0.10
        return shape
            .fill(background)
            .shadow(color: Color.black.opacity(interactive && hovering ? strength : 0), radius: 18, x: 0, y: 10)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var chevronMark: some View {
        if interactive {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(chevron)
                .opacity(hovering ? 1 : 0.5)
                .padding(.top, 15)
                .padding(.trailing, 16)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// 5.41 — pastille des options de saisie (Import, Correction, Archives / Repos) : 28 pt, liseré `line`,
/// active = fond accent léger et texte à l'encre.
struct TilesPillStyle: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content
            .foregroundColor(active ? TilesTheme.ink : TilesTheme.muted)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Capsule().fill(active ? TilesTheme.blue.opacity(0.12) : Color.clear))
            .overlay(Capsule().stroke(TilesTheme.line, lineWidth: 1))
            .contentShape(Capsule())
            .fixedSize()
    }
}

// MARK: Titre de chapitre découpé (« 4. Titre : sous-titre »)

struct TilesChapterTitle {
    let number: String?
    let title: String
    let subtitle: String?

    init(_ name: String) {
        var rest = name.trimmingCharacters(in: .whitespaces)
        var num: String? = nil
        if let dot = rest.firstIndex(of: "."), dot > rest.startIndex,
           rest[rest.startIndex..<dot].allSatisfy({ $0.isNumber }) {
            num = String(rest[rest.startIndex..<dot])
            rest = String(rest[rest.index(after: dot)...]).trimmingCharacters(in: .whitespaces)
        }
        number = num
        if let r = rest.range(of: " : ") {
            title = String(rest[..<r.lowerBound])
            subtitle = String(rest[r.upperBound...])
        } else {
            title = rest
            subtitle = nil
        }
    }
}

// MARK: Vue

struct TilesDashboardView: View {
    @ObservedObject var store: DataStore
    @Binding var showSidebar: Bool

    @AppStorage("interfaceMode") private var interfaceMode: String = "VT"
    @AppStorage("forceDarkMode") private var forceDarkMode: Bool = false
    @AppStorage("forceLightMode") private var forceLightMode: Bool = false
    @AppStorage("monthlyRecapLastSeen") private var recapLastSeen: String = ""
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var pomodoroController: PomodoroAppController

    @State private var inputText: String = ""
    @State private var savedFlash = false
    /// 5.35 — la saisie en cours est un import (texte déjà écrit ailleurs) : elle ne comptera pas comme écriture du jour.
    @State private var markImport = false
    @State private var pastEntryDate: Date? = nil   // 5.39 — nil = aujourd'hui ; une date passée pour rattraper un oubli
    /// 5.40 — jour de relecture : le total baisse sans casser la série.
    @State private var markCorrection = false
    /// 5.40 — « Annuler » n'apparaît que si l'enregistrement a vraiment changé un total.
    @State private var lastSaveUndoable = false
    @State private var showRecap = false
    @State private var showDefensePicker = false   // 5.40 — date de soutenance réglable depuis la tuile
    @FocusState private var inputFocused: Bool

    private var project: Project? { store.activeProject }
    private var chapter: Chapter? { store.activeChapter }
    private var entryDate: Date { pastEntryDate ?? Date() }
    private var entryDateStr: String { pastEntryDate.map(DataStore.dateString(from:)) ?? DataStore.today }
    private var entryIsToday: Bool { entryDateStr == DataStore.today }

    /// Total de référence pour le delta : le dernier total aujourd'hui, celui de la veille pour une date passée.
    private var referenceTotal: Int? {
        guard let project, let chapter else { return nil }
        return entryIsToday ? store.latestTotal(for: chapter.id, in: project.id)
                            : chapter.previousTotal(before: entryDateStr)
    }

    /// 5.40 — total tapé, converti en signes en mode mots.
    private var typedChars: Int? { inputInt.map { store.charsFromInput($0) } }

    /// Saisie déjà enregistrée pour ce chapitre à la date choisie.
    private var dayEntry: DailyEntry? { chapter?.entryForDate(entryDateStr) }

    /// 5.40 — les cases reprennent l'état de la saisie du jour choisi (une journée « import » reste visible et décochable).
    private func syncDayFlags() {
        markImport = dayEntry?.isImport ?? false
        markCorrection = dayEntry?.isCorrection ?? false
    }

    /// Date passée : une saisie suivante plus basse que le total tapé comptera en baisse ce jour-là.
    private var laterLowerEntry: DailyEntry? {
        guard !entryIsToday, let typed = typedChars, let chapter else { return nil }
        return chapter.entries.filter { $0.date > entryDateStr }.min(by: { $0.date < $1.date })
            .flatMap { $0.totalCount < typed ? $0 : nil }
    }
    private var unitWord: String { store.data.useWordCount ? "mots" : "signes" }

    private func num(_ value: Int) -> String {
        // 5.32 — espace normale entre les milliers : l'espace fine disparaissait dans les grands chiffres
        TilesTheme.spaced(DataStore.formatNumber(store.data.useWordCount ? value / 5 : value))
    }

    private var inputInt: Int? {
        let cleaned = inputText.filter { !$0.isWhitespace && $0 != "\u{00A0}" && $0 != "\u{202F}" }
        guard !cleaned.isEmpty else { return nil }
        return Int(cleaned)
    }

    private var recap: MonthlyRecap {
        MonthlyRecap.compute(store: store, monthStart: MonthlyRecap.previousMonthStart())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                // 5.25 — d'abord le chapitre actif, seul ; le reste vient ensuite, en plus petit
                if let project, let chapter {
                    heroCard(project: project, chapter: chapter)
                } else {
                    emptyCard
                }
                entryBar   // 5.29 : la saisie remonte juste sous le chapitre (demande de Clem)
                sectionLabel("Chiffres du jour")   // 5.41 — le titre de page reste « Aujourd'hui »
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ringTile(title: "Jour", value: store.dailyProgress, goal: store.effectiveDailyGoal, color: TilesTheme.blue)
                    ringTile(title: "Semaine", value: store.weeklyProgress, goal: store.data.weeklyGoal, color: TilesTheme.ink)
                    ringTile(title: MonthlyRecap.monthName(Date()).capitalized, value: store.currentCalendarMonthProgress,
                             goal: store.data.monthlyGoal, color: TilesTheme.ink)
                    streakTile
                    tile { TilesSlotContent(store: store) }
                    tile { TilesPaceContent(store: store) }   // 5.38 : sixième tuile, la ligne est pleine sur grand écran
                }
                TilesMonthBand(store: store)   // 5.38 : le rythme des 30 derniers jours, d'un coup d'œil
                if let project {
                    sectionLabel("Projet · \(project.name)")   // 5.41
                    TilesChapterList(store: store, project: project) { picked in
                        select(chapter: picked.id, in: project.id)
                    }
                }
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    deadlineTile
                    defenseTile
                    recapTile
                    nextBadgeTile
                    classicTile
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            .padding(.bottom, 20)
            .frame(maxWidth: 1560)
            .frame(maxWidth: .infinity)
        }
        .background(TilesTheme.bg.ignoresSafeArea())
        .sheet(isPresented: $showRecap) {
            MonthlyRecapView(store: store, recap: recap)
        }
        .onAppear {
            presentRecapIfDue()
            inputFocused = true   // 5.32 : prêt à saisir dès l'ouverture
            syncDayFlags()
        }
        .onChange(of: store.activeChapter?.id) { _, _ in syncDayFlags() }   // 5.40
        .onReceive(NotificationCenter.default.publisher(for: .dashboardSave)) { _ in save() }
        .onReceive(NotificationCenter.default.publisher(for: .dashboardFocusInput)) { _ in inputFocused = true }
    }

    // 5.41 — 210 au lieu de 190 : les légendes sur deux lignes ne sont plus coupées
    private var gridColumns: [GridItem] { [GridItem(.adaptive(minimum: 210, maximum: 420), spacing: 14)] }

    private func sectionLabel(_ text: String) -> some View {
        // 5.41 — vrai titre de section, aligné sur le texte des tuiles
        Text(text)
            .font(TilesTheme.sectionTitle)
            .foregroundColor(TilesTheme.ink.opacity(0.75))
            .lineLimit(1)
            .padding(.top, 10)
            .padding(.leading, 18)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: En-tête

    private var header: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.longDate(Date()))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(TilesTheme.muted)
                Text("Aujourd'hui")
                    .font(.system(size: 26, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundColor(TilesTheme.ink)
            }
            Spacer()
            // 5.41 — trois groupes : Pomodoro ; Notes, Sprint, Sanctuaire ; affichage (barre latérale, clair/sombre)
            HStack(alignment: .center, spacing: 16) {
                // 5.26 — raccourci Pomodoro : lance un bloc sur le chapitre actif (clic droit : durée, arrêt)
                PomodoroQuickControl(store: store)
                headerToolsGroup
                Rectangle()
                    .fill(TilesTheme.line)
                    .frame(width: 1, height: 18)
                    .accessibilityHidden(true)
                headerDisplayGroup
            }
        }
    }

    /// 5.41 — raccourcis d'écriture (5.36 : Sprint et Sanctuaire, 5.40 : Notes).
    private var headerToolsGroup: some View {
        HStack(spacing: 8) {
            headerButton(systemImage: "note.text", help: "Notes du chapitre : plan, idées, blocages, prochaine étape") {
                NotificationCenter.default.post(name: .showChapterNotes, object: nil)   // 5.40
            }
            headerButton(systemImage: "bolt.fill", help: "Sprint d'écriture (⇧⌘T)") {
                NotificationCenter.default.post(name: .showWritingSprint, object: nil)
            }
            headerButton(systemImage: "moon.stars.fill", help: "Sanctuaire (⌥⇧⌘K)") {
                NotificationCenter.default.post(name: .showSanctuary, object: nil)
            }
        }
    }

    /// 5.41 — réglages d'affichage : barre latérale, clair / sombre.
    private var headerDisplayGroup: some View {
        HStack(spacing: 8) {
            headerButton(systemImage: "sidebar.left", help: showSidebar ? "Masquer la barre latérale" : "Afficher la barre latérale") {
                withAppAnimation(Motion.panel) { showSidebar.toggle() }
            }
            headerButton(systemImage: colorScheme == .dark ? "sun.max.fill" : "moon.fill",
                         help: colorScheme == .dark ? "Passer en clair" : "Passer en sombre") {
                let goDark = colorScheme != .dark
                forceDarkMode = goDark
                forceLightMode = !goDark
            }
        }
    }

    private func headerButton(systemImage: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(TilesTheme.ink)
                .frame(width: 34, height: 34)
                .appGlass(in: Circle(), fallback: TilesTheme.card)
        }
        .buttonStyle(.pressable)
        .help(help)
        .accessibilityLabel(help)
    }

    // MARK: Chapitre en cours

    private func heroCard(project: Project, chapter: Chapter) -> some View {
        let parts = TilesChapterTitle(chapter.name)
        let latest = store.latestTotal(for: chapter.id, in: project.id)
        let ratio = chapter.goal > 0 ? min(1, Double(latest) / Double(chapter.goal)) : 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                chapterMenu(project: project, chapter: chapter, parts: parts)
                Spacer()
                if let info = deadlineInfo(chapter.deadline) {
                    Text(info.text)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(TilesTheme.red)
                }
            }
            HStack(alignment: .bottom, spacing: 20) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(parts.title)
                        .font(.system(size: 26, weight: .regular, design: .serif))
                        .tracking(-0.3)
                        .foregroundColor(TilesTheme.ink)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle = parts.subtitle {
                        Text(subtitle)
                            .font(.system(size: 14, design: .serif).italic())
                            .foregroundColor(TilesTheme.muted)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(num(latest))
                        .font(.system(size: 50, weight: .heavy).monospacedDigit())
                        .tracking(-0.4)
                        .foregroundColor(TilesTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                        .appAnimation(Motion.progress, value: latest)
                    Text(heroCaption(latest: latest, goal: chapter.goal))
                        .font(.system(size: 12))
                        .foregroundColor(TilesTheme.muted)
                        .lineLimit(1)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(TilesTheme.line)
                    Capsule().fill(TilesTheme.blue)
                        .frame(width: max(ratio > 0 ? 10 : 0, geo.size.width * ratio))
                        .appAnimation(Motion.progress, value: ratio)
                }
            }
            .frame(height: 10)
            .accessibilityElement()
            .accessibilityLabel("Progression du chapitre")
            .accessibilityValue("\(Int(ratio * 100)) %")
            chapterFacts(project: project, chapter: chapter, latest: latest)
        }
        .padding(TilesTheme.padLarge)   // 5.41 — marges et rayon des grandes cartes
        .tilesSurface(RoundedRectangle(cornerRadius: TilesTheme.radiusLarge, style: .continuous))
    }

    /// Les chiffres du chapitre actif, et seulement eux.
    private func chapterFacts(project: Project, chapter: Chapter, latest: Int) -> some View {
        let today = chapter.increment(for: DataStore.today)
        let remaining = max(0, chapter.goal - latest)
        let pace = store.requiredPacePerDay(for: chapter, in: project)
        let deadline = deadlineInfo(chapter.deadline)
        let lastEntry = (chapter.entries.max(by: { $0.date < $1.date })?.date).flatMap(DataStore.parseDate)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 12, alignment: .topLeading)],
                         alignment: .leading, spacing: 12) {
            fact("Aujourd'hui", (today < 0 ? "−" : "+") + num(abs(today)), color: TilesTheme.blue)
            fact("Reste", chapter.goal > 0 ? num(remaining) : "—")
            fact("Échéance", deadline?.short ?? "—")   // 5.38 : le rouge reste au seul rappel du haut de la carte
            fact("À écrire par jour", pace.map { num($0) } ?? "—")
            fact("Avancement", chapter.goal > 0 ? "\(Int(Double(latest) / Double(chapter.goal) * 100)) %" : "—")
            fact("Dernière saisie", lastEntry.map(Self.dayMonth) ?? "—")
        }
        .padding(.top, 2)
    }

    private func fact(_ label: String, _ value: String, color: Color = TilesTheme.ink) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: AppLook.fs(11), weight: .semibold))   // 5.41
                .foregroundColor(TilesTheme.muted)
            Text(value)
                .font(TilesTheme.factValue)   // 5.41
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func heroCaption(latest: Int, goal: Int) -> String {
        var s = goal > 0 ? "\(unitWord) sur \(num(goal))" : unitWord
        if !store.data.useWordCount {
            let done = latest / TilesTheme.sheetSize
            if goal > 0 {
                let all = Int((Double(goal) / Double(TilesTheme.sheetSize)).rounded(.up))
                s += " · \(done) feuillets sur \(all)"
            } else {
                s += " · \(done) feuillets"
            }
            // Format de page réglé autrement que le feuillet : on donne aussi les pages.
            if let cpp = store.charsPerPage, cpp != TilesTheme.sheetSize, let pages = store.pagesLabel(latest) {
                s += " · " + pages
            }
        }
        return s
    }

    private func chapterMenu(project: Project, chapter: Chapter, parts: TilesChapterTitle) -> some View {
        let label: String = {
            var s = parts.number.map { "Chapitre \($0)" } ?? project.name
            if let status = chapter.status { s += " · " + status.label.lowercased() }
            return s
        }()
        return Menu {
            ForEach(store.data.projects.filter { !$0.isArchived }) { p in
                Menu(p.name) {
                    ForEach(p.chapters.filter { !$0.isArchived }) { c in
                        Button(c.name) { select(chapter: c.id, in: p.id) }
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(label).font(.system(size: 13, weight: .semibold))
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .foregroundColor(TilesTheme.muted)   // 5.33 : libellé neutre
        }
        .menuStyle(.borderlessButton)
        .tint(TilesTheme.muted)   // 5.36 : le menu prenait la teinte d'accent malgré la couleur du libellé
        .fixedSize()
        .help("Changer de chapitre")
    }

    private func select(chapter chapterId: UUID, in projectId: UUID) {
        guard let idx = store.data.projects.firstIndex(where: { $0.id == projectId }) else { return }
        store.data.activeProjectId = projectId
        store.data.projects[idx].activeChapterId = chapterId
        store.save()
        inputText = ""
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Aucun chapitre sélectionné")
                .font(.system(size: 24, weight: .regular, design: .serif))
                .foregroundColor(TilesTheme.ink)
            Text("Choisis ou crée un chapitre dans la barre latérale pour commencer à saisir.")
                .font(.system(size: 14))
                .foregroundColor(TilesTheme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(TilesTheme.padLarge)   // 5.41 — comme la carte du chapitre
        .tilesSurface(RoundedRectangle(cornerRadius: TilesTheme.radiusLarge, style: .continuous))
    }

    // MARK: Tuiles

    /// 5.41 — `interactive` : tuile cliquable (chevron, survol) ; `veil` : voile sombre sur l'aplat.
    private func tile<Content: View>(background: Color = TilesTheme.card, interactive: Bool = false,
                                     chevron: Color = TilesTheme.muted, veil: Double = 0,
                                     @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .modifier(TilesTileFrame(background: background, interactive: interactive, chevron: chevron, veil: veil))
    }

    /// 5.41 — libellé de tuile (échelle commune).
    private func tileLabel(_ text: String, color: Color = TilesTheme.muted) -> some View {
        Text(text)
            .font(TilesTheme.tileLabel)
            .foregroundColor(color)
            .lineLimit(1)
    }

    /// 5.41 — chiffre de tuile : 26 pour un nombre, 20 pour un mot (« Aucune », « Dépassée »…).
    private func tileFigure(_ text: String, color: Color = TilesTheme.ink) -> some View {
        let numeric: Bool = text.contains(where: { $0.isNumber })
        return Text(text)
            .font(numeric ? TilesTheme.tileFigure : TilesTheme.tileFigureText)
            .tracking(numeric ? -0.3 : 0)
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    /// 5.41 — légende de tuile : deux lignes au plus (plus de coupure), texte complet au survol.
    private func tileCaption(_ text: String, color: Color = TilesTheme.muted) -> some View {
        Text(text)
            .font(TilesTheme.tileCaption)
            .foregroundColor(color)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
            .help(text)
    }

    private func ringTile(title: String, value: Int, goal: Int, color: Color) -> some View {
        let ratio = goal > 0 ? min(1, max(0, Double(value) / Double(goal))) : 0
        return tile {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(TilesTheme.line, lineWidth: 9)
                    Circle()
                        .trim(from: 0, to: ratio)
                        .stroke(color, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .appAnimation(Motion.progress, value: ratio)
                }
                .frame(width: 62, height: 62)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    tileLabel(title)   // 5.33 : libellés en gris, l'accent reste à l'anneau du jour
                    Text(num(value))
                        .font(TilesTheme.tileFigure)   // 5.41 — échelle commune
                        .tracking(-0.3)
                        .foregroundColor(TilesTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                    Text(goal > 0 ? "sur \(num(goal))" : "pas d'objectif")
                        .font(TilesTheme.tileCaption)
                        .foregroundColor(TilesTheme.muted)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(Int(ratio * 100)) % de l'objectif")
    }

    private var streakTile: some View {
        let streak = store.currentStreak
        return tile {
            VStack(alignment: .leading, spacing: 7) {
                tileLabel("Série · record \(store.longestStreak) j")
                tileFigure(streak > 1 ? "\(streak) jours" : "\(streak) jour")
                TilesDayChain(store: store, days: 7, bars: true)   // 5.33 : sept traits, plus légers que les pastilles à lettres
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var deadlineTile: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let next = store.chaptersWithDeadlines.first { item in
            guard let d = item.chapter.deadline.flatMap(DataStore.parseDate) else { return false }
            return Calendar.current.startOfDay(for: d) >= today
        }
        // 5.40 — les échéances dépassées ne disparaissent plus de la tuile
        let overdue = store.chaptersWithDeadlines.filter { item in
            guard let d = item.chapter.deadline.flatMap(DataStore.parseDate) else { return false }
            return Calendar.current.startOfDay(for: d) < today
        }
        return Button {
            NotificationCenter.default.post(name: .navigateToDeadlines, object: nil)
        } label: { deadlineTileContent(next: next, overdue: overdue) }
        .buttonStyle(.pressable)   // 5.41 — retour à l'appui, comme les autres tuiles cliquables
        .help("Ouvrir la page Échéances")
        .contextMenu {
            if let first = overdue.first {
                Button("Reporter « \(first.chapter.shortLabel) » d'une semaine") { postpone(first, days: 7) }
                Button("Reporter « \(first.chapter.shortLabel) » d'un mois") { postpone(first, days: 30) }
            }
        }
    }

    /// 5.40 — même report que sur la page Échéances : nouvelle date à compter d'aujourd'hui.
    private func postpone(_ item: (project: Project, chapter: Chapter), days: Int) {
        guard let p = store.data.projects.firstIndex(where: { $0.id == item.project.id }),
              let c = store.data.projects[p].chapters.firstIndex(where: { $0.id == item.chapter.id }),
              let target = Calendar.current.date(byAdding: .day, value: days, to: Date()) else { return }
        store.data.projects[p].chapters[c].deadline = DataStore.dateString(from: target)
        store.save()
    }

    private func deadlineTileContent(next: (project: Project, chapter: Chapter)?,
                                     overdue: [(project: Project, chapter: Chapter)]) -> some View {
        let overdueNote = overdue.isEmpty ? "" : " · \(overdue.count) dépassée\(overdue.count > 1 ? "s" : "")"
        return tile(interactive: true) {
            VStack(alignment: .leading, spacing: 6) {
                if let next, let info = deadlineInfo(next.chapter.deadline) {
                    tileLabel("Échéance · \(next.chapter.shortLabel)", color: TilesTheme.red)
                    tileFigure(info.short)
                    tileCaption(deadlineCaption(for: next.chapter, in: next.project) + overdueNote)
                } else if let first = overdue.first {
                    tileLabel("Échéance · \(first.chapter.shortLabel)", color: TilesTheme.red)
                    tileFigure("Dépassée")
                    tileCaption(overdue.count > 1
                                ? "\(overdue.count) échéances dépassées · clic droit pour reporter"
                                : "Clic droit pour reporter d'une semaine ou d'un mois")
                } else {
                    tileLabel("Échéance")
                    tileFigure("Aucune")
                    tileCaption("Aucune échéance à venir.")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func deadlineCaption(for chapter: Chapter, in project: Project) -> String {
        var s = chapter.deadline.flatMap(DataStore.parseDate).map(Self.dayMonth) ?? ""
        if let pace = store.requiredPacePerDay(for: chapter, in: project) {
            s += " · \(num(pace)) \(unitWord) par jour pour tenir"
        }
        return s
    }

    private var defenseTile: some View {
        Button { showDefensePicker = true } label: { defenseTileContent }
            .buttonStyle(.pressable)   // 5.41
            .help("Régler la date de soutenance")
            // 5.40 — la date se règle ici, sans passer par l'affichage Classique
            .popover(isPresented: $showDefensePicker, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Date de soutenance visée")
                        .font(.system(size: 13, weight: .semibold))
                    DatePicker("", selection: Binding(
                        get: { store.targetDefenseDate ?? Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date() },
                        set: { store.targetDefenseDate = $0 }
                    ), in: Date()..., displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                    if store.targetDefenseDate != nil {
                        Button("Retirer la date") {
                            store.targetDefenseDate = nil
                            showDefensePicker = false
                        }
                    }
                }
                .padding(14)
            }
    }

    /// 5.41 — aplat `inverse` et textes `onInverse` : sombre dans les deux modes (l'encre donnait un pavé crème en sombre).
    private var defenseTileContent: some View {
        let soft: Color = TilesTheme.onInverse.opacity(0.8)
        return tile(background: TilesTheme.inverse, interactive: true, chevron: TilesTheme.onInverse) {
            VStack(alignment: .leading, spacing: 6) {
                tileLabel("Soutenance", color: soft)
                if let date = store.targetDefenseDate {
                    let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()),
                                                               to: Calendar.current.startOfDay(for: date)).day ?? 0
                    tileFigure(days >= 0 ? "\(days) jours" : "Passée", color: TilesTheme.onInverse)
                    tileCaption(Self.fullDate(date) + (thesisPercent.map { " · \($0) % des chapitres écrits" } ?? ""),
                                color: soft)
                } else {
                    tileFigure("À définir", color: TilesTheme.onInverse)
                    tileCaption("Clique pour choisir la date.", color: soft)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Part écrite des chapitres du projet actif (hors archivés et hors total).
    private var thesisPercent: Int? {
        guard let project else { return nil }
        let chapters = project.chapters.filter { !$0.isArchived && $0.excludedFromThesisTotal != true && $0.goal > 0 }
        let goal = chapters.reduce(0) { $0 + $1.goal }
        guard goal > 0 else { return nil }
        let written = chapters.reduce(0) { $0 + store.latestTotal(for: $1.id, in: project.id) }
        return Int((Double(written) / Double(goal) * 100).rounded())
    }

    private var recapTile: some View {
        let r = recap
        // 5.41 — voile léger sur l'aplat en sombre seulement : l'accent y était trop vif
        let veil: Double = colorScheme == .dark ? 0.12 : 0
        return Button { showRecap = true } label: {
            tile(background: TilesTheme.blue, interactive: true, chevron: TilesTheme.onBlue, veil: veil) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Récap du mois")
                        .font(TilesTheme.tileLabel)
                        .lineLimit(1)
                    Text(r.monthName.capitalized)
                        .font(.system(size: 26, weight: .regular, design: .serif))   // 5.41 — le serif reste au mois
                        .tracking(-0.6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    HStack {
                        Text("\(num(r.total)) \(unitWord), \(r.writingDays) \(r.writingDays > 1 ? "jours" : "jour") d'écriture")
                            .font(.system(size: 13, weight: .semibold))   // 5.41 — légende lisible sur l'aplat
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 8)
                        // 5.41 — pastille inversée : fond `onBlue`, texte à l'accent (contraste identique à l'aplat)
                        Text("Voir")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(TilesTheme.blue)
                            .padding(.horizontal, 14)
                            .frame(height: 28)
                            .background(Capsule().fill(TilesTheme.onBlue))
                            .fixedSize()
                    }
                }
                .foregroundColor(TilesTheme.onBlue)
            }
        }
        .buttonStyle(.pressable)
        .help("Ouvrir le récap de \(r.monthName)")
    }

    /// 5.30 — accomplissement le plus proche ; ouvre la page Accomplissements.
    private var nextBadgeTile: some View {
        Button {
            NotificationCenter.default.post(name: .showAchievements, object: nil)
        } label: {
            tile(interactive: true) { TilesNextBadgeContent(store: store) }
        }
        .buttonStyle(.pressable)
        .help("Ouvrir les accomplissements")
    }

    private var classicTile: some View {
        Button { interfaceMode = "VA" } label: {
            tile(interactive: true) {
                VStack(alignment: .leading, spacing: 6) {
                    tileLabel("Tableau de bord complet")
                    Text("Tous les widgets")
                        .font(TilesTheme.tileFigureText)   // 5.41
                        .foregroundColor(TilesTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    tileCaption("Tous les widgets. Retour ici par le menu Affichage.")
                }
            }
        }
        .buttonStyle(.pressable)
        .help("Afficher le tableau de bord complet (⌥⌘1)")
    }

    // MARK: Saisie

    /// 5.41 — la barre ne déborde plus en fenêtre moyenne (le champ tombait à 0) : une ligne si tout tient,
    /// sinon deux étages dans la même surface (saisie en haut, date et options en dessous).
    private var entryBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                entrySingleLine
                entryTwoLines
            }
            .padding(8)
            .tilesSurface(RoundedRectangle(cornerRadius: TilesTheme.radius, style: .continuous))
            .overlay(pastEntryOutline)
            .onChange(of: pastEntryDate) { _, _ in
                syncDayFlags()
                inputText = entryIsToday ? "" : (dayEntry.map { "\(store.inputFromChars($0.totalCount))" } ?? "")
            }
            if let later = laterLowerEntry, let laterDate = DataStore.parseDate(later.date) {
                Text("Le total du \(Self.dayMonth(laterDate)) (\(num(later.totalCount))) est plus bas : ce jour-là comptera en baisse.")
                    .font(.system(size: 12))
                    .foregroundColor(TilesTheme.muted)
                    .padding(.leading, 18)
            }
        }
    }

    /// 5.41 — liseré ambre quand la saisie porte sur un jour passé.
    @ViewBuilder
    private var pastEntryOutline: some View {
        if pastEntryDate != nil {
            RoundedRectangle(cornerRadius: TilesTheme.radius, style: .continuous)
                .strokeBorder(Color.semAmber, lineWidth: 1.5)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// 5.41 — grand écran : tout sur une ligne.
    private var entrySingleLine: some View {
        HStack(spacing: 10) {
            entryChapterLabel
            entryDateControls
            entryField
            entryDelta
            entryFlags
            entryUndoButton
            entrySaveButton
        }
        .frame(height: 40)
    }

    /// 5.41 — fenêtre moyenne : saisie (40 pt), puis date et options (28 pt).
    private var entryTwoLines: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                entryChapterLabel
                entryField
                entryDelta
                entryUndoButton
                entrySaveButton
            }
            .frame(height: 40)
            HStack(spacing: 8) {
                entryDateControls
                Spacer(minLength: 8)
                entryFlags
            }
            .frame(minHeight: 28)
            .padding(.leading, 4)
        }
    }

    @ViewBuilder
    private var entryChapterLabel: some View {
        if let chapter {
            Text(chapter.shortLabel)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(TilesTheme.ink)
                .lineLimit(1)
                .fixedSize()
                .padding(.leading, 12)
        }
    }

    /// 5.39 — date de la saisie : aujourd'hui par défaut, une date passée pour rattraper un oubli.
    /// 5.40 — journée d'archives, de séminaire ou de repos (série préservée, quota à 0).
    private var entryDateControls: some View {
        HStack(spacing: 8) {
            if pastEntryDate != nil { pastEntryBadge }
            CompactDatePicker(date: Binding(
                get: { entryDate },
                set: { pastEntryDate = Calendar.current.isDateInToday($0) ? nil : $0 }
            ), maxDate: Date())
                .fixedSize()
                .help("Date de la saisie : choisir un jour passé pour rattraper un oubli")
            DayOffMenuButton(store: store, date: entryDateStr, compact: true)
                .fixedSize()
        }
    }

    /// 5.41 — « Saisie du 27 novembre » et retour à aujourd'hui.
    private var pastEntryBadge: some View {
        HStack(spacing: 5) {
            Text("Saisie du \(Self.dayMonth(entryDate))")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color.semAmber)
                .lineLimit(1)
                .fixedSize()
            Button { pastEntryDate = nil } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundColor(Color.semAmber)
                    .contentShape(Circle())
            }
            .buttonStyle(.pressable)
            .help("Revenir à aujourd'hui")
            .accessibilityLabel("Revenir à aujourd'hui")
        }
    }

    private var entryField: some View {
        TextField(entryPlaceholder, text: $inputText)
            .textFieldStyle(.plain)
            .font(.system(size: 17, weight: .semibold).monospacedDigit())
            .foregroundColor(TilesTheme.ink)
            .focused($inputFocused)
            .onSubmit { save() }
            .padding(.horizontal, 14)
            .frame(height: 40)
            // 5.41 — largeur minimale : le champ ne disparaît plus quand la fenêtre se resserre
            .frame(minWidth: 160, idealWidth: 260, maxWidth: .infinity)
            .background(Capsule().fill(TilesTheme.bg))
            .accessibilityLabel("Total du chapitre")
    }

    @ViewBuilder
    private var entryDelta: some View {
        if let delta = typedDelta {
            Text((delta < 0 ? "−" : "+") + num(abs(delta)))
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                .foregroundColor(TilesTheme.blue)
                .fixedSize()
        }
    }

    /// 5.35 / 5.40 — cases Import et Correction (mêmes conditions d'affichage qu'avant).
    @ViewBuilder
    private var entryFlags: some View {
        if let delta = typedDelta {
            if delta > 0 || markImport { importToggle }
            if delta < 0 { correctionToggle }
        }
    }

    /// 5.32 — revenir en arrière tout de suite après une saisie. 5.41 : bouton rond.
    @ViewBuilder
    private var entryUndoButton: some View {
        if savedFlash && lastSaveUndoable {
            Button {
                store.undo()
                withAppAnimation(Motion.quick) { savedFlash = false }
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(TilesTheme.ink)
                    .frame(width: 40, height: 40)
                    .overlay(Circle().stroke(TilesTheme.line, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.pressable)
            .help("Annuler l'enregistrement")
            .accessibilityLabel("Annuler l'enregistrement")
        }
    }

    private var entrySaveButton: some View {
        Button(action: save) {
            Text(savedFlash ? "Enregistré" : "Enregistrer")
                .font(.system(size: 14, weight: .semibold))
                // 5.41 — « Enregistré » : texte `onGreen` (le blanc tombait à 1,8:1 sur le vert du mode sombre)
                .foregroundColor(savedFlash ? TilesTheme.onGreen : (canSave ? TilesTheme.onBlue : TilesTheme.muted))
                .padding(.horizontal, 20)
                .frame(height: 40)
                // 5.32 — bouton inactif en gris neutre (l'accent atténué donnait un marron terne)
                .background(Capsule().fill(savedFlash ? TilesTheme.green : (canSave ? TilesTheme.blue : TilesTheme.line)))
                .fixedSize()
        }
        .buttonStyle(.plain)
        .disabled(!canSave)
        .help(entryIsToday ? "Enregistrer le total du jour (⌘S)" : "Enregistrer le total du \(Self.dayMonth(entryDate)) (⌘S)")
    }

    private var canSave: Bool { inputInt != nil && chapter != nil }

    /// 5.35 — case « Import » : à cocher quand on colle du texte déjà écrit ailleurs.
    private var importToggle: some View {
        Button { markImport.toggle() } label: {
            HStack(spacing: 5) {
                Image(systemName: markImport ? "checkmark.square.fill" : "square")
                    .font(.system(size: 12))
                Text("Import")
                    .font(.system(size: 12, weight: .medium))
            }
            .modifier(TilesPillStyle(active: markImport))   // 5.41 — pastille 28 pt, comme la ligne des options
        }
        .buttonStyle(.pressable)
        .help("Cocher si ce texte vient d'ailleurs (import) : il s'ajoute au total du chapitre, sans compter comme écriture du jour")
        .accessibilityLabel("Marquer cette saisie comme un import")
        .accessibilityAddTraits(markImport ? .isSelected : [])
    }

    /// 5.40 — case « Correction » quand le total baisse (texte retiré en relisant) : le jour compte pour la série.
    private var correctionToggle: some View {
        Button { markCorrection.toggle() } label: {
            HStack(spacing: 5) {
                Image(systemName: markCorrection ? "checkmark.square.fill" : "square")
                    .font(.system(size: 12))
                Text("Correction")
                    .font(.system(size: 12, weight: .medium))
            }
            .modifier(TilesPillStyle(active: markCorrection))   // 5.41 — pastille 28 pt, comme la ligne des options
        }
        .buttonStyle(.pressable)
        .help("Cocher si le total baisse parce que tu as retiré du texte en relisant : le jour compte pour la série")
        .accessibilityLabel("Marquer cette journée comme une correction")
        .accessibilityAddTraits(markCorrection ? .isSelected : [])
    }

    private var entryPlaceholder: String {
        guard let reference = referenceTotal else { return "Total du chapitre" }
        return entryIsToday ? "Total du chapitre (actuel : \(num(reference)))"
                            : "Total au \(Self.dayMonth(entryDate)) (avant : \(num(reference)))"
    }

    private var typedDelta: Int? {
        guard let typed = typedChars, let reference = referenceTotal else { return nil }
        return typed - reference
    }

    private func save() {
        guard let count = typedChars, let project, let chapter else { return }
        let previousValue = dayEntry?.totalCount ?? 0
        let isCorrection = markCorrection && (typedDelta ?? 0) < 0
        withAppAnimation(Motion.progress) {
            store.setTotalForDate(count, for: chapter.id, in: project.id, date: entryDateStr, isCorrection: isCorrection)
        }
        // 5.40 — la case enregistre son état réel (une journée cochée « import » par erreur se décoche ici)
        store.setEntryImport(markImport, chapterId: chapter.id, date: entryDateStr)
        lastSaveUndoable = count != previousValue
        inputText = ""
        pastEntryDate = nil   // 5.39 — après un rattrapage, la saisie revient sur aujourd'hui
        syncDayFlags()
        AchievementCatalog.announceNew(store: store, sessions: pomodoroController.data.sessions)   // 5.30
        withAppAnimation(Motion.quick) { savedFlash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
            withAppAnimation(Motion.quick) { savedFlash = false }
        }
    }

    // MARK: Récap du mois : affichage automatique

    /// Le récap du mois écoulé s'ouvre une fois, à la première ouverture du mois.
    private func presentRecapIfDue() {
        let key = MonthlyRecap.monthKey(MonthlyRecap.previousMonthStart())
        guard recapLastSeen != key else { return }
        guard !recapLastSeen.isEmpty else {
            // Première utilisation de l'affichage Tuiles : pas d'ouverture surprise.
            recapLastSeen = key
            return
        }
        recapLastSeen = key
        if recap.total != 0 || recap.previousTotal != 0 { showRecap = true }
    }

    // MARK: Dates

    private func deadlineInfo(_ deadline: String?) -> (text: String, short: String)? {
        guard let date = deadline.flatMap(DataStore.parseDate) else { return nil }
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day ?? 0
        if days > 1 { return ("À rendre dans \(days) jours", "\(days) jours") }
        if days == 1 { return ("À rendre demain", "Demain") }
        if days == 0 { return ("À rendre aujourd'hui", "Aujourd'hui") }
        return ("Échéance dépassée de \(-days) jour\(days < -1 ? "s" : "")", "Dépassée")
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateFormat = format
        return f
    }

    static func longDate(_ date: Date) -> String {
        let s = formatter("EEEE d MMMM").string(from: date)
        return s.prefix(1).uppercased() + s.dropFirst()
    }
    static func dayMonth(_ date: Date) -> String { formatter("d MMMM").string(from: date) }
    static func fullDate(_ date: Date) -> String { formatter("d MMMM yyyy").string(from: date) }
}
