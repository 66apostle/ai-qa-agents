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
- No deletes, no duplicates. Create new cases only, or update a case whose report line
  already carries a Qase case id (a `(Qase: <CODE>-<id>)` title token, step 1) or whose title
  already exists in Qase (step 3).
- Demo tickets (`DEMO-*`): dry run only, unless the user explicitly insists on writing.

## Steps

1. **Load the report** `<workspace>/output/<ID>-test-prep.md` (highest `.vN` if several; say
   which). If it is not there, check for a chat attachment; otherwise tell the user to run
   `/prep-testing <ID>` and stop. Parse the **Test parameters** table and the **Test Cases** section only: ID (e.g. `12767-01`), priority (P1/P2), title, type,
   objective, preconditions, postconditions, steps (action + expected result). If a title ends
   with a `(Qase: <CODE>-<id>)` token from an earlier push, take the numeric `<id>` as the
   case's Qase id and strip the token from the title before matching and mapping; this is the
   "report line already carries a Qase case id" case in step 3, and the id is passed as `id`
   to `qase_case_upsert`.
2. **Confirm the target.** Project code from `--code`, else `sources.json` → `real.qase.projectCode`
   (default `XP`). Call `qase_project_context` to confirm the project and see the suite tree.
   Verify `--suite` if given. If no suite was given, show the suite tree and ask which suite to
   use (or confirm root). Unresolvable → stop, create nothing.
3. **Find existing cases:** `qql_search` (named `qase_qql_search` in some Qase server versions; use
   whichever is listed) with
   `entity = "case" and project = "<CODE>" and title ~ "<ID>"`. Match each report case on its
   full title `<ID> - <title>`: report line has a Qase id (step 1) → update that case; exactly one title
   match → update it if any field differs, else skip; several matches → skip and list them; no
   match → create.
4. **Map each case** to `qase_case_upsert`:

| Report field | Param |
|---|---|
| title | `title`, prefixed `<ID> - ` (team convention, e.g. `XP-13058 - Verify …`) unless already prefixed; `(Qase: …)` token stripped |
| Qase id (from the `(Qase: <CODE>-<id>)` token, or the step 3 title match) | `id` (omit when creating) |
| project code | `code` |
| suite | `suite_id` |
| type | `type` (functional unless a better match exists) |
| case ID + objective | prepend to `description` (e.g. `12767-01 — <objective>`), then "Source: <ID>" with the Jira link |
| preconditions / postconditions | `preconditions` / `postconditions` |
| steps | `steps`, `steps_type: "classic"`, each `{action, expected_result}` |
| — | `automation`: "is-not-automated" |
| ticket ID, "prep-testing" | `tags` |

   Set `priority` from the case's P1/P2: P1 → high, P2 → medium. No priority → leave unset.
   Keep `{{parameters}}` exactly as written: never replace them with example values. Put the
   report's Test parameters rows used by the case at the top of `preconditions`, as a short
   "Parameters:" list.
5. **Dry run:** table of title, type, step count, target suite and action (create / update
   `<id>` / skip), plus the exact payload of the first case. End with: "Dry run. Say *confirm*
   to create N and update M cases in Qase project `<CODE>`."
   **Confirmed:** create or update cases one at a time; record each returned id. After each
   successful create (or a title match that had no id in the report), write the id into the
   report file next to the case title as `(Qase: <CODE>-<id>)`, so a re-run updates instead of
   duplicating. On any failure, stop, report what was already created or updated (with ids),
   and do not retry blindly.
6. **Report:** title → Qase id → link (`https://app.qase.io/case/<CODE>-<id>`); counts of
   created / updated / skipped / failed; reminder that out-of-scope items, "Needs dev testing"
   items and unconfirmed assumption cases were not pushed. The write-back is part of the
   confirmed push; the user's *confirm* covers it.
