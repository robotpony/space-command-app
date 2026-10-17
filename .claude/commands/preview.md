# /preview

Stage the space-command.ca site as it deploys and open it in the browser.

Run: tools/preview.sh

The script runs `tools/deploy.sh build` and `check`, stops any earlier preview on port 1314 (and refuses if something else holds the port), serves `.build/site/` at http://localhost:1314/, and opens it in Chrome once it answers. Run it in the background; don't skip it because a preview is already up, since the old one serves whatever was staged then.

There's no live reload: after editing `docs/design/mocks/teaser-site.html` or its icons, run `/preview` again. Report the local URL when the server starts.
