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
  update a case when the report line already carries a Qase case `id` for the target project
  (a `(Qase: <CODE>-<id>)` title token whose `<CODE>` is the target project, Step 1) or Qase
  already holds a case with the same title (Step 2b) — and only after that case passes the
  Step 2b ownership check. An update never moves a case to another suite.
- **No secrets reach Qase.** Tokens, signatures, keys and passwords stay Secret parameters
  (`{{access_token}}`, `{{request_signature}}`, `{{sdk_token}}`, `{{url_token}}`, …; project
  profile). Before the dry run, check every mapped field for a literal secret: a bearer token,
  a `request-signature`, `sdktoken` or `?token=` value, an API key or password, a JWT
  (`eyJ…`). Replace each with its parameter in the payload, list the replacements in the dry
  run, and tell the user the report itself still holds the value.
- **Demo tickets are dry-run only.** If the ticket is `DEMO-*`, treat the run as a dry run
  even with `--confirm`, unless the user explicitly insists on writing.

## Arguments

Parse `$ARGUMENTS`:
- **`<TICKET-ID>`** (required) — locates the latest report for the ticket (Step 1). If empty,
  ask.
- **`--confirm`** — actually write to Qase. Without it, dry-run only.
- **`--suite=<id>`** — target Qase suite ID (optional).
- **`--code=<PROJECT>`** — Qase project code. If omitted, read it from
  `config/sources.json` → `real.qase.projectCode`.

## Steps

Qase tools (`qase` server in `.mcp.json`, `@qase/mcp-server`): `qase_project_context`,
`qql_search`, `qase_get`, `qase_case_bulk_create` / `qase_case_create` (new cases; they take
no `id`) and `qase_case_update` (an existing case, by `code` and `id`). There is no upsert
tool: creating and updating are separate calls.

### Step 1 — Load the reviewed report

Read the latest version of the report: `output/<TICKET-ID>-test-prep.md`, or, when
`<TICKET-ID>-test-prep.v2.md` (v3, …) exist, the one with the highest N. Say which file you
read. If none exists, tell the user to run `/prep-testing <TICKET-ID>` and review the output
first, then stop.

Parse the **Test parameters** table and the **Test Cases** section only. For each case extract: ID (e.g. `12767-01`), priority (P1/P2), title, type
(Positive/Negative/Boundary), objective, preconditions, postconditions, and the numbered
steps (action + expected result). Ignore sections 1, 3, 4, and the out-of-scope list.

If a case title ends with a `(Qase: <CODE>-<id>)` token (written back by an earlier push),
strip it from the title before matching and mapping, and compare its `<CODE>` with the
project code resolved in Step 2:
- **Same code** → the numeric `<id>` is the case's Qase id: the "report line already carries
  a Qase case `id`" case in Step 2b. That case is updated with `qase_case_update`, after the
  Step 2b ownership check.
- **Different code** → the token points at a case in another project. Ignore its id for this
  push, match the case by title only (Step 2b), and say so in the dry run. Keep the token as
  it is; do not write a second token for this project.

### Step 2 — Confirm the Qase target

Resolve the project code (`--code` or config). Call `qase_project_context` with that code
to confirm the project exists and to see the suites tree. If `--suite` was given, verify it
exists in that tree.

If the project or suite cannot be resolved, stop and report — do not create anything.

### Step 2b — Find existing cases

Call `qase_qql_search` (named `qql_search` in some Qase server versions, e.g. the Cowork
connector; use whichever is listed) with `entity = "case" and project = "<CODE>" and title ~ "<TICKET-ID>"`.
Match each report case on its full Qase title, `<TICKET-ID> - <title>`:
- the report line carries a Qase id for this project (Step 1) → **update** that case;
- exactly one case has that title → **update** it if any field differs, otherwise **skip**;
- several cases have that title → **skip**, and list them for the user;
- no match → **create**.

**Ownership check.** Before any **update**, read the case with `qase_get`
(`entity: "case"`, `code: "<CODE>"`, `id`) and confirm it is this ticket's case:
- it exists in project `<CODE>`;
- its title starts with `<TICKET-ID> - `;
- if `--suite` was given, its `suite_id` is that suite.

If a check fails, do not update the case and do not create a replacement: mark it **skip**
with the reason and list it for the user. They can re-run with the right `--suite`, or remove
the token from the report to push the case as new.

### Step 3 — Map each case to a Qase case

Map the parsed fields to Qase case fields. New cases are created with `qase_case_bulk_create`
(or `qase_case_create`); existing ones are changed with `qase_case_update` (Step 4).

| Report field | Qase field |
|---|---|
| title | `title`, prefixed `<TICKET-ID> - ` (team convention, e.g. `XP-13058 - Verify …`) unless already prefixed; `(Qase: …)` token stripped |
| Qase id (from a `(Qase: <CODE>-<id>)` token for this project, or the Step 2b title match) | `id` — `qase_case_update` only; never sent on create |
| project code | `code` |
| suite (from `--suite`) | `suite_id` — on create only; never sent on update, so an update never moves a case |
| type (Positive→ treat as functional; keep label if it maps) | `type` |
| case ID + objective | prepend to `description` (e.g. `12767-01 — <objective>`), then the Jira link |
| preconditions | `preconditions` |
| postconditions | `postconditions` |
| numbered steps | `steps` (classic): each `{action, expected_result}` |
| — | `automation`: `"0"` (Manual — these are manual, pre-automation cases) |
| ticket ID + "prep-testing" | `tags` |

Use `steps_type: "classic"`. Set `priority` from the case's P1/P2: P1 → high, P2 → medium.
If a case has no priority, leave it unset.

Keep `{{parameters}}` exactly as written: never replace them with example values. Put the
report's Test parameters rows used by the case at the top of `preconditions`, as a short
"Parameters:" list.

### Step 4 — Dry-run OR write

**Without `--confirm` (default):** print a table of every case — title, type, step count,
target suite, and the action (create / update `<id>` / skip, with the reason for a skip).
Print the exact payload for the first case as a sample: its `qase_case_bulk_create` item for
a create, or its `qase_case_update` arguments for an update. List any secret replaced in the
payload (Safety rules). Then tell the user: "Dry run. Re-run with `--confirm` to create N and
update M cases in Qase project `<CODE>`." Write nothing.

**With `--confirm`:** create all new cases in one `qase_case_bulk_create` call (up to 100 per
call; split larger sets; `qase_case_create` when there is only one). The batch is validated
as a whole, so an invalid item creates nothing; the IDs come back in the order submitted.
Then update the existing cases one at a time with `qase_case_update` (`code`, `id` and the
mapped fields). After each successful create (or update of a title match that had no token
in the report), write the ID back into the report next to the case title, as
`(Qase: <CODE>-<id>)`, so a re-run updates instead of duplicating. Leave a title alone if it
already carries a token for another project (Step 1). If any call fails, stop, report which
cases already got created or updated (with their IDs), and do not retry blindly.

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
