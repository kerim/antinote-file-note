-- File Note: the filing menu for Antinote.
--
-- The ::file extension (file_note/) opens
--   filenote://file?text=<percent-encoded note>
-- This background app (no Dock icon, no window) receives that link, asks
-- where to file the note, hands the text to file_note.sh, and sends the
-- note to Antinote's Void only if filing worked. Cancel leaves the note alone.

use AppleScript version "2.4"
use scripting additions
use framework "Foundation"

-- The menu comes from file_note.sh --list, which reads the user's config
-- (~/.config/file_note/destinations). The script is copied into the app
-- bundle by build_app.sh.
property voidURL : "antinote://x-callback-url/deleteNote?mode=void"

on open location theURL
	try
		my fileNote(theURL)
	on error errMsg number errNum
		activate
		display alert "File Note failed" message errMsg & " (" & errNum & ")" as critical
	end try
end open location

on fileNote(theURL)
	my logLink(theURL)
	set noteText to my textFromURL(theURL) -- raises a clear error if unusable

	set scriptPath to quoted form of (POSIX path of (path to me) & "Contents/Resources/file_note.sh")
	set destinations to paragraphs of (do shell script scriptPath & " --list")
	if destinations is {} then error "No destinations in ~/.config/file_note/destinations."

	activate
	set choice to choose from list destinations with title "File Note" with prompt "File this note to:" default items {item 1 of destinations} OK button name "File"
	if choice is false then return -- cancelled: the note stays as it is
	set destName to item 1 of choice

	-- Text goes to the script through a temp file, never on the command line.
	-- Written with Foundation: AppleScript's own open for access failed
	-- silently here (2026-12-13: temp file made, nothing written, no alert).
	set tmpPath to do shell script "mktemp -t file_note"
	set ok to (current application's NSString's stringWithString:noteText)'s writeToFile:tmpPath atomically:false encoding:(current application's NSUTF8StringEncoding) |error|:(missing value)
	if not (ok as boolean) then
		do shell script "rm -f " & quoted form of tmpPath
		display alert "Not filed" message "Could not write the note to a temp file." as critical
		return
	end if

	try
		set msg to do shell script scriptPath & " " & quoted form of destName & " < " & quoted form of tmpPath & "; rc=$?; rm -f " & quoted form of tmpPath & "; exit $rc"
	on error errMsg
		display alert "Not filed" message errMsg as critical
		return
	end try

	-- Not "open location": inside this app that calls our own open location
	-- handler instead of Antinote (seen 2026-12-13). /usr/bin/open goes
	-- through Launch Services to Antinote.
	do shell script "open " & quoted form of voidURL
	display notification msg with title "File Note"
end fileNote

-- Everything after "text=", percent-decoded. Raises an error that says
-- what arrived when the link has no usable text.
on textFromURL(theURL)
	set n to length of theURL
	set marker to "text="
	set i to offset of marker in theURL
	if i is 0 then error "The link had no text= part (" & n & " characters arrived)."
	if i + (length of marker) > n then error "The link's text was empty."
	set encoded to text (i + (length of marker)) thru -1 of theURL
	set decoded to (current application's NSString's stringWithString:encoded)'s stringByRemovingPercentEncoding()
	if decoded is missing value then error "The link's text could not be decoded; it may have been cut off (" & n & " characters arrived, ending \"" & (text -(minimum(40, n)) thru -1 of theURL) & "\")."
	return decoded as text
end textFromURL

on minimum(a, b)
	if a < b then return a
	return b
end minimum

-- Records each link's length and ends in ~/Library/Logs/FileNote.log
-- (not the note's middle), to diagnose links that arrive damaged.
on logLink(theURL)
	try
		set n to length of theURL
		set k to minimum(60, n)
		set logLine to (do shell script "date '+%F %T'") & " len=" & n & " start=" & (text 1 thru k of theURL) & " end=" & (text -k thru -1 of theURL)
		do shell script "printf '%s\\n' " & quoted form of logLine & " >> ~/Library/Logs/FileNote.log"
	end try
end logLink

-- Launched directly (not by a link): nothing to do. The app stays open
-- (built with osacompile -s) so the next link is handled at once.
on run
end run
