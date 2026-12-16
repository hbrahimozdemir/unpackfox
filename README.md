<p align="center"><img src="docs/icon.png" width="128" alt="UnpackFox icon"></p>

<h1 align="center">UnpackFox</h1>
<p align="center"><b>Free RAR, ZIP and 7Z extractor for Mac — an open-source, classic-style archive manager</b><br>
RAR · ZIP · 7Z · TAR · GZ · XZ · BZ2 · CAB · ISO and more<br><br>
<a href="../../releases/latest"><b>⬇︎ Download UnpackFox 1.2.0</b></a> · <a href="https://hbrahimozdemir.github.io/unpackfox/">Website</a> · <a href="CHANGELOG.md">What's new</a> · <a href="README.tr.md">Türkçe</a></p>

---

UnpackFox brings the familiar layout of classic Windows archivers to the Mac: a command strip with big
buttons, an address bar, a file list with columns and a status bar. You browse inside archives just
like folders. If you are coming from WinRAR, you will feel at home.

> UnpackFox was called **Kesto** before version 1.2.0. Old links to the project redirect here.

<p align="center"><img src="docs/screenshots/unpackfox-en.gif" width="760" alt="UnpackFox: browsing a RAR archive, the Wizard and Settings"></p>

<table>
<tr><td><img src="docs/screenshots/en-2-archive.png" alt="Browsing inside a RAR archive"></td>
<td><img src="docs/screenshots/en-3-wizard.png" alt="Wizard: extract to the Desktop into a folder named after the archive"></td></tr>
<tr><td align="center"><sub>Browse inside a RAR archive like a folder</sub></td>
<td align="center"><sub>Wizard: Desktop by default, one click to extract</sub></td></tr>
</table>

## Features

- **Open and extract:** RAR (RAR4 and RAR5), ZIP, 7Z, TAR, TAR.GZ, TAR.XZ, TAR.BZ2, CAB, ISO, LZH, CPIO, XAR…
- **Create archives:** ZIP, 7Z, TAR.GZ, TAR.XZ, TAR.BZ2, TAR — 6 compression levels
- **Encrypted ZIP** creation (AES-256) and opening encrypted ZIP / 7Z
- **Add to and delete from existing archives** (ZIP, 7Z, TAR family)
- **Test:** checks every file in an archive for CRC / integrity errors
- **Extract to Folder:** one click extracts next to the archive into a folder named after it
  (plus **Extract Here** for extracting directly)
- **Wizard:** step-by-step extracting, creating and adding for beginners; the destination defaults
  to the Desktop and files go into a folder named after the archive
- **Multi-part RAR:** `name.part1.rar, name.part2.rar…` and `name.rar, name.r00, name.r01…` open in one go,
  whichever part you click
- **Split archives:** create 7Z, ZIP or TAR archives in parts (100 MB, 700 MB, 1 GB, 4 GB, 4.7 GB) as
  `name.7z.001, name.7z.002…`, the same format 7-Zip and WinRAR use; UnpackFox opens them from any part
- **Quick Look:** select an archive in Finder and press Space to see the files inside without opening it
- **Drag files out** of an archive straight into Finder or any other app
- **Keychain:** optionally save archive passwords in the macOS Keychain so you aren't asked again
- Fast on large archives: the archive is read only once, and viewing a single file stops early
- **28 languages:** the 21 most spoken languages, Traditional Chinese and Turkic languages (see below); chosen from the
  system language automatically and changeable in **Settings**
- **Settings:** language, default extraction destination (Desktop / archive's folder), named folder,
  default archive format and compression level
- Double-click a file inside an archive to open it
- Drag and drop: drop files on the window to archive them; drop an archive to open it
- **Finder right-click menu:** right-click files → Quick Actions / Services →
  *UnpackFox: Extract Here*, *UnpackFox: Extract to Folder*, *UnpackFox: Compress*
- **Smart extract:** no nested `project/project` folder when the archive already has a single top folder
- Optional: move a successfully extracted archive (all of its parts) to the Trash
- **Old ZIP file names:** Turkish (CP857), Cyrillic (CP866), Japanese, Chinese, Korean, Arabic… encodings,
  selectable in Settings; new archives store names in a form that also looks right on Windows (NFC)
- Option to keep macOS junk such as `.DS_Store` / `._*` out of archives
- **Safe extraction:** protected against `../`, symbolic-link and hard-link attacks; files extracted from
  downloaded archives keep the macOS quarantine flag, so apps inside still go through Gatekeeper; warns
  before opening executables from an archive; zip-bomb, file-count and disk-space limits
- **Make Default** button (Settings → Finder) and progress percentage on the Dock icon
- Universal app for Apple Silicon and Intel, no third-party dependencies, no ads, no tracking

> **About creating RAR files:** the RAR format belongs to RARLAB, and *creating* RAR archives is only
> possible with their licensed `rar` tool. UnpackFox **opens and extracts** RAR archives but does not create
> them. For new archives, 7Z (best compression) or ZIP (widest compatibility) is recommended.

## Installation

1. Download the latest `UnpackFox-x.y.z.dmg` from the [Releases](../../releases) page.
2. Open the DMG and drag **UnpackFox** into **Applications**.
3. On first launch macOS may warn you, because the app is not notarized by Apple.
   Go to **System Settings → Privacy & Security → "Open Anyway"**, or run in Terminal:
   ```bash
   xattr -dr com.apple.quarantine /Applications/UnpackFox.app
   ```

You can right-click archives and choose **Open With → UnpackFox**. To make it the default: right-click
a file → **Get Info → Open with: UnpackFox → Change All**, or use **Settings → Finder → Make Default**.

## FAQ

**How do I open a RAR file on a Mac?**
Install UnpackFox and double-click the `.rar` file (or right-click → **Open With → UnpackFox**). Browse its
contents like a folder, then use **Extract Here** or **Extract to Folder**. Right-clicking in Finder →
**Quick Actions → UnpackFox: Extract Here** works too.

**Is there WinRAR for Mac? Is UnpackFox a WinRAR alternative?**
WinRAR has no graphical Mac version. UnpackFox is a **free alternative to WinRAR for Mac** with a classic
archiver layout (command strip, address bar, file list, wizard). UnpackFox is not affiliated with or
endorsed by RARLAB or WinRAR.

**Can it open multi-part archives (part1.rar, part2.rar)?**
Yes. `name.part1.rar, name.part2.rar…` and `name.rar, name.r00, name.r01…` archives open in one go,
whichever part you click.

**Can it open password-protected RAR files?**
Encrypted ZIP and 7Z archives are supported. Encrypted RAR is not yet supported by libarchive, the
library UnpackFox uses.

**Can UnpackFox create RAR files?**
No. Creating RAR archives requires RARLAB's licensed tool. UnpackFox creates ZIP, 7Z and TAR.GZ/XZ/BZ2.

**Is it free? Are there ads?**
Completely free, ad-free and open source (MIT license). It never connects to the internet and
collects no data.

**Which macOS versions are supported?**
macOS 14 Sonoma and later, on Apple Silicon (M1, M2, M3, M4…) and Intel Macs.

## Keyboard shortcuts

| Shortcut | Command |
|---|---|
| ⌘O | Open archive |
| ⌥⌘A | Add to archive |
| ⌥⌘E | Extract… |
| ⌥⌘X | Extract Here |
| ⇧⌥⌘X | Extract to Folder (named after the archive) |
| ⌥⌘Z | Wizard |
| ⌘, | Settings |
| ⌥⌘K | Test |
| ⌘I | Info |
| ⌘↑ | Parent folder |
| ↩ / double-click | Open / enter |
| ⌫ | Delete |

## Building from source

Requirements: macOS 14+, Xcode 15+ (or the Command Line Tools).

```bash
git clone https://github.com/hbrahimozdemir/unpackfox.git
cd UnpackFox
./scripts/build-app.sh 1.2.0 --dmg   # build/UnpackFox.app and build/UnpackFox-1.2.0.dmg
swift test                           # engine and security tests
```

For quick runs while developing: `swift run`

## How it works

UnpackFox uses the **libarchive** library (BSD license) that already ships with macOS; the interface is
written in SwiftUI. There is no external program or component to download.

```
Sources/
  CArchive/        C bridge for libarchive (header declarations)
  UnpackFox/
    ArchiveEngine.swift   listing, extracting, testing, creating, adding/deleting
    BrowserModel.swift    navigation, selection, commands
    MainView.swift        command strip, address bar, list, status bar
    Sheets.swift          Add / Extract / Password / Progress / Info sheets
    Wizard.swift          step-by-step Wizard
    Localization.swift    L("…") translation helper, in-app language choice
    SettingsView.swift    Settings window
    LegacyEncoding.swift  legacy ZIP file-name encodings
    UnpackFoxApp.swift        app entry, menus, Finder services
    PasswordStore.swift   saving archive passwords in the Keychain
  UnpackFoxQuickLook/
    PreviewProvider.swift Quick Look extension: lists archive contents in Finder
scripts/
  build-app.sh      builds the .app and DMG
  check-strings.py  checks for missing translations
  make-icon.swift   fallback icon drawing (if AppIcon.png is missing)
  publish-github.sh GitHub repository settings
Resources/
  Info.plist, AppIcon.png, <code>.lproj/ for 28 languages
Tests/             engine, RAR4/RAR5, multi-part and security tests
```

## Contributing

Contributions are welcome — open an issue or send a pull request.

## Languages

English · 简体中文 · 繁體中文 · Español · हिन्दी · العربية · Português (Brasil) · বাংলা · Русский · 日本語 ·
Deutsch · Français · Türkçe · 한국어 · Italiano · Tiếng Việt · Bahasa Indonesia · Polski ·
Українська · فارسی · ไทย · Nederlands · Azərbaycan · Oʻzbek · Қазақ · Кыргызча · Türkmen · Татар

Translations were made with AI assistance; corrections from native speakers are very welcome.

## Adding a language

The translation keys are the Turkish source strings. For a new language, copy `Resources/en.lproj`
to, for example, `Resources/de.lproj`, translate the right-hand side, and add the language code to
`CFBundleLocalizations` in `Resources/Info.plist` and to `AppLanguage.supported` in
`Sources/UnpackFox/Localization.swift`. To check for missing translations:

```bash
python3 scripts/check-strings.py
```

## License

[MIT](LICENSE). libarchive is BSD-2-Clause licensed and ships with macOS.
"RAR" and "WinRAR" are trademarks of their respective owners; UnpackFox is not affiliated with or endorsed
by them. Mac and macOS are trademarks of Apple Inc.

<sub>Keywords: mac rar, rar for mac, open rar on mac, unrar mac, winrar mac, winrar alternative mac,
rar extractor, 7z mac, zip mac, archive utility, macOS archiver, RAR açma, Mac RAR açıcı.</sub>
