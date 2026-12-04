---
name: pr-review-sweep
description: >-
  Find open PRs that need my review (the p-i-pod team's request is still pending, or I
  reviewed them before), review each one in parallel with a reviewer subagent plus a
  fresh-eyes critic of that review, and post comment-only reviews under my GitHub
  account. Also reviews specific PRs given by number or URL. Use when the user says
  "PR review sweep", "scan for PRs", "review open PRs", "run the PR reviews again", or
  pastes PR links to review.
disable-model-invocation: true
---

# PR Review Sweep

Scan for PRs that need my review, review them in parallel, post comment-only reviews
in my voice, and keep a progress table on screen the whole time. Every `scripts/` and
`references/` path below is relative to this skill's own folder.

## Arguments

- **none**: scan, show the plan, and wait for my OK before reviewing.
- **`go`**: scan and start reviewing without waiting.
- **PR numbers or URLs**: skip the scan and review just those, without waiting.
  Several PRs given one after another in a session queue up; the user may reorder or
  drop them ("strike 17765") at any time.

## Hard rules

- **Comment-only.** Post reviews with event `COMMENT`. Approve only when the user says
  so in this conversation, per PR, and only with `scripts/approve.sh` (it refuses if the
  head moved since the check). Never `REQUEST_CHANGES`, never request reviewers, never
  resolve threads.
- **My voice, nothing else.** Reviews go out under my account. Never mention Claude, AI,
  agents or tools, and add no footer. Claim only what was actually done ("I ran the
  tests" only if a test really ran). See `references/voice.md`.
- **Never touch the working tree.** No checkout, switch, stash, reset or commit in the
  repo. Read PR code through the refs `scripts/prefetch.sh` creates. If `git status`
  shows changes, they're mine; leave them alone and don't mention them unless they
  appeared mid-session (then say so once).
- **Read-only agents.** No rspec, rails, rake, yarn, jest, docker, or anything touching a
  database. A skill PR's own shell tests may run only if fully offline, from copies
  extracted to the scratch dir. Never call Slack, Stripe, Sentry, Jira writes, or any
  service except read-only `gh api` and public docs.
- **No secrets or personal info** in any review: no customer emails, names, tokens.
- **Agent cap: about 12 at once**, counting reviewers, critics and helpers. Budget
  helpers only for big PRs (roughly 1500+ changed lines); stagger the rest.
- **Shell:** my login shell is pwsh, and the Bash tool here runs zsh. Put loops and
  anything clever in a bash script under the scratch dir (see Gotchas).

## Step 1: Set up

```bash
SCRATCH=/tmp/pr-review-$(date +%Y%m%d)   # scratch dir for everything this run writes
git status --short --branch               # note it; never act on it
bash .claude/scripts/adr-context.sh > "$SCRATCH/adr-index.md"   # once, here only
```

Run the ADR script once in the main thread. Reviewers read single ADRs with
`git -C ~/code/architecture-decisions show origin/main:<path>` and must not run the
fetch scripts, because parallel fetches in that clone collide.

## Step 2: Scan (skip when PRs were given)

```bash
scripts/scan.sh "$SCRATCH"
```

It lists open, non-draft PRs not authored by me where the team's review request is
**still pending** or I've reviewed before. 🔥 sorts first and 🍎 last, whether the
title uses the emoji or the `:fire:` / `:apple:` text codes. Why "pending": the team is
auto-requested on nearly every PR through CODEOWNERS, and GitHub drops the team request
once a member reviews. Filtering on request history pulls in almost everything.

That also means a PR drops off "team-pending" the moment one of these reviews posts. It
comes back as "reviewed-before" once GitHub's search catches up, which can take a few
minutes. Leave out PRs the user said they'll handle themselves this session.

## Step 3: Classify each candidate

```bash
scripts/since.sh <pr> [<pr> ...]
```

| What `since.sh` shows | Class | What to do |
|---|---|---|
| No review from me | **new** | Full review |
| Merged or closed | **closed** | Drop it; mention it in the report |
| Nothing new since my last review | **unchanged** | Skip |
| My threads all answered or resolved, small delta | **answered** | Quick check yourself (read the delta and replies). Clean → **to be approved** |
| My approval dismissed by a small push | **dismissed** | Quick check yourself. Clean → **to be approved** |
| Real new commits or replies | **changed** | Delta review against my last-reviewed commit |

## Step 4: Show the plan (skip with `go` or given PRs)

Table: PR (linked), author, topic, size, status, plan. Then the skip list with reasons,
and the fan-out (agent count, all in-process with no PIDs). Wait for my OK or edits.

## Step 5: Prefetch refs

```bash
scripts/prefetch.sh <pr> [<pr> ...]
```

It makes `refs/remotes/pr/<N>` for each head and `refs/remotes/pr/<N>-at-my-review` for
my last-reviewed commit, in one fetch so agents never race on `git fetch`.

## Step 6: Fan out

One background `general-purpose` reviewer per PR, with the prompt built from
`references/reviewer-brief.md`. Fill every `{{...}}` field. The PR-specific parts matter
most:
- what the area is,
- the risks to look at hardest (money and ledger, permissions, external writes, personal
  info, hooks or scripts that run on every machine),
- existing reviews to avoid repeating,
- for a delta review, my earlier review text and what changed since.

Launch independent reviewers in one message. When a PR waits in the queue for a free
slot, run `scripts/since.sh <pr>` again right before launching it. I may have reviewed
or approved it myself in the meantime, or it may have merged. Right after launching,
show the progress table:

| # | PR | Author | Work | Agents | Status |
|---|----|--------|------|--------|--------|

Write "(in-process, no PID)" for agents. Update the table each time one reports.

## Step 7: When each reviewer reports

1. If it posted: `scripts/verify-posted.sh <pr> <review-id>`. It checks the review
   exists on the right commit and flags AI wording or email addresses. Read the flagged
   lines yourself: a `.claude/` path or a PR about Claude Code is fine.
2. Spot-check what would hurt most if wrong: the main finding, any security claim, and
   any claim resting on outside docs (look in the agent's saved doc copies, or at the
   code yourself).
3. **Merged mid-review:** the reviewer holds the post. Ask me: post only the key point,
   post all of it reworded for a merged PR, file a follow-up ticket, or drop it.
4. Update the table.

## Step 8: Final report

Run `scripts/scan.sh` once more first. PRs get marked ready while reviews run, and a 🔥
one shouldn't wait for the next sweep. Queue anything new ahead of the remaining work by
priority, and say so.

Keep it terse, in this order:
- progress table
- **Reviews posted**: link, then one line per comment
- **To be approved**
- **Waiting** (e.g. on test-plan output)
- **Skipped**, with reasons
- security notes, including unverified ones, labeled as unverified
- **Left behind**: refs and their cleanup command, scratch files, and processes and ports
  (normally none)

Refs cleanup command to quote:
`git for-each-ref --format='%(refname)' refs/remotes/pr | xargs -n1 git update-ref -d`

## Fixing a wrong fact already posted under my name

Edit in place, which notifies nobody. GitHub keeps the edit history.

```bash
scripts/edit-review.sh review <pr> <review-id> <old-text-file> <new-text-file>
scripts/edit-review.sh comment <pr> <comment-id> <old-text-file> <new-text-file>
```

It saves the original first and refuses unless the old text matches exactly once. On a
merged PR, fix wrong facts only. Start no new activity there unless I ask.

## Gotchas

- **zsh variable modifiers:** zsh reads `$VAR:r`, `$VAR:c` and similar as modifiers.
  Write `${VAR}:refs/...`, or use a bash script.
- **zsh word splitting:** zsh doesn't split `set -- $pair` or unquoted `$list` into
  words. Loops over "pr:sha" pairs belong in a bash script.
- **zsh globs:** an unmatched glob like `refs/remotes/pr/17739*` is an error in zsh.
  Use `git for-each-ref 'refs/remotes/pr/'`.
- **Rebased PRs:** a diff from old head to new head drags in master. Compare the two
  patch series with
  `git range-diff $(git merge-base origin/master OLD)..OLD $(git merge-base origin/master NEW)..NEW`.
- **The PR body as it stood when I reviewed:** it may differ from today's. Pull the edit
  history with GraphQL `pullRequest.userContentEdits { editedAt diff }`.
- **Fast merges:** PRs here merge fast. Re-check state and head right before posting
  and before approving.
- **Overlapping reviews:** other reviewers, and my own hand-written comments, land while
  agents work. The brief has them re-read the threads right before posting.
- **Atlassian notices:** the Atlassian MCP may print a deprecation notice. Relay it once
  per run, not per agent.
