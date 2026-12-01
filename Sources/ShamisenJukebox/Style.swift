import SwiftUI

/// One button in the style picker. Each plays one Apple Music playlist on shuffle.
struct Style: Codable, Identifiable, Equatable {
    /// Stable identity. Defaults use fixed ids; new styles get a UUID.
    var id: String
    /// Name shown in the Now Playing line and for accessibility.
    var title: String
    /// Large text on the card. Blank means the card shows the title instead.
    var large: String
    /// Small line under the card's title.
    var blurb: String
    /// Exact Apple Music playlist name. Renaming the button does not change this.
    var playlist: String
    /// Index into `Style.palette`.
    var accentIndex: Int

    var accent: Color { Style.palette[accentIndex % Style.palette.count] }

    var largeText: String { large.isEmpty ? title : large }

    static let palette: [Color] = [
        Color(red: 0.86, green: 0.22, blue: 0.18),   // shu-iro vermilion
        Color(red: 0.78, green: 0.62, blue: 0.30),   // kincha gold
        Color(red: 0.30, green: 0.60, blue: 0.95),   // electric blue
        Color(red: 0.55, green: 0.85, blue: 0.70),   // jade
        Color(red: 0.62, green: 0.45, blue: 0.85),   // fuji purple
        Color(red: 0.95, green: 0.50, blue: 0.20),   // persimmon
        Color(red: 0.20, green: 0.70, blue: 0.70),   // teal
        Color(red: 0.92, green: 0.45, blue: 0.60),   // sakura pink
    ]

    /// The four styles the jukebox shipped with.
    static let defaults: [Style] = [
        Style(id: "tsugaru", title: "Traditional", large: "津軽", blurb: "Tsugaru and minyo",
              playlist: "Tsugaru", accentIndex: 0),
        Style(id: "minyo", title: "Fusion", large: "融合", blurb: "Shamisen with a twist",
              playlist: "Minyo", accentIndex: 1),
        Style(id: "modern", title: "Modern", large: "現代", blurb: "Anything from rock to beat box",
              playlist: "Modern", accentIndex: 2),
        Style(id: "recommended", title: "Recommended", large: "おすすめ", blurb: "A few of my personal favorites",
              playlist: "おすすめ", accentIndex: 3),
    ]
}

/// Persists the style list in UserDefaults as JSON.
enum StyleStore {
    static let key = "styles.list"

    /// Decodes the stored list. Empty or unreadable data falls back to the defaults.
    static func decode(_ data: Data) -> [Style] {
        if let styles = try? JSONDecoder().decode([Style].self, from: data) {
            return styles
        }
        return initialStyles()
    }

    static func encode(_ styles: [Style]) -> Data {
        (try? JSONEncoder().encode(styles)) ?? Data()
    }

    /// The default styles, keeping any playlist names the user set before the list became editable.
    static func initialStyles() -> [Style] {
        Style.defaults.map { style in
            var style = style
            if let saved = UserDefaults.standard.string(forKey: "playlist.\(style.id)"),
               !saved.trimmingCharacters(in: .whitespaces).isEmpty {
                style.playlist = saved
            }
            return style
        }
    }
}

enum SettingsKey {
    static let photoAlbum = "photos.album"
    static let slideInterval = "photos.interval"
}
