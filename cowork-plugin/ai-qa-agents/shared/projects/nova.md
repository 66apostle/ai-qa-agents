# Project profile — Team Nova (Jira project XP)

A **map, not a rulebook**: where the information for a Nova ticket lives, and how the team
works with it. The team's own Confluence pages (listed at the end) are the source of truth
for process. When they and this file disagree, they win — report the drift.

## Identity

| Item | Value |
|---|---|
| Jira site | `xtremepush.atlassian.net` |
| Project / board | `XP` · board 24 "Team Nova (XP Dev)" · board filter 13646 |
| Team field | Assigned Team (`customfield_11818`) = `Team Nova` |
| Tester field | Tester (`customfield_11814`) |
| Story points | `customfield_10102` |
| Confluence | space `DEV` |
| Code | Bitbucket workspace `xtremepush` (e.g. `xp-web-application`) |
| Qase | project `XP` |

## Fields to read

The default (compact) Jira view leaves custom fields out. Fetch the ticket with
`getJiraIssue` and `view: "evidence"`; custom fields then appear by name under
`fields.customFields`.

| Field | ID | What it is |
|---|---|---|
| Requirements | `customfield_11500` | The acceptance criteria. Quote each bullet as an AC. |
| Testing Notes | `customfield_11502` | The developer's test plan: steps, payloads, expected results, "Before the fix" baselines, accepted side effects. Mandatory for feature work. |
| Security Considerations | `customfield_11501` | Quote unless empty, `N/A` or `-`. |
| Performance Considerations | `customfield_12064` | Quote unless empty, `N/A` or `-`. |
| Development | `customfield_11200` | PR/build summary only (count, state). Find the PR itself in Bitbucket. |
| Environment | system field | Where the change applies, e.g. "N/A (All Envs.)". |

## Gathering checklist (coordinator, real mode)

Read-only throughout. Never comment on, transition or edit a ticket, page or PR.

1. **The ticket** — `getJiraIssue`, `view: "evidence"`: description, Requirements, Testing
   Notes, Security/Performance Considerations, labels, issue links, parent, Environment. Then
   all comments.
2. **Parent Epic** — the same way. Then its other children: JQL `parent = <EPIC-KEY>`. For up
   to 10 siblings in `Ready to Merge` or `Done` (most recent first), read the comments and keep
   QA sign-off comments (`QA PASSED` / `QA FAILED`) and developer answers about intended
   behaviour.
3. **Linked tickets** — the PRODUCT idea, QE tickets (automation backlog), other linked XP
   tickets.
4. **Confluence** — every page linked from the description, Testing Notes or comments. Some
   tickets keep their testing notes in a page (e.g. "XP-11963 SSO IdP Domain Binding: Testing
   notes"); also search space DEV for `title ~ "<TICKET-KEY>"`.
5. **Pull request** — Bitbucket operation `listBitbucketWorkspacePullRequests` (workspace
   `xtremepush`, `titleContains: "<TICKET-KEY>"`; PR titles start with the key). Fallback: PR
   links in comments, or a branch named `feature/<TICKET-KEY>-…`. Then
   `getBitbucketRepoPullRequest` (source/destination branch, state) and
   `getBitbucketRepoPullRequestDiff` (changed files). On a large diff keep the file list plus
   the hunks for files the Testing Notes mention. These operations are reached through the
   Atlassian MCP `discover` → `executeRead`.
6. **Existing coverage** — Qase `qql_search`:
   `entity = "case" and project = "XP" and title ~ "<TICKET-KEY>"`. Test files named in the
   ticket (e.g. a skipped spec and line) — read them in the target repo when it is available.

A source that cannot be read is a **GAP**, never a guess.

## Labels

| Label | Meaning for the pipeline |
|---|---|
| `test-api` | **Output, applied at the end of `/qa-flow`** (Gate 2): the ticket's cases got API automation in `api-mocha`. Never an input — it does not pick the target. |
| `test-ui` | **Output, applied at the end of `/qa-flow`** (Gate 2): the ticket's cases got UI automation in `ui-playwright`. Never an input. |
| `test-unit`, `test-integration` | Developer owns coverage → **Needs dev testing**, not QA automation |
| `no-automation` | **Output, applied at the end of `/qa-flow`** (Gate 2): Phase 3 found that none of the ticket's cases can be automated. Never an input — it does not skip Phase 3. |
| `qa-selectors` | The UI needs `data-qa` attributes from dev → list as a follow-up |
| `security`, `bug-regression`, `hotfix` | Priority signals — security behaviour is P1 |

The automation label comes last. At Gate 2 the pipeline suggests the one label that fits:
`test-api` / `test-ui` when at least one case now has an automated test in that target,
`no-automation` when no case in the report can be automated, otherwise none. It adds the
label only after the user confirms it, keeping every label the ticket already has.

Automation that cannot be written now goes to a **QE ticket** linked to the XP ticket; the
Epic is not closed until it is done. The pipeline drafts the QE ticket and creates it only
when a person explicitly asks for it.

## Workflow

From "Jira Workflow & QA Entry Criteria":

`Triage → To Do → In Progress → Tech Review → Ready for Testing → In Testing → Ready-To-Merge → Done`
Failed: `Rejected → In Progress → …`. QA can also move a ticket to `Blocked`.

**Entry criteria** — all true: status `Ready for Testing`; Testing Notes clear; branch linked;
Tech Review passed; a deployment path or environment is available. Missing or unclear Testing
Notes → ask the developer in the ticket (the pipeline drafts the question).

**Exit criteria** ("QA Execution, Sign-Off & Retest") — checklist executed; no blockers; all
findings documented; known issues and follow-ups agreed; QA sign-off comment added.

QA owns `Ready for Testing → In Testing → Ready-To-Merge / Rejected / Blocked`. The pipeline
never transitions a ticket on its own. The only exception is the final gate of `/qa-execute`:
it may post the sign-off comment and make the suggested transition, each only after the user
explicitly approves that specific action. Every other phase only says which transition
applies.

**All Jira writes**, each only on a person's explicit request or approval of that specific
action: the sign-off comment and the transition (above); a drafted bug or QE ticket, created
only when a person asks for it; the automation label at the end of `/qa-flow` (Labels).
Nothing else: no field edits, no other comments. Questions for the developer stay drafts for
the user to post.

**Retest** — scope depends on the fix: the failed flow only, the full checklist, or extra
regression around the impacted area. When the impact is unclear, development confirms it.
The pipeline also carries every Blocked or Not executed case into the retest, and a P1 case
blocks the sign-off until it runs, moves to dev testing with the developer's agreement, or
the user waives it (playbook Steps 1 and 7).

## Environments

- Sprint tickets are usually tested on a **temporary environment** built from the linked
  branch. A **test server** (`testN.xpu.sh`, API `https://api.testN.xpu.sh`) is used when the
  change needs it, e.g. Kafka integrations or other environment-specific flows.
- Always record server and project, written as `test13.project1`.
- REST calls use `xp.restUrl` and `xp.accessToken` read from the dashboard console, as the
  Testing Notes usually describe. A person signs in; never type credentials.
- **Never write a secret value** into a corpus, report, test case, Qase case, run file,
  comment or test file. Write its standard Secret parameter instead, the same name on every
  environment: `{{access_token}}` (a bearer token or the value of `xp.accessToken`),
  `{{request_signature}}`, `{{sdk_token}}`, `{{url_token}}` (a `?token=` value), and a
  snake_case name such as `{{api_key}}` or `{{password}}` for any other credential.
  Using a token at run time is allowed: `/qa-execute` may read it in the page and fill
  `{{access_token}}` in a curl command as it runs. Writing the value down is not.

## QA sign-off comment (team format)

```
QA PASSED                       (or QA FAILED)
test13.project1

1. <what was checked> — <measured result; link, curl or screenshot>
2. …

Known issues / follow-ups: <none | list, with ticket keys>
```

The pipeline drafts this; `/qa-execute` posts it only after explicit approval.

## Process sources (Confluence, space DEV)

- Quality Assurance (QA) Process — page 2215247874
- Jira Workflow & QA Entry Criteria — page 1937932315
- QA Execution, Sign-Off & Retest — page 1937833987
