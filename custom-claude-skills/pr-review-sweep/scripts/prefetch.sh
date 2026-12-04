#!/usr/bin/env bash
# Fetch each PR's head into refs/remotes/pr/<N>, and the commit I last reviewed into
# refs/remotes/pr/<N>-at-my-review. Everything happens in one fetch, so parallel review
# agents never race on `git fetch` and never need to check anything out.
# Written for the bash 3.2 that ships with macOS (no associative arrays).
#
# Usage: prefetch.sh <pr> [<pr> ...]   (run inside the repo)
# Env:   PR_SWEEP_REPO (default Negotiatus/negotiatus)
set -euo pipefail

REPO=${PR_SWEEP_REPO:-Negotiatus/negotiatus}
ME=$(gh api user --jq .login)
cd "$(git rev-parse --show-toplevel)"

specs=(master)
with_old=" "
for n in "$@"; do
  specs+=("+pull/$n/head:refs/remotes/pr/$n")
  sha=$(gh api "repos/$REPO/pulls/$n/reviews" --paginate \
    | jq -s -r --arg me "$ME" 'add // [] | [.[] | select(.user.login==$me)] | sort_by(.submitted_at) | last | .commit_id // ""')
  if [[ -n "$sha" ]]; then
    specs+=("$sha:refs/remotes/pr/$n-at-my-review")
    with_old+="$n "
  fi
done

git fetch --quiet origin "${specs[@]}"

for n in "$@"; do
  line="refs/remotes/pr/$n $(git rev-parse --short=10 "refs/remotes/pr/$n")"
  if [[ "$with_old" == *" $n "* ]]; then
    line+="  at-my-review $(git rev-parse --short=10 "refs/remotes/pr/$n-at-my-review")"
  fi
  echo "$line"
done
echo "origin/master $(git rev-parse --short=10 origin/master)"
