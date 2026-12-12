# Hopper Board: brief

Hopper Board is the third app in the Hopper collection (after Hopper and Hopper
Recovery). It's a **read-only wall display** for the media department: a corridor
TV showing every room, and small screens by each door showing one room.

It looks exactly like Hopper. Read `STYLE.md` and use `lib/theme.dart`,
`lib/widgets/*` and the fonts unchanged. The approved designs are
`mockups/Board.dc.html` and `mockups/OnAir.dc.html`. Open them in a browser and
click the tabs at the top. Build what they show.

## What it shows

1. **Corridor screen** (dark theme): every room as a tile, plus a big clock and date,
   and a scrolling tips bar along the bottom. Tile states:
   - **ON AIR**: red, glowing, moved to the front and made bigger, with "Recording for 24 min"
   - **Copying**: orange, progress bar, about how long is left
   - **In use**: yellow (cards in, or booked right now)
   - **Booked**: yellow, "BCT Showreel · 13:00–17:00"
   - **Free**: green, "Until 15:00, then L3 Media Y2"
   - **Offline**: grey, when a room hasn't reported for 90 seconds
2. **Door screen** (one room, full screen): a huge word you can read from down the
   corridor. Red **ON AIR** with a timer, orange **IN USE**, yellow **Setting up / Booked**,
   or green **FREE until 15:00**, plus the next booking.
3. **Notices slides**: they appear between the room views and change every 15 seconds:
   staff notices (up to 10), weekly totals ("46 shoots copied this week"), and how-to tips.
4. **Staff setup** (staff PIN): corridor or door mode; which rooms; which room for a door
   screen; turn copying progress, bookings and notices on or off; dark at night (e.g. 18:00–08:00).

## Where the data comes from

Board only **reads** the staff stats folder that every Hopper room computer already
writes. It never writes to it, apart from its own settings on its own computer.

```
<stats folder>/rooms/<room>.json      one per room computer, rewritten every few seconds
<stats folder>/offloads/<id>.json     one per finished copy (for weekly totals)
```

Room file today (see `reference/stats_store.dart`, class `RoomStatus`):

```json
{ "room": "Media Room 2", "state": "copying", "updated": "2026-12-12T14:32:05",
  "progress": 0.41, "code": "GREEN-OWL-89", "detail": "Normal footage · 2 cards · 9 min left",
  "version": "1.8.5" }
```

- `state` is one of `idle`, `in use`, `copying` or `finished`.
- A room is **offline** if `updated` is more than 90 seconds old.
- Read files with a size limit (64 KB) and ignore any that don't parse, the same as Hopper.

**Fields Hopper will add for Board** (in the main Hopper app, version 1.9).
Board should handle them being missing (older Hopper):

```json
{ "onAir": true, "onAirSince": "2026-12-12T14:08:00",
  "bookings": "Mon 15:00-17:00 L3 Media Y1\nTue 10:00-12:00 Creative Media L2",
  "roomType": "ingest" }
```

- `bookings` is the room's bookings text, one per line. Parse it with
  `parseBookings` / `roomAvailability` from `reference/room.dart`.
- `onAir` comes from an **ON AIR button** in Hopper on that room's computer. Someone
  taps it when they start recording and taps again to stop. Hopper turns it off by
  itself after 2 hours, or when cards go in for copying.

## Privacy (Board is in a public corridor)

- **Never show** `code` (shoot codes) or `detail` as written. Use `detail` only to
  pull out the time left. Show the course or project from the **bookings**, never
  shoot titles.
- No names, no footage, no thumbnails.
- Staff notices are typed by staff only.

## Behaviour

- Full screen, no title bar, starts at login, needs the staff PIN to close
  (the same idea as Hopper's Keep Hopper open).
- Refreshes every 2 seconds. If the stats folder can't be reached, it keeps the last
  picture and shows a small "Can't reach the server" note, never a blank screen.
- Burn-in care for TVs: everything shifts a few pixels every few minutes.
- Dark theme for the corridor and light theme for door screens, as in the mock-ups.
- Optional "dark at night" hours.
- Updates itself from GitHub Releases, the same as Hopper (sha256 checked).

## Platforms

Flutter desktop, Windows and macOS. Most likely a mini PC or old PC behind a TV.
