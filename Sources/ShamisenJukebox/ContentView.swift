import SwiftUI

struct ContentView: View {
    @ObservedObject var music: MusicController
    @ObservedObject var slideshow: PhotoSlideshow
    @AppStorage(SettingsKey.photoAlbum) private var albumName = "Shamisen"
    @AppStorage(SettingsKey.slideInterval) private var slideInterval = 10.0
    @AppStorage(StyleStore.key) private var stylesData = Data()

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
                GenrePicker(styles: StyleStore.decode(stylesData), active: music.activeStyle) { style in
                    Task { await music.play(style) }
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
                                   isPlaying: music.isPlaying, style: music.activeStyle)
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

// MARK: - Style picker

private struct GenrePicker: View {
    let styles: [Style]
    let active: Style?
    let onSelect: (Style) -> Void

    private static let spacing: CGFloat = 28
    private static let maxSide: CGFloat = 280
    private static let minSide: CGFloat = maxSide / 2   // cards never go below half size
    private static let margin: CGFloat = 32             // horizontal inset on each side

    var body: some View {
        GeometryReader { geo in
            let columns = Self.columns(count: styles.count, width: geo.size.width - Self.margin * 2)
            ScrollView {
                VStack(spacing: Self.spacing) {
                    ForEach(rows(columns: columns), id: \.first?.id) { row in
                        HStack(spacing: Self.spacing) {
                            ForEach(row) { style in
                                GenreCard(style: style, isActive: style.id == active?.id,
                                          side: columns.side) { onSelect(style) }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
                .padding(.horizontal, Self.margin)
            }
            .scrollIndicators(.hidden)
        }
    }

    /// Cards go in as few rows as possible. Each one shrinks from full size toward half size
    /// to make room, and wraps to a new row only when shrinking further would go below half.
    private static func columns(count: Int, width: CGFloat) -> (count: Int, side: CGFloat) {
        guard count > 0 else { return (1, maxSide) }
        let available = max(0, width)
        func side(_ columns: Int) -> CGFloat {
            min(maxSide, (available - CGFloat(columns - 1) * spacing) / CGFloat(columns))
        }
        for rows in 1...count {
            let columns = Int((Double(count) / Double(rows)).rounded(.up))
            if side(columns) >= minSide {
                return (columns, side(columns))
            }
        }
        return (1, side(1))
    }

    private func rows(columns: (count: Int, side: CGFloat)) -> [[Style]] {
        stride(from: 0, to: styles.count, by: columns.count).map { start in
            Array(styles[start..<min(start + columns.count, styles.count)])
        }
    }
}

private struct GenreCard: View {
    let style: Style
    let isActive: Bool
    let side: CGFloat
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Text(style.largeText)
                    .font(.system(size: side * 0.2, weight: .bold, design: .serif))
                    .foregroundStyle(style.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                if style.largeText != style.title {
                    Text(style.title)
                        .font(.system(size: side * 0.11, weight: .semibold, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Text(style.blurb)
                    .font(.system(size: max(12, side * 0.055)))
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(side * 0.09)
            .frame(width: side, height: side, alignment: .topLeading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(isActive ? style.accent : .white.opacity(hovering ? 0.35 : 0.12),
                                  lineWidth: isActive ? 3 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if isActive {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(style.accent)
                        .padding(side * 0.09)
                }
            }
            .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
            .scaleEffect(hovering ? 1.03 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hovering = h } }
        .accessibilityLabel("\(style.title): \(style.blurb)")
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
    let style: Style?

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
                    if let style {
                        Text(style.largeText == style.title ? style.title
                             : "\(style.largeText)  \(style.title.uppercased())")
                            .font(.caption.weight(.bold))
                            .tracking(1.5)
                            .foregroundStyle(style.accent)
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
