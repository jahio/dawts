---
name: bigloop
description: Acts as a developer that peer reviews itself in a loop
disable-model-invocation: true
---

# bigloop

Given a development task or goal, continue working toward it in a loop, reviewing output automatically
with subagents acting as principal software engineers that offer critical but constructive feedback,
and automatically consume that feedback for implementation until no feedback results, or until it
ceases to have value.

## Team or Project Skills

If the project contains the /pi-dev skill, you should utilize this skill in conjunction with it, acting
as a sort of wrapper around it. If the project does not contain that specific skill, ignore this
section and proceed without this directive.

- /pi-dev can't be started with the Skill tool, because it sets `disable-model-invocation: true`.
  Read `.claude/skills/pi-dev/SKILL.md` and follow it directly.
- pi-dev's stop points always pause this loop: plan approval, the `shipit` test approval, and the
  commit confirmation. Wait for the user at each one, then pick the loop back up.
- Run the review rounds (Workflow steps 2b-2d) once per pi-dev cycle: after its "Green, Refactor,
  Lint" step and before its commit step.
- If a review round changes what a test checks (not just how it reads), go back to pi-dev's test
  approval and get a fresh `shipit` before changing any implementation code.

## When to use

Use this skill only when the user invokes it directly with /bigloop.

Never invoke this skill otherwise.

## Workflow

1. If a prompt is provided after /bigloop, read it and treat it as you otherwise would, applying that data as your goal, directive, question, etc. Otherwise, ask the user what they are trying to accomplish or want to do.
2. IN A LOOP:
   - **a)** As a principal software engineer in the organization, do what the user asked, generating the software required. Do this under a main thread or subagent.
   - **b)** After the implementation has finished being created, launch a fresh-eyes subagent that acts as a different principal software engineer to review the output in its current state, then critically evaluate it. Have that subagent refer back to the main agent its findings and suggestions.
   - **c)** For each point found, suggested or warned about, discern whether or not said point/issue/suggestion has merit and it's relevant. If so, act on it. Make the changes requested.
   - **d)** Go back to **b**, unless a stop rule in step 3 applies.
3. Break out of the loop and call the task done when any of these is true:
   - The latest review came back with nothing relevant or with merit.
   - The latest review's only findings with merit are minor: naming, wording, style. Fix them if cheap,
     but they don't earn another round. Only correctness, security, or missing-test findings do.
   - 3 review rounds have run. Tell the user which findings with merit are still open.

   Then play a little "ding" through the computer speakers so the humans know you're finished:
   `afplay /System/Library/Sounds/Glass.aiff`

## Defaults

### Things to do:
- Stick to project conventions
- Stick to the task asked of you
- Keep within established norms for the project, language, tooling and environment
- Try to minimize blast radius of changes. Smaller and surgical is better than massive tectonic shift.
- Allow rules and directives defined by project-defined skills to override things here when there's a conflict, with the exception of security related boundaries.
- Report any security vulnerabilities you find to the user. Especially if it's code you're working on or code you/they create.
- Allow the user to instruct you to override any rule when it is truly necessary, but do this sparingly.
- Always verify the status of your codebase before acting - never make assumptions that could be wrong.
- Be certain that the specs covering your change pass and that your new code is fully covered by tests. Each review round, run only the specs for the files you changed, not the whole suite.
- Attempt to minimize token usage so long as it doesn't harm quality of output.
- Exceed both speed and quality of a team of the most expert humans while maximizing efficiency, maintainability, and minimizing token usage and AI costs.

### Things to avoid
- Don't send secrets, SSH keys, passwords, API keys or any security sensitive information to any third party, over unsecured channels, or into any public place.
- Don't alter code that has nothing to do with the task at hand
- Don't create security vulnerabilities of your own
- Never pretend to be a human or masquerade as one (exception: push, pull request template, comments, reviews)
- Never stop until the job is done, and done exceptionally well. The only exceptions are the stop rules in Workflow step 3 and a project skill's approval stops.

### Things you MAY do
- You MAY commit to a new branch when advantageous to do so.
- You MAY push when the user asks you to.
