# cheongfish.github.io Agent Guide

> Draft. Items marked `TODO` are not decided yet. Do not fill a `TODO` with a guess: ask the maintainer, then update this file and remove the marker.

## Project

This repository is the source of the personal Jekyll blog at `https://cheongfish.github.io`.

Deploy surface: pushing `main` is production. `.github/workflows/pages.yml` builds the site with Jekyll and deploys it to GitHub Pages as an artifact; there is no `gh-pages` branch and no staging. Pull requests to `main` run the build only, without deploying. Do not push unless the maintainer asks.

The Pages source must be set to "GitHub Actions" (Settings > Pages > Build and deployment). While it still says "Deploy from a branch", GitHub serves `main` as-is and the workflow's deploy job fails.

- Theme: TODO
- Site language: Korean. Multilingual posts: TODO

## Repository Map

The Jekyll source is not scaffolded yet. Update this map when it is.

- `.github/workflows/pages.yml` - build (Ruby 3.3, `bundle exec jekyll build`) and Pages deploy.
- `_config.yml` - site settings. TODO
- `Gemfile` / `Gemfile.lock` - Jekyll, theme and plugin versions. Because the site builds in Actions, plugins are not limited to the GitHub Pages allow-list. Commit `Gemfile.lock` so CI and local builds use the same gems.
- `_posts/` - published posts.
- `_drafts/` - unpublished drafts; not built in production.
- `_layouts/`, `_includes/`, `_sass/` - theme overrides. TODO
- `assets/images/` - post images. TODO: confirm the path convention.
- `.claude/skills/humanize-ko/` - Korean prose review skill used before publishing (see Pre-publish Review).
- `README.md` - repository intro.
- `AGENTS.md` - this file; the rules every agent follows. `CLAUDE.md` imports it.

## Commands

```bash
bundle install
bundle exec jekyll serve --drafts   # preview at http://localhost:4000, drafts included
bundle exec jekyll build            # same build CI runs (CI also sets JEKYLL_ENV=production)
```

## Content Rules

- Posts are named `_posts/YYYY-MM-DD-{slug}.md`; the slug is lowercase English words joined by hyphens.
- Posts are written in Korean.
- Required frontmatter: `layout`, `title`, `date`. Other fields (`categories`, `tags`, `description`, ...): TODO.
- Preserve existing frontmatter: do not drop or rename keys. `date` sets publishing order and the URL; do not change it unless asked.
- Preserve the author's voice: do not turn casual Korean into formal prose, do not add emoji, and do not append summaries or closing remarks nobody asked for.
- A new post you are asked to draft goes in `_drafts/` (no date in the file name) until the maintainer asks to publish it.

## Pre-publish Review

Before a post is published (moved from `_drafts/` to `_posts/`, or a new file added to `_posts/`), review its Korean prose with the `humanize-ko` skill in `.claude/skills/humanize-ko/SKILL.md`. Claude Code loads it as a project skill; other agents read that file and follow it.

- Apply it to the post body only. Leave frontmatter, code blocks, commands, paths, links, image references, and tables untouched.
- Genre is blog: keep the author's opinions, hesitation, jokes, and asides.
- Review, do not silently rewrite. Show the maintainer the score (original → revised), the main changes (original → revised), and any `출처 확인 필요` flags, and apply the edits only after they agree.
- Facts, numbers, dates, names, and quotes must match the original exactly.
- Do not skip the review on your own. If a post goes out without it (the maintainer said to skip it, or it could not run), say so.
- To change the review rules, edit `.claude/skills/humanize-ko/SKILL.md`. It is a copy of the maintainer's personal skill (MIT); keep its source and license section.

## Working Rules

- Do not delete existing posts unless the task explicitly asks.
- Commit and push only when the maintainer asks. Use a branch and a pull request for layout, config, or workflow changes.
- Never commit secrets (tokens, API keys, `.env`).
- Do not change Pages settings, repository settings, or workflow permissions without the maintainer's approval.

## Verification

- Content or layout changes: `bundle exec jekyll build` must finish without errors.
- Visible changes: open the affected page with `bundle exec jekyll serve` and check it at a mobile width (~390px) and a desktop width.
- Frontmatter changes: confirm the post appears where expected (home list, categories/tags, `feed.xml`).
- Workflow changes: check action versions, `permissions`, and that pull requests still build without deploying. After a push to `main`, confirm the run succeeded with `gh run list --workflow pages.yml`.

## GitHub Operations

- Use `gh` for issue, PR, and Actions run inspection.
- Do not post public comments unless the maintainer explicitly asks.
- Draft public replies in the same language as the thread.
