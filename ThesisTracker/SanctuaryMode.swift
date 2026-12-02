import SwiftUI
import AppKit
import Combine

// MARK: - Mode Sanctuaire

/// Mode focus ultra-strict : plein écran, masque la menu bar, decompte visible,
/// un seul chapitre accessible. Durée 60-240 min, sortie par esc (avec confirmation).
struct SanctuaryModeView: View {
    @ObservedObject var store: DataStore
    @EnvironmentObject private var pomodoroController: PomodoroAppController
    let onDismiss: () -> Void

    /// Publisher créé une seule fois (et non à chaque évaluation de `body`)
    let ticker = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    @State private var totalSeconds: Int = 90 * 60
    @State private var startedAt: Date? = nil
    @State private var now: Date = Date()
    @State private var showExitConfirm: Bool = false
    @State private var noteText: String = ""
    /// Session déjà enregistrée (journal + Pomodoro) : évite les doublons
    @State private var didRecordSession: Bool = false

    private var chapter: Chapter? { store.activeChapter }
    private var project: Project? { store.activeProject }

    private var isRunning: Bool { startedAt != nil }
    /// Fin prévue : le temps restant est calculé depuis cette date (pas de décrément)
    private var endDate: Date? {
        startedAt?.addingTimeInterval(TimeInterval(totalSeconds))
    }
    private var elapsed: TimeInterval {
        guard let s = startedAt else { return 0 }
        return max(0, now.timeIntervalSince(s))
    }
    private var remaining: TimeInterval {
        guard let endDate else { return Double(totalSeconds) }
        return max(0, endDate.timeIntervalSince(now))
    }
    private var ratio: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(1.0, elapsed / Double(totalSeconds))
    }
    private var isFinished: Bool { isRunning && remaining <= 0 }

    var body: some View {
        ZStack {
            Color(red: 0.06, green: 0.06, blue: 0.10)
                .ignoresSafeArea()
            content
        }
        .onAppear { hideMenuBar() }
        .onDisappear {
            restoreMenuBar()
            // Fermeture par un autre chemin : la session n'est pas perdue (enregistrée une seule fois)
            if isRunning { recordSessionIfNeeded(early: !isFinished) }
            pomodoroController.setExternalFocusActive(false)
        }
        .onReceive(ticker) { _ in
            now = Date()
            // Fin atteinte : enregistrer tout de suite (même si l'utilisateur ne clique pas « Sortir »)
            if isFinished { recordSessionIfNeeded(early: false) }
        }
        .alert("Sortir du sanctuaire ?", isPresented: $showExitConfirm) {
            Button("Continuer", role: .cancel) { showExitConfirm = false }
            Button("Sortir", role: .destructive) {
                if isRunning { recordSessionIfNeeded(early: !isFinished) }
                onDismiss()
            }
        } message: {
            Text(isRunning ? "Tu n'as pas terminé. La session sera notée comme interrompue." : "Quitter le sanctuaire ?")
        }
        .onExitCommand { handleExit() }
    }

    @ViewBuilder
    private var content: some View {
        if isFinished {
            finishedView
        } else if isRunning {
            runningView
        } else {
            setupView
        }
    }

    // MARK: -

    private var setupView: some View {
        VStack(spacing: 28) {
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 36))
                    .foregroundColor(.white.opacity(0.85))
                Text("Sanctuaire")
                    .font(.system(size: 28, weight: .bold, design: AppLook.fontDesign))
                    .foregroundColor(.white)
                Text("Aucune distraction. Un chapitre. Une intention.")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.65))
            }
            if let chapter, let project {
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.name.uppercased())
                        .font(.system(size: AppLook.fs(10), weight: .bold))
                        .foregroundColor(.white.opacity(0.5))
                        .kerning(1.2)
                    Text(chapter.name)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(16)
                .frame(maxWidth: 400)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: AppLook.r(12, 18), style: .continuous))
            } else {
                Text("Aucun chapitre sélectionné.")
                    .foregroundColor(.white.opacity(0.5))
            }
            VStack(spacing: 10) {
                Text("DURÉE")
                    .font(.system(size: AppLook.fs(10), weight: .bold))
                    .foregroundColor(.white.opacity(0.5))
                    .kerning(1.2)
                HStack(spacing: 8) {
                    durationButton(minutes: 60)
                    durationButton(minutes: 90)
                    durationButton(minutes: 120)
                    durationButton(minutes: 180)
                    durationButton(minutes: 240)
                }
            }
            Button {
                let start = Date()
                startedAt = start
                now = start
                didRecordSession = false
                // Empêche de lancer un Pomodoro pendant le sanctuaire
                pomodoroController.setExternalFocusActive(true)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    Text("Entrer dans le sanctuaire")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(.black)
                .padding(.horizontal, 22).padding(.vertical, 12)
                .background(Color.white)
                .clipShape(Capsule())
            }
            .buttonStyle(.pressable)
            .disabled(chapter == nil)
            Spacer()
            Button("Quitter") { onDismiss() }
                .buttonStyle(.pressable)
                .font(.system(size: AppLook.fs(11)))
                .foregroundColor(.white.opacity(0.4))
        }
        .padding(40)
    }

    private func durationButton(minutes: Int) -> some View {
        Button { totalSeconds = minutes * 60 } label: {
            Text("\(minutes) min")
                .font(.system(size: AppLook.fs(11), weight: .semibold))
                .foregroundColor(totalSeconds == minutes * 60 ? .black : .white.opacity(0.7))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(totalSeconds == minutes * 60 ? Color.white : Color.white.opacity(0.08))
                .clipShape(Capsule())
        }
        .buttonStyle(.pressable)
    }

    private var runningView: some View {
        VStack(spacing: 24) {
            Spacer()
            if let chapter {
                VStack(spacing: 6) {
                    Text("FOCUS")
                        .font(.system(size: AppLook.fs(10), weight: .bold))
                        .foregroundColor(.white.opacity(0.4))
                        .kerning(1.4)
                    Text(chapter.name)
                        .font(.system(size: 22, weight: .semibold, design: AppLook.fontDesign))
                        .foregroundColor(.white.opacity(0.9))
                }
            }
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.1), lineWidth: 4)
                    .frame(width: 220, height: 220)
                Circle()
                    .trim(from: 0, to: ratio)
                    .stroke(
                        LinearGradient(colors: [Color.white.opacity(0.6), Color.white],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .frame(width: 220, height: 220)
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(formatTime(remaining))
                        .font(.system(size: 48, weight: .bold, design: AppLook.fontDesign))
                        .foregroundColor(.white)
                        .monospacedDigit()
                    Text("restant")
                        .font(.system(size: AppLook.fs(11)))
                        .foregroundColor(.white.opacity(0.4))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("CAPTURE RAPIDE")
                    .font(.system(size: AppLook.fs(10), weight: .bold))
                    .foregroundColor(.white.opacity(0.4))
                    .kerning(1.0)
                TextField("Une idée, une question, à reprendre…", text: $noteText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .padding(10)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: AppLook.r(8, 12), style: .continuous))
                Button {
                    let trimmed = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        _ = store.addFragment(content: trimmed, tags: ["sanctuaire"])
                        noteText = ""
                    }
                } label: {
                    Text("Capter dans le carnet")
                        .font(.system(size: AppLook.fs(11), weight: .semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.pressable)
                .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .frame(maxWidth: 420)
            Spacer()
            Text("⎋ pour sortir")
                .font(.system(size: AppLook.fs(10)))
                .foregroundColor(.white.opacity(0.3))
        }
        .padding(40)
    }

    private var finishedView: some View {
        VStack(spacing: 28) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundColor(.white)
            Text("Session terminée")
                .font(.system(size: 28, weight: .bold, design: AppLook.fontDesign))
                .foregroundColor(.white)
            Text("\(totalSeconds / 60) minutes de focus profond.")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.6))
            Button {
                recordSessionIfNeeded(early: false)
                onDismiss()
            } label: {
                Text("Sortir")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 24).padding(.vertical, 10)
                    .background(Color.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(.pressable)
            Spacer()
        }
    }

    // MARK: - Helpers

    private func handleExit() {
        if isRunning && !isFinished {
            showExitConfirm = true
        } else {
            // Session terminée : même enregistrement que le bouton « Sortir »
            if isFinished { recordSessionIfNeeded(early: false) }
            onDismiss()
        }
    }

    /// Enregistre la session une seule fois : note de journal + session de concentration Pomodoro.
    private func recordSessionIfNeeded(early: Bool) {
        guard let start = startedAt, !didRecordSession else { return }
        didRecordSession = true
        let end = Date()
        let active = min(max(0, end.timeIntervalSince(start)), TimeInterval(totalSeconds))
        saveSessionNote(early: early, activeDuration: active)
        pomodoroController.recordExternalFocusSession(
            startedAt: start,
            endedAt: early ? end : start.addingTimeInterval(TimeInterval(totalSeconds)),
            activeDuration: active,
            plannedDuration: TimeInterval(totalSeconds),
            note: "Sanctuaire — \(chapter?.name ?? "—")",
            completed: !early
        )
        pomodoroController.setExternalFocusActive(false)
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let total = Int(t.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    private func saveSessionNote(early: Bool, activeDuration: TimeInterval) {
        let duration = Int(activeDuration / 60)
        let chapterName = chapter?.name ?? "—"
        let prefix = early ? "[Sanctuaire interrompu]" : "[Sanctuaire]"
        _ = store.addJournalEntry(
            content: "\(prefix) \(duration) min de focus profond sur « \(chapterName) ».",
            tags: ["sanctuaire"]
        )
    }

    private func hideMenuBar() {
        NSApp.presentationOptions = [.autoHideMenuBar, .autoHideDock]
    }
    private func restoreMenuBar() {
        NSApp.presentationOptions = []
    }
}
