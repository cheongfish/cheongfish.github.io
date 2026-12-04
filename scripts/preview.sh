#!/usr/bin/env bash
# Local preview at http://localhost:4000 (drafts included, live reload).
# Runs Jekyll in the same Ruby 3.3 image CI uses, so no local Ruby/Bundler is needed.
# Gems are cached in vendor/bundle (git-ignored). Extra arguments go to `jekyll serve`. Stop with Ctrl+C.
set -euo pipefail

cd "$(dirname "$0")/.."

PORT="${PORT:-4000}"
LIVERELOAD_PORT="${LIVERELOAD_PORT:-35729}"
TTY=()
[ -t 0 ] && TTY=(-it)

exec docker run --rm "${TTY[@]}" \
  --name cheongfish-blog-preview \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e BUNDLE_PATH=/site/vendor/bundle \
  -v "$PWD":/site \
  -w /site \
  -p "$PORT:4000" \
  -p "$LIVERELOAD_PORT:35729" \
  ruby:3.3 \
  bash -c 'bundle install --quiet && bundle exec jekyll serve --host 0.0.0.0 --drafts --livereload "$@"' -- "$@"
