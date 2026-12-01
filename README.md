# Shamisen Jukebox

a full-window macOS jukebox with built-in slideshow. It plays your Apple Music playlists through the Music app while showing a slideshow from a Photos album.

This is just a fun little app that I threw together for a bazaar. Somewhat shamisen-themed, but could be adapted for anything, really. It's pretty simple, but worked for what I needed. 

## Setup
1. In Music, create four playlists named **Tsugaru**, **Minyo**, **Modern**, **おすすめ**
   (or pick other names in Settings, ⌘,).
2. In Photos, create an album named **Shamisen** (or pick another album in Settings).
3. Build and run:

       ./build.sh --run

   The first time, macOS asks to allow Photos access and control of Music. Allow both.

## Use

### Choosing music
- Click the button in the lower right to open the style cards: **Tsugaru**, **Minyo**, **Modern**, and **おすすめ**. Click it again to close them.
- Click a card to start that playlist on shuffle. The cards hide as soon as playback starts.
- The lower left shows what's playing: the track title, artist, album, and artwork.
- Left and right arrows skip to the previous or next song.

### Watching the slideshow
- Photos from your **Shamisen** album fade in and out with a slow zoom, in random order.
- Space shows the next photo right away.
- Click anywhere on the background that isn't a button to pause or resume the slideshow. A "Slideshow paused" badge appears in the upper right while it's paused.

### Settings (⌘,)
- **Apple Music playlists:** the exact Music playlist name each style plays. Renaming a card doesn't change which playlist it plays.
- **Photos album:** which album to show.
- **Slide interval:** how long each photo stays on screen before the next one, in seconds.

### Troubleshooting
- A red banner at the top means Music or Photos couldn't be reached, or a playlist or album wasn't found. The message says which name to check in Settings.
- If the slideshow is blank, allow Photos access in System Settings › Privacy & Security › Photos.
