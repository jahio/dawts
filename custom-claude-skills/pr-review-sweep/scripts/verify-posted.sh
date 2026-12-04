#!/usr/bin/env bash
# Confirm a review posted under my name, then flag anything that shouldn't be in it:
# wording that hints a tool wrote it, and email addresses. Flags are for a human read:
# a `.claude/` path or a PR about Claude Code is fine.
#
# Usage: verify-posted.sh <pr> <review-id> [scratch-dir]
# Env:   PR_SWEEP_REPO (default Negotiatus/negotiatus)
set -euo pipefail

REPO=${PR_SWEEP_REPO:-Negotiatus/negotiatus}
n=$1
id=$2
OUT=${3:-/tmp/pr-review-$(date +%Y%m%d)}
mkdir -p "$OUT"
text="$OUT/posted-$n-$id.txt"

gh api "repos/$REPO/pulls/$n/reviews/$id" \
  --jq '"review \(.id) by \(.user.login) \(.state) \(.submitted_at) commit=\(.commit_id[0:10])"'
gh pr view "$n" --repo "$REPO" --json state,headRefOid --jq '"PR now \(.state) head=\(.headRefOid[0:10])"'

{
  gh api "repos/$REPO/pulls/$n/reviews/$id" --jq .body
  gh api "repos/$REPO/pulls/$n/reviews/$id/comments" --paginate --jq '.[] | "--- \(.path):\(.line // .original_line)\n\(.body)"'
} > "$text"
echo "inline comments: $(grep -c '^--- ' "$text" || true)   full text: $text"

echo "== wording to check:"
grep -n -i -E 'generated (with|by)|drafted|as an ai|subagent|anthropic|co-authored-by|🤖|(^|[^[:alnum:]./])claude([^[:alnum:]]|$)' "$text" || echo "   none"
echo "== email addresses:"
grep -n -o -E '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "$text" || echo "   none"
