---
name: Nexa Files
description: All-in-one file manager for Android and Windows; white line icons on solid color squares, soft blue accent, pure-black OLED ground.
colors:
  oled-black: "#000000"
  ground-dark: "#0A0A0A"
  bar: "#101010"
  card: "#151515"
  line: "#262626"
  text: "#F2F2F2"
  text-2: "#A3A3A3"
  nexa-blue: "#6CB4FF"
  nexa-blue-bg: "#12263D"
  nexa-blue-light-theme: "#1A66B8"
  status-warn: "#F5A524"
  status-danger: "#E5484D"
  accent-image: "#F59E0B"
  accent-video: "#8B5CF6"
  accent-document: "#3B82F6"
  accent-audio: "#F43F5E"
  accent-archive: "#6366F1"
  accent-apk: "#10B981"
  accent-code: "#9085E9"
  accent-other: "#64748B"
  folder-back: "#1E4F8A"
  folder-front: "#6CB4FF"
  badge-ink: "#FFFFFF"
typography:
  app-bar-title:
    fontFamily: "Inter"
    fontSize: "20px"
    fontWeight: 700
  card-title:
    fontFamily: "Inter"
    fontSize: "17px"
    fontWeight: 700
  section-header:
    fontFamily: "Inter"
    fontSize: "16px"
    fontWeight: 700
  body:
    fontFamily: "Inter"
    fontSize: "14px"
    fontWeight: 400
  caption:
    fontFamily: "Inter"
    fontSize: "12px"
    fontWeight: 400
  tile-label:
    fontFamily: "Inter"
    fontSize: "12.5px"
    fontWeight: 500
  nav-label:
    fontFamily: "Inter"
    fontSize: "12px"
    fontWeight: 600
rounded:
  chip: "10px"
  swatch: "14px"
  tile: "16px"
  fab: "18px"
  card: "16px"
  pill: "24px"
  dialog: "28px"
  badge: "29% of badge size"
spacing:
  page-home: "12px"
  page: "16px"
  card-gap: "12px"
  card-pad: "14px"
  card-pad-hero: "20px"
  nav-clearance: "120px"
components:
  card:
    backgroundColor: "surfaceContainerHigh"
    rounded: "{rounded.card}"
  list-tile:
    rounded: "{rounded.tile}"
    padding: "0 16px"
  icon-badge:
    textColor: "{colors.badge-ink}"
    rounded: "{rounded.badge}"
    size: "40px (lists), 36px (settings topics), 44px (tool grid), 52px (home categories)"
  tool-tile:
    typography: "{typography.tile-label}"
    rounded: "{rounded.tile}"
    height: "92px"
  category-button:
    textColor: "{colors.badge-ink}"
    size: "52px"
  navigation-bar:
    backgroundColor: "surfaceContainer"
    typography: "{typography.nav-label}"
    height: "68px"
  input:
    backgroundColor: "surfaceContainerHighest"
    rounded: "{rounded.tile}"
  dialog:
    rounded: "{rounded.dialog}"
---

# Design System: Nexa Files

## Overview

**Creative North Star: "The Lit Toolbox on Black"**

Every feature has a solid color square with a white line icon that always means the same thing, on neutral bordered cards over a pure-black OLED ground. Color carries identity per feature; the chrome around it stays quiet and neutral, with one soft blue accent. The approved 1.13 board is the reference for every screen.

Density is phone-first and one-handed: lists in cards, grids of tools, one obvious action per card. Windows ships the same design with a NavigationRail at 840px and wider.

**Key Characteristics:**
- Pure-black ground (`#000000`) by default; dark mode with `oled = true` is the shipped default.
- Fixed color per feature, drawn from one registry, shown through IconBadge.
- Flat, 16px-radius neutral cards with a 1px line; no elevation shadows.
- Material 3 components, Nexa blue accent by default; Material You is an option.
- Motion that is short, eased-out, and disabled by the system "Remove animations" setting.

## Colors

Nexa blue for chrome, a fixed categorical palette for features, black for the ground.

### Primary
- **Nexa Blue** (`nexa-blue`): the default accent, exact in dark themes and darkened to `nexa-blue-light-theme` on light, where the soft blue would vanish. Built by `appScheme` in `lib/ui/theme.dart`. The user can pick another "Cor do app" (`seedChoices`) or turn on Material You (Android). Settings saved before 1.13 move to Nexa blue once (`identity` in `app_state.dart`). Used for selected states, ThemePicker selection border, EmptyState icon, drawer group labels, recent-timeline timestamps. Never used as a feature color.

### Feature palette (the per-feature colors)
- **Tool colors** live in `lib/ui/home/hub_tools.dart` (`HubTool.color`, one per tool id). Read them anywhere with `toolColor('<id>')` (e.g. `toolColor('clean')`, `toolColor('backup')`, `toolColor('pc')`).
- **File-kind accents** live in `lib/core/file_kinds.dart` as `FileKind.accent` (`accent-*` tokens). Used for category buttons, file icons in lists, and the Análise "Por tipo de arquivo" list.
- **Chart colors** are `FileKind.color(brightness)`: the colorblind-validated categorical palette with light/dark variants. Only charts and treemaps use this; file icons in lists use `.accent`.
- **Folders** are two flat layers, `folder-back` and `folder-front`, drawn in `lib/ui/widgets/folder_icon.dart`. Known folders carry a dark emblem; app folders carry the app icon in the bottom-right corner with a dark outline.

### Status
- **Storage level** (`usageColor` in `common.dart`): the app accent up to 69%, amber (`status-warn`) from 70 to 89%, red (`status-danger`) from 90%. Only for how full a storage is, on every ring and bar that shows it. Not decorative.

### Neutral
- **OLED Black** (`oled-black`): scaffold, app bar, `surface` and `surfaceContainerLowest`.
- **Neutral surface steps** (`darkSurfaces`, `lib/ui/theme.dart`): `bar` for `surfaceContainerLow / surfaceContainer`, `card` for `surfaceContainerHigh`, `line` for `surfaceContainerHighest / outlineVariant`. The same for any accent; OLED only changes the ground from `ground-dark` to black. Light cards use `surfaceContainerLow`.

### Named Rules
**The One Registry Rule.** A feature's color is defined once (HubTool or FileKind) and read through `toolColor()` / `.accent`. The same feature is the same color on home, drawer, Análise, Rede and Configurações.

**The Charts Stay Validated Rule.** Data visualization uses `FileKind.color`, never the brighter `.accent` shortcut colors.

**The Black Ground Rule.** In OLED mode the ground is `#000000`; depth comes from the neutral container steps and the 1px line, not shadows.

## Typography

**Body Font:** Inter, bundled as one variable file (`assets/fonts/Inter.ttf`, OFL); nothing comes from the network. Letter spacing is zero everywhere: the Material default spacing is removed in `buildTheme`. Monospace only in editors and checksums.

**Character:** Plain sans; hierarchy comes from weight (700/800 titles against 400 body), not size jumps.

### Hierarchy
- **App bar title** (700, 20px): every screen's top bar, left-aligned.
- **Card title** (600, 13.5px, up to 2 lines on home; 800 17px on the Rede Wi-Fi hero). A long word shrinks instead of breaking.
- **Home section title** (700, 14px): Recentes, Favoritos, with a collapse arrow and "Ver tudo" (600, 12.5px, primary).
- **Section header** (700, `titleMedium` ~16px): `SectionHeader` above each card group.
- **Body** (400, 14px): list titles and copy; secondary lines in `onSurfaceVariant`.
- **Caption** (400, 12px): sizes, dates, card subtitles in `onSurfaceVariant`.
- **Tile label** (500, 11px, one line, ellipsis): ToolTile and ThemePicker labels.
- **Nav label** (600, 12.5px): only on the active item of `FloatingNavBar`.

## Layout

- Screens are a `ListView` of SectionHeader + Card pairs. Page padding 12px on home, 16px elsewhere; tab pages end with `pageEnd(context)`, which clears the floating bar plus whatever else floats ("+", TasksPanel). Never hardcode that space.
- Gaps between cards 10-12px; card inner padding 14px (compact), 16px (list cards), 20px (hero card).
- Tool grids: 5 columns on home (8 above 600px wide); 4 columns in Caixa de ferramentas (6 above 600px), fixed 92px row height.
- Shell: `FloatingNavBar` (58px capsule, radius 22, 12px from the edges, content scrolls under it) below 840px. Only the active tab shows its label; every tab responds across its full share of the width. With files selected in Arquivos the action bar replaces it.
- Window strip (`tab_strip.dart`): 32px chips, radius 10, 48px touch height; the active one is `secondaryContainer` with a 2px primary line at the bottom. The boxed number is how many windows are open.
- All four tabs share the same top: window strip, then a 48px bar with ☰ (or the up arrow in Arquivos), title 20/700 and ⋮. Back closes the drawer, then returns to Início, then leaves the app.
- Lists (`LineRow`, `EntryListTile`): 40px icon, 12px gap, name 13.5-14.5/500, detail 11.5-12 in `onSurfaceVariant`, no card around. File rows are 56px with a 1px hairline on top.
- Selection: 22px checkbox at the end of the row, row tinted with half-strength `secondaryContainer`, `FloatingBar` with the actions. Marking a file never moves the list.
- Home sections (tools, Recentes, Favoritos) sit straight on the background, no card. Recentes is a flat list of the last 4 files.
- At 840px and wider: NavigationRail with app icon. Four tabs: Início, Arquivos, Análise, Rede. The drawer belongs to the shell Scaffold so it covers the bottom bar.
- Touch targets at least 48dp where the row allows (40 in the path line); text scales with the system font size. Above 130% (`largeText`) icon grids drop to 3 columns, home cards stack and row texts take two lines.
- Names sort naturally (`compareNames`): nota_2 before nota_10. Two windows on folders with the same name show the parent: "DCIM/Camera".
- Icons are `LineIcon` everywhere; only the video/music player controls and the timeline keep the filled Material ones, for contrast over media.

## Elevation & Depth

Flat and tonal. Cards, app bar (`scrolledUnderElevation: 0`, transparent tint) and navigation are elevation 0; depth is the neutral surface ladder on black.

### Named Rules
**The Blue Marks Rule.** Blue marks what is active or tappable: a chip, a pill, an outline, a value. It never fills a card, a bar or a panel. Snackbars, menus, dialogs, the paste bar and the copy progress use the same grey raised surface with a 1px line as the cards.

**The Tonal Depth Rule.** Lift a surface by moving it one container step, never with a shadow. The one exception is the floating bottom bar. Cards carry a 1px `outlineVariant` line.

## Shapes

Soft, generous rounding everywhere: cards 16px, list tiles and inputs 16px, FAB 18px, dialogs and bottom sheets 28px (top corners), chips 10px, ThemePicker swatches 14px, the home title pill 24px. IconBadge corners scale at 29% of its size (52px gives 15, 44px gives 13, 40px gives 12). File thumbnails use 30% of size capped at 14px.

## Components

All shared widgets live in `lib/ui/widgets/common.dart` unless noted. Reuse them; do not restyle per screen.

### IconBadge (signature)
Solid color rounded square with a white line icon at half its size. `IconBadge(icon, color, size:)`. Sizes: 40 default list leading, 36 inside settings topics, 44 in ToolTile, 52 for home categories, 56 for a hero card. Color always from `toolColor()` or `FileKind.accent`.

### LineIcon (`lib/ui/widgets/line_icon.dart`)
Screens keep passing an `IconData`; if it has a drawing in the list, it renders as a 1.8 stroke on a 24 grid, otherwise it falls back to the Material icon. New drawings go only in that list.

### Category button (home)
IconBadge 52 with the label below. Lives privately in `home_page.dart` (`_Library`); colors from `FileKind.accent`.

### ToolTile (`lib/ui/home/hub_tools.dart`)
IconBadge 48 over a one-line 12.5px label, 16px ink radius, optional corner badge (+/−) in edit mode. Used in home and Caixa de ferramentas grids, always inside a Card.

### Cards / Containers
- **Corner Style:** 16px. **Background:** `surfaceContainerHigh` (dark). **Shadow:** none. **Border:** 1px `outlineVariant`. `margin: 0`, anti-alias clip so InkWell ripples respect the corners.
- Grouped navigation is one Card containing ListTiles (each with an IconBadge leading and a chevron trailing), as on Análise tools, Rede "Transferir e fazer backup", Configurações sections.
- Hero card: a single tappable Card, 20px padding, IconBadge 56, 17px/800 title, `onSurfaceVariant` subtitle, chevron (Rede Wi-Fi card).

### UsageRing
UsageRing: circular progress with round cap, `usageColor`, `surfaceContainerHighest` track, percentage centered (800 weight); animates 0 to value in 700ms easeOutCubic.

### SectionHeader
Title (titleMedium, 700) with optional trailing widget, padding 20 top / 10 bottom / 4 sides. Sentence case, a real label for the card below.

### EmptyState
104px `surfaceContainerHigh` circle with a 48px primary icon, scales in from 0.85 (450ms easeOutBack), titleMedium title, optional message and action.

### ThemePicker (`lib/ui/widgets/theme_picker.dart`)
Card with four miniature swatches (Sistema, Claro, Escuro, Preto OLED); selected swatch gets a 2.5px primary border and bold primary label; a hint line animates in for OLED/Sistema.

### Inputs, Chips, Buttons, Dialogs
Stock M3 via `buildTheme`: filled inputs on `surfaceContainerHighest`, borderless, 16px. Chips 10px with `outlineVariant` side; selected `secondaryContainer`. Buttons 12px. FilledButton for primary actions, TextButton for cancel; destructive confirm uses `error` fill via `confirm(destructive: true)`. Snackbars float.

### Navigation
`FloatingNavBar` on phones, NavigationRail on wide screens, both with a `secondaryContainer` indicator and line icons. The drawer is 300px wide on `surfaceContainerLow`: storage with usage bars, favorites, trash, vault and tools as plain line icons, updates and settings at the bottom.

### Motion
- Tab switch: fade-through keeping state (`_FadeThroughStack` in `lib/ui/shell.dart`), 260ms in easeOutCubic with 0.97 to 1 scale, 120ms out.
- Routes: predictive back on Android, FadeForwards on Windows (`pageTransitionsTheme`).
- Small state changes: 200ms easeOutCubic (AnimatedContainer / AnimatedSize).
- Every animation reads `MediaQuery.disableAnimations` and drops to zero duration.

## Allowed variations

Six user choices, all in Configurações > Aparência (`lib/ui/appearance_section.dart`). The first value is the default and is the approved look; "Voltar ao visual do Nexa" restores it. Few on purpose: every new option multiplies the combinations to test.

| Choice | Values | Where it is applied |
|---|---|---|
| Theme | **dark**, light, OLED black, automatic | `darkSurfaces`, `main.dart` |
| Accent | **Nexa blue**, 6 colors, wallpaper (Android 12+) | `appScheme`, `seedChoices` |
| Icon style | **square**, circle, outline | `NexaStyle.badge` |
| Folder color | **blue**, classic yellow, accent | `NexaStyle.folder` |
| Bottom bar | **floating**, fixed (phones only) | `FloatingBar` |
| File list | **normal**, compact | `Settings.viewMode` |

Icon style, folders and bar travel in the theme as `NexaStyle` (a `ThemeExtension`), so even `const` widgets repaint at once. Read them with `NexaStyle.from(context)`; never read the setting or copy the values in a screen.

## Do's and Don'ts

### Do:
- **Do** give every new feature a color in `hubTools()` and read it with `toolColor('<id>')` wherever that feature appears.
- **Do** put lists inside a 16px Card with IconBadge leading icons and a chevron for navigation.
- **Do** wrap every selectable list or grid in `DragSelect` with `DragSelectItem` children (`widgets/drag_select.dart`): hold and slide to mark, hold a marked one to unmark. In duplicate groups the drag skips the copy that stays.
- **Do** start every group with `SectionHeader` and reuse `EmptyState`, `UsageRing`, `LineRow`, `confirm`, `promptText`, `showSnack`.
- **Do** keep pure black as the default ground and keep containers neutral.
- **Do** honor `MediaQuery.disableAnimations` in any new animation.
- **Do** use `FileKind.color` for charts and file-type icons.

### Don't:
- **Don't** add shadows to cards; the 1px line is their only edge.
- **Don't** give the same feature two different colors across screens, or use dynamic primary as a feature color.
- **Don't** use `.accent` colors in charts or treemaps.
- **Don't** hardcode greys; use the `surfaceContainer*` steps.
- **Don't** load fonts or images from the network.
