# Dynamic Island for KDE Plasma

A notch at the top of your screen for KDE Plasma 6 on Wayland. It shows what's playing, replaces Plasma's volume and notification popups, and opens into a small panel with a calendar, weather, a timer and a few tools.

A 16-second demo, recorded on my laptop with demo data:


https://github.com/user-attachments/assets/41d47ead-64d6-4dfa-99cd-7c2cd56dae01


I wanted something like the Dynamic Island on macOS for my Arch setup, inspired by Notchy. I built it with Claude as a coding assistant: Claude wrote most of the code, and I decided what it should do and tried it out on my laptop (CachyOS, Plasma 6, Wayland) as it grew.

## Install

You need KDE Plasma 6 on Wayland and Qt 6.8 or newer. Paste this in a terminal:

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Alnyz/dynamic-island/main/install.sh)"
```

It works on Arch, Fedora, openSUSE, Debian and Ubuntu, and systems based on them. If it says `curl` is missing, install that first, for example with `sudo apt install curl`. It first shows a list of extras to tick, such as Bluetooth, screenshots and the lens effect for glass. Then it gets the packages it needs (this asks for your password), builds the island and starts it. The island itself goes in `~/.local`, only for you.

To start it at login, turn on Settings → General → Start at login.

To update, run the same command again. To remove it, add `-- --uninstall` at the end:

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Alnyz/dynamic-island/main/install.sh)" -- --uninstall
```

If you'd rather read the script first, or change something, get the whole project and run it from there:

```sh
git clone https://github.com/Alnyz/dynamic-island.git
cd dynamic-island
./install.sh
```

There, `git pull && ./install.sh` updates it and `./install.sh --uninstall` removes it.

Removing it turns Plasma's own volume box and notification popups back on. Your settings, notes and themes stay, and it tells you where they are.

### Good to know

- It uses KWin and Plasma services, so it won't work on X11 or other desktops. For Plasma 5 on X11, see the [`port/plasma5-x11`](https://github.com/Alnyz/dynamic-island/tree/port/plasma5-x11) branch, maintained by [@viktorg1](https://github.com/viktorg1).
- It uses Plasma's private music and volume modules. A Plasma update can change those and break the music or mixer parts.
- Browser downloads only show if Plasma's browser integration add-on is installed in the browser.
- [Better Blur DX](https://github.com/xarblu/kwin-effects-better-blur-dx), for the lens effect, is made by other people. The script can install it on Arch (from the AUR) and Fedora (from COPR). Elsewhere, follow its own steps. After a Plasma update you may need to install it again.

### Build it yourself

On other systems, install the development packages of Qt 6 (Base, Declarative, Shader Tools), LayerShellQt, D-Bus and KDE Frameworks 6 (KCalendarCore, KConfig, KGlobalAccel, KGuiAddons, KIdleTime, KWindowSystem), plus Kirigami, `plasma-workspace` and `plasma-pa`. Then:

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$HOME/.local"
cmake --build build
cmake --install build
```

Run the tests with:

```sh
cd build && ctest
```

## Using it

| Do this | What happens |
|---|---|
| Click the pill, or press Meta+N | Opens the panel |
| Press Meta+N again, or Esc | Closes the panel |
| Point at the pill | Shows the song title and a seek bar you can drag |
| Scroll on the pill | Changes the volume, or the minutes left while the timer shows |
| Middle-click the pill | Plays or pauses |
| Swipe on the touchpad | Switches between music and the timer |
| Right-click the pill | Quick menu: pause notifications for an hour, start a 5, 10 or 25 minute timer, hide the island for an hour, open Settings |
| Press Meta+Shift+V | Opens clipboard history with the search box ready |
| Press Meta+Shift+N | Draws the island up into the top edge until you press it again, restarts included |

When you open the panel with Meta+N, the keyboard works too: 1 to 9 or Tab switch tabs, Space plays or pauses, and ← and → seek 5 seconds.

While hidden, the island shows no alerts, and Plasma's own volume box and notification popups come back. Timers keep running, and Meta+N brings the island back too. Set how long the animation takes, or turn it off with 0, in Settings → Behaviour.

You can change these shortcuts in System Settings → Shortcuts → Dynamic Island. To use Meta+V for clipboard history, first take Meta+V off Plasma's own clipboard popup there.

## What it does

### The pill

- **Music:** cover art and a small level meter that moves with the sound. When a song has timed lyrics, the line being sung replaces the title and the notch grows to fit it. It only scrolls when the line is wider than the screen.
- **Headphones:** when headphones or Bluetooth audio disconnect, music pauses instead of carrying on out of the speakers. Turn it off in Settings → Behaviour.
- **Timer:** the countdown. When music plays too, the pill takes turns between them.
- **Downloads and copies:** while a download, copy or extraction runs, the pill shows the file name (or "3 jobs"), the total percent and a thin line filling along the bottom. Point at it to see each job and its time left. On the music and timer turns, a small blue chip shows jobs are still running.
- **When nothing is going on:** either a glance or an animation. A glance shows the next thing worth knowing: an event starting soon, low battery on the laptop or a Bluetooth device, your next To-Do task (with a circle to tick it off), the time, the weather, or how many system updates are waiting. The updates count is off by default; click it to see the packages and update them in a terminal. The animations are aurora, wave, fireflies, a pixel cat, or your own GIF or WebP.
- **Battery:** point at the battery ring to see the charge, whether it's charging, and the time until full or empty.
- **Missed notifications:** an amber bell counts the ones you haven't looked at yet. Click it to open them.

### Alerts

Short alerts pop up in the pill for:

- Volume, brightness, and Caps Lock or Num Lock. These replace Plasma's on-screen box.
- Notifications. These replace Plasma's popups. Click one to open its app, or use the app's own buttons (Mark as read, Accept, ...) right on the alert. Typed replies still go through Plasma's popup, because only Plasma can deliver them to the app.
- Downloads and copies finishing or failing. Click a finished one to open its folder.
- An app starting to use the microphone or camera, a Bluetooth device connecting, and the charger being plugged in or out.
- The internet going down while Wi-Fi is on, and coming back. Once a minute the island loads Arch's small NetworkManager test page (ping.archlinux.org) to tell.
- A calendar event 5 minutes before it starts. Click it to join when the event has a Meet, Zoom or Teams link.
- An earthquake felt near you, in Indonesia only. Every 2 minutes the island downloads BMKG's public list of felt earthquakes and works out the distance on your computer, so BMKG never learns where you are. Click it for BMKG's page.
- A VPN connecting or dropping, Tailscale and WireGuard included.
- Memory reaching 90% used, and the processor staying at 95°C or more for a minute. Each warns once, then again only after it has come back down.
- A drive getting past 90% full, once until it drops back under 85%. Click it to open Filelight (or the file manager) on your home folder.

Every notification is saved, even ones that never popped up (because of do not disturb, a locked screen, or the panel being open).

Over a full-screen game or film, alerts still show for a moment. Notifications only show there if their app is on your urgent list or the notification is marked critical, unless you turn on "Show all notifications". You can turn each kind off under Settings → Alerts → Over full-screen apps.

### Panel tabs

- **Home:** today's prayer times (if turned on), music, the month calendar, weather for the next few hours, upcoming events and the timer. Click a day in the calendar to see its events; public holidays are orange and festivals have an orange dot. Click the weather for the full forecast on weather.com. Events with a Meet, Zoom or Teams link get a Join button.
- **Music:** the cover with a soft colour glow, seeking, shuffle, repeat and player volume. With more than one player open, pick which one the island follows. The lyrics button shows synced lyrics; click a line to jump to it. The level bars, seek bars and a thin edge on the pill can take the cover's main colour (Settings → Look).
- **Timer:** drag the minute tape or pick a preset, or start a Pomodoro (25 minutes of focus, 5 minute breaks, a long break every fourth). The pill's countdown is red while you focus and green on a break.
- **Sound mixer:** output and input devices, mic level, and volume for each app.
- **Notifications:** the saved ones from the last 7 days, grouped by app, with new ones marked. Click one to open its app. In Settings you choose how long they're kept and which kinds and apps are saved.
- **To-Do:** add tasks, tick them off and clear the done ones.
- **System:** how busy the processor is and how hot (a one minute graph), memory, graphics, drive space, battery, network speed, and the three apps using the most. Stop closes an app the normal way, after asking. It reads nothing while the tab is closed.
- **The `⋯` menu:** clipboard history, notes, a shelf for dragged files, quick links to sites and folders, and a colour picker.

Deleting a note, clipboard item or task shows Undo for a few seconds.

### Quick buttons

The panel has buttons for battery, volume, Wi-Fi, Bluetooth (with a badge for a connected device's battery), do not disturb, keeping the screen awake, screenshot and lock. They use `wpctl`, `nmcli`, `bluetoothctl`, `spectacle` and `loginctl`.

### Look

- Themes: one click in Settings → Themes changes the whole island. Frosted Glass, Nord, Catppuccin Mocha, Dracula, Gruvbox and Dusk come with it. See [Themes](#themes).
- A notch joined to the top edge, or a floating pill. Switching between them animates.
- Dark or light colours, Plasma's colour scheme, or any colour you pick. Text turns dark or light to stay readable.
- An opacity slider makes it see-through, with KWin's blur behind it if you want. The blur strength slider changes KWin's own setting, so it affects every blurred window.
- A glass look: solid at the top and clear towards the bottom, with a tint slider. With Better Blur DX it can also bend what is behind its edges, like a lens.

## Settings

Open Settings with the gear button in the panel. It covers themes, style and accent colour, sizes, a 12-hour clock, which monitor it shows on, behaviour, which alerts to show, the idle pill, calendars, weather, quick buttons and quick links.

### Themes

- Click a theme in Settings → Themes to apply it. You can still change any setting afterwards. If your look isn't saved as a theme yet, it's kept as "My look" first, so you can go back to it.
- To make one, set the colours and sizes you want in Look, add text, card and button colours or a background picture in Themes, and press "Save as theme…". "Import folder…" adds a theme someone sent you. Right-click one of your own to open its folder or delete it.
- Themes hold only settings and a picture, never code.
- Frosted Glass needs KWin's blur effect. How strong the frost looks follows the blur strength slider, which themes don't change because it affects every window.
- You can also write a theme by hand. [Theme settings](themes.md) lists everything it can change.
- Find themes other people made, or share yours, in [Themes on GitHub Discussions](https://github.com/Alnyz/dynamic-island/discussions/categories/themes). [How to share a theme](themes.md#share-your-theme) has the steps.
- To add yours to the app, see [Making a theme](CONTRIBUTING.md#making-a-theme).

### Calendar

- Public holidays and festivals come from Google's public holiday calendar for your country. That's the country your weather location is in, or else the one from your system language (en_IN gives India, for example). Pick another country, or turn festivals or holidays off, in Settings → Calendar.
- For your own events, paste your calendar's secret iCal address. In Google Calendar it's under Settings → your calendar → Integrate calendar → Secret address in iCal format. The address is kept in the settings file and never shown or logged.

### Weather

Weather comes from [Open-Meteo](https://open-meteo.com). Your location is found from your IP address through geojs.io, or you can set a city in Settings. If the IP lookup gives no city name, the place is named from its coordinates through BigDataCloud.

### Prayer times

- Off by default. Turn them on in Settings → Prayer times.
- They're worked out on your computer from the weather location, with no extra service.
- The method follows your country: Kemenag in Indonesia, JAKIM in Malaysia, MUIS in Singapore, Umm al-Qura in Saudi Arabia, and so on, with Muslim World League elsewhere. You can also pick one yourself, and move each prayer a few minutes to match your mosque.
- From half an hour before each prayer, a short reminder pops up every 5 minutes. An alert comes at the prayer time.
- The call to prayer has its own switch, also off by default. While it plays, the alert stays; click the alert to stop the sound. The built-in recording is [Beautiful adhan](https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg) by Adam-synagda (CC0), with the voice lightly brought forward. "Use my own…" plays an MP3, OGG, Opus, FLAC or WAV file of your choice instead, and Subuh can have its own.

### Lyrics and missing covers

- Lyrics come from [BetterLyrics](https://lyrics-api.boidu.dev), [lrc.red](https://lrc.red) and QQ Music (through BetterLyrics), which time each word. If none of them has the song, [LRCLIB](https://lrclib.net) is asked. They're only asked while lyrics are on screen, and they get the artist, title, album and length. Turn lyrics, any one source, or the pill's lyric line off in Settings → Behaviour.
- Browsers often leave out the cover of a song you skip to. When one is missing, the island looks the song up on the iTunes Search API, sending only the artist and title. Turn this off in Settings → Behaviour.

## Where things are stored

- Settings: `~/.config/dynamic-island.conf` (only you can read it, since it can hold calendar addresses)
- Clipboard history: `~/.local/share/dynamic-island/clipboard`
- Notes: `~/.local/share/dynamic-island/notes`, one text file per note
- Your own themes: `~/.local/share/dynamic-island/themes`, one folder per theme
- To-Do list: `~/.local/share/dynamic-island/todo.json`
- Saved notifications: `~/.local/share/dynamic-island/notifications.json` (only you can read it, since it holds message text)

## License

MIT, see [LICENSE](LICENSE).

The icons in `data/icons` are from [Lucide](https://lucide.dev) (ISC), apart from play, pause, previous and next, which were drawn for the island. The licence is beside the files.

The [Inter](https://rsms.me/inter/) font in `data/fonts` is under the SIL Open Font License, which is beside the files.
