# File Note

A filing menu for [Antinote](https://antinote.io). Type `::file` in a note,
pick a destination, and the note is filed there, then sent to Antinote's
Void (restorable from **File → Recover Notes from The Void…**). If filing
fails, an alert says why and the note stays. Cancel leaves the note alone.

Long notes work: Antinote's own Quick Export (Cmd-S) refuses notes over
about 1,000 words, but a link opened by an extension carries the whole note.

Destinations are yours to define, in a small config file:

| Type | What it does |
|---|---|
| `folder` | Writes `Antinote-YYYY-MM-DD HH-MM-SS.md` into a folder, e.g. an Obsidian vault's inbox |
| `shortcut` | Runs an Apple Shortcut with the note as input, through the `shortcuts` command, so no Shortcuts window opens (e.g. a Shortcut that makes an Apple Journal entry) |
| `silverbullet` | Creates `Inbox/YYYY-MM-DD/HH-MM-SS` in a [SilverBullet](https://silverbullet.md) space through its HTTP API, never replacing a page |

## How it works

- `file_note/`: the Antinote extension. `::file` opens
  `filenote://file?text=<the note>`.
- `FileNote.applescript`: a small background app (no Dock icon, stays open
  so the menu comes up at once) that handles `filenote://`, shows the menu,
  runs `file_note.sh`, and voids the note on success.
- `file_note.sh`: does the filing. `file_note.sh --list` prints the menu;
  `file_note.sh "<label>" < note.txt` files a note.
- `build_app.sh`: builds `~/Applications/File Note.app`, puts a copy of
  `file_note.sh` inside it, and registers `filenote://`.
- `file_note.test.sh`, `fake_silverbullet.py`: tests (`bash file_note.test.sh`).

## Setup

1. Copy `destinations.example` to `~/.config/file_note/destinations` and
   edit it. One line per menu item, `Label | type | target`, in menu order.
   For `silverbullet`, add a fourth field naming a keychain item, and store
   the space's API token there:

       security add-generic-password -s <keychain item> -a file_note -T /usr/bin/security -w

2. Build the app: `bash build_app.sh` (run it again after changing
   `file_note.sh` or the AppleScript; config changes need no rebuild).
   Add **File Note** to System Settings → General → Login Items to keep it
   fast after a restart.

3. Install the extension: copy `file_note/extension.json`, `index.js` and
   `README.md` into
   `~/Library/Containers/com.chabomakers.Antinote/Data/Library/Application Support/Antinote/Extensions/file_note/`
   (Antinote is sandboxed; this is the folder it reads), then click
   **Preferences → Extensions → Reload Extensions**.

4. In Antinote, turn on **Settings → Privacy → Allow other apps to delete
   notes**, so the note can be voided after filing.

The first time, macOS may ask whether File Note can use the folders you file
into (e.g. Documents); allow it. Rebuilding the app can make it ask again.

## License

MIT
