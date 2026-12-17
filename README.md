# Discoveries

A pocket-sized Bluetooth remote for Apple Music on Mac. Tap to skip. Hold to keep.

| M5StickS3 control | Action |
| --- | --- |
| Tap **A** | Skip to the next song |
| Hold **A** for 0.65 seconds | Save the current song to **Discoveries** |
| Tap **B** | Play or pause |

## Start listening

1. Open `Discoveries.app` on your Mac. Allow Bluetooth access and control of Music when prompted.
2. Start a station or playlist in Music and turn on the M5StickS3. It connects automatically and displays the song title, artist, and battery level.
3. Hold **A** when you hear something you want to revisit. **Saved!** confirms the save. **Already saved** means the song is already on the playlist.

Keep your Mac awake and Discoveries running. You can unplug the USB cable after setup.

## Saving songs

Discoveries adds a song to your Music library first if needed. It checks the title, artist, and album to avoid duplicates.

If you see **Check Mac**, open **♫ D** in the Mac menu bar to check the last result. You can also save directly from that menu with **Save Current Song**.

## Build and set up

Skip this section if the app and remote are already configured.

1. **Playlist** — Create one regular playlist named **Discoveries** in Music. Run the command below in Terminal and copy the result into `destinationID` in [Save.applescript](Mac/Save.applescript).

   ```sh
   osascript -e 'tell application "Music" to get persistent ID of user playlist "Discoveries"'
   ```

2. **Mac** — Install Xcode Command Line Tools, then run `./build.sh` from the project folder to create `Discoveries.app`.
3. **M5StickS3** — In Arduino IDE, install the M5Stack board package (3.3.10), M5Unified (0.3.1), and M5GFX (0.3.1). Open [Stick.ino](Stick/Stick.ino), select **M5StickS3** and **Huge APP (3MB No OTA/1MB SPIFFS)**, then upload over USB.

The app follows the playlist by ID. If you delete and recreate it, update the ID and rebuild the Mac app.

Use Discoveries in a trusted setting. The Bluetooth connection is unauthenticated and carries playback commands, song titles, and artist names.

## License

[MIT](LICENSE) © 2026 Alexander Teinum
