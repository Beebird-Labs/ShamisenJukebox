import SwiftUI

struct SettingsView: View {
    @ObservedObject var slideshow: PhotoSlideshow
    @AppStorage(StyleStore.key) private var stylesData = Data()
    @AppStorage(SettingsKey.photoAlbum) private var albumName = "Shamisen"
    @AppStorage(SettingsKey.slideInterval) private var slideInterval = 10.0
    @State private var editingID: String?

    private var styles: [Style] { StyleStore.decode(stylesData) }

    var body: some View {
        Form {
            Section {
                ForEach(styles.indices, id: \.self) { index in
                    HStack(spacing: 12) {
                        Button { move(index, by: -1) } label: { Image(systemName: "chevron.up") }
                            .disabled(index == 0)
                            .help("Move up")
                        Button { move(index, by: 1) } label: { Image(systemName: "chevron.down") }
                            .disabled(index == styles.count - 1)
                            .help("Move down")
                        Text(styles[index].title.isEmpty ? "Untitled style" : styles[index].title)
                            .foregroundStyle(styles[index].accent)
                        Spacer()
                        Button("Edit") { editingID = styles[index].id }
                    }
                    .buttonStyle(.borderless)
                }
                Button("Add Style") { add() }
                Button("Restore Defaults", role: .destructive) { save(Style.defaults) }
            } header: {
                Text("Styles")
            } footer: {
                Text("Each style is one button in the picker. Playlist names must match your Music library exactly. Each plays on shuffle.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Photos") {
                Picker("Album", selection: $albumName) {
                    Text("None").tag("")
                    if !albumName.isEmpty && !slideshow.albumTitles.contains(albumName) {
                        Text("\(albumName) (not found)").tag(albumName)
                    }
                    ForEach(slideshow.albumTitles, id: \.self) { Text($0).tag($0) }
                }
                Stepper(value: $slideInterval, in: 4...60, step: 1) {
                    Text("Show each photo for \(Int(slideInterval)) seconds")
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .sheet(isPresented: Binding(get: { editingID != nil }, set: { if !$0 { editingID = nil } })) {
            if let index = styles.firstIndex(where: { $0.id == editingID }) {
                styleSheet(index)
            }
        }
    }

    /// The pop-up editor for one style.
    private func styleSheet(_ index: Int) -> some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Button name", text: field(index, \.title))
                    TextField("Large text (optional, defaults to the name)", text: field(index, \.large))
                    TextField("Subtitle", text: field(index, \.blurb))
                    TextField("Apple Music playlist", text: field(index, \.playlist))
                }

                if styles.count > 1 {
                    Section {
                        Button(role: .destructive) {
                            editingID = nil
                            remove(at: index)
                        } label: {
                            Label("Delete Style", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Done") { editingID = nil }
                    .keyboardShortcut(.defaultAction)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 460, height: 420)
    }

    /// A binding to one text field of one style. Every edit is saved straight away.
    private func field(_ index: Int, _ path: WritableKeyPath<Style, String>) -> Binding<String> {
        Binding(
            get: { styles[index][keyPath: path] },
            set: { newValue in
                var updated = styles
                updated[index][keyPath: path] = newValue
                save(updated)
            }
        )
    }

    private func add() {
        var updated = styles
        updated.append(Style(id: UUID().uuidString, title: "New Style", large: "", blurb: "",
                             playlist: "", accentIndex: updated.count))
        save(updated)
    }

    private func move(_ index: Int, by offset: Int) {
        let target = index + offset
        guard styles.indices.contains(index), styles.indices.contains(target) else { return }
        var updated = styles
        updated.swapAt(index, target)
        save(updated)
    }

    private func remove(at index: Int) {
        var updated = styles
        updated.remove(at: index)
        save(updated)
    }

    private func save(_ styles: [Style]) {
        stylesData = StyleStore.encode(styles)
    }
}
