import SwiftUI

struct PomodoroTimerTabView: View {
    @Binding var showSidebar: Bool
    @EnvironmentObject private var controller: PomodoroAppController
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            // Top bar with section picker
            HStack(spacing: 0) {
                // Sidebar toggle (consistent with other views)
                Button {
                    withAppAnimation(.easeOut(duration: 0.15)) {
                        showSidebar.toggle()
                    }
                } label: {
                    Image(systemName: showSidebar ? "sidebar.left" : "sidebar.left")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.labelMuted)
                        .frame(width: 32, height: 32)
                        .background(Color.glassFill)
                        .clipShape(AppLook.buttonShape(8))
                        .overlay(AppLook.buttonShape(8).stroke(Color.glassBorder, lineWidth: 1))
                }
                .buttonStyle(.pressable)
                .padding(.leading, 16)
                .help("Afficher ou masquer la barre latérale")
                .accessibilityLabel("Afficher ou masquer la barre latérale")

                Spacer()

                // Section tabs
                HStack(spacing: 4) {
                    ForEach(PomodoroAppController.AppSection.allCases) { section in
                        sectionTab(section)
                    }
                }
                .padding(4)
                .background(FloatingSurface(radius: 10))   // 5.27 : verre en Tuiles
                .clipShape(RoundedRectangle(cornerRadius: AppLook.r(10, 14), style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppLook.r(10, 14), style: .continuous).stroke(AppLook.tiles ? Color.clear : Color.glassBorder, lineWidth: 1))

                Spacer()

                // Status message
                Text(controller.statusMessage)
                    .font(.system(size: AppLook.fs(11)))
                    .foregroundColor(.labelMuted)
                    .lineLimit(1)
                    .padding(.trailing, 16)
            }
            .padding(.vertical, 10)
            .background(AppBackdrop())
            .overlay(alignment: .bottom) {
                Divider()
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

    private func sectionTab(_ section: PomodoroAppController.AppSection) -> some View {
        let isSelected = controller.selectedSection == section
        return Button {
            withAppAnimation(.easeInOut(duration: 0.15)) {
                controller.selectedSection = section
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: section.icon)
                    .font(.system(size: AppLook.fs(11), weight: .medium))
                Text(section.title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundColor(isSelected ? .white : Color.primary.opacity(0.65))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isSelected ? Color.accent : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: AppLook.r(7, 10), style: .continuous))
        }
        .buttonStyle(.pressable)
    }
}
