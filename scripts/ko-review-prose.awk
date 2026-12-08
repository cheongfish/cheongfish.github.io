# Prose that the Korean review covers: the frontmatter `summary` block and the body
# after the frontmatter, without fenced code blocks (diagrams, code, commands are out
# of the review's scope). Shared by ko-review-gate.sh and ko-review-mark.sh.
NR == 1 && /^---$/ { fm = 1; next }
fm && /^---$/ { fm = 0; next }
fm {
  if (/^summary:/) { sum = 1; print; next }
  if (sum && /^[ \t-]/) { print; next }
  sum = 0; next
}
/^[ \t]*(```|~~~)/ { code = !code; next }
!code { print }
