import SwiftUI

// MARK: - 5.24 Affichage « Tuiles » : chaîne des jours, chapitres, créneau, session
// Ces blocs reprennent des fonctions qui existent déjà (calendrier d'écriture, bornes
// d'objectif, créneaux, minuteur) : ils ne font que les montrer sur le nouvel accueil.

// MARK: Chaîne des jours (statuts du calendrier d'écriture)

struct TilesDayChain: View {
    @ObservedObject var store: DataStore
    var days: Int = 14
    /// 5.33 — traits fins (tuile Série) au lieu des pastilles à lettre.
    var bars: Bool = false

    private enum DayState { case written, neutral, missed, today }
    private struct Item { let date: Date; let state: DayState; var isToday = false }

    private var items: [Item] {
        let cal = DataStore.gregorianCal
        // 5.40 — mêmes jours que la série : un jour « Correction » compte, il n'est plus « manqué »
        let active = store.activeWritingDays
        let today = cal.startOfDay(for: Date())
        var out: [Item] = []
        for offset in (0..<days).reversed() {
            guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let written = active.contains(DataStore.dateString(from: date))
            let state: DayState
            if written { state = .written }
            else if offset == 0 { state = .today }
            else if store.isNeutralStreakDay(date) { state = .neutral }
            else { state = .missed }
            out.append(Item(date: date, state: state, isToday: offset == 0))
        }
        return out
    }

    private static let letters = ["D", "L", "M", "M", "J", "V", "S"]

    var body: some View {
        HStack(spacing: bars ? 5 : 4) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                if bars { bar(item) } else { cell(item) }
            }
        }
        .fixedSize()
        .accessibilityElement()
        .accessibilityLabel("Les \(days) derniers jours")
        .accessibilityValue("\(items.filter { $0.state == .written }.count) jours écrits")
    }

    private func bar(_ item: Item) -> some View {
        let fill: Color
        let help: String
        switch item.state {
        case .written: fill = item.isToday ? TilesTheme.blue : TilesTheme.ink; help = "écrit"
        case .neutral: fill = TilesTheme.line; help = "non prévu, repos ou pause"
        // 5.41 — jours manqués et aujourd'hui plus lisibles (0,55 → 0,7 ; 0,35 → 0,5)
        case .missed:  fill = TilesTheme.red.opacity(0.7); help = "jour prévu, non écrit"
        case .today:   fill = TilesTheme.blue.opacity(0.5); help = "aujourd'hui, pas encore écrit"
        }
        return Capsule().fill(fill)
            .frame(width: 18, height: 5)
            .help("\(TilesDashboardView.dayMonth(item.date)) : \(help)")
    }

    private func cell(_ item: Item) -> some View {
        let weekday = DataStore.gregorianCal.component(.weekday, from: item.date)
        let letter = Self.letters[max(0, min(6, weekday - 1))]
        let fill: Color
        let stroke: Color
        let text: Color
        let dashed: Bool
        let help: String
        switch item.state {
        case .written:
            fill = TilesTheme.ink; stroke = .clear; text = TilesTheme.card; dashed = false; help = "écrit"
        case .neutral:
            fill = .clear; stroke = TilesTheme.line; text = TilesTheme.muted; dashed = true; help = "non prévu, repos ou pause"
        case .missed:
            fill = TilesTheme.red.opacity(0.16); stroke = .clear; text = TilesTheme.red; dashed = false; help = "jour prévu, non écrit"
        case .today:
            fill = .clear; stroke = TilesTheme.blue; text = TilesTheme.blue; dashed = false; help = "aujourd'hui, pas encore écrit"
        }
        return Text(letter)
            .font(.system(size: AppLook.fs(10), weight: .bold))   // 5.41
            .foregroundColor(text)
            .frame(width: 20, height: 20)
            .background(Circle().fill(fill))
            .overlay(Circle().stroke(stroke, style: StrokeStyle(lineWidth: 1.5, dash: dashed ? [3, 3] : [])))
            .help("\(TilesDashboardView.dayMonth(item.date)) : \(help)")
    }
}

// MARK: Chapitres du projet (bornes plancher / plafond / environ)

struct TilesChapterList: View {
    @ObservedObject var store: DataStore
    let project: Project
    let onSelect: (Chapter) -> Void

    private var chapters: [Chapter] { project.chapters.filter { !$0.isArchived } }
    /// 5.41 — ligne survolée (fond léger).
    @State private var hoveredChapter: UUID? = nil

    private func num(_ value: Int) -> String {
        DataStore.formatNumber(store.data.useWordCount ? value / 5 : value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // 5.41 — le titre de section (« Projet · nom ») est porté par l'accueil ; ici, le nom en libellé
            Text(project.name)
                .font(TilesTheme.tileLabel)
                .foregroundColor(TilesTheme.muted)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
            if chapters.isEmpty {
                Text("Ce projet n'a pas encore de chapitre. Ajoute-en un depuis la barre latérale.")
                    .font(.system(size: 14))
                    .foregroundColor(TilesTheme.muted)
                    .padding(.horizontal, 8)
            }
            ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                if index > 0 { Rectangle().fill(TilesTheme.line).frame(height: 1).padding(.horizontal, 8) }
                row(chapter)
            }
        }
        // 5.41 — marges 24 au total (16 + 8 de chaque ligne, pour laisser la place au fond de survol)
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
        .tilesSurface(RoundedRectangle(cornerRadius: TilesTheme.radiusLarge, style: .continuous))
    }

    private func row(_ chapter: Chapter) -> some View {
        let parts = TilesChapterTitle(chapter.name)
        let total = store.latestTotal(for: chapter.id, in: project.id)
        let isActive = project.activeChapterId == chapter.id
        let state = chapter.goalState(total: total)
        let color: Color = {
            switch state {
            case .reached:     return TilesTheme.muted   // 5.38 : un chapitre fini ne doit pas attirer plus l'œil que le chapitre en cours
            case .overCeiling: return TilesTheme.red
            default:           return isActive ? TilesTheme.blue : TilesTheme.ink
            }
        }()
        return Button { onSelect(chapter) } label: {
            HStack(alignment: .center, spacing: 16) {
                Text(parts.number ?? "·")
                    .font(.system(size: 15, weight: .heavy).monospacedDigit())
                    .foregroundColor(isActive ? TilesTheme.blue : TilesTheme.muted)
                    .frame(width: 22, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(parts.title)
                            .font(.system(size: 16, design: .serif))
                            .foregroundColor(isActive ? TilesTheme.ink : TilesTheme.ink.opacity(0.86))
                            .lineLimit(1)
                        if state == .reached || chapter.isCompleted {
                            Image(systemName: "checkmark")
                                .font(.system(size: AppLook.fs(10), weight: .bold))   // 5.41
                                .foregroundColor(TilesTheme.muted)
                                .accessibilityLabel("Objectif atteint")
                        }
                    }
                    Text(caption(chapter))
                        .font(.system(size: 12))
                        .foregroundColor(TilesTheme.muted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // 5.41 — la jauge se resserre en fenêtre étroite au lieu d'écraser le titre
                bar(chapter: chapter, total: total, color: color)
                    .frame(minWidth: 80, idealWidth: 170, maxWidth: 170)
                    .frame(height: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(num(total))
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundColor(TilesTheme.ink)
                    Text(store.pagesLabel(total) ?? " ")
                        .font(.system(size: 12))
                        .foregroundColor(TilesTheme.muted)
                }
                .frame(width: 92, alignment: .trailing)
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(hoveredChapter == chapter.id ? TilesTheme.line.opacity(0.5) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .onHover { inside in
            // 5.41 — état de survol des lignes
            if inside {
                hoveredChapter = chapter.id
            } else if hoveredChapter == chapter.id {
                hoveredChapter = nil
            }
        }
        .help(isActive ? "Chapitre en cours" : "Passer à ce chapitre")
        .accessibilityLabel("\(chapter.name), \(num(total)) sur \(num(chapter.goal))")
    }

    private func caption(_ chapter: Chapter) -> String {
        var bits: [String] = []
        if chapter.goal > 0 { bits.append("\(chapter.effectiveGoalKind.label) \(num(chapter.goal))") }
        if let status = chapter.status { bits.append(status.label.lowercased()) }
        if let date = chapter.deadline.flatMap(DataStore.parseDate) {
            bits.append("échéance " + TilesDashboardView.dayMonth(date))
        }
        if !chapter.countsInThesisTotal { bits.append("hors total") }
        return bits.isEmpty ? "sans objectif" : bits.joined(separator: " · ")
    }

    /// Jauge : le plafond est marqué par un trait, la fourchette « environ » par une bande.
    private func bar(chapter: Chapter, total: Int, color: Color) -> some View {
        let goal = Double(max(0, chapter.goal))
        let kind = chapter.effectiveGoalKind
        let scale = max(1, kind == .around ? goal * (1 + Chapter.aroundTolerance) : goal, Double(total))
        let ratio = goal > 0 ? min(1, Double(total) / scale) : 0
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(TilesTheme.line)
                if goal > 0, kind == .around {
                    Rectangle()
                        .fill(TilesTheme.green.opacity(0.28))
                        .frame(width: geo.size.width * (goal * 2 * Chapter.aroundTolerance / scale))
                        .offset(x: geo.size.width * (goal * (1 - Chapter.aroundTolerance) / scale))
                }
                Capsule().fill(color).frame(width: ratio > 0 ? max(8, geo.size.width * ratio) : 0)
                if goal > 0, kind == .atMost {
                    Rectangle()
                        .fill(TilesTheme.ink)
                        .frame(width: 2, height: geo.size.height + 8)
                        .offset(x: min(geo.size.width - 2, geo.size.width * (goal / scale)), y: 0)
                }
            }
            .frame(height: geo.size.height)
        }
        .accessibilityHidden(true)
    }
}

// MARK: Rythme des 30 derniers jours (5.38)

/// Les trente derniers jours, sans les imports : apports quotidiens et jours écrits.
struct TilesMonthData {
    let values: [Int]          // du plus ancien à aujourd'hui
    let goal: Int
    var writtenDays: Int { values.filter { $0 > 0 }.count }
    var average: Int { values.isEmpty ? 0 : values.reduce(0, +) / values.count }

    init(store: DataStore, days: Int = 30) {
        let cal = DataStore.gregorianCal
        let today = cal.startOfDay(for: Date())
        let totals = store.writtenTotals()
        var out: [Int] = []
        for offset in (0..<days).reversed() {
            guard let d = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            out.append(max(0, totals[DataStore.dateString(from: d)] ?? 0))
        }
        values = out
        goal = store.effectiveDailyGoal
    }
}

/// Tuile « Rythme » : moyenne par jour et nombre de jours écrits sur trente.
struct TilesPaceContent: View {
    @ObservedObject var store: DataStore

    var body: some View {
        let data = TilesMonthData(store: store)
        let divisor = store.data.useWordCount ? 5 : 1
        VStack(alignment: .leading, spacing: 5) {
            // 5.41 — échelle commune des tuiles
            Text("Rythme · 30 jours")
                .font(TilesTheme.tileLabel)
                .foregroundColor(TilesTheme.muted)
                .lineLimit(1)
            Text(TilesTheme.spaced(DataStore.formatNumber(data.average / divisor)))
                .font(TilesTheme.tileFigure)
                .tracking(-0.3)
                .foregroundColor(TilesTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("par jour · \(data.writtenDays) jours écrits")
                .font(TilesTheme.tileCaption)
                .foregroundColor(TilesTheme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Bande pleine largeur : une barre par jour, la ligne de l'objectif, aujourd'hui à la couleur d'accent.
struct TilesMonthBand: View {
    @ObservedObject var store: DataStore

    var body: some View {
        let data = TilesMonthData(store: store)
        let divisor = store.data.useWordCount ? 5 : 1
        let top = max(1, data.values.max() ?? 0, data.goal)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("30 derniers jours")
                    .font(TilesTheme.tileLabel)
                    .foregroundColor(TilesTheme.muted)
                Spacer()
                if data.goal > 0 {
                    Text("objectif \(TilesTheme.spaced(DataStore.formatNumber(data.goal / divisor))) par jour")
                        .font(.system(size: 12))
                        .foregroundColor(TilesTheme.muted)
                }
            }
            if data.writtenDays == 0 {
                // 5.41 — bande vide : une phrase plutôt que trente traits gris
                Text("Aucune saisie ces 30 derniers jours")
                    .font(.system(size: 12))
                    .foregroundColor(TilesTheme.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 64)
            } else {
                monthBars(data: data, top: top)
            }
        }
        .padding(TilesTheme.pad)   // 5.41 — mêmes marges que les tuiles
        .tilesSurface(RoundedRectangle(cornerRadius: TilesTheme.radius, style: .continuous))
    }

    private func monthBars(data: TilesMonthData, top: Int) -> some View {
        let divisor = store.data.useWordCount ? 5 : 1
        return GeometryReader { geo in
            let count = max(1, data.values.count)
            let gap: CGFloat = 4
            let width = max(2, (geo.size.width - gap * CGFloat(count - 1)) / CGFloat(count))
            ZStack(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(Array(data.values.enumerated()), id: \.offset) { index, value in
                        let ratio = CGFloat(value) / CGFloat(top)
                        let isToday = index == count - 1
                        RoundedRectangle(cornerRadius: min(4, width / 2), style: .continuous)
                            .fill(value == 0 ? TilesTheme.line : (isToday ? TilesTheme.blue : TilesTheme.ink.opacity(0.62)))
                            .frame(width: width, height: value == 0 ? 3 : max(4, geo.size.height * ratio))
                    }
                }
                if data.goal > 0 {
                    Rectangle()
                        .fill(TilesTheme.muted.opacity(0.55))
                        .frame(height: 1)
                        .offset(y: -geo.size.height * CGFloat(data.goal) / CGFloat(top))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomLeading)
        }
        .frame(height: 64)
        .accessibilityElement()
        .accessibilityLabel("Écriture des 30 derniers jours")
        .accessibilityValue("\(data.writtenDays) jours écrits, \(DataStore.formatNumber(data.average / divisor)) par jour en moyenne")
    }
}

// MARK: Prochain créneau d'écriture

struct TilesSlotContent: View {
    @ObservedObject var store: DataStore
    @ObservedObject private var calendarService = WritingCalendarService.shared

    private struct Upcoming { let start: Date; let end: Date; let title: String; let fromCalendar: Bool }

    /// Prochain créneau : le plus proche entre les créneaux réguliers et ceux lus dans le calendrier.
    private var upcoming: Upcoming? {
        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        var candidates: [Upcoming] = []
        for offset in 0..<8 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            let weekday = cal.component(.weekday, from: day)
            for slot in store.writingSlots where slot.weekdays.contains(weekday) {
                guard let time = slot.startTime,
                      let start = cal.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day) else { continue }
                let end = start.addingTimeInterval(Double(max(0, slot.durationMinutes)) * 60)
                if end > now { candidates.append(Upcoming(start: start, end: end, title: slot.displayLabel, fromCalendar: false)) }
            }
        }
        for event in calendarService.upcoming.prefix(20) {
            candidates.append(Upcoming(start: event.start, end: event.end, title: event.title, fromCalendar: true))
        }
        return candidates.min { $0.start < $1.start }
    }

    private static let hour: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateFormat = "HH:mm"
        return f
    }()

    private func dayWord(_ up: Upcoming) -> String {
        let cal = Calendar.current
        if up.start <= Date() { return "En ce moment" }
        if cal.isDateInToday(up.start) { return "Aujourd'hui" }
        if cal.isDateInTomorrow(up.start) { return "Demain" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateFormat = "EEEE d"
        let s = f.string(from: up.start)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Prochain créneau")
                .font(TilesTheme.tileLabel)   // 5.41
                .foregroundColor(TilesTheme.muted)   // 5.36 : libellé neutre, comme les autres tuiles
            if let up = upcoming {
                Text("\(Self.hour.string(from: up.start))–\(Self.hour.string(from: up.end))")
                    .font(TilesTheme.tileFigure)   // 5.41
                    .tracking(-0.3)
                    .foregroundColor(TilesTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(dayWord(up)) · \(up.title)" + (up.fromCalendar ? " · calendrier" : ""))
                    .font(TilesTheme.tileCaption)
                    .foregroundColor(TilesTheme.muted)
                    .lineLimit(2)
            } else {
                Text("Aucun")
                    .font(TilesTheme.tileFigureText)   // 5.41 — un mot, pas un chiffre
                    .foregroundColor(TilesTheme.ink)
                // 5.40 — lien direct vers les Réglages au lieu d'une simple phrase
                SettingsLink {
                    Text("Régler les créneaux d'écriture…")
                        .font(TilesTheme.tileCaption.weight(.medium))
                        .foregroundColor(TilesTheme.blue)
                        .lineLimit(2)
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Session (minuteur et intention)

struct TilesSessionContent: View {
    @ObservedObject var store: DataStore
    @EnvironmentObject private var controller: PomodoroAppController

    private var snap: PomodoroTimerSnapshot { controller.timerSnapshot }
    private var isIdle: Bool { snap.phase == .idle }

    private var clock: String {
        let seconds = max(0, Int(snap.remainingTime.rounded()))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Session")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(TilesTheme.blue)
            Text(isIdle ? "Prêt" : clock)
                .font(.system(size: 22, weight: .heavy).monospacedDigit())
                .tracking(-0.8)
                .foregroundColor(TilesTheme.ink)
                .contentTransition(.numericText())
            if let intention = controller.activeIntention, !isIdle {
                Text("« \(intention) »")
                    .font(.system(size: 14, design: .serif).italic())
                    .foregroundColor(TilesTheme.muted)
                    .lineLimit(2)
            }
            PomodoroQuickControl(store: store)
        }
    }
}

// MARK: Changement d'apparence (Tuiles ↔ affichages d'origine)

/// Quand l'affichage change, les couleurs de l'app sont relues et la fenêtre est redessinée.
struct AppLookRefresher: ViewModifier {
    @AppStorage("interfaceMode") private var interfaceMode: String = "VT"
    @AppStorage("tilesPaper") private var paper: Bool = true
    @AppStorage("tilesAccentHex") private var accentHex: String = AppLook.defaultAccentHex
    @AppStorage("forceDarkMode") private var forceDark: Bool = false
    @AppStorage("forceLightMode") private var forceLight: Bool = false
    @State private var token = 0

    func body(content: Content) -> some View {
        content
            .tint(Color.accent)   // 5.27 — interrupteurs, curseurs et sélecteurs à la couleur d'accent
            .id(token)
            .onChange(of: interfaceMode) { _, _ in redraw() }
            .onChange(of: paper) { _, _ in redraw() }
            .onChange(of: accentHex) { _, _ in redraw() }
            .onChange(of: forceDark) { _, _ in AppLook.applyAppearance() }
            .onChange(of: forceLight) { _, _ in AppLook.applyAppearance() }
            .onAppear { AppLook.applyAppearance() }
    }

    private func redraw() {
        AppLook.refresh()
        token += 1
    }
}

// MARK: Réglage du fond (Réglages)

struct TilesLookSettingsSection: View {
    @AppStorage("tilesPaper") private var paper: Bool = true
    @AppStorage("forceDarkMode") private var forceDark: Bool = false
    @AppStorage("forceLightMode") private var forceLight: Bool = false

    /// 0 = système, 1 = clair, 2 = sombre.
    private var appearance: Binding<Int> {
        Binding(
            get: { forceDark ? 2 : (forceLight ? 1 : 0) },
            set: { value in
                forceDark = value == 2
                forceLight = value == 1
                AppLook.applyAppearance()
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("APPARENCE")
                .font(.system(size: AppLook.fs(10), weight: .bold))
                .foregroundColor(.labelMuted)
                .kerning(1.2)
            VStack(alignment: .leading, spacing: 8) {
                Picker("Apparence", selection: appearance) {
                    Text("Système").tag(0)
                    Text("Clair").tag(1)
                    Text("Sombre").tag(2)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text("S'applique à toute l'app, quel que soit l'affichage. Le bouton soleil / lune de l'accueil Tuiles fait la même chose.")
                    .font(.system(size: AppLook.fs(11)))
                    .foregroundColor(.labelMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .background(Color.cardBg, in: AppLook.rect(14, 20))   // 5.41 — même rayon que les autres sections des Réglages
            .padding(.bottom, 10)

            Text("FOND (AFFICHAGE TUILES)")
                .font(.system(size: AppLook.fs(10), weight: .bold))
                .foregroundColor(.labelMuted)
                .kerning(1.2)
            VStack(alignment: .leading, spacing: 8) {
                Picker("Fond", selection: $paper) {
                    Text("Papier").tag(true)
                    Text("Neutre").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text("« Papier » : fond et cartes légèrement chauds, comme une feuille. « Neutre » : blanc et gris clair. La couleur d'accent de l'affichage Tuiles se choisit dans « Couleur d'accent » ; elle est distincte de celle des affichages d'origine.")
                    .font(.system(size: AppLook.fs(11)))
                    .foregroundColor(.labelMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .background(Color.cardBg, in: AppLook.rect(14, 20))   // 5.41 — même rayon que les autres sections des Réglages
        }
        .onChange(of: paper) { _, _ in AppLook.refresh() }
    }
}

// MARK: - 5.27 Surface flottante : verre en Tuiles, carte pleine sinon

/// Fond des éléments qui flottent au-dessus du contenu (bandeaux, bulles, saisie rapide, barres d'onglets).
/// En apparence Tuiles : verre d'Apple, dépoli pour rester lisible. Sinon : la carte pleine d'origine.
struct FloatingSurface: View {
    var radius: CGFloat

    var body: some View {
        if AppLook.tiles {
            // 5.31 — vu à l'écran : un verre « Liquid Glass » placé en fond se dessine par-dessus le contenu
            // (les onglets des Échéances et du Minuteur étaient invisibles). Matériau translucide à la place.
            RoundedRectangle(cornerRadius: radius + 6, style: .continuous).fill(.regularMaterial)
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.cardBg)
        }
    }
}

extension AppLook {
    /// Fond d'un popover : laissé au matériau du système en Tuiles (verre), carte pleine sinon.
    static var popoverBackground: Color { tiles ? .clear : .cardBg }
}
