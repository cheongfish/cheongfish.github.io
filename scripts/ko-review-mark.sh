#!/usr/bin/env bash
# Record a humanize-ko review result for a post's current prose (summary + body),
# for scripts/ko-review-gate.sh. Usage: scripts/ko-review-mark.sh <file> <score|skip>
# Keeps one entry per post in .claude/ko-review.json (committed) and stages that file.
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 <file> <score|skip>" >&2; exit 1; }
f=$1 score=$2
[[ "$score" =~ ^([0-9]+|skip)$ ]] || { echo "score must be a number or skip" >&2; exit 1; }
cd "$(git rev-parse --show-toplevel)"
[ -f "$f" ] || { echo "no such file: $f" >&2; exit 1; }
record=.claude/ko-review.json
body=$(awk -f scripts/ko-review-prose.awk <"$f")
hash=$(printf '%s' "$body" | sha256sum | cut -d' ' -f1)
[ -f "$record" ] || echo '{}' >"$record"
if [ "$score" = skip ]; then sj='"skip"'; else sj=$score; fi
tmp=$(mktemp)
jq -S --arg f "$f" --arg h "$hash" --argjson s "$sj" --arg t "$(date -Iseconds)" \
  '.[$f] = {hash: $h, score: $s, reviewed_at: $t}' "$record" >"$tmp" && mv "$tmp" "$record"
git add "$record"
[ "$score" = skip ] || [ "$score" -ge 45 ] || echo "warning: $score < 45, the commit gate will still block $f" >&2
