<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="betterNotch app icon">
</p>

<h1 align="center">betterNotch</h1>

<p align="center">
  <b>Your MacBook's notch, now listening to your music.</b><br>
  A live audio visualizer, now playing and media controls that grow out of the notch.
</p>

<p align="center">
  <a href="https://github.com/tegemenozyurek/betterNotch/releases/latest"><img src="https://img.shields.io/github/v/release/tegemenozyurek/betterNotch?label=release&color=7c5cff" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14.2%2B-111111?logo=apple" alt="macOS 14.2 or later">
  <img src="https://img.shields.io/badge/Apple%20Silicon-native-111111" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white" alt="Swift and SwiftUI">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-2ea44f" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/tegemenozyurek/betterNotch/releases/latest"><b>Download for macOS</b></a>
  &nbsp;·&nbsp;
  <a href="#installation">Install guide</a>
  &nbsp;·&nbsp;
  <a href="#features">Features</a>
</p>

<p align="center">
  <img src="docs/screenshots/hero.png" width="820" alt="betterNotch open under the notch: album art, song title, a live visualizer and playback controls">
</p>

---

## Three notch styles

Pick how the notch looks while music plays. Every style reacts to the actual audio coming out of your Mac.

<table>
  <tr>
    <td width="33%" align="center"><img src="docs/screenshots/style-wings.png" alt="Wings style: album art and a mini visualizer on both sides of the notch"></td>
    <td width="33%" align="center"><img src="docs/screenshots/style-liquid.png" alt="Liquid style: black liquid dripping from the notch"></td>
    <td width="33%" align="center"><img src="docs/screenshots/style-smoke.png" alt="Smoke style: colored smoke pouring out from under the notch"></td>
  </tr>
  <tr>
    <td align="center"><b>Wings</b><br><sub>Album art and a mini visualizer on both sides, with a neon glow in the artwork's colors.</sub></td>
    <td align="center"><b>Liquid</b><br><sub>Black liquid drips from the notch with the bass and flows back in.</sub></td>
    <td align="center"><b>Smoke</b><br><sub>Soft, tinted smoke pours out from under the notch on every beat.</sub></td>
  </tr>
</table>

Hover over the notch and it widens, then drops down into a full player. Closing lifts it back up and tucks it into the notch. The physical notch never shows during the animation.

## Meeting mode

In a Google Meet, Zoom, Discord, Teams or FaceTime call, the notch stops pretending a song is playing. It switches to a call view with your call app, a call timer, a live voice visualizer and a microphone mute button that works for every app. Music pauses when the call starts and picks up again when it ends.

<table>
  <tr>
    <td width="60%" align="center"><img src="docs/screenshots/meeting-open.png" alt="Meeting mode open: call app, call status, voice visualizer, mute button"></td>
    <td width="40%" align="center"><img src="docs/screenshots/meeting-closed.png" alt="Meeting mode closed: call app icon and a green voice visualizer around the notch"></td>
  </tr>
</table>

## Settings with a live preview

Every page shows the real notch under a mock menu bar and updates as you change things. Every page has **Restore Defaults**.

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/settings.png" alt="Settings, Appearance page: live preview, notch style and panel choices"></td>
    <td width="33%"><img src="docs/screenshots/settings-meeting.png" alt="Settings, Meeting Mode page"></td>
    <td width="33%"><img src="docs/screenshots/settings-gestures.png" alt="Settings, Tap Gestures page with a live tap test"></td>
  </tr>
  <tr>
    <td align="center"><sub>Appearance</sub></td>
    <td align="center"><sub>Meeting Mode</sub></td>
    <td align="center"><sub>Tap Gestures</sub></td>
  </tr>
</table>

## Features

**Music**
- **Real audio visualizer.** Core Audio captures what your Mac is playing and an FFT splits it into bands, so the bars move with what you actually hear. Spotify, Apple Music, YouTube, games: anything works.
- **Now playing and controls.** Album art, title and artist, with previous, play/pause and next. Long titles scroll across and back instead of being cut off.
- **Neon glow.** A light hugging the notch's edge, in the album art's colors, pulsing with the bass.

**Smart**
- **Meeting mode.** Knows which app is using your microphone and shows a dedicated call view.
- **Tap gestures.** Double tap the case to the right of the trackpad for the next song, to the left for the previous one. Uses the MacBook's built-in motion sensor.
- **Full screen aware.** In full screen apps the notch only opens on click, so it never covers an app's toolbar.
- **No stale songs.** If your song is paused and something else is playing, the notch says so instead of showing the old track.

**Native**
- **Fits every notched Mac.** The notch size is measured from the screen, never hard-coded.
- **Liquid Glass** controls on macOS 26, and an optional Liquid Glass panel.
- **Lightweight.** A Swift and SwiftUI menu bar app with no Dock icon. Nothing is recorded and nothing leaves your Mac.

## Installation

**Requirements:** a Mac with a notch (MacBook Air M2 or later, MacBook Pro 14"/16" 2021 or later), Apple Silicon, **macOS 14.2 or later**. macOS 26 is recommended for Liquid Glass. On Macs without a notch it shows a floating island at the top of the main display.

### Download the app

1. Download `betterNotch.zip` from the [latest release](https://github.com/tegemenozyurek/betterNotch/releases/latest) and unzip it.
2. Move `betterNotch.app` to your **Applications** folder.
3. **The first time, right-click the app → Open → Open.**
   betterNotch is a free open-source app and isn't notarized by Apple, so a plain double-click shows a warning once. If macOS still refuses to open it:
   ```bash
   xattr -dr com.apple.quarantine /Applications/betterNotch.app
   ```

### Or build it from source

You only need Apple's Command Line Tools:

```bash
xcode-select --install
```

```bash
git clone https://github.com/tegemenozyurek/betterNotch.git
cd betterNotch
INSTALL_DIR=/Applications ./build.sh install
```

`./build.sh install` builds the app, copies it to `INSTALL_DIR` (default: your Desktop) and launches it. `./build.sh` alone only builds into `build/betterNotch.app`.

## First launch: permissions

| Permission | What it's for | If you missed the prompt |
| --- | --- | --- |
| **System Audio Recording** | The visualizer, glow and style effects. Audio is analyzed live and **never recorded or saved**. | System Settings → Privacy & Security → **Screen & System Audio Recording** → turn on betterNotch |
| **Automation (Spotify / Music)** | Song, artist, artwork and the playback buttons. | System Settings → Privacy & Security → **Automation** → betterNotch → turn on Spotify / Music |

The Automation prompt appears once Spotify or Music is running.

## Using betterNotch

- **Play some music.** The notch shows your chosen style around it.
- **Hover over the notch** to open the full player (or click, if you prefer that in Settings → General).
- **Settings:** click the betterNotch icon in the menu bar (a small screen with a notch and a waveform) → **Settings…** (⌘,). If you hide the menu bar icon, open betterNotch again from Finder to get back to Settings.
- **Tap gestures** are off by default. Turn them on in Settings → Tap Gestures, press **Calibrate** and tap once to the right of the trackpad. Use the live test to pick a comfortable sensitivity. Only a deliberate double tap counts, so typing won't skip songs.
- **Launch at login:** Settings → General.
- **Quit:** menu bar icon → *Quit betterNotch*.

## Supported players

| Player | Song info and artwork | Controls | Visualizer |
| --- | --- | --- | --- |
| Spotify | Yes | Yes | Yes |
| Apple Music | Yes | Yes | Yes |
| Anything else (browsers, YouTube, games…) | Limited | Limited | Yes |

Since macOS 15.4, Apple limits third-party access to the system's Now Playing info, so song details and controls for other apps may not be available. The visualizer always works because it listens to the actual audio output.

## Troubleshooting

<details>
<summary><b>The bars don't move</b></summary>

Make sure *System Audio Recording* is turned on for betterNotch (see Permissions), then quit and reopen it. Check that sound is actually playing through your current output device.
</details>

<details>
<summary><b>No song title or artwork</b></summary>

Turn on Automation for Spotify / Music. If you never saw the prompt, run `tccutil reset AppleEvents app.betternotch` and reopen betterNotch.
</details>

<details>
<summary><b>The hardware notch peeks out around the edges</b></summary>

Settings → Advanced → **Notch fit**. Nudge *Height adjust* or *Width adjust* by a point or two.
</details>

<details>
<summary><b>macOS asks for permissions again after I rebuilt the app</b></summary>

Locally built apps are ad-hoc signed, so macOS treats each build as a new app. Grant the permission again once.
</details>

<details>
<summary><b>Something else</b></summary>

Settings → Advanced → *Open log file* (`~/Library/Logs/betterNotch.log`), then [open an issue](https://github.com/tegemenozyurek/betterNotch/issues) with what you see.
</details>

## How it works

| File | Role |
| --- | --- |
| `SystemAudioTap.swift` | A Core Audio process tap and a private aggregate device to read system output audio (macOS 14.2+). |
| `SpectrumAnalyzer.swift` | Windowed FFT (Accelerate/vDSP), log-spaced bands, tilt compensation, automatic gain and smoothing. |
| `SpectrumDriver.swift` | Publishes the bands to SwiftUI at 60 fps. |
| `NowPlaying.swift` | Spotify / Music via AppleScript, MediaRemote as a fallback, artwork color palette. |
| `NotchWindow.swift` | The borderless panel above the menu bar, notch measurement, hover, click and full screen handling. |
| `NotchView.swift` | The notch UI, the two-stage open/close morph, neon glow and visualizer drawing. |
| `NotchModes.swift` | Liquid and Smoke styles, scrolling titles, meeting views, tap feedback. |
| `MeetingDetector.swift` | Finds which app uses the microphone (Core Audio process objects) and mutes the mic. |
| `TapDetector.swift` | Reads the accelerometer and gyroscope to detect double taps beside the trackpad. |
| `MenuBarIcon.swift` | The menu bar glyph, drawn in code as a template image. |
| `AppSettings.swift`, `SettingsView.swift` | Persistent settings and the Settings window. |

**Development tip:** `open -a betterNotch --args --preview-expanded --preview-mode=meeting` keeps the notch open and pins what it shows (`music`, `audio` or `meeting`), handy for UI work and screenshots.

## Uninstall

1. Quit betterNotch and delete `betterNotch.app`.
2. Optionally remove its settings and log:
   ```bash
   defaults delete app.betternotch
   rm ~/Library/Logs/betterNotch.log
   ```

## License

[MIT](LICENSE)
