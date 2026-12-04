#!/usr/bin/env bash
# Approve PRs, but only when each is still open and its head is still the commit that
# was checked. A push after the check means nobody has looked at the new code.
#
# Usage: approve.sh <pr>:<checked-head-sha-or-prefix> [...]
# Env:   PR_SWEEP_REPO (default Negotiatus/negotiatus)
set -uo pipefail

REPO=${PR_SWEEP_REPO:-Negotiatus/negotiatus}
ME=$(gh api user --jq .login)
status=0

for arg in "$@"; do
  n=${arg%%:*}
  want=${arg#*:}
  if [[ "$n" == "$arg" || -z "$want" ]]; then
    echo "#$arg: expected <pr>:<sha>; skipping"; status=1; continue
  fi
  now=$(gh pr view "$n" --repo "$REPO" --json state,headRefOid --jq '"\(.state) \(.headRefOid)"')
  echo "#$n now: $now"
  if [[ "$now" == "OPEN $want"* ]]; then
    gh pr review "$n" --repo "$REPO" --approve
    gh api "repos/$REPO/pulls/$n/reviews" --paginate \
      | jq -s -r --arg me "$ME" --arg n "$n" 'add | [.[] | select(.user.login==$me)] | sort_by(.submitted_at) | last | "#\($n) \(.state) \(.submitted_at) commit=\(.commit_id[0:10]) \(.html_url)"'
  else
    echo "#$n: head moved or PR not open; NOT approving"; status=1
  fi
done
exit $status
