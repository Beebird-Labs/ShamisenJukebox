import AppKit
import SwiftUI

struct TrackInfo: Equatable {
    var title: String
    var artist: String
    var album: String
    var persistentID: String
}

/// Drives the Music app over Apple Events: starts a playlist on shuffle and
/// reports what is playing. Using Music.app means no MusicKit developer token
/// is needed and the user's own Apple Music playlists just work.
@MainActor
final class MusicController: ObservableObject {
    @Published private(set) var track: TrackInfo?
    @Published private(set) var artwork: NSImage?
    @Published private(set) var isPlaying = false
    @Published private(set) var activeGenre: Genre?
    @Published var pickerVisible = true
    @Published var errorMessage: String?

    private var timer: Timer?
    private var polling = false
    private let runner = AppleScriptRunner()

    private static let musicBundleID = "com.apple.Music"

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.poll() }
        }
        Task { await poll() }
    }

    // MARK: - User actions

    func togglePicker() {
        withAnimation(.spring(duration: 0.4)) { pickerVisible.toggle() }
    }

    func play(_ genre: Genre) async {
        let playlist = UserDefaults.standard.string(forKey: genre.playlistKey)?
            .trimmingCharacters(in: .whitespaces)
        let name = (playlist?.isEmpty == false ? playlist! : genre.defaultPlaylist)

        let source = """
        tell application "Music"
            set shuffle enabled to true
            set shuffle mode to songs
            set song repeat to all
            play playlist "\(name.appleScriptEscaped)"
        end tell
        """
        do {
            _ = try await runner.run(source)
            activeGenre = genre
            // Choosing a style hides the cards; the button in the corner brings them back.
            withAnimation(.easeInOut(duration: 0.8)) { pickerVisible = false }
            errorMessage = nil
            // Music may have come forward while launching; keep the jukebox in front.
            NSApp.activate(ignoringOtherApps: true)
            await poll()
        } catch let error as AppleScriptError {
            errorMessage = error.userMessage(playlist: name)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Skips to the next or previous song in the playing playlist.
    func skip(forward: Bool) async {
        // Don't launch Music just to skip; there's nothing to skip if it isn't open.
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleID).isEmpty else { return }
        let command = forward ? "next track" : "previous track"
        do {
            _ = try await runner.run("tell application \"Music\" to \(command)")
            await poll()   // show the new song's details right away
        } catch let error as AppleScriptError {
            errorMessage = error.userMessage(playlist: "")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Polling

    private func poll() async {
        guard !polling else { return }
        polling = true
        defer { polling = false }


        // Never use `tell application "Music"` here unless Music is already
        // running, otherwise quitting Music would immediately relaunch it.
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleID).isEmpty else {
            isPlaying = false
            track = nil
            artwork = nil
            return
        }

        let source = """
        tell application "Music"
            -- Note: short names like "st" are reserved words in Music's
            -- dictionary and stop the script compiling, so spell names out.
            set playerStateText to player state as string
            if playerStateText is "stopped" then return {playerStateText, "", "", "", ""}
            try
                set theTrack to current track
                return {playerStateText, name of theTrack, artist of theTrack, album of theTrack, persistent ID of theTrack}
            on error
                return {playerStateText, "", "", "", ""}
            end try
        end tell
        """
        let result: NSAppleEventDescriptor
        do {
            result = try await runner.run(source)
        } catch let error as AppleScriptError {
            // Don't fail silently: say so if permission is missing, and log anything else.
            if error.number == -1743 { errorMessage = error.userMessage(playlist: "") }
            NSLog("ShamisenJukebox: Music status query failed: %@ (%d)", error.message, error.number)
            return
        } catch {
            return
        }
        guard result.numberOfItems >= 5 else { return }
        func item(_ i: Int) -> String { result.atIndex(i)?.stringValue ?? "" }

        let state = item(1)
        isPlaying = (state == "playing")

        let id = item(5)
        if state == "stopped" || id.isEmpty {
            track = nil
            artwork = nil
        } else {
            let info = TrackInfo(title: item(2), artist: item(3), album: item(4), persistentID: id)
            if info.persistentID != track?.persistentID {
                track = info
                artwork = await fetchArtwork()
            } else {
                track = info
            }
        }

    }

    private func fetchArtwork() async -> NSImage? {
        let source = """
        tell application "Music"
            try
                if (count of artworks of current track) > 0 then
                    return raw data of artwork 1 of current track
                end if
            end try
            return ""
        end tell
        """
        guard let result = try? await runner.run(source) else { return nil }
        let data = result.data
        return data.isEmpty ? nil : NSImage(data: data)
    }
}

// MARK: - AppleScript plumbing

struct AppleScriptError: Error {
    let number: Int
    let message: String

    func userMessage(playlist: String) -> String {
        switch number {
        case -1728, -1719:
            return "Couldn’t find a playlist named “\(playlist)” in Music. Check the playlist names in Settings (⌘,)."
        case -1743:
            return "Shamisen Jukebox isn’t allowed to control Music. Turn it on in System Settings › Privacy & Security › Automation."
        case -600:
            return "The Music app isn’t responding."
        default:
            return "Music reported an error: \(message) (\(number))"
        }
    }
}

/// Runs AppleScript on a single background queue so the UI never blocks while
/// Music launches or responds slowly. NSAppleScript is not thread-safe, so all
/// work stays on that one serial queue.
final class AppleScriptRunner: @unchecked Sendable {
    private let queue = DispatchQueue(label: "ShamisenJukebox.applescript")
    private var cache: [String: NSAppleScript] = [:]

    func run(_ source: String) async throws -> NSAppleEventDescriptor {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                let script: NSAppleScript
                if let cached = self.cache[source] {
                    script = cached
                } else if let fresh = NSAppleScript(source: source) {
                    self.cache[source] = fresh
                    script = fresh
                } else {
                    continuation.resume(throwing: AppleScriptError(number: 0, message: "Could not create script"))
                    return
                }
                var errorInfo: NSDictionary?
                let result = script.executeAndReturnError(&errorInfo)
                if let errorInfo {
                    let number = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
                    let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Unknown error"
                    continuation.resume(throwing: AppleScriptError(number: number, message: message))
                } else {
                    continuation.resume(returning: result)
                }
            }
        }
    }
}

private extension String {
    var appleScriptEscaped: String {
        replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
}
