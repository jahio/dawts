#!/usr/bin/env bash
# For each PR, show what happened since my last review, so it can be classed as new,
# unchanged, answered, dismissed, changed or closed. The class printed is a hint.
# Read the lines under it before deciding.
#
# Usage: since.sh <pr> [<pr> ...]
# Env:   PR_SWEEP_REPO (default Negotiatus/negotiatus)
set -euo pipefail

REPO=${PR_SWEEP_REPO:-Negotiatus/negotiatus}
OWNER=${REPO%%/*}
NAME=${REPO#*/}
ME=$(gh api user --jq .login)

for n in "$@"; do
  info=$(gh pr view "$n" --repo "$REPO" --json state,headRefOid,reviewDecision,author,title \
    --jq '"\(.state)\t\(.headRefOid)\t\(.reviewDecision)\t\(.author.login)\t\(.title)"')
  IFS=$'\t' read -r state head decision author title <<<"$info"

  reviews=$(gh api "repos/$REPO/pulls/$n/reviews" --paginate | jq -s 'add // []')
  last=$(jq -r --arg me "$ME" '[.[] | select(.user.login==$me) | .submitted_at] | max // ""' <<<"$reviews")
  last_commit=$(jq -r --arg me "$ME" '[.[] | select(.user.login==$me)] | sort_by(.submitted_at) | last | .commit_id // ""' <<<"$reviews")
  my_verdict=$(jq -r --arg me "$ME" '[.[] | select(.user.login==$me and .state!="COMMENTED")] | sort_by(.submitted_at) | last | .state // "-"' <<<"$reviews")

  echo "=== #$n $state head=${head:0:10} decision=$decision author=$author"
  echo "    $title"

  if [[ "$state" != "OPEN" ]]; then echo "    class: closed"; continue; fi
  if [[ -z "$last" ]]; then echo "    class: new"; continue; fi

  echo "    my last review: $last on ${last_commit:0:10} (latest verdict: $my_verdict)"

  commits=$(gh api "repos/$REPO/pulls/$n/commits" --paginate \
    | jq -s -r --arg t "$last" 'add | .[] | select(.commit.committer.date > $t) | "    commit \(.sha[0:10]) \(.commit.committer.date) \(.commit.message | split("\n")[0])"')
  line_comments=$(gh api "repos/$REPO/pulls/$n/comments" --paginate \
    | jq -s -r --arg t "$last" --arg me "$ME" 'add | .[] | select(.created_at > $t and .user.login != $me) | "    line-comment \(.user.login) \(.created_at) \(.path)"')
  convo=$(gh api "repos/$REPO/issues/$n/comments" --paginate \
    | jq -s -r --arg t "$last" --arg me "$ME" 'add | .[] | select(.created_at > $t and .user.login != $me) | "    convo \(.user.login) \(.created_at)"')
  # Bot reviews (Copilot, Wiz) are listed but never count as a change on their own.
  others=$(jq -r --arg t "$last" --arg me "$ME" '.[] | select(.submitted_at > $t and .user.login != $me and (.user.login | endswith("[bot]") | not)) | "    review \(.user.login) \(.state) \(.submitted_at)"' <<<"$reviews")

  # A thread of mine counts as answered once it's resolved or someone else has replied
  # after my last comment in it.
  threads=$(gh api graphql -f query="query { repository(owner:\"$OWNER\", name:\"$NAME\") { pullRequest(number:$n) { reviewThreads(first:100) { nodes { isResolved path comments(first:100) { nodes { author { login } createdAt } } } } } } }" \
    | jq -r --arg me "$ME" '
        [ .data.repository.pullRequest.reviewThreads.nodes[]
          | select(.comments.nodes[0].author.login == $me)
          | (.comments.nodes | map(select(.author.login == $me)) | last | .createdAt) as $mine
          | { resolved: .isResolved,
              answered: (.isResolved or (.comments.nodes | any(.author.login != $me and .createdAt > $mine))) } ]
        | "\(length) \(map(select(.resolved)) | length) \(map(select(.answered)) | length)"')
  read -r t_total t_resolved t_answered <<<"$threads"
  echo "    my threads: $t_total total, $t_resolved resolved, $t_answered answered"

  [[ -n "$commits" ]] && echo "$commits"
  [[ -n "$line_comments" ]] && echo "$line_comments"
  [[ -n "$convo" ]] && echo "$convo"
  [[ -n "$others" ]] && echo "$others"

  if [[ -z "$commits$line_comments$convo$others" ]]; then
    echo "    class: unchanged"
  elif [[ -z "$commits$line_comments$convo" ]]; then
    echo "    class: unchanged (only other people's reviews since; read them in case they raise something)"
  elif [[ "$my_verdict" == "DISMISSED" ]]; then
    echo "    class: dismissed (my approval was dismissed; check how big the new commits are)"
  elif [[ "$t_total" -gt 0 && "$t_answered" -eq "$t_total" ]]; then
    echo "    class: answered (every thread of mine is resolved or replied to; check the delta)"
  else
    echo "    class: changed"
  fi
done
