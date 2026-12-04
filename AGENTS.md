# cheongfish.github.io Agent Guide

> Draft. Items marked `TODO` are not decided yet. Do not fill a `TODO` with a guess: ask the maintainer, then update this file and remove the marker.

## Project

This repository is the source of the personal Jekyll blog at `https://cheongfish.github.io`.

Deploy surface: pushing `main` is production. `.github/workflows/pages.yml` builds the site with Jekyll and deploys it to GitHub Pages as an artifact; there is no `gh-pages` branch and no staging. Pull requests to `main` run the build only, without deploying. Do not push unless the maintainer asks.

The Pages source must be set to "GitHub Actions" (Settings > Pages > Build and deployment). While it still says "Deploy from a branch", GitHub serves `main` as-is and the workflow's deploy job fails.

- Theme: `minimal-mistakes-jekyll` 4.28 as a gem (`theme:` in `_config.yml`), Jekyll 4.4. To override a theme file, copy it from the gem (`bundle info --path minimal-mistakes-jekyll`) to the same path here.
- Site language: Korean. Multilingual posts: TODO

## Repository Map

- `.github/workflows/pages.yml` - build (Ruby 3.3, `bundle exec jekyll build`) and Pages deploy.
- `_config.yml` - site settings: locale `ko-KR`, timezone `Asia/Seoul`, permalink `/:categories/:title/`, post defaults (`layout: single`, TOC, read time). `description` and `author.bio` are TODO. `jekyll serve` does not reload this file; restart it.
- `_data/navigation.yml` - header menu.
- `index.html` - home page (`layout: home`, paginated 10 per page).
- `_pages/` - non-post pages: category, tag and year archives, and `404.md`.
- `_portfolio/` - portfolio collection, listed at `/portfolio/` (`_pages/portfolio-archive.md`, grid, sorted by `order`). `example-project.md` is an unpublished template: copy it to a new file and drop `published: false`.
- `_pages/resume.md` - resume at `/resume/`. Unpublished until filled in; then also uncomment its entry in `_data/navigation.yml`.
- `Gemfile` / `Gemfile.lock` - Jekyll, theme and plugin versions. Because the site builds in Actions, plugins are not limited to the GitHub Pages allow-list. Commit `Gemfile.lock` so CI and local builds use the same gems.
- `_posts/` - published posts.
- `_drafts/` - unpublished drafts; not built in production.
- `assets/css/main.scss` - theme Sass entry; overrides theme variables before the import (`$max-width: 1440px`). Every page also gets `classes: wide` from `_config.yml` defaults, which drops the theme's empty right-sidebar column; keep both when restyling layout width.
- `_includes/series.html` - series table of contents. Posts with the same `series:` frontmatter value are listed by date; put `{% include series.html %}` at the top of each post in the series instead of hand-written links.
- `_layouts/`, `_sass/` - theme overrides; none yet.
- `assets/images/` - post images (create on first use), referenced as `/assets/images/...`.
- `.claude/skills/humanize-ko/` - Korean prose review skill used before publishing (see Korean Prose Review).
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
- Required frontmatter: `title`. `date` comes from the file name and `layout: single` from `_config.yml` defaults. Use `categories` (one per post; it becomes the URL prefix) and `tags`. Optional: `excerpt`, `toc: false`, `header` images.
- Preserve existing frontmatter: do not drop or rename keys. `date` sets publishing order and the URL; do not change it unless asked.
- Preserve the author's voice: do not turn casual Korean into formal prose, do not add emoji, and do not append summaries or closing remarks nobody asked for.
- A new post you are asked to draft goes in `_drafts/` (no date in the file name) until the maintainer asks to publish it.

## Korean Prose Review

Every Korean document in this repository is reviewed with the `humanize-ko` skill in `.claude/skills/humanize-ko/SKILL.md` before it is published. Claude Code loads it as a project skill; other agents read that file and follow it.

Scope: any file whose prose is Korean, whatever its kind: posts (`_posts/`, and `_drafts/` when they are moved to `_posts/`), pages (`_pages/`, including about, resume, and `404.md`), portfolio entries, `README.md`, and Korean strings in `_config.yml` and `_data/` (`description`, `author.bio`, menu titles). Out of scope: `AGENTS.md`, `CLAUDE.md`, and the skill file itself, whose wording is rules, not prose.

When: whenever Korean prose is added or changed, before the change is committed for publishing. A draft left in `_drafts/` is reviewed when it is moved to `_posts/`. Typo-only fixes do not need a full review.

- Review the prose only. Leave frontmatter keys, code blocks, commands, paths, links, image references, and table data untouched.
- Pick the skill's genre by document: posts and portfolio write-ups are blog (keep the author's opinions, hesitation, jokes, and asides, and follow the voice samples in the skill); the resume is a report (noun-ending bullets, numbers instead of adjectives, no invented results); short UI strings get the light mode.
- Review, do not silently rewrite. Show the maintainer the score (original → revised), the main changes (original → revised), and any `출처 확인 필요` flags, and apply the edits only after they agree.
- Facts, numbers, dates, names, and quotes must match the original exactly.
- Do not skip the review on your own. If Korean prose goes out without it (the maintainer said to skip it, or it could not run), say so.
- To change the review rules, edit `.claude/skills/humanize-ko/SKILL.md`. It is a copy of the maintainer's personal skill (MIT); keep its source and license section.

## Working Rules

- Do not delete existing posts unless the task explicitly asks.
- Commit and push only when the maintainer asks. Use a branch and a pull request for layout, config, or workflow changes.
- Never commit secrets (tokens, API keys, `.env`).
- This repository and site are public, and git history keeps deleted text. Do not add phone numbers, home address, date of birth, or ID numbers to the resume or any page; contact info stays at email and public profile links. Warn the maintainer if they ask to add such details.
- Do not change Pages settings, repository settings, or workflow permissions without the maintainer's approval.

## Verification

- Content or layout changes: `bundle exec jekyll build` must finish without errors. The theme's Sass prints many deprecation warnings; they are expected and not errors.
- Visible changes: open the affected page with `bundle exec jekyll serve` and check it at a mobile width (~390px) and a desktop width.
- Frontmatter changes: confirm the post appears where expected (home list, categories/tags, `feed.xml`).
- Workflow changes: check action versions, `permissions`, and that pull requests still build without deploying. After a push to `main`, confirm the run succeeded with `gh run list --workflow pages.yml`.

## GitHub Operations

- Use `gh` for issue, PR, and Actions run inspection.
- Do not post public comments unless the maintainer explicitly asks.
- Draft public replies in the same language as the thread.
