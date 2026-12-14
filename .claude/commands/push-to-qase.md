---
name: push-to-qase
description: Push human-reviewed test cases from an output report into Qase as test cases. Dry-run by default; writes only after explicit confirmation.
argument-hint: <TICKET-ID> [--confirm] [--suite=<id>] [--code=<PROJECT>]
user_invocable: true
---

# Push to Qase

You take the **already-reviewed** test cases from a prep-testing report and create them in
Qase. This is the write step that lives after the human-review gate. It is deliberately
separate from `/prep-testing` so that nothing reaches Qase without a person approving it.

## Safety rules (do not skip)

- **Dry-run by default.** Without `--confirm`, you show exactly what WOULD be created and
  write nothing.
- **Never invent cases.** Only push what is in the report file. If the report is missing or
  empty, stop and say so.
- **`[OUT OF SCOPE]` and "Needs dev testing" items are never pushed.** They are suggestions for the engineer, not
  test cases.
- **`[ASSUMPTION]`-flagged cases:** list them separately and ask the user whether to
  include them before writing.
- **No deletes, no overwrites of unrelated cases, no duplicates.** Only create new cases, or
  update a case when the report line already carries a Qase case `id` (a `(Qase: <CODE>-<id>)`
  title token, Step 1) or Qase already holds a case with the same title (Step 2b).
- **Demo tickets are dry-run only.** If the ticket is `DEMO-*`, treat the run as a dry run
  even with `--confirm`, unless the user explicitly insists on writing.

## Arguments

Parse `$ARGUMENTS`:
- **`<TICKET-ID>`** (required) — locates `output/<TICKET-ID>-test-prep.md`. If empty, ask.
- **`--confirm`** — actually write to Qase. Without it, dry-run only.
- **`--suite=<id>`** — target Qase suite ID (optional).
- **`--code=<PROJECT>`** — Qase project code. If omitted, read it from
  `config/sources.json` → `real.qase.projectCode`.

## Steps

### Step 1 — Load the reviewed report

Read `output/<TICKET-ID>-test-prep.md`. If it does not exist, tell the user to run
`/prep-testing <TICKET-ID>` and review the output first, then stop.

Parse the **Test parameters** table and the **Test Cases** section only. For each case extract: ID (e.g. `12767-01`), priority (P1/P2), title, type
(Positive/Negative/Boundary), objective, preconditions, postconditions, and the numbered
steps (action + expected result). Ignore sections 1, 3, 4, and the out-of-scope list.

If a case title ends with a `(Qase: <CODE>-<id>)` token (written back by an earlier push),
take the numeric `<id>` as the case's Qase id and strip the token from the title before
matching and mapping. That id is the "report line already carries a Qase case `id`" case
used in Step 2b, and is passed as `id` to `qase_case_upsert` so the case is updated.

### Step 2 — Confirm the Qase target

Resolve the project code (`--code` or config). Call `qase_project_context` with that code
to confirm the project exists and to see the suites tree. If `--suite` was given, verify it
exists in that tree.

If the project or suite cannot be resolved, stop and report — do not create anything.

### Step 2b — Find existing cases

Call `qase_qql_search` (named `qql_search` in some Qase server versions, e.g. the Cowork
connector; use whichever is listed) with `entity = "case" and project = "<CODE>" and title ~ "<TICKET-ID>"`.
Match each report case on its full Qase title, `<TICKET-ID> - <title>`:
- the report line carries a Qase id (Step 1) → **update** that case;
- exactly one case has that title → **update** it if any field differs, otherwise **skip**;
- several cases have that title → **skip**, and list them for the user;
- no match → **create**.

### Step 3 — Map each case to a Qase case

Map the parsed fields to `qase_case_upsert` parameters:

| Report field | qase_case_upsert param |
|---|---|
| title | `title`, prefixed `<TICKET-ID> - ` (team convention, e.g. `XP-13058 - Verify …`) unless already prefixed; `(Qase: …)` token stripped |
| Qase id (from the `(Qase: <CODE>-<id>)` token, or the Step 2b title match) | `id` (omit when creating) |
| project code | `code` |
| suite (from `--suite`) | `suite_id` |
| type (Positive→ treat as functional; keep label if it maps) | `type` |
| case ID + objective | prepend to `description` (e.g. `12767-01 — <objective>`), then the Jira link |
| preconditions | `preconditions` |
| postconditions | `postconditions` |
| numbered steps | `steps` (classic): each `{action, expected_result}` |
| — | `automation`: "is-not-automated" (these are manual, pre-automation) |
| ticket ID + "prep-testing" | `tags` |

Use `steps_type: "classic"`. Set `priority` from the case's P1/P2: P1 → high, P2 → medium.
If a case has no priority, leave it unset.

Keep `{{parameters}}` exactly as written: never replace them with example values. Put the
report's Test parameters rows used by the case at the top of `preconditions`, as a short
"Parameters:" list.

### Step 4 — Dry-run OR write

**Without `--confirm` (default):** print a table of every case — title, type, step count,
target suite, and the action (create / update `<id>` / skip). Print the exact
`qase_case_upsert` payload for the first case as a sample. Then tell the user: "Dry run.
Re-run with `--confirm` to create N and update M cases in Qase project `<CODE>`." Write
nothing.

**With `--confirm`:** create or update the cases one at a time via `qase_case_upsert`. After
each, capture the returned case ID. After each successful create (or a title match that had
no id in the report), write the ID back into the report next to the case title, as
`(Qase: <CODE>-<id>)`, so a re-run updates instead of duplicating. If any call fails, stop,
report which cases already got created or updated (with their IDs), and do not retry blindly.

### Step 5 — Report

Print a table: case title → Qase case ID → browse link
(`{qase.baseUrl}/case/{CODE}-{id}` — infer the Qase web URL, or just show the ID if unsure).
State how many were created, updated, skipped, or failed. Remind the user that `[OUT OF SCOPE]` and
unconfirmed `[ASSUMPTION]` cases and "Needs dev testing" items were not pushed.

## After this

Automated tests are generated by Phase 3 of the pipeline:

```
/qa-flow <TICKET-ID> --from=implement --target=ui-playwright|api-mocha
```

That reads the same reviewed report, follows the target's stack profile in `docs/stacks/`,
and writes the tests into the target repo listed in `config/targets.json` — closing the loop
Jira → test docs → Qase → automated tests. The Qase push is optional: Phase 3 works straight
from the reviewed report.
