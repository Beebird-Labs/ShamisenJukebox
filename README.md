# Shamisen Jukebox

A full-window macOS jukebox for shamisen music. It plays your Apple Music playlists
through the Music app while showing a slideshow from a Photos album.

## Setup
1. In Music, create four playlists named **Tsugaru**, **Minyo**, **Modern**, **おすすめ**
   (or pick other names in Settings, ⌘,).
2. In Photos, create an album named **Shamisen** (or pick another album in Settings).
3. Build and run:

       ./build.sh --run

   The first time, macOS asks to allow Photos access and control of Music. Allow both.

## Use
- The button in the lower right (or Space) shows the three style cards.
- Click a card to start that playlist on shuffle. The cards hide after 10 seconds of playback.
- What's playing shows in the lower left.
