<p align="center">
  <img src="Resources/AppIcon.png" width="160" alt="betterNotch icon">
</p>

<h1 align="center">betterNotch</h1>

<p align="center">
  Your MacBook's notch, now listening to your music.<br>
  A real-time audio visualizer, now-playing info and media controls that live around the notch.
</p>

<p align="center">
  <img src="docs/screenshots/notch-expanded.png" width="620" alt="betterNotch expanded: album art, song info, live visualizer and playback controls under the notch">
</p>

<p align="center">
  <img src="docs/screenshots/notch-collapsed.png" width="620" alt="betterNotch collapsed: album art and a mini visualizer on either side of the notch, with a neon glow">
  <br><sub>Closed: artwork and a live mini visualizer around the notch, with the neon glow. Hover to open the full player above.</sub>
</p>

---

## Features

- **Real audio visualizer:** captures system audio with Core Audio process taps and runs an FFT on it, so the bars move with what you're actually hearing. It works with any app: Spotify, Apple Music, YouTube, games and more.
- **Lives in the notch:** album art on the left, mini visualizer on the right. Hover (or click) and the notch grows into a full player.
- **Media controls:** previous, play/pause and next.
- **Neon glow:** a light that hugs the notch's edge, takes its colors from the album artwork and pulses with the bass.
- **Liquid Glass:** glass controls on macOS 26, and an optional Liquid Glass panel.
- **Fits every notched Mac:** the notch size is measured from the screen, never hard-coded.
- **Five notch styles:** *Wings* (album art + mini visualizer), *Electric Leak* (thin blue-white current creeps along the notch's frame like a leaking wire, spread over the sides, corners and bottom; more arcs with the music), *Electric* (the notch's edge crackles with plasma; bass, mids and treble each drive their own stretch of the edge, with sparks on the beat), *Liquid* (black liquid drips from the notch with the bass and flows back in) and *Smoke* (soft, colored smoke pours out from under the notch and swells with the music).
- **Meeting mode:** in a Google Meet, Zoom, Discord, Teams or FaceTime call, the notch switches to a call view with your call app, a call timer, a live voice visualizer and a system-wide mic mute button. Music pauses when the call starts and resumes after.
- **Tap gestures:** double tap the case to the right of the trackpad for the next song, to the left for the previous one. Uses the MacBook's built-in motion sensor, with a live test and calibration in Settings.
- **Scrolling titles:** long song names glide across and back instead of being cut off.
- **Plays nice with full screen apps:** by default the notch only opens on click there, so it never covers an app's toolbar.
- **Settings with a live preview:** every page shows the real notch reacting as you change things. Every page has **Restore Defaults**.
- **Lightweight:** a native Swift/SwiftUI menu bar app with no Dock icon.

<p align="center">
  <img src="docs/screenshots/notch-electric.png" width="420" alt="The Electric notch style: plasma and currents running along the notch's edge">
  <img src="docs/screenshots/notch-liquid.png" width="420" alt="The Liquid notch style: black liquid dripping from the notch">
  <img src="docs/screenshots/notch-smoke.png" width="420" alt="The Smoke notch style: colored smoke pouring out from under the notch">
  <img src="docs/screenshots/notch-leak.png" width="420" alt="The Electric Leak notch style: thin blue-white arcs creeping along the notch frame">
  <br><sub>The Electric, Liquid, Smoke and Electric Leak styles.</sub>
</p>

<p align="center">
  <img src="docs/screenshots/settings.png" width="640" alt="betterNotch Settings window with General, Appearance, Neon Glow, Visualizer, Playback, Advanced and About tabs">
</p>

## Requirements

- A Mac with a notch (MacBook Air M2 or later, MacBook Pro 14"/16" 2021 or later). It also runs on other Macs and shows a floating island at the top of the main display.
- **macOS 14.2 or later.** macOS 26 is recommended for Liquid Glass.
- Apple Silicon.

## Installation

### Option A: Download the app

1. Download `betterNotch.zip` from the [latest release](../../releases/latest) and unzip it.
2. Move `betterNotch.app` to your **Applications** folder (or anywhere you like).
3. **Open it the first time with right-click → Open → Open.**
   The app isn't notarized by Apple (it's a free open-source project), so a plain double-click shows a warning the first time. If macOS still refuses to open it, run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/betterNotch.app
   ```

### Option B: Build from source

You only need Apple's Command Line Tools (Xcode itself is optional):

```bash
xcode-select --install
```

Then clone the repo and build:

```bash
git clone https://github.com/tegemenozyurek/betterNotch.git
cd betterNotch
INSTALL_DIR=/Applications ./build.sh install
```

`./build.sh install` builds the app, copies it to `INSTALL_DIR` (default: your Desktop) and launches it. Run `./build.sh` alone to only build into `build/betterNotch.app`.

## First launch: permissions

betterNotch asks for two permissions. Both are needed for the full experience:

| Permission | Why | If you missed it |
| --- | --- | --- |
| **System Audio Recording** | Feeds the visualizer and the neon glow. Audio is analyzed live and **never recorded or saved**. | System Settings → Privacy & Security → **Screen & System Audio Recording** → enable betterNotch |
| **Automation (Spotify / Music)** | Shows the song, artist and artwork and powers the playback buttons. | System Settings → Privacy & Security → **Automation** → betterNotch → enable Spotify / Music |

The Automation prompt only appears once Spotify or Music is running.

## Usage

- **Play some music.** The notch grows small "wings" with the album art and a mini visualizer.
- **Hover over the notch** (or click it, if you choose click in Settings) to open the full player.
- **Settings:** click the ♪ icon in the menu bar → **Settings…** (⌘,). If you hid the menu bar icon, open betterNotch again from Finder and Settings comes up.
- **Launch at login:** Settings → General → *Launch at login*.
- **Quit:** ♪ menu → *Quit betterNotch*, or Settings → About.

## Meeting mode & tap gestures

- **Meeting mode** turns on automatically when an app uses your microphone and names the app (Meet in any browser, Zoom, Discord, Teams, FaceTime, Slack, WhatsApp, Webex…). Configure it in Settings → Meeting Mode.
- **Tap gestures** are off by default. Turn them on in Settings → Tap Gestures, press **Calibrate**, and tap once on the right of the trackpad so betterNotch learns your Mac's orientation. Use the live test to find a comfortable sensitivity. Taps need to be a deliberate, isolated double tap, so typing won't skip songs.

## Supported players

| Player | Song info & artwork | Controls | Visualizer |
| --- | --- | --- | --- |
| Spotify | ✅ | ✅ | ✅ |
| Apple Music | ✅ | ✅ | ✅ |
| Any other app (browsers, YouTube, games…) | ⚠️ | ⚠️ | ✅ |

Since macOS 15.4, Apple limits third-party access to the system "Now Playing" info. For apps other than Spotify and Music, song info and controls may not be available, but the visualizer always works because it listens to the actual audio output.

## Troubleshooting

**The bars don't move.**
Make sure *System Audio Recording* is enabled for betterNotch (see the table above), then quit and reopen the app. Check that something is actually playing through your current output device.

**No song title or artwork.**
Enable Automation for Spotify / Music. If you never saw the prompt, run `tccutil reset AppleEvents app.betternotch` and reopen the app.

**The hardware notch peeks out around the edges.**
Settings → Advanced → **Notch fit**. Nudge *Height adjust* or *Width adjust* by a point or two.

**macOS asks for permissions again after I rebuilt the app.**
Locally built apps are ad-hoc signed, so macOS treats each new build as a new app. Grant the permission again once after rebuilding.

**Something else.**
Settings → Advanced → *Open log file* (`~/Library/Logs/betterNotch.log`), and [open an issue](../../issues) with what you see.

## How it works

| File | Role |
| --- | --- |
| `SystemAudioTap.swift` | Creates a Core Audio process tap and a private aggregate device to read system output audio (macOS 14.2+). |
| `SpectrumAnalyzer.swift` | Windowed FFT (Accelerate/vDSP), log-spaced bands, tilt compensation, automatic gain and smoothing. |
| `SpectrumDriver.swift` | Publishes the bands to SwiftUI at 60 fps. |
| `NowPlaying.swift` | Spotify / Music via AppleScript, MediaRemote as a fallback, artwork color palette extraction. |
| `NotchWindow.swift` | The borderless panel above the menu bar, notch measurement, hover and click handling. |
| `NotchView.swift` | The notch UI, animations, neon glow and visualizer drawing. |
| `NotchModes.swift` | Electric style, scrolling titles, meeting views, tap feedback. |
| `MeetingDetector.swift` | Finds which app uses the microphone (Core Audio process objects) and mutes the mic. |
| `TapDetector.swift` | Reads the accelerometer and gyroscope to detect double taps on either side of the trackpad. |
| `AppSettings.swift`, `SettingsView.swift` | Persistent settings and the Settings window. |

**Development tip:** launch with `open -a betterNotch --args --preview-expanded` to keep the notch open while you work on the UI or take screenshots.

## Uninstall

1. Quit betterNotch and delete `betterNotch.app`.
2. Optionally remove its settings and log:
   ```bash
   defaults delete app.betternotch
   rm ~/Library/Logs/betterNotch.log
   ```

## License

[MIT](LICENSE)
