import SwiftUI

struct PomodoroTimerTabView: View {
    @Binding var showSidebar: Bool
    @EnvironmentObject private var controller: PomodoroAppController
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            // 5.41 — barre du haut : bouton rond de barre latérale, onglets en pastilles communs (avec icônes).
            // Le statut n'est plus répété à droite : le sous-titre de la page Minuteur l'affiche déjà.
            HStack(spacing: 0) {
                SidebarToggleButton(isShown: $showSidebar)
                Spacer(minLength: 12)
                CapsuleTabs(tabs: PomodoroAppController.AppSection.allCases,
                            selection: sectionBinding,
                            title: { (section: PomodoroAppController.AppSection) -> String in section.title },
                            icon: { (section: PomodoroAppController.AppSection) -> String? in section.icon })
                Spacer(minLength: 12)
                // Contrepoids du bouton de gauche : les onglets restent centrés.
                Color.clear.frame(width: 34, height: 34)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(AppBackdrop())
            .overlay(alignment: .bottom) {
                // 5.41 — pas de filet en Tuiles.
                if !AppLook.tiles { Divider() }
            }

            // Content
            Group {
                switch controller.selectedSection {
                case .today:
                    PomodoroTodayView()
                case .journal:
                    PomodoroJournalView()
                case .statistics:
                    PomodoroStatisticsView()
                case .projects:
                    PomodoroProjectsView()
                case .settings:
                    PomodoroTimerSettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(AppBackdrop())
        .environmentObject(controller)
    }

    private var sectionBinding: Binding<PomodoroAppController.AppSection> {
        Binding<PomodoroAppController.AppSection>(
            get: { controller.selectedSection },
            set: { newValue in controller.selectedSection = newValue }
        )
    }
}
