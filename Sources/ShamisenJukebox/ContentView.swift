import SwiftUI

struct ContentView: View {
    @ObservedObject var music: MusicController
    @ObservedObject var slideshow: PhotoSlideshow
    @AppStorage(SettingsKey.photoAlbum) private var albumName = "Shamisen"
    @AppStorage(SettingsKey.slideInterval) private var slideInterval = 10.0

    var body: some View {
        ZStack {
            SlideshowView(slideshow: slideshow, interval: slideInterval)

            // Darken the bottom edge so the metadata and button stay readable on any photo.
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            if music.pickerVisible {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .transition(.opacity)
                GenrePicker(active: music.activeGenre) { genre in
                    Task { await music.play(genre) }
                }
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }

            VStack {
                if let message = music.errorMessage {
                    ErrorBanner(message: message) { music.errorMessage = nil }
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                HStack(alignment: .bottom) {
                    NowPlayingView(track: music.track, artwork: music.artwork,
                                   isPlaying: music.isPlaying, genre: music.activeGenre)
                    Spacer(minLength: 24)
                    PickerButton(isOpen: music.pickerVisible) { music.togglePicker() }
                }
            }
            .padding(28)
        }
        .overlay(alignment: .topTrailing) {
            if slideshow.isPaused {
                Label("Slideshow paused", systemImage: "pause.fill")
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(28)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        // Left/right arrows move through the playlist; space shows the next photo. Invisible buttons carry the
        // shortcuts so they only apply in this window, not in Settings' text fields.
        .background {
            Group {
                Button("Previous Song") { Task { await music.skip(forward: false) } }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button("Next Song") { Task { await music.skip(forward: true) } }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                Button("Next Photo") { slideshow.move(forward: true) }
                    .keyboardShortcut(.space, modifiers: [])
            }
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        // A click anywhere that isn't a control pauses or resumes the slideshow.
        // Buttons handle their own clicks first, so they never reach this.
        .contentShape(Rectangle())
        .onTapGesture { slideshow.togglePause() }
        .animation(.easeInOut(duration: 0.3), value: slideshow.isPaused)
        .animation(.easeInOut(duration: 0.35), value: music.errorMessage)
        .animation(.easeInOut(duration: 0.5), value: music.track)
        .task(id: "\(albumName)|\(slideInterval)") {
            slideshow.start(albumName: albumName, interval: slideInterval)
        }
    }
}

// MARK: - Genre picker

private struct GenrePicker: View {
    let active: Genre?
    let onSelect: (Genre) -> Void

    private static let styles: [Genre] = [.tsugaru, .minyo, .modern, .recommended]

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 28
            let side = min(280, (geo.size.width - 64 - spacing * 2) / 3)
            VStack(spacing: spacing) {
                HStack(spacing: spacing) {
                    ForEach(Self.styles) { genre in
                        GenreCard(genre: genre, isActive: genre == active, side: side) { onSelect(genre) }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct RecommendedBar: View {
    let genre: Genre
    let isActive: Bool
    let width: CGFloat
    let height: CGFloat
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(genre.title)
                .font(.system(size: height * 0.42, weight: .bold, design: .serif))
                .foregroundStyle(genre.accent)
                .frame(width: width, height: height)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(isActive ? genre.accent : .white.opacity(hovering ? 0.35 : 0.12),
                                      lineWidth: isActive ? 3 : 1)
                )
                .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
                .scaleEffect(hovering ? 1.02 : 1)
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hovering = h } }
        .accessibilityLabel(genre.title)
    }
}

private struct GenreCard: View {
    let genre: Genre
    let isActive: Bool
    let side: CGFloat
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Text(genre.japanese)
                    .font(.system(size: side * 0.2, weight: .bold, design: .serif))
                    .foregroundStyle(genre.accent)
                Spacer(minLength: 0)
                Text(genre.title)
                    .font(.system(size: side * 0.11, weight: .semibold, design: .serif))
                Text(genre.blurb)
                    .font(.system(size: max(12, side * 0.055)))
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(side * 0.09)
            .frame(width: side, height: side, alignment: .topLeading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(isActive ? genre.accent : .white.opacity(hovering ? 0.35 : 0.12),
                                  lineWidth: isActive ? 3 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if isActive {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(genre.accent)
                        .padding(side * 0.09)
                }
            }
            .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
            .scaleEffect(hovering ? 1.03 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hovering = h } }
        .accessibilityLabel("\(genre.title): \(genre.blurb)")
    }
}

// MARK: - Corners

private struct PickerButton: View {
    let isOpen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isOpen ? "xmark" : "music.note.list")
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 64, height: 64)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.2)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(isOpen ? "Hide styles" : "Choose a style")
    }
}

private struct NowPlayingView: View {
    let track: TrackInfo?
    let artwork: NSImage?
    let isPlaying: Bool
    let genre: Genre?

    var body: some View {
        if let track {
            HStack(spacing: 16) {
                Group {
                    if let artwork {
                        Image(nsImage: artwork).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "music.note")
                            .font(.system(size: 30))
                            .foregroundStyle(.white.opacity(0.6))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.white.opacity(0.08))
                    }
                }
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: .black.opacity(0.5), radius: 10, y: 4)

                VStack(alignment: .leading, spacing: 3) {
                    if let genre {
                        Text(genre.title == genre.japanese ? genre.title : "\(genre.japanese)  \(genre.title.uppercased())")
                            .font(.caption.weight(.bold))
                            .tracking(1.5)
                            .foregroundStyle(genre.accent)
                    }
                    Text(track.title)
                        .font(.title2.weight(.semibold))
                    if !track.artist.isEmpty {
                        Text(track.artist).font(.body)
                    }
                    if !track.album.isEmpty {
                        Text(track.album).font(.callout).foregroundStyle(.white.opacity(0.65))
                    }
                }
                .lineLimit(1)
                .shadow(color: .black.opacity(0.6), radius: 6)

                if !isPlaying {
                    Image(systemName: "pause.fill").foregroundStyle(.white.opacity(0.6))
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(track.persistentID)
        }
    }
}

private struct ErrorBanner: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
            Text(message).font(.callout)
            Button(action: dismiss) { Image(systemName: "xmark") }.buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: Capsule())
        .task {
            try? await Task.sleep(for: .seconds(8))
            dismiss()
        }
    }
}
