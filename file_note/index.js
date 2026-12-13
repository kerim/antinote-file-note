// file_note — type ::file to open the File Note filing menu.
//
// Antinote's Cmd-S Quick Export refuses long notes ("too long") before it
// opens any URL, so this command is the trigger instead. An extension's
// openURL payload can carry a long note (::journal sends 1,600+ words the
// same way), so the text goes in the link: filenote://file?text=<note>.
// The File Note helper app (../FileNote.applescript) shows the menu, files
// the note, and sends it to The Void only if filing worked.

(function () {
  const extensionName = "file_note";
  const globalScope =
    typeof global !== "undefined" ? global : typeof window !== "undefined" ? window : this;

  const FILE_NOTE_URL = "filenote://file?text=";
  // Opened on error with the note's text, so the note is never left emptied.
  const RESTORE_NOTE_URL = "antinote://x-callback-url/overwriteCurrent?content=";

  if (typeof globalScope.__EXTENSION_SHARED__ === "undefined") {
    globalScope.__EXTENSION_SHARED__ = {};
  }
  const helpers = (globalScope.__EXTENSION_SHARED__[extensionName] =
    globalScope.__EXTENSION_SHARED__[extensionName] || {});

  const COMMAND_TOKEN = /::file(\([^)]*\))?(?![A-Za-z0-9_])/g;

  /** The note as it was before the command was typed. */
  function noteWithoutCommand(noteText) {
    return noteText.split("\n").map(function (line) {
      COMMAND_TOKEN.lastIndex = 0;
      return COMMAND_TOKEN.test(line) ? line.replace(COMMAND_TOKEN, "").replace(/\s+$/, "") : line;
    }).join("\n");
  }

  /** Text to file: command removed, blank lines at either end trimmed. */
  function noteBody(noteText) {
    return noteWithoutCommand(noteText).replace(/^(\s*\n)+/, "").replace(/\s+$/, "");
  }

  const extensionRoot = new Extension({
    name: extensionName,
    version: "1.0.0",
    endpoints: [],
    requiredAPIKeys: [],
    author: "kerim",
    category: "Productivity",
    dataScope: "full"
  });

  const file = new Command({
    name: "file",
    parameters: [],
    type: "openURL",
    helpText:
      "Open the File Note menu for this note. " +
      "Needs the File Note app.",
    tutorials: [
      new TutorialCommand({command: "file", description: "Choose where to file this note"})
    ],
    extension: extensionRoot
  });

  file.execute = function (payload) {
    const note = (payload && typeof payload.fullText === "string") ? payload.fullText : "";
    const body = noteBody(note);
    if (body === "") {
      return new ReturnObject({
        status: "error",
        message: "This note is empty.",
        payload: RESTORE_NOTE_URL + encodeURIComponent(noteWithoutCommand(note))
      });
    }
    return new ReturnObject({
      status: "success",
      message: "Opening File Note",
      payload: FILE_NOTE_URL + encodeURIComponent(body)
    });
  };

  helpers.noteWithoutCommand = noteWithoutCommand;
  helpers.noteBody = noteBody;
  helpers.FILE_NOTE_URL = FILE_NOTE_URL;
  helpers.RESTORE_NOTE_URL = RESTORE_NOTE_URL;
})();
