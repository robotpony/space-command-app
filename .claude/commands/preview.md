# /preview

Serve the space-command.ca site with Hugo and open it in the browser.

Run: tools/preview.sh

The script checks the Hugo version against `site/.hugo-version`, stops any earlier preview of this checkout on port 1314 (and refuses if something else holds the port), serves `site/` in memory with `hugo server` at http://localhost:1314/, and opens it in Chrome once it answers. Run it in the background; don't skip it because a preview is already up, since an old server can hold stale templates and config.

Edits to `site/`, `docs/help/`, `CHANGELOG.md` and the mounted pages in `docs/design/mocks/` reload on their own. The preview has no `?v=` stamps, sitemap or `robots.txt`, which `tools/deploy.sh` adds; for the exact staged site, run `tools/deploy.sh build`. Report the local URL when the server starts.
