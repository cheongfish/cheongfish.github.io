# cheongfish.github.io Agent Guide

> Draft. Items marked `TODO` are not decided yet. Do not fill a `TODO` with a guess: ask the maintainer, then update this file and remove the marker.

## Project

This repository is the source of the personal Jekyll blog at `https://cheongfish.github.io`.

Deploy surface: pushing `main` is production. `.github/workflows/pages.yml` builds the site with Jekyll and deploys it to GitHub Pages as an artifact; there is no `gh-pages` branch and no staging. Pull requests to `main` run the build only, without deploying. Do not push unless the maintainer asks.

The Pages source must be set to "GitHub Actions" (Settings > Pages > Build and deployment). While it still says "Deploy from a branch", GitHub serves `main` as-is and the workflow's deploy job fails.

- Theme: Minimal Mistakes, `dirt` skin restyled at the top of `assets/css/main.scss`: sky blue (`$sky-color`, `$border-color`; `_masthead.scss` reads `$masthead-background-color`), accent `$accent-color` for links, buttons and the TOC, Pretendard font (loaded in `_includes/head/custom.html`), light GitHub-style code colors (`$base00`-`$base0f`). Posts are two columns (body + right TOC) without the left author profile (`author_profile: false`, `classes: no-profile` in `_config.yml` post defaults) and without share buttons. Jekyll 4.4. The layout is ported from [sirzzang/sirzzang.github.io](https://github.com/sirzzang/sirzzang.github.io): its full copy of the theme in `_layouts/`, `_includes/`, `_sass/`, `assets/js/` and `assets/css/main.scss` overrides the `minimal-mistakes-jekyll` gem, which is kept only as the fallback. Edit those local files, not the gem. `THEME-LICENSE` is the theme's MIT license; keep it. The port left out that site's ads, analytics, favicons and content.
- Site language: Korean. Multilingual posts: TODO

## Repository Map

- `.github/workflows/pages.yml` - build (Ruby 3.3, `bundle exec jekyll build`) and Pages deploy.
- `_config.yml` - site settings: locale `ko-KR`, timezone `Asia/Seoul`, permalink `/:title/` (old `/data-engineering/...` URLs redirect through `redirect_from`), post defaults (`layout: single`, TOC, read time). `jekyll serve` does not reload this file; restart it.
- `_data/navigation.yml` - header menu.
- `index.html` - home page (`layout: home`): the 12 latest posts as cards (thumbnail = `header.teaser`, else the first image in the post, else a block with the sub-menu name; series badge; excerpt). The topic map (`_includes/topic-map.html`) is on All Posts (`/categories/`).
- `_data/menu.yml` - topics and their sub-menus, plus post natures. Each topic with `nav: true` is drawn on the home topic map and needs a `_pages/<Topic>.md` (`layout: topic`). Topics are not in the header menu: their series are grouped under the topic on `/series/`, so give each topic a group in `_data/series_groups.yml` and set `group:` on its series.
- `_data/series.yml`, `_data/series_groups.yml` - series and the order of their parts (by post slug), shown at `/series/` and as the series line under each post title.
- `_data/backlinks.yml` - "posts that link here" per URL; empty for now.
- `_pages/` - non-post pages: topic pages (`Data.md`), `Series.md`, All Posts (`category-archive.md`, `/categories/`), tags, `404.md`.
- `_portfolio/` - portfolio collection, listed at `/portfolio/` (`_pages/portfolio-archive.md`, grid, sorted by `order`). `example-project.md` is an unpublished template: copy it to a new file and drop `published: false`.
- `_pages/resume.md` - resume at `/resume/`. Unpublished until filled in; then also uncomment its entry in `_data/navigation.yml`.
- `Gemfile` / `Gemfile.lock` - Jekyll, theme and plugin versions. Because the site builds in Actions, plugins are not limited to the GitHub Pages allow-list. Commit `Gemfile.lock` so CI and local builds use the same gems.
- `_posts/` - published posts.
- `_drafts/` - unpublished drafts; not built in production.
- `assets/css/main.scss` - theme Sass entry plus the ported site styles (topic map, series, links, Nanum Gothic).
- Font sizes: post body (`.page__content`) is 14px and the header menu is fixed in px (menu 20px, site title 16/20/24px), both set at the end of `assets/css/main.scss`. The base size (`html`, 16px in `_sass/minimal-mistakes/_reset.scss`) still drives everything else, so changing it does not move the menu or the body.
- `assets/images/` - post images (create on first use), referenced as `/assets/images/...`.
- `.claude/skills/humanize-ko/` - Korean prose review skill used before publishing (see Korean Prose Review).
- `.claude/settings.json`, `scripts/ko-review-gate.sh`, `scripts/ko-review-mark.sh`, `scripts/ko-review-prose.awk` - Claude Code commit gate for the Korean prose review (see Korean Prose Review). Pass records go to `.claude/ko-review.json` (one entry per post: prose hash, score, time), which is committed with the post.
- `README.md` - repository intro.
- `AGENTS.md` - this file; the rules every agent follows. `CLAUDE.md` imports it.

## Commands

```bash
./scripts/preview.sh   # preview at http://localhost:4000 (drafts, live reload), in Docker; gems cached in vendor/bundle
```

The maintainer checks changes in this local preview before they are pushed. Without Docker, with Ruby and Bundler installed:

```bash
bundle install
bundle exec jekyll serve --drafts   # preview at http://localhost:4000, drafts included
bundle exec jekyll build            # same build CI runs (CI also sets JEKYLL_ENV=production)
```

## Content Rules

- Posts are named `_posts/YYYY-MM-DD-{slug}.md`; the slug is lowercase English words joined by hyphens.
- Posts are written in Korean.
- Required frontmatter: `title`. `date` comes from the file name and `layout: single` from `_config.yml` defaults. `categories` holds one or more sub-menu ids from `_data/menu.yml` and exactly one nature id (e.g. `[data-lakehouse, concept]`); a post whose sub-menu id is not in `menu.yml` shows up in no topic. Add a new sub-menu or topic to `menu.yml` first (ask the maintainer before inventing a topic). Categories do not affect the URL. Also use `tags`. Optional: `excerpt`, `summary` (a list of short sentences drawn as a 요약 box before the body by `_includes/post-summary.html`; only what the body says), `toc: false`, `header` images.
- Preserve existing frontmatter: do not drop or rename keys. `date` sets publishing order; do not change it unless asked. The URL is `/{slug}/`, so a renamed file needs `redirect_from` with its old URL.
- Preserve the author's voice: do not turn casual Korean into formal prose, do not add emoji, and do not append summaries or closing remarks nobody asked for.
- Headings (`##`, `###`) in posts read like a tech blog's table of contents:
  - Name the topic and the technical term, so the TOC alone shows what a section covers (`## Checkpoint와 Replay를 이용한 작업 재개`, not `## 저장과 재개`). Promise only what the section says; no hype.
  - End Korean headings on a noun, the first heading of a post included (`## 병렬 호출의 사용 기준`, `## 품질 체계의 필요성`). No sentences or questions (`~다`, `~까`, `~나`), no `~하기`, and no `~할 때` or `~것`. Short English headings are fine.
  - No colon followed by an explanation (`## 가용성: 30초 안에 복구`), and no label prefix (`예:`, `사례:`, `실습:`). Drop the explanation or make it a `###` under the heading. A colon inside an identifier (`externalTrafficPolicy:local`) is fine.
  - Aim for 3 to 5 `##` per post, not counting `# Reference`: merge short neighboring sections and keep their topics as `###`.
  - Changing a heading changes its anchor: search `_posts/`, `_drafts/`, `_pages/` and `_data/` for links to the old one first.
- Table column headers are short Korean nouns or noun phrases (`확인 내용`, `잘못된 예`, `선택 주체`), or the technical term itself:
  - No sentences, questions, or clauses that trail off (`무엇을 보나`, `이렇게 쓰면`), and no colon explanations.
  - Prefer a concrete noun over `~것`, `~일`, `~쪽` (`격리 대상`, not `격리하는 것`). A clear modifier + noun is fine (`좋아지는 품질`).
  - Row labels in the first column of a comparison table (empty first header) follow the same rule (`저장 대상`, not `저장하는 것`). Other cells may be sentences.
- Diagrams: write them as ```` ```mermaid ```` blocks, not ASCII art. `assets/js/mermaid-init.js` (loaded by `_includes/scripts.html` only on pages that have one) renders them at natural size in the site colors; wide ones scroll sideways on mobile, so prefer `flowchart TB` or short labels when a diagram gets wide.
- A post that belongs to a series is added to `_data/series.yml` at its place; do not hand-write series links in the body.
- A new post you are asked to draft goes in `_drafts/` (no date in the file name) until the maintainer asks to publish it.
- Drafting new posts:
  - Do not reuse a fixed opening (`이번 글에선 ~을 정리한다`) or closing (`다시 한번 정리하자면 ~`) in every post. Start directly with the problem, question, or example, and end on the final point or an open question.
  - Keep tables to at most 1–2 per post, only when comparing or mapping several items. If 2–3 items can be explained in 2–3 sentences, write prose instead.
  - Do not fill a post with book or spec summaries alone. Before drafting, pull 1–2 points of the maintainer's own perspective (why they looked it up, what felt unclear, or where they disagree) from their notes or by asking; never invent personal experience.
  - Vary paragraph length instead of cutting every paragraph to 2–3 sentences. Keep sentence endings consistent with the body (`~한다`), and do not switch bullet lists into noun-style endings (`~함`, `~둠`, `~줌`).
  - Avoid repeating defensive disclaimers or meta-commentary (`2026-12-28 기준이다`, `가상의 회사다`, `표 오른쪽은 내가 해석한 내용이다`). Mention a spec version or reference date once only where it actually matters.

## Korean Prose Review

Every Korean document in this repository is reviewed with the `humanize-ko` skill in `.claude/skills/humanize-ko/SKILL.md` before it is published. Claude Code loads it as a project skill; other agents read that file and follow it.

Scope: any file whose prose is Korean, whatever its kind: posts (`_posts/`, and `_drafts/` when they are moved to `_posts/`), pages (`_pages/`, including about, resume, and `404.md`), portfolio entries, `README.md`, and Korean strings in `_config.yml` and `_data/` (`description`, `author.bio`, menu titles). Out of scope: `AGENTS.md`, `CLAUDE.md`, and the skill file itself, whose wording is rules, not prose.

When: whenever Korean prose is added or changed, before the change is committed for publishing. A draft left in `_drafts/` is reviewed when it is moved to `_posts/`. Typo-only fixes do not need a full review.

- Review the prose only. Leave frontmatter keys, code blocks, commands, paths, links, and image references untouched. Keep all facts and values inside tables unchanged, though a small 2–3 row table that reads better as prose may be unpacked into sentences (per rule 16 of `humanize-ko`).
- Pick the skill's genre by document: posts and portfolio write-ups are blog (keep the author's opinions, hesitation, jokes, and asides, and follow the voice samples in the skill); the resume is a report (noun-ending bullets, numbers instead of adjectives, no invented results); short UI strings get the light mode.
- Review, do not silently rewrite. Show the maintainer the score (original → revised), the main changes (original → revised), and any `출처 확인 필요` flags, and apply the edits only after they agree.
- Passing score: a document is ready to publish only when its revised text scores 45/50 or higher on the skill's 50-point rubric. This bar applies on top of the skill's own procedure: keep revising past the skill's one-extra-pass limit until it is met. The skill's hard rules still win over the score: do not change facts, numbers, names, quotes, the strength of claims, or the author's voice to gain points. If 45 cannot be reached without breaking one of them, stop and report the score and what blocks it instead of forcing it.
- Facts, numbers, dates, names, and quotes must match the original exactly.
- Do not skip the review on your own. If Korean prose goes out without it (the maintainer said to skip it, or it could not run), say so.
- Commit gate (Claude Code only): a `PreToolUse` hook blocks `git commit` while any staged `_posts/*.md` has a changed body or `summary`; fenced code blocks (code, commands, Mermaid diagrams) and other frontmatter are not compared without a recorded pass. After the maintainer agrees to the revised text, record it with `scripts/ko-review-mark.sh <file> <score>` (it stages `.claude/ko-review.json`), then `git add` the post and commit again. Use `skip` instead of a score only for typo-only fixes or when the maintainer says to skip, and say so. Commits made outside Claude Code are not gated, and the other in-scope files above still need the review by hand.
- To change the review rules, edit `.claude/skills/humanize-ko/SKILL.md`. It is a copy of the maintainer's personal skill (MIT); keep its source and license section.

## Working Rules

- Do not delete existing posts unless the task explicitly asks.
- Commit and push only when the maintainer asks. Use a branch and a pull request for layout, config, or workflow changes.
- Never commit secrets (tokens, API keys, `.env`).
- This repository and site are public, and git history keeps deleted text. Do not add phone numbers, home address, date of birth, or ID numbers to the resume or any page; contact info stays at email and public profile links. Warn the maintainer if they ask to add such details.
- Do not change Pages settings, repository settings, or workflow permissions without the maintainer's approval.

## Verification

- Content or layout changes: `bundle exec jekyll build` must finish without errors. The theme's Sass prints many deprecation warnings; they are expected and not errors.
- Images: keep each image on its own line with blank lines around it; an image in the same paragraph as text sits inline next to the text. Image-only paragraphs are centered by `assets/css/main.scss`.
- Visible changes: open the affected page with `./scripts/preview.sh` and check it at a mobile width (~390px) and a desktop width.
- Frontmatter changes: confirm the post appears where expected (home topic map and recent updates, its topic page, `/series/`, tags, `feed.xml`).
- Workflow changes: check action versions, `permissions`, and that pull requests still build without deploying. After a push to `main`, confirm the run succeeded with `gh run list --workflow pages.yml`.

## GitHub Operations

- Use `gh` for issue, PR, and Actions run inspection.
- Do not post public comments unless the maintainer explicitly asks.
- Draft public replies in the same language as the thread.
