#!/bin/bash
# file_note.sh: file one note, read from stdin, to a destination from the
# File Note config.
#
#   file_note.sh --list      print the menu labels, one per line
#   file_note.sh "<label>"   file the note on stdin to that destination
#
# Config: ~/.config/file_note/destinations (or $FILE_NOTE_CONFIG), one
# destination per line, fields separated by "|":
#
#   Label | folder       | /path/to/folder
#   Label | shortcut     | Shortcut name
#   Label | silverbullet | https://host/space | keychain service holding the token
#
# folder:       writes "Antinote-YYYY-MM-DD HH-MM-SS.md" into the folder
#               (an Obsidian vault folder, or any folder an app watches)
# shortcut:     runs the Shortcut with the note as a text file input, through
#               the shortcuts command (no Shortcuts window)
# silverbullet: creates Inbox/YYYY-MM-DD/HH-MM-SS (SilverBullet's Quick Note
#               name) through the HTTP API, never replacing an existing page.
#               Store the token with:
#                 security add-generic-password -s <service> -a file_note -T /usr/bin/security -w
#
# Exits non-zero on any failure, so File Note leaves the note in Antinote.
# Tests override the token with FILE_NOTE_SB_TOKEN.

set -u

CONFIG="${FILE_NOTE_CONFIG:-$HOME/.config/file_note/destinations}"

fail() { printf 'File Note: %s\n' "$*" >&2; exit 1; }
trim() { local s="$1"; s="${s#"${s%%[![:space:]]*}"}"; printf '%s' "${s%"${s##*[![:space:]]}"}"; }

# Each config line as label, type, arg1, arg2 joined by SEP (not a tab:
# read would merge empty tab-separated fields), comments and blanks skipped.
SEP=$'\x1f'
config_entries() {
  [[ -r "$CONFIG" ]] || fail "No config at $CONFIG. See destinations.example."
  local line label type a1 a2
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="$(trim "$line")"
    [[ -z "$line" || "$line" == \#* ]] && continue
    IFS='|' read -r label type a1 a2 <<<"$line"
    printf '%s\n' "$(trim "$label")$SEP$(trim "$type")$SEP$(trim "${a1:-}")$SEP$(trim "${a2:-}")"
  done < "$CONFIG"
}

read_body() {
  # Note text minus whitespace at either end, plus one newline.
  body="$(cat)"
  body="${body#"${body%%[![:space:]]*}"}"
  body="${body%"${body##*[![:space:]]}"}"
  [[ -n "$body" ]] || fail "This note is empty."
  body+=$'\n'
}

to_folder() {
  local dir="${1/#\~/$HOME}" name path n=0
  [[ -n "$dir" ]] || fail "No folder given for \"$label\" in $CONFIG."
  [[ -d "$dir" ]] || fail "Folder not found: $dir"
  while :; do
    name="Antinote-$(date '+%Y-%m-%d %H-%M-%S').md"
    path="$dir/$name"
    # set -C: never overwrite an existing file; try the next second instead.
    if ( set -C; printf '%s' "$body" > "$path" ) 2>/dev/null; then
      printf '%s\n' "Saved to $label: $name"
      return 0
    fi
    [[ -e "$path" ]] || fail "Could not write $path"
    (( ++n >= 3 )) && fail "A note named $name already exists; nothing was saved."
    sleep 1
  done
}

to_shortcut() {
  local name="$1" dir out rc
  [[ -n "$name" ]] || fail "No Shortcut name given for \"$label\" in $CONFIG."
  dir="$(mktemp -d)" || fail "Could not make a temp folder."
  printf '%s' "$body" > "$dir/note.txt"
  out="$(shortcuts run "$name" --input-path "$dir/note.txt" 2>&1)"; rc=$?
  rm -rf "$dir"
  [[ $rc -eq 0 ]] || fail "The \"$name\" Shortcut failed: $out"
  printf '%s\n' "Sent to $label"
}

to_silverbullet() {
  local base="${1%/}" service="$2" token="${FILE_NOTE_SB_TOKEN:-}" page code n=0
  [[ -n "$base" ]] || fail "No space URL given for \"$label\" in $CONFIG."
  if [[ -z "$token" ]]; then
    [[ -n "$service" ]] || fail "No keychain service given for \"$label\" in $CONFIG."
    token="$(security find-generic-password -s "$service" -w 2>/dev/null)" ||
      fail "No token in the keychain under \"$service\"."
  fi
  token="${token//[[:space:]]/}"
  while :; do
    page="Inbox/$(date '+%Y-%m-%d')/$(date '+%H-%M-%S')"
    # If-None-Match: * makes the server refuse (412) rather than overwrite.
    code="$(printf '%s' "$body" | curl -sS -o /dev/null -w '%{http_code}' \
      -X PUT "$base/.fs/$page.md" \
      -H "Authorization: Bearer $token" \
      -H "Content-Type: application/octet-stream" \
      -H "If-None-Match: *" \
      --data-binary @- 2>&1)" || fail "Could not reach $base ($code)"
    case "$code" in
      2??) printf '%s\n' "Sent to $label: $page"; return 0 ;;
      412) (( ++n >= 3 )) && fail "Page $page already exists; nothing was sent."
           sleep 1 ;;
      401|403) fail "SilverBullet refused the token (HTTP $code)." ;;
      *) fail "SilverBullet answered HTTP $code; nothing was sent." ;;
    esac
  done
}

[[ $# -eq 1 ]] || fail 'usage: file_note.sh --list | file_note.sh "<label>"'

[[ -r "$CONFIG" ]] || fail "No config at $CONFIG. See destinations.example."

if [[ "$1" == "--list" ]]; then
  config_entries | cut -d "$SEP" -f1
  exit 0
fi

entry="$(config_entries | awk -F "$SEP" -v l="$1" '$1 == l { print; exit }')"
[[ -n "$entry" ]] || fail "No destination \"$1\" in $CONFIG."
IFS="$SEP" read -r label type arg1 arg2 <<<"$entry"

read_body
case "$type" in
  folder) to_folder "$arg1" ;;
  shortcut) to_shortcut "$arg1" ;;
  silverbullet) to_silverbullet "$arg1" "$arg2" ;;
  *) fail "Unknown type \"$type\" for \"$label\" (use folder, shortcut or silverbullet)." ;;
esac
