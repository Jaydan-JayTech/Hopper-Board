# Hopper Pro design (UI 2.0)

Main Hopper now has two looks, picked in **Settings › Look & sound › Design**:

- **Classic**: cream paper, thick ink outlines, hard shadows, Space Grotesk headings.
  Everything in the original STYLE.md still applies to it.
- **Pro**: dark, calm, like an editing app (Premiere / Resolve). Thin grey outlines,
  no hard shadows, Inter everywhere. **Pro is going to be the default soon**, so build
  Pro screens first and make sure Classic still works.

Every Hopper app must support both, switch the same way, and look exactly like main
Hopper in each. Use the files in this kit as they are: they **replace** the older
`lib/theme.dart` and `lib/widgets/*.dart` from the first kit.

## Files

| File | What it is |
|---|---|
| `lib/theme.dart` | Adds `HopperColors.proDark`, `pro` and `edge`, `c.border(w)` / `c.side(w)`, `HopperType.pro`, `buildTheme(brightness, pro: …)` |
| `lib/widgets/common.dart` | Same widgets, now Pro-aware (flat `ChunkyButton`, thin outlines) |
| `lib/widgets/motion.dart`, `top_bar.dart` | Same, Pro-aware |
| `reference/main_theme_switch.dart` | How main Hopper's `MaterialApp` switches design |
| `reference/settings_design_choice.dart` | The Classic / Pro picker in Settings (with little previews) |
| `reference/pro_shell.dart` | Pro layout for step-by-step screens: left sidebar with steps, status and Staff |
| `reference/pro_dashboard.dart` | Pro start screen: greeting, clock, big tiles, no step list |
| `reference/pro_cards.dart`, `pro_copying.dart` | Pro card list (thumbnails) and copying screen (countdown + one bar per camera) |
| `reference/on_air.dart` | ON AIR button, countdown and red pill (Pro and Classic) |
| `reference/carry_on_widgets.dart` | Warning banners that work in both designs |
| `screenshots/` | Real drawings of main Hopper's Pro screens (1360×860 unless named 720). Match these. |
| `mockups/*.dc.html` | The UI 2.0 boards: critique, design switch, directions, ON AIR Pro, Premiere add-on |

These `reference/` files are `part of` main Hopper's screens, so read them for layout,
sizes and wording. Don't copy them in whole.

## Switching

```dart
final pro = settings.design == 'pro';   // stored setting: 'classic' or 'pro'
HopperType.pro = pro;                    // display() and mono() become Inter
MaterialApp(
  theme: buildTheme(Brightness.light, pro: pro),
  darkTheme: buildTheme(Brightness.dark, pro: pro),
  themeMode: pro ? ThemeMode.dark : settings.themeMode,   // Pro is always dark
)
```

In Settings, Light / Dark is greyed out while Pro is on. When **Hopper Hub** exists it
will hold `design` in its shared settings so every app switches together. Until then,
each app has its own Design setting with the same picker.

## Pro colours (`HopperColors.proDark`)

| Role | Colour |
|---|---|
| Background `bg` | `#17181B` |
| Panel `panel` | `#212226` |
| Raised / inputs `lineSoft` | `#2A2C31` |
| Lines `line` | `#34363C` |
| Outline `edge` | `#3E4047` |
| Text `ink` | `#ECECEE` |
| Soft text `soft` | `#B1B3BA` |
| Muted text `muted` | `#8E919A` |
| Accent (still the only one) | `#FF6B2C` |
| Success / soft / text | `#4CC38A` / `#1C3328` / `#8FE0B5` |
| Warning bg / text | `#4A3A0E` / `#FDE8A8` |
| Danger | `#FF8A80` |
| ON AIR red | `#E5372B` |

Never hard-code these in a screen: `final c = HopperColors.of(context);`.

## The rules that make Pro look right

- **Outlines:** never `Border.all(color: c.ink, width: 3)`. Use `c.border(w)` and
  `c.side(w)`. Classic gives an ink line of width w. Pro gives a 1 px grey `edge` line, or
  a 2 px orange line when w ≥ 3 (for "selected"). For big window outlines use
  `c.border(c.pro ? 2 : 3)` so Pro windows don't get an orange frame.
- **Shadows:** hard offset shadows are Classic only:
  `BoxShadow(color: c.pro ? Colors.transparent : c.shadow, offset: …)`.
- **Type:** Pro has no Space Grotesk and no JetBrains Mono. `display()` and `mono()`
  switch to Inter by themselves once `HopperType.pro` is set. Pro labels are sentence case
  ("Step 3 of 3 · Copying"), not UPPERCASE MONO.
- **Corners:** 10–18 px. Panels `panel` on `bg` with a 1 px `line` border.
- **Buttons:** `ChunkyButton` is flat in Pro: orange fill for the main action, outlined for
  the rest. Still one orange button per screen.
- **Layout:** step-by-step flows use the sidebar shell (`pro_shell.dart`): steps on the
  left, the task in the middle, details on the right. Start / dashboard screens use
  full-width tiles with **no** step list (see `pro_dashboard_860.png`).
- **Small screens:** everything must fit at 1280×720 as well as 1360×860 and 1920×1080.
  Main Hopper switches to a compact layout below 800 px tall.

## Checking it

Main Hopper draws every Pro screen in tests at 1360×860 and 1280×720 and fails on any
overflow. Do the same: a widget test per screen in both designs, with `HopperType.pro`
set and `buildTheme(Brightness.dark, pro: true)`.
