---
name: Nexa Files
description: All-in-one file manager for Android and Windows; the home screen's colored-badge language on a pure-black OLED ground.
colors:
  oled-black: "#000000"
  seed-indigo: "#3D5AFE"
  status-ok: "#17A34A"
  status-warn: "#F5A524"
  status-danger: "#E5484D"
  accent-image: "#D95926"
  accent-video: "#B04BD6"
  accent-document: "#3987E5"
  accent-audio: "#E5484D"
  accent-archive: "#D55181"
  accent-apk: "#008300"
  accent-code: "#9085E9"
  accent-other: "#5B6B85"
  folder-dark: "#7C9CD6"
  folder-light: "#5B7BB0"
  badge-ink: "#FFFFFF"
typography:
  app-bar-title:
    fontFamily: "Roboto (platform default), sans-serif"
    fontSize: "22px"
    fontWeight: 700
  card-title:
    fontFamily: "Roboto (platform default), sans-serif"
    fontSize: "17px"
    fontWeight: 700
  section-header:
    fontFamily: "Roboto (platform default), sans-serif"
    fontSize: "16px"
    fontWeight: 700
  body:
    fontFamily: "Roboto (platform default), sans-serif"
    fontSize: "14px"
    fontWeight: 400
  caption:
    fontFamily: "Roboto (platform default), sans-serif"
    fontSize: "12px"
    fontWeight: 400
  tile-label:
    fontFamily: "Roboto (platform default), sans-serif"
    fontSize: "12.5px"
    fontWeight: 500
  nav-label:
    fontFamily: "Roboto (platform default), sans-serif"
    fontSize: "12px"
    fontWeight: 600
rounded:
  chip: "10px"
  swatch: "14px"
  tile: "16px"
  fab: "18px"
  card: "20px"
  pill: "24px"
  dialog: "28px"
  badge: "30% of badge size"
spacing:
  page-home: "12px"
  page: "16px"
  card-gap: "12px"
  card-pad: "14px"
  card-pad-hero: "20px"
  nav-clearance: "120px"
components:
  card:
    backgroundColor: "surfaceContainerHigh (primary-tinted, see Colors)"
    rounded: "{rounded.card}"
  list-tile:
    rounded: "{rounded.tile}"
    padding: "0 16px"
  icon-badge:
    textColor: "{colors.badge-ink}"
    rounded: "{rounded.badge}"
    size: "40px (lists), 36px (settings/analysis), 32px (drawer), 48px (tool grid), 56px (hero)"
  tool-tile:
    typography: "{typography.tile-label}"
    rounded: "{rounded.tile}"
    height: "92px"
  category-button:
    textColor: "{colors.badge-ink}"
    size: "54px"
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

Every feature has a colored, slightly glossy badge that always means the same thing, laid out on tonal rounded cards floating on a pure-black OLED ground. The home screen is the reference and the identity (user-pinned); every other screen (Análise, Rede, Configurações, the drawer, tool pages) speaks its language rather than inventing its own. Color carries identity per feature; the chrome around it stays quiet, Material 3, and tinted with the dynamic primary so cards never read as dead grey.

Density is phone-first and one-handed: lists in cards, grids of tools, one obvious action per card. Windows ships the same design with a NavigationRail at 840px and wider.

**Key Characteristics:**
- Pure-black ground (`#000000`) by default; dark mode with `oled = true` is the shipped default.
- Fixed color per feature, drawn from one registry, shown through IconBadge.
- Tonal, flat, 20px-radius cards; no borders, no elevation shadows.
- Material 3 components and Material You dynamic color for chrome.
- Motion that is short, eased-out, and disabled by the system "Remove animations" setting.

## Colors

Dynamic primary for chrome, a fixed categorical palette for features, black for the ground.

### Primary
- **Dynamic Primary**: Material You wallpaper color when available (harmonized); fallback seed **Indigo Seed** (`seed-indigo`), or the user's "Cor do app" swatch (`seedChoices` in `lib/ui/theme.dart`) when wallpaper colors are off or unavailable (always on Windows). Used for selected states, ThemePicker selection border, EmptyState icon, drawer group labels, recent-timeline timestamps. Never used as a feature color.

### Feature palette (the per-feature colors)
- **Tool colors** live in `lib/ui/home/hub_tools.dart` (`HubTool.color`, one per tool id). Read them anywhere with `toolColor('<id>')` (e.g. `toolColor('clean')`, `toolColor('backup')`, `toolColor('pc')`).
- **File-kind accents** live in `lib/core/file_kinds.dart` as `FileKind.accent` (`accent-*` tokens). Used for category buttons, drawer library entries, and the Análise "Por tipo de arquivo" list.
- **Chart colors** are `FileKind.color(brightness)`: the colorblind-validated categorical palette with light/dark variants. Charts, treemaps and file-type icons in the browser use this, never `.accent`.
- **Folders** use `folder-dark` / `folder-light` (the yellow-folder art in FolderIcon is the brand trait in the browser).

### Status
- **Status Green / Amber / Red** (`status-ok`, `status-warn`, `status-danger`): only for usage fullness via `UsageBar.statusColor` (amber from 75%, red from 90%). Not decorative.

### Neutral
- **OLED Black** (`oled-black`): scaffold, app bar, `surface` and `surfaceContainerLowest`.
- **Tinted surface steps** (computed in `oledScheme`, `lib/ui/theme.dart`): grey 8/12/19/28 blended with primary at 3/4/5/6% for `surfaceContainerLow / surfaceContainer / surfaceContainerHigh / surfaceContainerHighest`; `outlineVariant` is grey 44 + 5%. Cards use `surfaceContainerHigh` in dark, `surfaceContainerLow` in light.

### Named Rules
**The One Registry Rule.** A feature's color is defined once (HubTool or FileKind) and read through `toolColor()` / `.accent`. The same feature is the same color on home, drawer, Análise, Rede and Configurações.

**The Charts Stay Validated Rule.** Data visualization uses `FileKind.color`, never the brighter `.accent` shortcut colors.

**The Black Ground Rule.** In OLED mode the ground is `#000000`; depth comes from the primary-tinted container steps, not grey or shadows.

## Typography

**Body Font:** Roboto (platform default via Material 3; Segoe UI on Windows). No bundled or network fonts (offline-first). Monospace only in editors and checksums.

**Character:** Plain system sans; hierarchy comes from weight (700/800 titles against 400 body), not size jumps.

### Hierarchy
- **App bar title** (700, 22px): every screen's top bar, left-aligned.
- **Card title** (700, 17px; 800 on the Rede Wi-Fi hero): titles inside home cards (Recentes, Favoritos).
- **Section header** (700, `titleMedium` ~16px): `SectionHeader` above each card group.
- **Body** (400, 14px): list titles and copy; secondary lines in `onSurfaceVariant`.
- **Caption** (400, 12px): sizes, dates, card subtitles in `onSurfaceVariant`.
- **Tile label** (500, 12.5px, one line, ellipsis): ToolTile and ThemePicker labels.
- **Nav label** (600, 12px): NavigationBar.

## Layout

- Screens are a `ListView` of SectionHeader + Card pairs. Page padding 12px on home, 16px elsewhere; bottom padding 120px on tab pages to clear the NavigationBar and TasksPanel.
- Gaps between cards 10-12px; card inner padding 14px (compact), 16px (list cards), 20px (hero card).
- Tool grids: 5 columns on home (8 above 600px wide); 4 columns in Caixa de ferramentas (6 above 600px), fixed 92px row height.
- Shell: NavigationBar (68px) below 840px; NavigationRail with app icon at 840px and wider. Four tabs: Início, Arquivos, Análise, Rede. The drawer belongs to the shell Scaffold so it covers the bottom bar.
- Touch targets at least 48dp; text scales with the system font size.

## Elevation & Depth

Flat and tonal. Cards, app bar (`scrolledUnderElevation: 0`, transparent tint) and navigation are elevation 0; depth is the primary-tinted surface ladder on black.

### Shadow Vocabulary
- **Category glow** (`BoxShadow(color: accent @ 35%, blur 10, offset 0,4)`): only on the round category buttons on home. It is the one shadow in the system.

### Named Rules
**The Tonal Depth Rule.** Lift a surface by moving it one container step, never with a shadow or a border.

## Shapes

Soft, generous rounding everywhere: cards 20px, list tiles and inputs 16px, FAB 18px, dialogs and bottom sheets 28px (top corners), chips 10px, ThemePicker swatches 14px, the home title pill 24px. IconBadge corners scale at 30% of its size (a squircle-ish rounded square); category buttons are full circles. File thumbnails use 30% of size capped at 14px.

## Components

All shared widgets live in `lib/ui/widgets/common.dart` unless noted. Reuse them; do not restyle per screen.

### IconBadge (signature)
Rounded square with a top-left to bottom-right gradient (color lerped 18% to white, then the color), white icon at 54% of size. `IconBadge(icon, color, size:)`. Sizes: 40 default list leading, 36 in settings/Análise lists, 32 in the drawer, 48 in ToolTile, 56 for a hero card. Color always from `toolColor()` or `FileKind.accent`.

### Category button (home)
54px circle, gradient (25% to white), white 28px icon, the category glow shadow, 13px/600 label below. Lives privately in `home_page.dart` (`_Library`); colors from `FileKind.accent`.

### ToolTile (`lib/ui/home/hub_tools.dart`)
IconBadge 48 over a one-line 12.5px label, 16px ink radius, optional corner badge (+/−) in edit mode. Used in home and Caixa de ferramentas grids, always inside a Card.

### Cards / Containers
- **Corner Style:** 20px. **Background:** `surfaceContainerHigh` (dark). **Shadow:** none. **Border:** none. `margin: 0`, anti-alias clip so InkWell ripples respect the corners.
- Grouped navigation is one Card containing ListTiles (each with an IconBadge leading and a chevron trailing), as on Análise tools, Rede "Transferir e fazer backup", Configurações sections.
- Hero card: a single tappable Card, 20px padding, IconBadge 56, 17px/800 title, `onSurfaceVariant` subtitle, chevron (Rede Wi-Fi card).

### UsageRing / UsageBar
UsageRing: circular progress with round cap, status color, `surfaceContainerHighest` track, percentage centered (800 weight); animates 0 to value in 700ms easeOutCubic. UsageBar: linear equivalent, fully rounded.

### SectionHeader
Title (titleMedium, 700) with optional trailing widget, padding 20 top / 10 bottom / 4 sides. Sentence case, a real label for the card below.

### EmptyState
104px `surfaceContainerHigh` circle with a 48px primary icon, scales in from 0.85 (450ms easeOutBack), titleMedium title, optional message and action.

### ThemePicker (`lib/ui/widgets/theme_picker.dart`)
Card with four miniature swatches (Sistema, Claro, Escuro, Preto OLED); selected swatch gets a 2.5px primary border and bold primary label; a hint line animates in for OLED/Sistema.

### Inputs, Chips, Buttons, Dialogs
Stock M3 via `buildTheme`: filled inputs on `surfaceContainerHighest`, borderless, 16px. Chips 10px with `outlineVariant` side; selected `secondaryContainer`. FilledButton for primary actions, TextButton for cancel; destructive confirm uses `error` fill via `confirm(destructive: true)`. Snackbars float.

### Navigation
NavigationBar/Rail on `surfaceContainer` with `secondaryContainer` indicator; outlined icons, filled when selected. NavigationDrawer groups use 13px/700 primary group labels and 32px IconBadges.

### Motion
- Tab switch: fade-through keeping state (`_FadeThroughStack` in `lib/ui/shell.dart`), 260ms in easeOutCubic with 0.97 to 1 scale, 120ms out.
- Routes: predictive back on Android, FadeForwards on Windows (`pageTransitionsTheme`).
- Small state changes: 200ms easeOutCubic (AnimatedContainer / AnimatedSize).
- Every animation reads `MediaQuery.disableAnimations` and drops to zero duration.

## Do's and Don'ts

### Do:
- **Do** give every new feature a color in `hubTools()` and read it with `toolColor('<id>')` wherever that feature appears.
- **Do** put lists inside a 20px tonal Card with IconBadge leading icons and a chevron for navigation.
- **Do** start every group with `SectionHeader` and reuse `EmptyState`, `UsageRing`/`UsageBar`, `ThemePicker`, `confirm`, `promptText`, `showSnack`.
- **Do** keep pure black as the default ground and let containers carry the primary tint.
- **Do** honor `MediaQuery.disableAnimations` in any new animation.
- **Do** use `FileKind.color` for charts and file-type icons.

### Don't:
- **Don't** add shadows or borders to cards; the category-button glow is the only shadow.
- **Don't** give the same feature two different colors across screens, or use dynamic primary as a feature color.
- **Don't** use `.accent` colors in charts or treemaps.
- **Don't** use grey fills on OLED black; use the tinted `surfaceContainer*` steps.
- **Don't** load fonts or images from the network.
