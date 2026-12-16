# Changelog

## 1.2.3

- Fix: dragging files out of an archive to Finder works again (broken in 1.2.2).
  Double-clicking a folder's name still opens it.

## 1.2.2

- Fix: double-clicking a folder's name inside an archive opens it again (only the other columns worked in 1.2.1).
  Dragging out to Finder now starts from anywhere on the row.

## 1.2.1

- Security: dragging a crafted ".." item out of an archive can no longer hand Finder files from outside it.
- Splitting an archive never overwrites or deletes existing `.001`, `.002`… files.
- Archives that claim impossible file sizes no longer crash the app or the Quick Look preview.
- A saved Keychain password is no longer deleted silently when it fails, and adding files to an
  unencrypted archive no longer encrypts it with an old saved password.
- Dragged items are refreshed when the archive changes; file names are no longer written to the system log.

## 1.2.0 — UnpackFox

- **New name: UnpackFox** (formerly Kesto) and a new fox icon. The old GitHub address redirects here.
- **Wizard** button and window now show a fox holding a magic wand, matching the app icon.
- **Drag files out of archives into Finder** now works: drag a file or folder by its name to the
  Desktop or any Finder window and it is extracted there.
- About window shows a short description and the project link.
- Note: because the app's identifier changed, macOS treats UnpackFox as a new app. Settings start fresh
  and passwords saved in the Keychain by Kesto are not shown. Set UnpackFox as the default app for
  RAR files via Get Info → Open with → Change All.

## 1.1.0

- Save archive passwords in the macOS Keychain
- Drag files out of an archive into Finder
- Create split (multi-part) 7Z / ZIP / TAR archives
- Quick Look preview of archive contents in Finder
- Traditional Chinese (28 languages)

## 1.0.0

- First public release
