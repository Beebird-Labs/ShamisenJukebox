import SwiftUI

struct SettingsView: View {
    @ObservedObject var slideshow: PhotoSlideshow
    @AppStorage(Genre.tsugaru.playlistKey) private var tsugaru = Genre.tsugaru.defaultPlaylist
    @AppStorage(Genre.minyo.playlistKey) private var minyo = Genre.minyo.defaultPlaylist
    @AppStorage(Genre.modern.playlistKey) private var modern = Genre.modern.defaultPlaylist
    @AppStorage(Genre.recommended.playlistKey) private var recommended = Genre.recommended.defaultPlaylist
    @AppStorage(SettingsKey.photoAlbum) private var albumName = "Shamisen"
    @AppStorage(SettingsKey.slideInterval) private var slideInterval = 10.0

    var body: some View {
        Form {
            Section {
                TextField(Genre.tsugaru.title, text: $tsugaru)
                TextField(Genre.minyo.title, text: $minyo)
                TextField(Genre.modern.title, text: $modern)
                TextField(Genre.recommended.title, text: $recommended)
            } header: {
                Text("Apple Music playlists")
            } footer: {
                Text("Exact names of playlists in your Music library. Each plays on shuffle.")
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
    }
}
