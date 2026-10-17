# /preview-mocks

Open the UX mocks in the browser.

Run: tools/preview-mocks.sh [page]

With no argument it opens the UX sketch (`space-command-ux.html`); pass another file in `docs/design/mocks/` (e.g. `teaser-site.html`) to open that instead. The script stops any earlier mock preview on port 1315 (and refuses if something else holds the port), serves `docs/design/mocks/` straight from the folder at http://localhost:1315/, and opens the page in Chrome once it answers. Run it in the background.

It serves the files as they are, so a browser reload shows edits; there's no need to run it again. Report the local URL when the server starts.
