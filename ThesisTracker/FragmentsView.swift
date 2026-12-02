import SwiftUI

// MARK: - Carnet de fragments

struct FragmentsWidget: View {
    @ObservedObject var store: DataStore
    @State private var showSheet = false
    @State private var quickText: String = ""

    private var active: [Fragment] { store.activeFragments }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: AppLook.r(8, 12))
                            .fill(Color.semAmber.opacity(0.12))
                            .frame(width: 28, height: 28)
                        Image(systemName: "scribble.variable")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color.semAmber)
                    }
                    Text("Carnet de fragments")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(active.count)")
                        .font(.system(size: AppLook.fs(10), weight: .semibold))
                        .foregroundColor(.labelMuted)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.labelMuted.opacity(0.1))
                        .clipShape(Capsule())
                }

                HStack(spacing: 6) {
                    TextField("Idée qui passe…", text: $quickText, onCommit: addFragment)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .padding(7)
                        .background(Color.fieldBg)
                        .clipShape(RoundedRectangle(cornerRadius: AppLook.r(7, 10)))
                    Button(action: addFragment) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18))
                            .foregroundColor(Color.semAmber)
                    }
                    .buttonStyle(.pressable)
                    .disabled(quickText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help("Ajouter le fragment")
                    .accessibilityLabel("Ajouter le fragment")
                }

                if !active.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(active.prefix(3)) { fragment in
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color.semAmber)
                                    .frame(width: 4, height: 4)
                                Text(fragment.content)
                                    .font(.system(size: AppLook.fs(11)))
                                    .foregroundColor(.labelMuted)
                                    .lineLimit(1)
                                Spacer()
                            }
                        }
                        if active.count > 3 {
                            Text("+ \(active.count - 3) autres")
                                .font(.system(size: AppLook.fs(10)))
                                .foregroundColor(.labelMuted.opacity(0.7))
                        }
                    }
                }
                Button { showSheet = true } label: {
                    Text("Ouvrir le carnet")
                        .font(.system(size: AppLook.fs(11), weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.semAmber)
                        .clipShape(Capsule())
                }
                .buttonStyle(.pressable)
            }
        }
        .sheet(isPresented: $showSheet) {
            FragmentsSheet(store: store)
        }
    }

    private func addFragment() {
        _ = store.addFragment(content: quickText)
        quickText = ""
    }
}

// MARK: - Sheet

struct FragmentsSheet: View {
    @ObservedObject var store: DataStore
    @Environment(\.dismiss) private var dismiss
    @State private var newText: String = ""
    @State private var showArchived: Bool = false
    @State private var movePickerFor: UUID? = nil
    @State private var editingFragment: Fragment? = nil

    private var fragments: [Fragment] {
        showArchived ? store.data.fragments.filter { $0.archivedAt != nil }.sorted { $0.createdAt > $1.createdAt }
                     : store.activeFragments
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            composer
            Divider()
            if fragments.isEmpty {
                emptyState
            } else {
                listView
            }
        }
        .sheetFrame(width: 540, height: 600)
        .sheet(item: $editingFragment) { fragment in
            EditFragmentSheet(store: store, fragment: fragment)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Carnet de fragments").font(.system(size: 16, weight: .semibold))
                Text("\(store.activeFragments.count) actif\(store.activeFragments.count > 1 ? "s" : "") · \(store.data.fragments.count) total")
                    .font(.system(size: AppLook.fs(11))).foregroundColor(.labelMuted)
            }
            Spacer()
            Toggle(isOn: $showArchived) {
                Text("Archivés").font(.system(size: AppLook.fs(11)))
            }
            .toggleStyle(.switch)
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.labelMuted)
            }
            .buttonStyle(.pressable)
            .help("Fermer")
            .accessibilityLabel("Fermer")
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
    }

    private var composer: some View {
        HStack(spacing: 6) {
            Image(systemName: "scribble.variable").foregroundColor(.labelMuted)
            TextField("Nouvelle idée orpheline…", text: $newText, onCommit: {
                _ = store.addFragment(content: newText)
                newText = ""
            })
            .textFieldStyle(.plain)
            .font(.system(size: 12))
            Button {
                _ = store.addFragment(content: newText)
                newText = ""
            } label: {
                Text("Capter")
                    .font(.system(size: AppLook.fs(11), weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Color.semAmber)
                    .clipShape(Capsule())
            }
            .buttonStyle(.pressable)
            .disabled(newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "scribble.variable")
                .font(.system(size: 36, weight: .light))
                .foregroundColor(.labelMuted.opacity(0.55))
            Text(showArchived ? "Aucun fragment archivé" : "Aucun fragment")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.labelMuted)
            Text(showArchived
                 ? "Les fragments que tu marqueras comme « utilisé » apparaîtront ici."
                 : "Capture une idée, une citation, une phrase à recycler — sans casser ton flux d'écriture.")
                .font(.system(size: AppLook.fs(11)))
                .foregroundColor(.labelMuted.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(30)
        .accessibilityElement(children: .combine)
    }

    private var listView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(fragments) { fragment in
                    fragmentRow(fragment)
                    if fragment.id != fragments.last?.id {
                        Divider().padding(.leading, 18)
                    }
                }
            }
        }
    }

    private func fragmentRow(_ fragment: Fragment) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(fragment.createdAt)
                    .font(.system(size: AppLook.fs(10), weight: .medium))
                    .foregroundColor(.labelMuted.opacity(0.7))
                Spacer()
                Button { editingFragment = fragment } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: AppLook.fs(11)))
                        .foregroundColor(.labelMuted.opacity(0.6))
                }
                .buttonStyle(.pressable)
                .help("Modifier le texte et les tags")
                .accessibilityLabel("Modifier le fragment")
                if fragment.archivedAt == nil {
                    Menu {
                        if let project = store.activeProject {
                            ForEach(project.chapters) { ch in
                                Button(ch.name) {
                                    store.moveFragmentToChapter(fragmentId: fragment.id, chapterId: ch.id, in: project.id)
                                }
                            }
                        }
                    } label: {
                        Label("Déplacer", systemImage: "arrow.right.circle")
                            .font(.system(size: AppLook.fs(10)))
                            .foregroundColor(.accent)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Déplacer vers un chapitre")
                    Button { store.archiveFragment(fragment.id) } label: {
                        Image(systemName: "archivebox")
                            .font(.system(size: AppLook.fs(11)))
                            .foregroundColor(.labelMuted.opacity(0.6))
                    }
                    .buttonStyle(.pressable)
                    .help("Archiver")
                    .accessibilityLabel("Archiver")
                } else {
                    Button { store.unarchiveFragment(fragment.id) } label: {
                        Image(systemName: "tray.and.arrow.up")
                            .font(.system(size: AppLook.fs(11)))
                            .foregroundColor(.labelMuted.opacity(0.6))
                    }
                    .buttonStyle(.pressable)
                    .help("Restaurer")
                    .accessibilityLabel("Restaurer")
                }
                Button { store.deleteFragment(fragment.id) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: AppLook.fs(11)))
                        .foregroundColor(.labelMuted.opacity(0.6))
                }
                .buttonStyle(.pressable)
                .help("Supprimer")
                .accessibilityLabel("Supprimer")
            }
            Text(fragment.content)
                .font(.system(size: 12))
                .foregroundColor(fragment.archivedAt == nil ? .primary : .labelMuted)
                .contentShape(Rectangle())
                .onTapGesture { editingFragment = fragment }
                .help("Cliquer pour modifier")
            if !fragment.tags.isEmpty {
                HStack(spacing: 4) {
                    ForEach(fragment.tags, id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.system(size: AppLook.fs(10), weight: .medium))
                            .foregroundColor(Color.semAmber)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.semAmber.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .contextMenu {
            Button("Modifier…") { editingFragment = fragment }
            if fragment.archivedAt == nil {
                Button("Archiver") { store.archiveFragment(fragment.id) }
            } else {
                Button("Restaurer") { store.unarchiveFragment(fragment.id) }
            }
            Divider()
            Button("Supprimer", role: .destructive) { store.deleteFragment(fragment.id) }
        }
    }
}

// MARK: - Modification d'un fragment (texte et tags)

struct EditFragmentSheet: View {
    @ObservedObject var store: DataStore
    let fragment: Fragment
    @Environment(\.dismiss) private var dismiss
    @State private var content: String
    @State private var tagsText: String

    init(store: DataStore, fragment: Fragment) {
        self.store = store
        self.fragment = fragment
        _content = State(initialValue: fragment.content)
        _tagsText = State(initialValue: fragment.tags.joined(separator: ", "))
    }

    /// « thèse, #archives,  Rex , thèse » → ["thèse", "archives", "Rex"] :
    /// séparés par des virgules, « # » de tête retiré, vides et doublons écartés.
    static func parseTags(_ text: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for part in text.split(separator: ",") {
            var tag = part.trimmingCharacters(in: .whitespacesAndNewlines)
            while tag.hasPrefix("#") { tag.removeFirst() }
            tag = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tag.isEmpty, !seen.contains(tag.lowercased()) else { continue }
            seen.insert(tag.lowercased())
            result.append(tag)
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Modifier le fragment")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Text(fragment.createdAt)
                    .font(.system(size: AppLook.fs(10), weight: .medium))
                    .foregroundColor(.labelMuted.opacity(0.7))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Texte").font(.system(size: AppLook.fs(11), weight: .medium)).foregroundColor(.labelMuted)
                TextEditor(text: $content)
                    .font(.system(size: 12))
                    .frame(minHeight: 120)
                    .padding(6)
                    .background(Color.fieldBg)
                    .clipShape(RoundedRectangle(cornerRadius: AppLook.r(8, 12)))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Tags (séparés par des virgules)")
                    .font(.system(size: AppLook.fs(11), weight: .medium))
                    .foregroundColor(.labelMuted)
                TextField("ex. citation, chapitre 4, à vérifier", text: $tagsText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(8)
                    .background(Color.fieldBg)
                    .clipShape(RoundedRectangle(cornerRadius: AppLook.r(8, 12)))
            }
            HStack {
                Button("Annuler") { dismiss() }
                    .buttonStyle(.pressable)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                Spacer()
                Button {
                    store.updateFragment(fragment.id,
                                         content: content,
                                         tags: Self.parseTags(tagsText))
                    dismiss()
                } label: {
                    Text("Enregistrer")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Color.semAmber)
                        .clipShape(Capsule())
                }
                .buttonStyle(.pressable)
                .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
