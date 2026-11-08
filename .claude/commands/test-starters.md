# /test-starters

Make the real starter blogs the playtest folder copies on each `/reset-tests`: Jekyll's (`jekyll new`), Hexo's (`npx hexo-cli init`), Eleventy's (a clone of 11ty/eleventy-base-blog, then `npm install`) and Astro's (`npm create astro@latest -- --template blog`), into `.build/test-starters/`.

Run: tools/test-starters.sh        (only those missing)
Or:  tools/test-starters.sh refresh (make them all again)

This downloads packages and runs their install scripts, so run it only when the user asks for it. A tool that isn't installed is skipped and named: Jekyll needs `gem install jekyll bundler`, the others Node (`brew install node`). Then run `/reset-tests` to copy them into `~/projects/test`.

Report which it made, which it skipped and why.
