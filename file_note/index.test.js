// Tests for file_note. Run with the antinote-extensions scaffold harness.

function describe(name, fn) { console.log('\n' + name); fn(); }
function it(name, fn) {
  try { fn(); console.log('  ✓ ' + name); }
  catch (e) { console.log('  ✗ ' + name); console.log('    Error: ' + e.message); }
}
function expect(actual) {
  return {
    toBe: function (expected) {
      if (actual !== expected) { throw new Error('Expected ' + JSON.stringify(expected) + ' but got ' + JSON.stringify(actual)); }
    }
  };
}

var helpers = global.__EXTENSION_SHARED__.file_note;

function decodeSent(url) {
  expect(url.indexOf(helpers.FILE_NOTE_URL)).toBe(0);
  return decodeURIComponent(url.slice(helpers.FILE_NOTE_URL.length));
}

describe('noteBody', function () {
  it('removes the command on its own line', function () {
    expect(helpers.noteBody('Hello\nworld\n::file')).toBe('Hello\nworld');
  });
  it('removes the command at the end of a line', function () {
    expect(helpers.noteBody('Hello world ::file')).toBe('Hello world');
  });
  it('leaves longer words like ::filed alone', function () {
    expect(helpers.noteBody('see ::filed\n::file')).toBe('see ::filed');
  });
  it('keeps inner blank lines and trims the ends', function () {
    expect(helpers.noteBody('\n\nA\n\nB\n\n::file\n')).toBe('A\n\nB');
  });
});

describe('file command', function () {
  it('opens File Note with the note text', function () {
    var r = file.execute({fullText: 'First line\nSecond "q" & 100% 台灣 🎉\n::file', parameters: []});
    expect(r.status).toBe('success');
    expect(decodeSent(r.payload)).toBe('First line\nSecond "q" & 100% 台灣 🎉');
  });
  it('carries a long note whole', function () {
    var words = [];
    for (var i = 0; i < 3000; i++) words.push('word' + i);
    var r = file.execute({fullText: words.join(' ') + '\n::file'});
    expect(decodeSent(r.payload)).toBe(words.join(' '));
  });
  it('URL has no raw spaces, newlines, & or #', function () {
    var r = file.execute({fullText: 'a b\nc & d # e\n::file'});
    expect(/[\s&#]/.test(r.payload.slice(helpers.FILE_NOTE_URL.length))).toBe(false);
  });
  it('refuses an empty note and puts it back', function () {
    var r = file.execute({fullText: '  \n::file\n'});
    expect(r.status).toBe('error');
    expect(r.payload.indexOf(helpers.RESTORE_NOTE_URL)).toBe(0);
  });
});
