#!/usr/bin/env bash
# List open PRs that may need my review, highest priority first.
#
# A PR is listed when it's open, not a draft, not mine, and either the team's review
# request is still pending or I've reviewed it before. The team is auto-requested on
# almost every PR, and GitHub drops that request once a team member reviews, so only a
# still-pending request means "nobody on the team has looked yet".
#
# Usage: scan.sh [scratch-dir]
# Env:   PR_SWEEP_REPO (default Negotiatus/negotiatus), PR_SWEEP_TEAM (default p-i-pod)
# Output (tab-separated): number, author, size, why, created, title, url
set -euo pipefail

REPO=${PR_SWEEP_REPO:-Negotiatus/negotiatus}
TEAM=${PR_SWEEP_TEAM:-p-i-pod}
OUT=${1:-/tmp/pr-review-$(date +%Y%m%d)}
mkdir -p "$OUT"

ME=$(gh api user --jq .login)

gh pr list --repo "$REPO" --state open --limit 500 \
  --json number,title,author,isDraft,reviewRequests,createdAt,additions,deletions,changedFiles,url \
  > "$OUT/open.json"

reviewed=$(gh search prs --repo "$REPO" --state open --reviewed-by "$ME" --limit 200 \
  --json number --jq '[.[].number]')
direct=$(gh search prs --repo "$REPO" --state open --review-requested "$ME" --limit 200 \
  --json number --jq '[.[].number]')

echo "# $(date -u +%FT%TZ) repo=$REPO team=$TEAM me=$ME open=$(jq length "$OUT/open.json")"

# Team requests come back as "Org/slug" or "slug" depending on the gh version, so match
# the slug at the end of either form.
jq -r --arg me "$ME" --arg team "$TEAM" --argjson reviewed "$reviewed" --argjson direct "$direct" '
  [ .[]
    | select(.isDraft | not)
    | select(.author.login != $me)
    | . as $p
    | ([.reviewRequests[]? | (.slug // .name // .login // "")]
        | any(test("(^|/)" + $team + "$"))) as $team_pending
    | ($reviewed | index($p.number) != null) as $mine
    | ($direct | index($p.number) != null) as $asked_me
    | select($team_pending or $mine)
    | . + {
        why: ([ (if $team_pending then "team-pending" else empty end),
                (if $mine then "reviewed-before" else empty end),
                (if $asked_me then "requested-me" else empty end) ] | join(",")),
        prio: (if (.title | test("🔥|:fire:")) then 0 elif (.title | test("🍎|:apple:|:green_apple:")) then 2 else 1 end)
      }
  ]
  | sort_by(.prio, .number)
  | .[]
  | [ .number, .author.login, "+\(.additions)/-\(.deletions) files=\(.changedFiles)",
      .why, .createdAt[0:16], .title, .url ]
  | @tsv' "$OUT/open.json"
