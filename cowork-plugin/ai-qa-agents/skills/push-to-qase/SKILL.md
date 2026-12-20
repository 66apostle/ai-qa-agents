---
name: push-to-qase
description: Pushes human-reviewed test cases from a saved test-prep report into Qase. Dry-run by default; writes only when the user confirms. Use for "/push-to-qase TS-1234", "push these cases to Qase", "create the test cases in Qase".
argument-hint: TICKET-ID [--confirm] [--suite=id] [--code=PROJECT]
---

# Push to Qase

Create the **already-reviewed** cases from a test-prep report in Qase. This is the only write
step after Gate 1. Read `../../shared/cowork-environment.md` first (§1 workspace, §4 Qase).

## Safety rules

- **Dry-run by default.** Without `--confirm` (or the user plainly saying "yes, create them"
  after seeing a dry run), show what would be created and write nothing.
- Push only what is in the report. Missing or empty report → stop and say so.
- `[OUT OF SCOPE]` and "Needs dev testing" items are never pushed.
- Cases with `[ASSUMPTION]` steps: list them separately and ask before including them.
- No deletes, no duplicates, no overwrites of unrelated cases. Create new cases only, or
  update a case whose report line already carries a Qase case id for the target project (a
  `(Qase: <CODE>-<id>)` title token whose `<CODE>` is the target project, step 1) or whose
  title already exists in Qase (step 3) — and only after that case passes the step 3
  ownership check. An update never moves a case to another suite.
- No secrets reach Qase. Tokens, signatures, keys and passwords stay Secret parameters
  (`{{access_token}}`, `{{request_signature}}`, `{{sdk_token}}`, `{{url_token}}`, …; project
  profile). Before the dry run, check every mapped field for a literal secret (a bearer token,
  a `request-signature`, `sdktoken` or `?token=` value, an API key or password, a JWT
  `eyJ…`); replace each with its parameter in the payload, list the replacements in the dry
  run, and tell the user the report itself still holds the value.
- Demo tickets (`DEMO-*`): dry run only, unless the user explicitly insists on writing.

## Steps

1. **Load the report** `<workspace>/output/<ID>-test-prep.md` (highest `.vN` if several; say
   which). If it is not there, check for a chat attachment; otherwise tell the user to run
   `/prep-testing <ID>` and stop. Parse the **Test parameters** table and the **Test Cases** section only: ID (e.g. `12767-01`), priority (P1/P2), title, type,
   objective, preconditions, postconditions, steps (action + expected result). If a title ends
   with a `(Qase: <CODE>-<id>)` token from an earlier push, strip it from the title before
   matching and mapping, and compare its `<CODE>` with the project code from step 2. Same
   code → the numeric `<id>` is the case's Qase id: the "report line already carries a Qase
   case id" case in step 3, updated with `qase_case_update` after the ownership check.
   Different code → the token points at another project: ignore its id for this push, match
   by title only (step 3), say so in the dry run, and keep the token as it is (no second
   token is written).
2. **Confirm the target.** Project code from `--code`, else `sources.json` → `real.qase.projectCode`
   (default `XP`). Call `qase_project_context` to confirm the project and see the suite tree.
   Verify `--suite` if given. If no suite was given, show the suite tree and ask which suite to
   use (or confirm root). Unresolvable → stop, create nothing.
3. **Find existing cases:** `qql_search` (named `qase_qql_search` in some Qase server versions; use
   whichever is listed) with
   `entity = "case" and project = "<CODE>" and title ~ "<ID>"`. Match each report case on its
   full title `<ID> - <title>`: report line has a Qase id for this project (step 1) → update that case; exactly one title
   match → update it if any field differs, else skip; several matches → skip and list them; no
   match → create.
   **Ownership check** before any update: read the case with `qase_get` (`entity: "case"`,
   `code`, `id`) and confirm it exists in project `<CODE>`, its title starts with `<ID> - `,
   and, when a suite was chosen, its `suite_id` is that suite. If a check fails, do not
   update it and do not create a replacement: mark it skip with the reason and list it for
   the user.
4. **Map each case** to Qase case fields: new cases go to `qase_case_bulk_create` (or
   `qase_case_create`), existing ones to `qase_case_update`. There is no upsert tool.

| Report field | Param |
|---|---|
| title | `title`, prefixed `<ID> - ` (team convention, e.g. `XP-13058 - Verify …`) unless already prefixed; `(Qase: …)` token stripped |
| Qase id (from a `(Qase: <CODE>-<id>)` token for this project, or the step 3 title match) | `id` — `qase_case_update` only; never sent on create |
| project code | `code` |
| suite | `suite_id` — on create only; never sent on update, so an update never moves a case |
| type | `type` (functional unless a better match exists) |
| case ID + objective | prepend to `description` (e.g. `12767-01 — <objective>`), then "Source: <ID>" with the Jira link |
| preconditions / postconditions | `preconditions` / `postconditions` |
| steps | `steps`, `steps_type: "classic"`, each `{action, expected_result}` |
| — | `automation`: `"0"` (Manual) |
| ticket ID, "prep-testing" | `tags` |

   Set `priority` from the case's P1/P2: P1 → high, P2 → medium. No priority → leave unset.
   Keep `{{parameters}}` exactly as written: never replace them with example values. Put the
   report's Test parameters rows used by the case at the top of `preconditions`, as a short
   "Parameters:" list.
5. **Dry run:** table of title, type, step count, target suite and action (create / update
   `<id>` / skip, with the reason for a skip), plus the exact payload of the first case (its
   `qase_case_bulk_create` item, or its `qase_case_update` arguments) and any secret replaced
   in the payload. End with: "Dry run. Say *confirm* to create N and update M cases in Qase
   project `<CODE>`."
   **Confirmed:** create all new cases in one `qase_case_bulk_create` call (up to 100 per
   call; `qase_case_create` for a single case); the batch is validated as a whole and returns
   the ids in the order submitted. Then update existing cases one at a time with
   `qase_case_update`. After each successful create (or update of a title match that had no
   token in the report), write the id into the report file next to the case title as
   `(Qase: <CODE>-<id>)`, so a re-run updates instead of duplicating; leave a title alone if
   it already carries a token for another project. On any failure, stop, report what was
   already created or updated (with ids), and do not retry blindly.
6. **Report:** title → Qase id → link (`https://app.qase.io/case/<CODE>-<id>`); counts of
   created / updated / skipped / failed; reminder that out-of-scope items, "Needs dev testing"
   items and unconfirmed assumption cases were not pushed. The write-back is part of the
   confirmed push; the user's *confirm* covers it.
