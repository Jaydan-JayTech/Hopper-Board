# Hopper style kit

Every Hopper app (Hopper, Hopper Recovery, and any later ones) must look exactly
like the main Hopper app. Use the files in this kit as they are. Don't restyle,
don't swap fonts, don't change colours, and don't make "close enough" copies.

## Use these files unchanged

| File | What it is |
|---|---|
| `lib/theme.dart` | `HopperColors` (light + dark), `display()` / `body()` / `mono()` text helpers, `buildTheme()` |
| `lib/widgets/common.dart` | `LogoMark`, `MonoLabel`, `InkBox`, `ChunkyButton`, `Segmented`, `HopperSwitch`, `ToggleRow`, `Tag`, `SquareIconButton`, `HopperTextField` |
| `lib/widgets/motion.dart` | `Motion` (respects Reduce motion), `FadeSlideIn`, `PopIn`, `StampIn`, `PulseDot`, `ShimmerBar`, `CountText`, `Marquee`, `CountdownRing` |
| `lib/widgets/top_bar.dart` | `HopperTopBar`: 64 px bar, logo mark, app name, 2 px ink line underneath |
| `assets/fonts/` | Space Grotesk, Inter, JetBrains Mono (variable fonts) |
| `analysis_options.yaml` | Same lint rules |
| `.github/workflows/build.yml` | Same Mac + Windows build and release pipeline (rename "Hopper" inside it) |

pubspec.yaml font block, exactly:

```yaml
flutter:
  uses-material-design: true
  fonts:
    - family: SpaceGrotesk
      fonts:
        - asset: assets/fonts/SpaceGrotesk.ttf
    - family: Inter
      fonts:
        - asset: assets/fonts/Inter.ttf
    - family: JetBrainsMono
      fonts:
        - asset: assets/fonts/JetBrainsMono.ttf
```

Main app: `MaterialApp(theme: buildTheme(Brightness.light), darkTheme: buildTheme(Brightness.dark), themeMode: ...)`.
Always get colours with `final c = HopperColors.of(context);`. Never hard-code a colour in a screen.

## Colours

| Role | Light | Dark |
|---|---|---|
| Background (`bg`) | `#F3EFE6` warm paper | `#15130F` |
| Panel / cards | `#FFFFFF` | `#221E19` |
| Ink (text, outlines) | `#16130F` | `#F1EBDF` |
| Muted text | `#6B6358` | `#A89F90` |
| Soft text | `#4A443B` | `#C9C0B0` |
| Line | `#DDD5C6` | `#3A342C` |
| Accent (the only accent) | `#FF6B2C` orange | `#FF6B2C` |
| Success | `#1F7A4D` | `#4CC38A` |
| Warning background | `#FFE9A8` | `#4A3A0E` |
| Danger | `#B42318` | `#FF8A80` |

Orange is the one accent. Use it for the main action on a screen and almost nothing else.
Green means checked or safe, yellow means wait or check, and red means a problem.

## Type

- **Space Grotesk 700** (`display()`): headings, big numbers, codes. Tight: letter spacing −2% of size.
- **Inter** (`body()`): everything else. 400 for reading, 600/700 for labels.
- **JetBrains Mono** (`mono()`): small UPPERCASE labels with letter spacing 1 (e.g. `STEP 1 OF 3 · CARDS`), file names, paths, codes in lists.
- Room-screen sizes: hero heading 62–76, sub-line 17–18, buttons 20–26. Dialogs: heading 24–32, body 14–15.

## Shapes and layout

- Chunky, printed-poster look: **2–3 px ink borders**, **hard offset shadows** (4–8 px, no blur), rounded corners 12–24.
- Buttons: `ChunkyButton`. Primary = orange with ink border + shadow, secondary = panel colour with ink border, quiet = no border.
- Top bar: `HopperTopBar` on every main screen, with the app name next to the logo mark ("Hopper Recovery").
- Big, clear screens: one question per screen, one main button. Room-screen padding is about 56 px at the sides.
- Lists: white cards with 2 px `lineSoft` borders. Settings uses the sidebar layout (dark sidebar, 7-ish sections, card rows).
- If a container has a `BoxShadow`, its `BoxDecoration` must also set `color` (otherwise the shadow shows through).

## Motion

Small and quick: `FadeSlideIn` for new screens, `PopIn` for cards, `StampIn` for "done" moments.
Always go through `Motion.d(context, ms)` so Reduce motion works.

## Words

- Plain English for students: short sentences, no jargon, no blame. "Put the card back in" not "Device disconnected".
- Say what's safe: "Nothing is moved", "Every file checked", "Don't format the card yet".
- UK spelling. Curly apostrophes (’) in UI text.

## Rules every Hopper app follows

- Built for college students: no names, logins, emails or ID cards. Shoot codes instead.
- Nothing is uploaded anywhere. Staff-only stats folder. Logs deleted after 30 days.
- Staff PIN for anything risky (PBKDF2, lockout after 5 tries).
- Never delete or change a student’s original footage or card unless staff confirm.
- Flutter desktop, macOS + Windows. No phone version.

## Mock-ups

Every feature is mocked up first on a design canvas, then built.
`mockups/board_template.py` makes 1360×860 tabbed boards in the same style, and
`mockups/*.dc.html` are two real boards to copy from.

## Releases

Each GitHub release gets a tag, title and description ready to paste in.
