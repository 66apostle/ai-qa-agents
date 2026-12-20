---
name: review-tests
description: Reviews test code in the Playwright or Mocha test repo against that repo's own review checklist and conventions, like a senior reviewer on the team. Reports findings; fixes only mechanical ones when asked. Use for "/review-tests", "review my test branch", "review these specs", "check this PR's tests".
argument-hint: [--target=ui-playwright|api-mocha] [TICKET-ID] [--base=main] [--files=a,b] [--fix]
---

# Review Tests

Phase 3.5 of the pipeline, also usable alone on any branch or file set. Read
`../../shared/cowork-environment.md` first (§1 workspace, §3 Atlassian for the PR diff, §6
target repos).

## Arguments

- `--target=<key>` — from `targets.json`. If omitted: a ticket ID resolves through its report;
  otherwise use whichever connected target repo has uncommitted changes; if both or neither,
  ask.
- `TICKET-ID` — loads the Test Cases section of `<workspace>/output/<ID>-test-prep.md` (highest
  `.vN` if several; say which) for the coverage-vs-intent check. Strip any trailing
  `(Qase: <CODE>-<id>)` token from case titles before matching. It also loads the same context
  `/qa-flow` uses for the review: the corpus's Testing Notes and Code change & regression
  surface sections, and the PR diff (step 3).
- `--base=<branch>` — default `main`. Ignored when the working tree has uncommitted changes.
- `--files=a,b` — review exactly these files.
- `--fix` — apply only mechanical, unambiguous fixes. Without it, edit nothing.

## Steps

1. Resolve the target and connect its repo folder.
2. Scope: uncommitted changes if any, else `git diff <base>...HEAD`. Empty scope → say so and
   stop.
3. With a ticket ID, collect the context (as `/qa-flow` Phase 3, steps 1–3): from the latest
   report, verbatim, the Test Cases, Testing Notes (with "Before the fix" baselines) and Code
   change & regression surface sections; and, in real mode, the PR diff for the PR in the Code
   change section via `getBitbucketRepoPullRequestDiff` (environment §3), read-only — on a
   large diff keep the file list plus the hunks for files the cases or Testing Notes touch.
   No ticket, no report, demo mode, no PR or an unreadable diff → "none" for that part, and
   say why.
4. Read `../../shared/agents/test-reviewer.md` and follow it on that scope, with the context
   from step 3.
5. Present the report grouped by the checklist's sections. Do not soften it. If the baseline
   checks did not run because the context was "none", say so.
6. With `--fix`: apply only the mechanical fixes, then run the target's lint/format/type-check
   and `runSpec` (environment §6.4 for run failures). Report what changed and what was left.

## Rules

Never weaken a test to resolve a finding. Never commit or push. Touch only files in the scope.
An empty finding list is a good result — say so plainly.
