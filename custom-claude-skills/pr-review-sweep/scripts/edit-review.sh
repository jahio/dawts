#!/usr/bin/env bash
# Fix wrong text already posted under my name by editing it in place. Editing notifies
# nobody, and GitHub keeps the edit history. The original is saved first, and the edit is
# refused unless the old text matches exactly once.
#
# Usage: edit-review.sh review  <pr> <review-id>  <old-text-file> <new-text-file> [scratch-dir]
#        edit-review.sh comment <pr> <comment-id> <old-text-file> <new-text-file> [scratch-dir]
# Env:   PR_SWEEP_REPO (default Negotiatus/negotiatus)
set -euo pipefail

REPO=${PR_SWEEP_REPO:-Negotiatus/negotiatus}
kind=$1
n=$2
id=$3
old_file=$4
new_file=$5
OUT=${6:-/tmp/pr-review-$(date +%Y%m%d)}
mkdir -p "$OUT"

case "$kind" in
  review)  url="repos/$REPO/pulls/$n/reviews/$id"; method=PUT ;;
  comment) url="repos/$REPO/pulls/comments/$id";   method=PATCH ;;
  *) echo "first argument must be 'review' or 'comment'"; exit 2 ;;
esac

orig="$OUT/$kind-$n-$id-original.md"
fixed="$OUT/$kind-$n-$id-fixed.md"
gh api "$url" --jq .body > "$orig"

ruby -e '
  body, old, new = ARGV.map { |f| File.read(f) }
  old = old.chomp
  new = new.chomp
  count = body.scan(old).size
  abort "old text matched #{count} times; expected exactly 1, so nothing was changed" unless count == 1
  print body.sub(old) { new }
' "$orig" "$old_file" "$new_file" > "$fixed"

diff "$orig" "$fixed" || true
gh api -X "$method" "$url" -F body=@"$fixed" --jq '"updated \(.id) \(.html_url)"'
echo "original saved at $orig"
