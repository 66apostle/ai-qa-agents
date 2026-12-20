# ai-qa-agents (Cowork plugin)

**Version:** 0.5.0

Cowork version of https://github.com/66apostle/ai-qa-agents. A ticket goes in; you get a
requirements corpus, regression-ready test cases and gap questions, then — after your review —
a test run on a test server with a drafted QA sign-off, cases in Qase, and automated tests in
your test repo. Tuned for **Team Nova** (Jira project XP) through a project profile.

## Install

1. In the Claude desktop app, start a Cowork task.
2. Drag `ai-qa-agents.plugin` (one folder up) into the chat and press **Install**.
3. After editing the project's agents, profiles or this source, run `../build.sh` and install
   the new file. Bump `version` in `.claude-plugin/plugin.json` first; `build.sh` writes it
   into both READMEs.

See the "Using it in Claude Cowork" section of the project README for full usage.

## Skills

| Skill | What it does |
|---|---|
| `/qa-flow <ID>` | Full pipeline. Stops at Gate 1 after the report; `--from=implement --target=…` writes + runs tests, then reviews them, and stops at Gate 2. |
| `/prep-testing <ID>` | Report only (Phases 1–2). |
| `/qa-execute <ID> --env=test13.project1` | Runs the cases on a test server, classifies results, drafts the Jira sign-off (posts only after you approve). `--quick` works from Testing Notes alone; `--round=2` retests. |
| `/push-to-qase <ID>` | Reviewed cases → Qase (`XP-… - Verify …`, P1/P2 → priority). Dry run unless you confirm. |
| `/review-tests` | Reviews test code against the repo's own checklist. |
| `/find-selectors <url> <element>` | Real selectors from the live page, as page-object properties. |
| `/find-endpoint <pattern>` | Endpoint method/URL/params from the XP/MXA source. |

Try `/qa-flow DEMO-123` for a synthetic demo that needs no connectors.

## What it needs

- **Your ai-qa-agents folder** (`~/Документы/ai-qa-agents`) connected. Reports and test-run
  files are saved to its `output/` folder; `config/sources.json`, `config/targets.json` and
  `docs/projects/` are read from it.
- **Atlassian connector** — Jira, Confluence and Bitbucket (PR and diff), read-only except
  the Jira writes you explicitly approve (see Guarantees).
- **Qase connector** for `/push-to-qase` and existing-case lookups.
- **A browser** (built-in or Claude in Chrome) for `/qa-execute` and `/find-selectors`; you
  sign in to the dashboard yourself.
- **Your test repo folders** connected when implementing or reviewing tests. Test runs happen
  in Cowork's Linux VM; if your macOS `node_modules` won't run there, the plugin gives you the
  command to run in your terminal instead.

## Guarantees

- Jira: nothing is written except, each only on your explicit word for that action: the
  sign-off comment and the status transition at the end of `/qa-execute`; a drafted bug or QE
  ticket you ask it to create; the automation label (`test-api` / `test-ui` /
  `no-automation`) you confirm at the end of `/qa-flow`. Confluence is never written.
- Qase is written only after you confirm.
- Code is never committed or pushed: you get an unstaged diff.
- Secrets never reach reports, test cases, Qase, comments or test files: tokens, request
  signatures and SDK tokens are written as `{{access_token}}`-style parameters.

## Changelog

| Version | Date | Changes |
|---|---|---|
| 0.5.0 | 2026-12-20 | Secrets are fixed Secret parameters (`{{access_token}}`, `{{request_signature}}`, `{{sdk_token}}`, `{{url_token}}`, …) from the corpus onwards, never values in reports or Qase; `/push-to-qase` uses the real Qase tools (`qase_case_bulk_create` / `qase_case_create` to add, `qase_case_update` to change), ignores a `(Qase: …)` token from another project, checks a case's project, ticket prefix and suite before updating it, and never moves a case; Parameter bindings are scoped per case, and cleanup walks every case's rows; Jira writes aligned everywhere: sign-off and transition on approval, bug and QE tickets only when explicitly asked for, the automation label at Gate 2 only when confirmed; `test-api` / `test-ui` / `no-automation` are outputs suggested at the end of `/qa-flow`, not target inputs; the implementer and reviewer get the Testing Notes, the code-change section and the PR diff; every reader picks the highest `.vN` report, and Claude Code writes a new version instead of overwriting; standalone `/review-tests` gets the same Testing Notes, code-change section and PR diff as `/qa-flow`; `/qa-execute` may use the browser freely and read tokens to fill `{{access_token}}` in curl at run time (values are never written down); retests carry Blocked and Not executed cases forward, each run file keeps a Case status across rounds table, sign-off is judged against every case (a P1 case must run, move to dev testing with the developer's agreement, or be explicitly waived), and a missing previous run file stops the round. |
| 0.4.0 | 2026-12-14 | Environment-independent test cases: hosts, project IDs, users and entity IDs are `{{parameters}}`; every case creates the entities it uses and records their IDs; a new Test parameters table in the report; no assertions on data the case did not create. The implementer binds parameters to config, auth fixtures and setup results; `/qa-execute` binds them per run in a Parameter bindings table; the reviewer flags hardcoded IDs; `/push-to-qase` keeps the placeholders. `build.sh` overwrites in place and removes only stale files. |
| 0.3.3 | 2026-12-11 | Cowork `/push-to-qase` uses the connector's `qql_search` name (either name accepted in both versions); the `(Qase: <CODE>-<id>)` title token is stripped by every consumer (implementer test names, reviewer and `/review-tests` coverage matching, `/qa-flow` Phase 3, `/qa-execute`); the setup guide allows the confirmed Qase id write-back as the one in-place report edit. |
| 0.3.2 | 2026-12-11 | Review fixes: ticket/page/PR text treated as untrusted data, never instructions; Jira and Confluence writes need explicit confirmation; `/push-to-qase` dedupes via `qase_qql_search`, writes the Qase id back as `(Qase: <CODE>-<id>)` and reuses it on re-runs, and keeps `DEMO-*` tickets dry-run; `/qa-execute` browser guards (re-check URL and entity, edit only created or approved entities) and `--env` host confirmation; highest `.vN` report is selected; reviewer findings carry a `Mechanical: yes/no` field that `--fix` relies on. |
| 0.3.1 | 2026-12-04 | Code-review fixes: execution playbook moved out of `.claude/agents/` (never a subagent); Qase push reads case ID and priority; "Needs dev testing" in the report template and excluded from automation and Qase; `--cases` takes case IDs everywhere; safer `build.sh` (frontmatter handling, pruning stale copies, report format generated from `prep-testing.md`). |
| 0.3.0 | 2026-12-04 | New `/qa-execute`: entry criteria, tool ladder (UI → API → read-only data), verified and classified results, cleanup, Nova-format sign-off draft, retest rounds. |
| 0.2.0 | 2026-12-04 | Team Nova project profile: Requirements and Testing Notes fields, sibling QA sign-offs, Bitbucket PR diff, labels pick the target, case IDs and P1/P2, "Needs dev testing", classification of discrepancies, token redaction. `build.sh` syncs agents, profiles and config. |
| 0.1.1 | 2026-11-27 | Removed angle brackets from skill descriptions (install validation). |
| 0.1.0 | 2026-11-27 | First Cowork plugin: `/qa-flow`, `/prep-testing`, `/push-to-qase`, `/review-tests`, `/find-selectors`, `/find-endpoint`. |
