import SwiftUI

/// The three shamisen styles the jukebox can play. Each maps to one Apple Music playlist.
enum Genre: String, CaseIterable, Identifiable {
    case tsugaru, minyo, modern, recommended

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tsugaru: "Traditional"
        case .minyo: "Fusion"
        case .modern: "Modern"
        case .recommended: "Favorites"
        }
    }

    var japanese: String {
        switch self {
        case .tsugaru: "津軽"
        case .minyo: "民謡"
        case .modern: "モダン"
        case .recommended: "おすすめ"
        }
    }

    var blurb: String {
        switch self {
        case .tsugaru: "Tsugaru and Minyo"
        case .minyo: "Shamisen with a twist"
        case .modern: "Anything from rock to beat box"
        case .recommended: "My personal favorites"
        }
    }

    var accent: Color {
        switch self {
        case .tsugaru: Color(red: 0.86, green: 0.22, blue: 0.18)   // shu-iro vermilion
        case .minyo: Color(red: 0.78, green: 0.62, blue: 0.30)     // kincha gold
        case .modern: Color(red: 0.30, green: 0.60, blue: 0.95)    // electric blue
        case .recommended: Color(red: 0.55, green: 0.85, blue: 0.70) // jade
        }
    }

    /// UserDefaults key holding the Apple Music playlist name for this genre.
    var playlistKey: String { "playlist.\(rawValue)" }

    /// Playlist name used until the user changes it in Settings. Kept separate from
    /// the card label so renaming a card doesn't change which Music playlist it plays.
    var defaultPlaylist: String {
        switch self {
        case .tsugaru: "Tsugaru"
        case .minyo: "Minyo"
        case .modern: "Modern"
        case .recommended: "おすすめ"
        }
    }
}

enum SettingsKey {
    static let photoAlbum = "photos.album"
    static let slideInterval = "photos.interval"
}
