# /deploy

Deploy the space-command.ca site (the teaser page) to the server.

1. Run: `tools/deploy.sh` (stages `docs/design/mocks/teaser-site.html` as `.build/site/index.html` with its icons, checks it, rsyncs it, and tags the deploy `deploy-YYYY-MM-DD`).
2. Report the rsync output and the tag. Remind the user to `git push --tags` if they want the tag on the remote.

To see what would change on the server without deploying, run `tools/deploy.sh dry-run` instead. `tools/deploy.sh help` lists all subcommands.

If `tools/config.toml` doesn't exist or is missing `[deploy]`, the script fails with a clear error; relay it and point the user to `tools/config.toml.example`. If it refuses because of uncommitted changes, say so and don't commit on the user's behalf just to deploy.
