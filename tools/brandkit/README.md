# brandkit

Redraws ShutterDrop's brand files from `ShutterDrop/LogoGeometry.swift`, so the app icon, the README logo and the lockups always match the mark the app draws. Run it after changing the logo's geometry or colors. It isn't part of the app or its tests.

## Run it

You need the DM Sans variable font (`DMSans[opsz,wght].ttf`, SIL Open Font License) from [Google Fonts](https://fonts.google.com/specimen/DM+Sans). The font isn't kept in this repository.

From the repository root:

```bash
swiftc tools/brandkit/main.swift ShutterDrop/LogoGeometry.swift -o /tmp/brandkit
```

```bash
mkdir -p /tmp/brand && /tmp/brandkit "path/to/DMSans[opsz,wght].ttf" /tmp/brand
```

## Where the files go

| Output | Copy to |
| --- | --- |
| `AppIcon.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png` | `ShutterDrop/Assets.xcassets/AppIcon.appiconset/` |
| `Wordmark.svg` | `ShutterDrop/Assets.xcassets/Wordmark.imageset/` |
| `logo.svg` | `docs/` |
| `shutterdrop-mark-*.svg`, `shutterdrop-wordmark-*.svg`, `shutterdrop-horizontal-*.svg`, `shutterdrop-stacked-*.svg` | `docs/brand/` |
