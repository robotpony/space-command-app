# /deploy

Deploy the space-command.ca site to the server.

1. Run: `tools/deploy.sh` (builds `site/` with Hugo from a clean worktree of pushed HEAD into `.build/site/`, adds the sitemap and `?v=` stamps, checks it, rsyncs it, tags the deploy `deploy-YYYY-MM-DD`, pushes that tag to `origin`, and checks the live `version.txt`).
2. Report the rsync output, the tag and the live check. If the script says the tag push failed, run the `git push origin <tag>` it names.

To see what would change on the server without deploying, run `tools/deploy.sh dry-run` instead. `tools/deploy.sh help` lists all subcommands.

If `tools/config.toml` doesn't exist or is missing `[deploy]`, the script fails with a clear error; relay it and point the user to `tools/config.toml.example`. If it refuses because HEAD isn't pushed, say so and don't push on the user's behalf just to deploy. Uncommitted changes don't block it: it builds from a clean worktree of HEAD, so they aren't shipped.
