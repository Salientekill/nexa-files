# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

Windows desktop ships from the same Flutter code and reuses the Android (Material 3) design language, adapted for mouse and wide windows.

## Users
General Android users who today juggle ES File Explorer, ZArchiver and MX Player. They open the app to find a file, free space, unzip something, watch a video or move files to a PC or server — usually on the go, one-handed, without reading instructions. It must be obvious without a tutorial.

## Product Purpose
Nexa Files is an all-in-one file manager: browsing, archives (ZIP/RAR/7z), media player, storage analysis and cleaning, network/cloud (SFTP, FTP, SMB, WebDAV, S3, Google Drive, Wi-Fi transfer, nearby send, DLNA cast), vault, and a toolbox (PDF, image, video editing, downloader). Success: one app replaces three or four, and everyday tasks take fewer taps than in the apps it replaces.

## Positioning
All in one, free and open source, with no ads and no tracking, fast and light, and modern-looking — unlike the ad-heavy, menu-cluttered incumbents.

## Operating Context
Phone in portrait, often one-handed; landscape for video. Large folders (thousands of items) and removable storage (SD, USB OTG, `/storage/emulated/0` and Xiaomi `999`). Windows: mouse, keyboard, resizable window.

## Capabilities and Constraints
- Flutter 3.50 with `material_ui`; Material 3 with Android dynamic color (Material You) is the current theme basis; light, dark and OLED-black themes exist.
- UI copy is Brazilian Portuguese with correct accents and real plurals.
- Feature set is large; the design must keep it discoverable without crowding the first screen (customizable "Minhas ferramentas" on the home grid, the rest in "Caixa de ferramentas").
- No network-loaded assets or fonts at runtime (offline-first, privacy).

## Brand Commitments
- Name: Nexa Files. App icon: the yellow folder mark in `assets/icon/source.jpg`.
- Yellow folders with app/emblem badges in the browser are a deliberate, recognizable trait.
- The home screen's visual language is the app's identity (user-pinned 2026-12-12): colored gradient rounded-square icon badges with a fixed color per feature, round colored category buttons, tonal rounded cards. Every other screen inherits it; it is not to be replaced by a new visual world.
- Dark pure-black (OLED) theme is the default and the priority, for battery saving; light and gray-dark stay available.

## Evidence on Hand
README.md feature list. No testimonials, user counts or benchmarks exist — do not invent them.

## Product Principles
1. Obvious first: the common task is one tap away; advanced options live one level deeper.
2. One app, one language: every module (player, archive, network, tools) looks and behaves like part of the same app.
3. Respect the user: no ads, no dark patterns, honest copy about what leaves the device.
4. Fast feels fast: instant feedback, smooth motion, nothing blocks the UI.

## Accessibility & Inclusion
Touch targets ≥ 48dp, text scales with system font size, sufficient contrast in light/dark/OLED, icons never carry meaning alone in critical actions.
