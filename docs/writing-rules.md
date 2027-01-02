# Writing Rules

Rules for posts in `_posts/` and `_drafts/`. `AGENTS.md` holds the rest: where drafts go, what to preserve in existing posts, and the Korean prose review.

## All Posts

- Posts are named `_posts/YYYY-MM-DD-{slug}.md`; the slug is lowercase English words joined by hyphens.
- Posts are written in Korean.
- Required frontmatter: `title`. `date` comes from the file name and `layout: single` from `_config.yml` defaults. `categories` holds one or more sub-menu ids from `_data/menu.yml` and exactly one nature id (e.g. `[data-lakehouse, concept]`); a post whose sub-menu id is not in `menu.yml` shows up in no topic. Add a new sub-menu or topic to `menu.yml` first (ask the maintainer before inventing a topic). Categories do not affect the URL. Also use `tags`. Optional: `excerpt`, `summary` (a list of short sentences drawn as a 요약 box before the body by `_includes/post-summary.html`; only what the body says), `toc: false`, `header` images.
- Preserve the author's voice: do not turn casual Korean into formal prose, do not add emoji, and do not append summaries or closing remarks nobody asked for. The `## 마무리` section (see Closing Section) is the one exception.
- Headings (`##`, `###`) in posts read like a tech blog's table of contents:
  - Name the topic and the technical term, so the TOC alone shows what a section covers (`## Checkpoint와 Replay를 이용한 작업 재개`, not `## 저장과 재개`). Promise only what the section says; no hype.
  - End Korean headings on a noun, the first heading of a post included (`## 병렬 호출의 사용 기준`, `## 품질 체계의 필요성`). No sentences or questions (`~다`, `~까`, `~나`), no `~하기`, and no `~할 때` or `~것`. Short English headings are fine.
  - No colon followed by an explanation (`## 가용성: 30초 안에 복구`), and no label prefix (`예:`, `사례:`, `실습:`). Drop the explanation or make it a `###` under the heading. A colon inside an identifier (`externalTrafficPolicy:local`) is fine.
  - There is no limit on the number of `##` or `###`. Merge neighboring sections on one topic, and introduce a concept where the post first needs it instead of collecting background sections up front. Skip a `###` when the text reads as one flow.
  - No heading directly under another heading: put one or two sentences between a `##` and its first `###` that say what ties the parts together or sets them apart. Do not list or announce the parts. If there is nothing to say, drop the `###`.
  - Changing a heading changes its anchor: search `_posts/`, `_drafts/`, `_pages/` and `_data/` for links to the old one first.
- Table column headers are short Korean nouns or noun phrases (`확인 내용`, `잘못된 예`, `선택 주체`), or the technical term itself:
  - No sentences, questions, or clauses that trail off (`무엇을 보나`, `이렇게 쓰면`), and no colon explanations.
  - Prefer a concrete noun over `~것`, `~일`, `~쪽` (`격리 대상`, not `격리하는 것`). A clear modifier + noun is fine (`좋아지는 품질`).
  - Row labels in the first column of a comparison table (empty first header) follow the same rule (`저장 대상`, not `저장하는 것`). Other cells may be sentences.
- Diagrams: write them as ```` ```mermaid ```` blocks, not ASCII art. `assets/js/mermaid-init.js` (loaded by `_includes/scripts.html` only on pages that have one) renders them at natural size in the site colors; wide ones scroll sideways on mobile, so prefer `flowchart TB` or short labels when a diagram gets wide.
- A post that belongs to a series is added to `_data/series.yml` at its place; do not hand-write series links in the body.
- Drafting new posts and revising existing ones:
  - Do not reuse a fixed opening (`이번 글에선 ~을 정리한다`) or closing (`다시 한번 정리하자면 ~`) in every post. Start directly with the problem, question, or example (see Opening), and end with a `## 마무리` section (see Closing Section).
  - Use at most 4 tables per post, whatever its nature, and only when comparing or mapping several items. If 2–3 items can be explained in 2–3 sentences, write prose instead.
  - Do not fill a post with book or spec summaries alone. Before drafting, pull 1–2 points of the maintainer's own perspective (why they looked it up, what felt unclear, or where they disagree) from their notes or by asking; never invent personal experience.
  - Vary paragraph length instead of cutting every paragraph to 2–3 sentences. Keep sentence endings consistent with the body (`~한다`), and do not switch bullet lists into noun-style endings (`~함`, `~둠`, `~줌`).
  - Avoid repeating defensive disclaimers or meta-commentary (`2026-12-28 기준이다`, `가상의 회사다`, `표 오른쪽은 내가 해석한 내용이다`). Mention a spec version or reference date once only where it actually matters. In experience posts, measurement conditions, limits on comparing results, and notation definitions are not disclaimers: state each once.

## Sentence and Paragraph Structure

For every post, new or existing, of every nature. Keep the `~다` ending; these rules shape how sentences connect, not the tone.

- Build a paragraph as one line of reasoning, usually 3 to 5 sentences: situation, problem, response, result. Not every paragraph needs all four.
- Show how sentences relate with a connective where the logic turns (`하지만`, `그래서`, `반면`, `다만`). Do not open consecutive sentences with one.
- Put the purpose before the action (`~하려고 ~했다`) and the reason right after the claim (`~때문이다`).
- After a number, say what it means in the same or the next sentence.
- Explain how something works in the present tense; tell what was done in the past tense, with the person who did it as the subject.
- When a section leads to the next, end it on the problem the next one answers. Do not announce it (`다음으로 ~를 알아보자`), and phrase it as a question at most once per post.
- Bold a whole concluding sentence, at most one per `##` section, not scattered keywords.

## Opening

Every post opens with a short intro that ends on a teaser: the reason to keep reading. The 요약 box says what the post covers; the opening says what problem it leaves the reader with, and the body answers it.

- Place: right under the 요약 box, as the first `##` of the post.
- Heading: written for this post, naming the problem or odd situation its opening describes (`## Running인데 요청을 받지 못하는 pod`), not the answer. Like other headings it ends on a noun, with no question, sentence, or hype. No title that would fit any post (`들어가며`, `Intro`, `문제 제기`), and no repeated frame within a series.
- The opening heading is exempt, like `## 마무리`, from the rule that headings name the topic. If the next `##` names the same problem, merge the two or change one.
- Length: 2 to 3 short paragraphs, the teaser included. The teaser is the last one, 2 to 3 sentences.
- Order: the problem, question, or example first; then, only if needed, why the author looked into it or the source the post follows; then the teaser.
- Teaser: name one or two concrete situations from the body that go wrong or are hard to decide, and stop before the answer (`파일이 절반만 저장됐을 때 다음 단계가 시작되면`, not `중요한 내용을 다룬다`). At most one question, which counts toward the one-per-post limit above.
- The body must answer everything the teaser raises. `## 마무리` answers the opening problem in different words.
- Do not list the sections or announce the post (`이 글에서는 ~를 순서대로 알아본다`), and no hype (`놀라운`, `꼭 알아야 할`).
- `summary` sentences state the topic and the result, but do not spell out the exact answer the teaser holds back.
- Vary the shape between posts; do not reuse one sentence frame across a series.
- Skip the teaser for short notice posts such as a course introduction.
- Existing posts get one only when the maintainer asks. Show the draft first; adding it changes the body, so the Korean prose review in `AGENTS.md` applies.

## Closing Section

Every post ends with a `## 마무리` section, placed right before `# Reference` (or the `---` above it), or last when there is no Reference. The 요약 box says what the post covers; the closing says what the reader should take from it. The two may overlap in content, but not in wording.

- Heading: always `## 마무리`. It is exempt from the rule that headings name the topic.
- Length: 3 to 5 sentences in one or two paragraphs. No tables, diagrams, or `###`. A list is allowed only for 2 to 3 questions the reader can check their own case with; it does not count toward the sentences.
- First sentence: answer the problem, question, or example the post opened with. Do not start with `지금까지 ~를 알아보았다` or `정리하자면`.
- Middle: connect the one or two points that matter most. Do not copy `summary` sentences or walk through the sections in order.
- End, by kind of post:
  - Concept and study posts: a criterion for choosing, when to apply it, a limit that remains, or the check questions above.
  - Experience posts: the result and the specific problems that remain.
  - A later part of a series may be mentioned only if it is already published.
- Only what the body says, with the same strength of claim. No new facts, no invented experience or feelings, and no greetings (`도움이 되길 바란다`, `읽어 주셔서 감사합니다`).
- Vary the shape between posts; do not reuse one sentence frame across a series.
- If the last section or its last sentence is already the conclusion, move it into `## 마무리` instead of saying it twice.
- Skip it for short notice posts such as a course introduction.
- Existing posts get one only when the maintainer asks. Show the draft first; adding it changes the body, so the Korean prose review in `AGENTS.md` applies.

## Concept and Study Posts

For posts with the nature `concept` or `study`, in addition to the rules above:

- Gather material in this order. For a post based on a course, read both the maintainer's vault note and the lecture transcript: the note is a summary and can miss explanations or examples. When revising a published post, check it against these rules first and list what is missing. Search the web only for gaps the note and the transcript do not fill, not to add links.
- Show how the core mechanism works at least once, with whichever fits best: code, configuration, a table schema, a request or message example, or a worked calculation. A diagram of the components alone does not count. Keep it to the lines the explanation needs.
- Do not stop at "set it appropriately" or "as much as the backend can handle". Say what to measure or compare to decide, and add a short worked example when the answer is a number. Mark assumed values as assumptions once.
- When comparing alternatives, say under which conditions each one fits, not only their pros and cons.
- When recommending a technique, name what it leaves unsolved and how that is usually handled.
- Check product behavior, defaults, and version-specific claims against official documentation. List the sources the post relies on under `# Reference`; never add one that was not read.
- If a topic does not fit at this depth in one post, narrow the scope or propose splitting the post. Do not list names without explaining them.

## Experience Posts

For posts with the nature `troubleshooting` or `dev-log`, in addition to the rules above:

- Before drafting, collect from the maintainer's notes or by asking: the goal, the environment, what was tried, the measured results, and what is still open. Mark missing items `TODO`; never invent a number, a failed attempt, or a cause.
- Follow the order of the investigation: problem and goal, setup, observation, hypotheses, cause, decision, result. This is a checklist, not a fixed set of headings.
- Keep the wrong turns that changed the direction. For each rejected hypothesis, give the evidence that ruled it out. If an earlier judgment changed, say what changed it.
- State the conditions needed to read a result (version, scale, load, data) once, near the result. Across runs, say what changed and what stayed the same. If runs are not comparable, say so.
- For a design decision, name the alternatives considered and why each was not chosen.
- Separate what was measured from what is inferred, and what is fixed from what is only planned.
- Do not publish internal figures, hostnames, or customer data. Use relative values (`N`, `1.5N`) and define the notation once.
- Every chart or screenshot gets a one-line caption saying what to read from it.
- In `## 마무리`, name the specific problems that remain, if any. Do not promise a next post.
