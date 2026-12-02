import SwiftUI
import AppKit

// MARK: - 5.41 Éléments communs des pages et des feuilles
//
// Un seul bouton d'en-tête, un seul en-tête de page, un seul jeu d'onglets, une seule pastille
// de filtre, un seul en-tête et un seul pied de feuille. Les pages gardent leur structure et leur
// navigation ; seuls leurs habits sont rendus identiques.

/// Bouton rond d'en-tête (barre latérale, export PNG…), le même que sur l'accueil Tuiles.
struct PageHeaderButton: View {
    let systemImage: String
    let help: String
    var isActive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(isActive ? .accent : .primary)
                .frame(width: 34, height: 34)
                .appGlass(in: Circle(), fallback: .cardBg)
                .overlay(Circle().stroke(isActive ? Color.accent.opacity(0.45) : AppLook.hairline, lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .help(help)
        .accessibilityLabel(help)
    }
}

/// Bouton « barre latérale » des pages.
struct SidebarToggleButton: View {
    @Binding var isShown: Bool
    var body: some View {
        PageHeaderButton(systemImage: "sidebar.left", help: "Afficher ou masquer la barre latérale", isActive: isShown) {
            withAppAnimation(.easeOut(duration: 0.15)) { isShown.toggle() }
        }
    }
}

/// En-tête de page : bouton optionnel à gauche, titre (`TypeScale.pageTitle`), sous-titre, actions à droite.
struct PageHeader<Leading: View, Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            leading()
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(TypeScale.pageTitle)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.labelMuted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
    }
}

extension PageHeader where Leading == EmptyView {
    init(title: String, subtitle: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.leading = { EmptyView() }
        self.trailing = trailing
    }
}

extension PageHeader where Leading == EmptyView, Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.leading = { EmptyView() }
        self.trailing = { EmptyView() }
    }
}

extension View {
    /// Marges et largeur maximale d'une page, comme l'accueil Tuiles (24 pt, 1 560 pt au plus).
    func pageFrame() -> some View {
        self
            .padding(.horizontal, AppLook.tiles ? 24 : 20)
            .frame(maxWidth: AppLook.tiles ? 1560 : .infinity)
            .frame(maxWidth: .infinity)
    }
}

/// Onglets en pastilles, les mêmes dans Statistiques, Échéances et Minuteur.
struct CapsuleTabs<Tab: Hashable>: View {
    let tabs: [Tab]
    @Binding var selection: Tab
    let title: (Tab) -> String
    var icon: ((Tab) -> String?)? = nil

    var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs, id: \.self) { tab in
                let selected = tab == selection
                Button {
                    withAppAnimation(.easeInOut(duration: 0.15)) { selection = tab }
                } label: {
                    HStack(spacing: 5) {
                        if let name = icon?(tab) {
                            Image(systemName: name).font(.system(size: AppLook.fs(11), weight: .medium))
                        }
                        Text(title(tab))
                            .font(.system(size: 12, weight: selected ? .semibold : .medium))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .foregroundColor(selected ? AppLook.onAccent : .primary.opacity(0.75))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(selected ? Color.accent : Color.clear))
                    .contentShape(Capsule())
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Color.fieldBg))
    }
}

/// Pastille de filtre : fond adaptatif lisible en clair comme en sombre, pleine à l'accent quand choisie.
struct FilterChipStyle: ViewModifier {
    let selected: Bool
    func body(content: Content) -> some View {
        content
            .foregroundColor(selected ? AppLook.onAccent : .labelMuted)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(selected ? Color.accent : (AppLook.tiles ? Color.fieldBg : Color.glassFill)))
            .overlay(Capsule().stroke(selected ? Color.clear : (AppLook.tiles ? Color.clear : Color.glassBorder), lineWidth: 1))
            .contentShape(Capsule())
    }
}

extension View {
    func filterChip(selected: Bool) -> some View { modifier(FilterChipStyle(selected: selected)) }
}

/// En-tête de feuille : titre (`TypeScale.sheetTitle`), sous-titre, bouton fermer rond.
struct SheetHeader: View {
    let title: String
    var subtitle: String? = nil
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(TypeScale.sheetTitle)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.labelMuted)
                        .lineLimit(2)
                        .help(subtitle)
                }
            }
            Spacer(minLength: 8)
            PageHeaderButton(systemImage: "xmark", help: "Fermer", action: onClose)
                .keyboardShortcut(.cancelAction)
        }
    }
}

/// Pied de feuille : « Annuler » secondaire, action principale en pastille d'accent.
struct SheetFooter: View {
    var cancelTitle = "Annuler"
    let primaryTitle: String
    var primaryDisabled = false
    let onCancel: () -> Void
    let onPrimary: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Spacer()
            Button(cancelTitle, action: onCancel)
                .buttonStyle(.pressable)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.labelMuted)
                .padding(.horizontal, 14).padding(.vertical, 7)
            Button(action: onPrimary) {
                Text(primaryTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppLook.onAccent)
                    .padding(.horizontal, 16).padding(.vertical, 7)
                    .background(Capsule().fill(Color.accent))
            }
            .buttonStyle(.pressable)
            .disabled(primaryDisabled)
            .keyboardShortcut(.defaultAction)
        }
    }
}

/// Champ de texte long sur fond adaptatif (le fond blanc du système faisait un rectangle clair en sombre).
struct SheetTextEditor: View {
    @Binding var text: String
    var minHeight: CGFloat = 80
    var body: some View {
        TextEditor(text: $text)
            .font(.system(size: 13))
            .scrollContentBackground(.hidden)
            .padding(8)
            .frame(minHeight: minHeight)
            .background(Color.fieldBg, in: RoundedRectangle(cornerRadius: AppLook.r(8, 12), style: .continuous))
    }
}
