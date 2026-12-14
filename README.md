# Hopper Board

The third app in the Hopper collection: a **read-only wall display** for the media
department. A corridor TV shows every room, and small screens by each door show one room.
It looks exactly like Hopper (same `theme.dart`, widgets and fonts, unchanged).

## What it shows

- **Corridor** (dark): every room as a tile, a big clock and date, and tips scrolling
  along the bottom. ON AIR rooms jump to the front and glow red. Up to 9 rooms on a
  screen, then it pages through them.
- **Door** (light): one room, full screen, with a huge ON AIR / IN USE / BOOKED / FREE
  and the next booking.
- **Notices slides** (corridor only): staff notices, this week’s totals and how-to tips.
  Rooms show for 30 seconds, then one notices slide for 15 seconds.

## Two designs: Classic and Pro

The same as main Hopper, picked in **Staff setup › Look & sound › Design**:

- **Classic**: the look in `STYLE.md`. Dark corridor, light door screens, ink outlines,
  Space Grotesk headings.
- **Pro**: the look in `STYLE-PRO.md`. Every screen dark, thin grey outlines, no hard
  shadows, Inter everywhere. Staff setup becomes a sidebar like main Hopper's Settings.

The change shows straight away. `lib/theme.dart` and `lib/widgets/` are main Hopper's
Pro-aware kit files, unchanged. The Pro mock-ups are `mockups/BoardPro-*.dc.html`.

## Where the data comes from

Board only **reads** the staff stats folder Hopper already writes:

```
<stats folder>/rooms/<room>.json      live status of each room computer
<stats folder>/offloads/<id>.json     finished copies (for this week’s totals)
```

It never writes there. Its own settings stay on its own computer.
ON AIR and bookings need the fields Hopper 1.9 adds (`onAir`, `onAirSince`,
`bookings`, `roomType`). With older Hopper, rooms still show Free / In use /
Copying / Offline.

**Privacy:** shoot codes are never read. `detail` is only used to pull out the time
left, and only if that part is made of numbers and time words. Courses come from each
room’s bookings. No names, footage or thumbnails.

## Staff

- First start opens setup: choose the stats folder and set a staff PIN.
- To get back to setup: move the mouse or tap the screen, then the gear in the corner
  (or press Ctrl+, / ⌘,). It needs the staff PIN.
- Closing Board (Alt+F4, ⌘Q or the button in setup) needs the staff PIN.
- PIN: PBKDF2-SHA256, locks for 5 minutes after 5 wrong tries.

## Screen care

- Everything shifts a few pixels every 3 minutes (burn-in care).
- Optional “dark at night” hours (black screen with a small dim clock).
- Reduce motion stops the glow, blinking and scrolling.
- If the server can’t be reached, Board keeps the last picture and shows
  “Can’t reach the server”.

## Updates

The same as Hopper’s, from GitHub Releases (`Jaydan-JayTech/Hopper-Board`). In staff setup:

- **Automatic updates**: Overnight (installs between 2 and 5 am) or Off.
- **Undo a bad update**: if the new version hasn’t started properly within 2 minutes,
  the old version is put back by itself.
- **Beta versions**: also installs releases marked “pre-release” on GitHub.
- **Show “what’s new”**: a small note on the screen for 3 minutes after an update.
  Setup also shows this version’s release notes.
- **Go back to an older version**: pick any earlier release. The PIN and settings keep working.
- **Check for updates**: any time.

Every download must match its sha256 in `SHA256SUMS.txt` from the same release,
or nothing is installed.

## Tests

`test/screens_test.dart` draws every screen (corridor, door, notices, staff setup, PIN)
in both designs at 1280×720 and 1360×860 with the real fonts, and fails on any overflow.
It also checks the board fills a 1080p TV. To save a picture of every screen, run the
tests with `SCREENSHOTS=1`; they go in `build/screens/`.

## Building

GitHub Actions (`.github/workflows/build.yml`) makes the Windows and macOS project
files with `flutter create`, then builds:

- `Hopper-Board-Windows-Setup.exe` (Inno Setup, installs for the current user, no admin)
- `Hopper-Board-macOS.dmg`
- `SHA256SUMS.txt`

The files already in `macos/` (AppDelegate, entitlements, app name) are kept.
To make a release, create a tag like `v1.0.0` on the Releases page.

## Files

| Path | What it is |
|---|---|
| `lib/theme.dart`, `lib/widgets/*`, `assets/fonts/` | Hopper’s style kit, unchanged |
| `lib/room.dart` | Hopper’s bookings parser, unchanged |
| `lib/board/` | Stats reader, room states, settings and PIN, kiosk, updater |
| `lib/screens/` | Corridor, door, notices, staff setup, PIN dialogs |
| `mockups/` | The approved designs |
