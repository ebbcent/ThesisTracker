import SwiftUI

/// #20 — Wrapper unifié : bascule entre heatmap annuelle et calendrier mensuel.
/// Les deux vues gardent leur propre état interne ; le toggle flotte en safe-area top.
struct UnifiedActivityView: View {

    @ObservedObject var store: DataStore
    @Binding var showSidebar: Bool

    enum ViewMode { case heatmap, calendar }
    @State private var mode: ViewMode
    /// 5.41 — dans Statistiques, les onglets Activité / Calendrier font déjà la bascule :
    /// la paire d'icônes flottante y est masquée (elle doublait les onglets).
    private let showsModeToggle: Bool

    init(store: DataStore, showSidebar: Binding<Bool>, initialMode: ViewMode = .heatmap, showsModeToggle: Bool = true) {
        self.store = store
        self._showSidebar = showSidebar
        self._mode = State(initialValue: initialMode)
        self.showsModeToggle = showsModeToggle
    }

    var body: some View {
        Group {
            switch mode {
            case .heatmap:
                HeatmapView(store: store, showSidebar: $showSidebar)
            case .calendar:
                CalendarView(store: store, showSidebar: $showSidebar)
            }
        }
        .id(mode)
        .transition(.opacity)
        .appAnimation(.easeInOut(duration: 0.18), value: mode)
        .safeAreaInset(edge: .top, spacing: 0) {
            if showsModeToggle {
                toggleBar
            }
        }
    }

    // MARK: - Toggle bar

    private var toggleBar: some View {
        HStack {
            Spacer()
            HStack(spacing: 2) {
                modeButton(icon: "tablecells.fill", target: .heatmap, tooltip: "Vue annuelle (heatmap)")
                modeButton(icon: "calendar",        target: .calendar, tooltip: "Vue mensuelle (calendrier)")
            }
            .padding(3)
            .background(FloatingSurface(radius: 9))   // 5.27 : verre en Tuiles
            .clipShape(RoundedRectangle(cornerRadius: AppLook.r(9, 13), style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppLook.r(9, 13), style: .continuous)
                    .stroke(Color.cardBorder, lineWidth: 1)
            )
            .padding(.trailing, 20)
        }
        .padding(.vertical, 6)
        .background(AppBackdrop())
    }

    private func modeButton(icon: String, target: ViewMode, tooltip: String) -> some View {
        let selected = mode == target
        return Button {
            withAppAnimation(.easeInOut(duration: 0.18)) { mode = target }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(selected ? AppLook.onAccent : .labelMuted)   // 5.41 — texte sur accent
                .frame(width: 30, height: 26)
                .background(selected ? Color.accent : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: AppLook.r(6, 10), style: .continuous))
        }
        .buttonStyle(.pressable)
        .help(tooltip)
        .appAnimation(.easeInOut(duration: 0.15), value: selected)
        .accessibilityLabel(tooltip)
    }
}
