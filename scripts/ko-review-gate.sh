#!/usr/bin/env bash
# Claude Code PreToolUse hook (Bash): before `git commit`, require a passing
# humanize-ko review (45/50 or higher) for every staged _posts/*.md whose prose
# (frontmatter `summary` + body) changed. Other frontmatter changes pass.
# Passes are recorded by scripts/ko-review-mark.sh in .claude/ko-review.json (committed).
set -euo pipefail

cmd=$(jq -r '.tool_input.command // empty')
grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+commit\b' <<<"$cmd" || exit 0

root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$root"
record=.claude/ko-review.json

# Print the reviewed prose of a markdown blob: the frontmatter `summary` list and the body.
body() { awk -f "$root/scripts/ko-review-prose.awk"; }

# With -a/--all, unstaged tracked changes are committed too; check the work tree then.
all=0
grep -Eq '(^|[[:space:]])(-a|--all|-[a-zA-Z]*a[a-zA-Z]*)([[:space:]]|$)' <<<"$cmd" && all=1

if [ "$all" = 1 ]; then
  files=$(git diff HEAD --name-only --diff-filter=ACMR -- '_posts/*.md' 2>/dev/null || true)
else
  files=$(git diff --cached --name-only --diff-filter=ACMR -- '_posts/*.md')
fi
[ -n "$files" ] || exit 0

missing=()
while IFS= read -r f; do
  if [ "$all" = 1 ]; then new=$(body <"$f"); else new=$(git show ":$f" | body); fi
  old=$(git show "HEAD:$f" 2>/dev/null | body || true)
  [ "$new" = "$old" ] && continue
  hash=$(printf '%s' "$new" | sha256sum | cut -d' ' -f1)
  if ! { [ -f "$record" ] && jq -e --arg f "$f" --arg h "$hash" \
      '.[$f] | select(. != null and .hash == $h and (.score == "skip" or (.score | type == "number" and . >= 45)))' "$record" >/dev/null; }; then
    missing+=("$f")
  fi
done <<<"$files"

[ ${#missing[@]} -eq 0 ] && exit 0

{
  echo "커밋 차단: 아래 _posts 글의 본문이나 summary가 바뀌었는데 humanize-ko 검수 통과 기록(45/50 이상)이 없습니다."
  printf '  - %s\n' "${missing[@]}"
  echo "AGENTS.md의 Korean Prose Review 절차대로 humanize-ko 스킬로 검수하고, 점수와 주요 변경을 메인테이너에게 보여 동의를 받아 반영한 뒤"
  echo "  scripts/ko-review-mark.sh <파일> <수정 후 점수>"
  echo "로 기록(.claude/ko-review.json이 자동으로 stage됨)하고 글도 git add 한 뒤 다시 커밋하세요. 오타 수정뿐이거나 메인테이너가 검수를 건너뛰라고 한 경우에만 점수 대신 skip을 쓰고, 그 사실을 알리세요."
} >&2
exit 2
