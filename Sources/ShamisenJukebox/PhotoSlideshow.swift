import AppKit
import Photos
import SwiftUI

/// Cycles through the images of one Photos album, shuffled.
@MainActor
final class PhotoSlideshow: ObservableObject {
    /// The photo on screen plus, during a crossfade, the one it is fading in over.
    @Published private(set) var slides: [Slide] = []
    @Published private(set) var status: String?
    @Published private(set) var albumTitles: [String] = []

    @Published private(set) var isPaused = false

    struct Slide: Identifiable {
        let id: Int
        let image: NSImage
        /// Slideshow clock time when this slide began fading in.
        let start: TimeInterval
        /// How long this slide takes to fade in.
        let fade: Double
    }

    /// How long a new photo takes to fade in over the previous one.
    nonisolated static let fadeDuration: Double = 3.5
    /// Quicker fade used when the user skips photos with the arrow keys.
    nonisolated static let skipFadeDuration: Double = 0.5

    private var task: Task<Void, Never>?
    private var nextSlideID = 0
    private var pausedTotal: TimeInterval = 0
    private var pauseStart: Date?

    /// Photos shown so far, so the arrow keys can go back and forward through them.
    private var history: [NSImage] = []
    private var cursor = -1
    private var lastShown = -Double.infinity
    /// Set when the user asks for a new photo before the timer is up.
    private var advanceRequested = false

    /// Seconds on a clock that stands still while the slideshow is paused. Fades,
    /// zooms and photo changes all run off this, so pausing freezes them mid-motion.
    func clock(at date: Date = Date()) -> TimeInterval {
        (pauseStart ?? date).timeIntervalSinceReferenceDate - pausedTotal
    }

    func togglePause() {
        if let pauseStart {
            pausedTotal += Date().timeIntervalSince(pauseStart)
            self.pauseStart = nil
            isPaused = false
        } else {
            pauseStart = Date()
            isPaused = true
        }
    }

    func start(albumName: String, interval: Double) {
        task?.cancel()
        task = Task { await run(albumName: albumName, interval: max(Self.fadeDuration + 1, interval)) }
    }

    private func run(albumName: String, interval: Double) async {
        let auth = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard auth == .authorized || auth == .limited else {
            status = "Allow Photos access in System Settings › Privacy & Security › Photos to show the slideshow."
            return
        }
        albumTitles = Self.fetchAlbumTitles()

        guard !albumName.isEmpty else {
            status = "Choose a Photos album in Settings (⌘,)."
            slides = []
            return
        }
        guard let album = Self.findAlbum(named: albumName) else {
            status = "No Photos album named “\(albumName)”. Choose one in Settings (⌘,)."
            slides = []
            return
        }

        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        let result = PHAsset.fetchAssets(in: album, options: options)
        var assets: [PHAsset] = []
        result.enumerateObjects { asset, _, _ in assets.append(asset) }
        guard !assets.isEmpty else {
            status = "The album “\(albumName)” has no photos."
            slides = []
            return
        }
        status = nil

        history = []
        cursor = -1
        advanceRequested = false
        var queue: [PHAsset] = []
        while !Task.isCancelled {
            if queue.isEmpty { queue = assets.shuffled() }
            let asset = queue.removeLast()
            // Load the next image while the current one is still on screen.
            guard let image = await Self.loadImage(asset) else { continue }
            // Wait out the interval on the pausable clock, unless the user moves on sooner.
            while !Task.isCancelled && clock() - lastShown < interval && !advanceRequested {
                try? await Task.sleep(for: .milliseconds(50))
            }
            if Task.isCancelled { return }
            // A photo the user asked for gets the quick fade; timed ones get the slow one.
            let requested = advanceRequested
            advanceRequested = false
            history.append(image)
            if history.count > 200 { history.removeFirst(history.count - 200) }
            cursor = history.count - 1
            display(image, fade: requested ? Self.skipFadeDuration : Self.fadeDuration)
        }
    }

    /// Left/up goes to the previous photo, right/down to the next.
    func move(forward: Bool) {
        if forward {
            if cursor + 1 < history.count {
                cursor += 1
                display(history[cursor], fade: Self.skipFadeDuration)
            } else {
                advanceRequested = true   // the running loop brings up a fresh photo
            }
        } else if cursor > 0 {
            cursor -= 1
            display(history[cursor], fade: Self.skipFadeDuration)
        }
    }

    /// Fades `image` in over the photo currently on screen and restarts the timer.
    private func display(_ image: NSImage, fade: Double = PhotoSlideshow.fadeDuration) {
        nextSlideID += 1
        lastShown = clock()
        // Keep only the photo currently on screen underneath the new one; the
        // view fades the new slide in, so the old one never dims to black.
        slides = Array(slides.suffix(1)) + [Slide(id: nextSlideID, image: image, start: lastShown, fade: fade)]
    }

    private static func fetchAlbumTitles() -> [String] {
        var titles: Set<String> = []
        for type in [PHAssetCollectionType.album, .smartAlbum] {
            PHAssetCollection.fetchAssetCollections(with: type, subtype: .any, options: nil)
                .enumerateObjects { collection, _, _ in
                    if let title = collection.localizedTitle, !title.isEmpty { titles.insert(title) }
                }
        }
        return titles.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private static func findAlbum(named name: String) -> PHAssetCollection? {
        for type in [PHAssetCollectionType.album, .smartAlbum] {
            var found: PHAssetCollection?
            PHAssetCollection.fetchAssetCollections(with: type, subtype: .any, options: nil)
                .enumerateObjects { collection, _, stop in
                    if collection.localizedTitle == name { found = collection; stop.pointee = true }
                }
            if let found { return found }
        }
        return nil
    }

    private static func loadImage(_ asset: PHAsset) async -> NSImage? {
        let screen = NSScreen.main
        let scale = screen?.backingScaleFactor ?? 2
        let size = screen?.frame.size ?? CGSize(width: 1920, height: 1080)
        let target = CGSize(width: min(size.width * scale, 4096), height: min(size.height * scale, 4096))

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat   // exactly one callback
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true       // pull from iCloud if needed

        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(
                for: asset, targetSize: target, contentMode: .aspectFill, options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}

/// Full-bleed slideshow with crossfades and a slow Ken Burns zoom.
struct SlideshowView: View {
    @ObservedObject var slideshow: PhotoSlideshow
    let interval: Double

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.06, blue: 0.05), Color(red: 0.02, green: 0.02, blue: 0.03)],
                startPoint: .top, endPoint: .bottom
            )
            // Redraws every frame while running; stops entirely while paused.
            TimelineView(.animation(paused: slideshow.isPaused)) { context in
                let now = slideshow.clock(at: context.date)
                let zoomDuration = interval + PhotoSlideshow.fadeDuration * 2
                ZStack {
                    ForEach(slideshow.slides) { slide in
                        let elapsed = max(0, now - slide.start)
                        // Only the newest slide fades. Anything underneath stays fully opaque,
                        // so a quick skip never shows the dark background through a half-faded photo.
                        let isNewest = slide.id == slideshow.slides.last?.id
                        KenBurnsImage(
                            image: slide.image,
                            zoom: min(1, elapsed / zoomDuration),
                            opacity: isNewest ? smoothstep(elapsed / max(slide.fade, 0.01)) : 1,
                            seed: slide.id
                        )
                    }
                }
            }
            if slideshow.slides.isEmpty, let status = slideshow.status {
                Text(status)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                    .padding(.bottom, 360)
            }
        }
        .clipped()
        .ignoresSafeArea()
    }
}

/// Ease-in-out curve on 0...1, used for the fade.
private func smoothstep(_ x: Double) -> Double {
    let t = min(1, max(0, x))
    return t * t * (3 - 2 * t)
}

private struct KenBurnsImage: View {
    let image: NSImage
    /// 0...1 progress through the slow zoom.
    let zoom: Double
    let opacity: Double
    let seed: Int

    var body: some View {
        // Alternate the drift direction so consecutive slides feel different.
        let anchor: UnitPoint = [.topLeading, .bottomTrailing, .topTrailing, .bottomLeading, .center][seed % 5]
        GeometryReader { geo in
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: geo.size.width, height: geo.size.height)
                .scaleEffect(1 + 0.12 * zoom, anchor: anchor)
                .clipped()
        }
        // Fades in on top of the previous photo, which stays fully opaque underneath.
        .opacity(opacity)
    }
}
