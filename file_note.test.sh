#!/bin/bash
# Tests for file_note.sh. Run: bash file_note.test.sh
# Uses a temp folder, a temp config, a fake `shortcuts` and a local fake
# SilverBullet; touches nothing real.
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"; pass=0; failn=0; srv=""
trap '[ -n "$srv" ] && kill $srv 2>/dev/null; rm -rf "$tmp"' EXIT
ok()  { pass=$((pass+1)); echo "ok   $1"; }
bad() { failn=$((failn+1)); echo "FAIL $1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
fn() { "$here/file_note.sh" "$@"; }

port=$((20000 + RANDOM % 20000))
mkdir -p "$tmp/inbox" "$tmp/log" "$tmp/bin"
export FILE_NOTE_CONFIG="$tmp/destinations"
cat > "$FILE_NOTE_CONFIG" <<CONF
# comment line

Notes vault | folder | $tmp/inbox
  Journal   | shortcut     | Antinote to Journal
Wiki        | silverbullet | http://127.0.0.1:$port/space/ | test_service
Broken      | teleport     | x
No folder   | folder       |
CONF

long="$(python3 -c 'print(" ".join(["word%d" % i for i in range(3000)]))')"
note=$'\n\n# Title & 100% \xe5\x8f\xb0\xe7\x81\xa3 | pipe\n\n'"$long"$'\n\n  '
expected=$'# Title & 100% \xe5\x8f\xb0\xe7\x81\xa3 | pipe\n\n'"$long"$'\n'

# Menu
check "--list gives labels in file order" '[ "$(fn --list | tr "\n" ",")" = "Notes vault,Journal,Wiki,Broken,No folder," ]'
FILE_NOTE_CONFIG="$tmp/none" fn --list >/dev/null 2>&1; rc=$?
check "--list without config fails" '[ $rc -ne 0 ]'

# folder
out="$(printf '%s' "$note" | fn "Notes vault")"; rc=$?
f="$(ls "$tmp/inbox")"
check "folder: exit 0" '[ $rc -eq 0 ]'
check "folder: name pattern" '[[ "$f" =~ ^Antinote-[0-9]{4}-[0-9]{2}-[0-9]{2}\ [0-9]{2}-[0-9]{2}-[0-9]{2}\.md$ ]]'
check "folder: body trimmed, intact (3000 words)" '[ "$(cat "$tmp/inbox/$f"; echo x)" = "${expected}x" ]'
printf 'one' | fn "Notes vault" >/dev/null; printf 'two' | fn "Notes vault" >/dev/null
check "folder: no overwrite on collision" '[ "$(ls "$tmp/inbox" | wc -l)" -eq 3 ]'
fn "No folder" <<<"x" 2>/dev/null; rc=$?
check "folder: missing path fails" '[ $rc -ne 0 ]'
printf '  \n\n ' | fn "Notes vault" 2>/dev/null; rc=$?
check "empty note refused" '[ $rc -ne 0 ]'

# shortcut (fake `shortcuts` records its input)
cat > "$tmp/bin/shortcuts" <<'SH'
#!/bin/bash
[ "$1 $2 $3" = "run Antinote to Journal --input-path" ] || exit 9
cp "$4" "$JOURNAL_GOT"; exit "${JOURNAL_RC:-0}"
SH
chmod +x "$tmp/bin/shortcuts"; export JOURNAL_GOT="$tmp/journal.txt"
printf '%s' "$note" | PATH="$tmp/bin:$PATH" fn Journal >/dev/null; rc=$?
check "shortcut: exit 0" '[ $rc -eq 0 ]'
check "shortcut: got the trimmed note" '[ "$(cat "$JOURNAL_GOT"; echo x)" = "${expected}x" ]'
printf 'x' | JOURNAL_RC=1 PATH="$tmp/bin:$PATH" fn Journal 2>/dev/null; rc=$?
check "shortcut: failure fails" '[ $rc -ne 0 ]'

# silverbullet (fake server answers 412 once, then 201)
python3 -I "$here/fake_silverbullet.py" $port "$tmp/log" secret 1 & srv=$!; sleep 1
export FILE_NOTE_SB_TOKEN=" secret
"
printf '%s' "$note" | fn Wiki >/dev/null; rc=$?
check "silverbullet: exit 0 after one 412 retry" '[ $rc -eq 0 ]'
put="$(ls "$tmp"/log/put-* | head -1)"
check "silverbullet: path Inbox/YYYY-MM-DD/HH-MM-SS.md" '[[ "$(head -1 "$put")" =~ ^/space/\.fs/Inbox/[0-9]{4}-[0-9]{2}-[0-9]{2}/[0-9]{2}-[0-9]{2}-[0-9]{2}\.md$ ]]'
check "silverbullet: body intact" '[ "$(tail -n +2 "$put"; echo x)" = "${expected}x" ]'
FILE_NOTE_SB_TOKEN=wrong fn Wiki <<<"x" 2>/dev/null; rc=$?
check "silverbullet: bad token fails" '[ $rc -ne 0 ]'

# errors
fn Broken <<<"x" 2>/dev/null; rc=$?
check "unknown type fails" '[ $rc -ne 0 ]'
fn Nowhere <<<"x" 2>/dev/null; rc=$?
check "unknown label fails" '[ $rc -ne 0 ]'

echo "$pass passed, $failn failed"; [ $failn -eq 0 ]
