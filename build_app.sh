#!/bin/bash
# Builds ~/Applications/File Note.app from FileNote.applescript and registers
# its filenote:// link. Run on the Mac, from iTerm: bash build_app.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
app="$HOME/Applications/File Note.app"
plist="$app/Contents/Info.plist"
pb=/usr/libexec/PlistBuddy

mkdir -p "$HOME/Applications"
# Quit a running copy first (the app stays open between uses).
# By path, not bundle id, so a copy built under an older id is caught too.
pkill -f "File Note.app/Contents/MacOS/" || true
rm -rf "$app"
# -s: stay open, so after the first launch the menu comes up at once
# (a fresh applet launch plus Foundation loading takes about a second).
osacompile -s -o "$app" "$here/FileNote.applescript"

$pb -c "Set :CFBundleIdentifier io.github.kerim.filenote" "$plist" 2>/dev/null ||
  $pb -c "Add :CFBundleIdentifier string io.github.kerim.filenote" "$plist"
$pb -c "Add :LSUIElement bool true" "$plist"            # no Dock icon
$pb -c "Add :CFBundleURLTypes array" "$plist"
$pb -c "Add :CFBundleURLTypes:0 dict" "$plist"
$pb -c "Add :CFBundleURLTypes:0:CFBundleURLName string File Note" "$plist"
$pb -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" "$plist"
$pb -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string filenote" "$plist"

# The app runs its own copy of the script, so the repo can live anywhere.
cp "$here/file_note.sh" "$app/Contents/Resources/file_note.sh"
chmod +x "$app/Contents/Resources/file_note.sh"
# Editing Info.plist breaks osacompile's ad-hoc signature; sign again.
codesign --force --deep --sign - "$app"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
# Start the new copy in the background.
open -g "$app"
echo "Built and started $app"
