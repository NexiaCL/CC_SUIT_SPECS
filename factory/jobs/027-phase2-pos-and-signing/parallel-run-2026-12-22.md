# POS parallel run, 2026-12-22: lanes, and the business, design and technical activities that allow parallel agents

Goal: finish the POS faster with several agents at once, without two agents on the same path and without waiting for a decision that already has a default. Source: `parallel-plan.md` (waves, limits), `delivery-plan.md` (tiers), `ownership.json` (disjoint paths per lane) and the open tasks of each change on 2026-12-22.

## 1. State found

- `qa` of `CC_SUIT_POS` is at `077741f`. Most open lines in the built POS changes (P01, P02, P03, P09, P10, P12, P13, P16) are the mandatory ceremony (review, runs, reports, docs), not code. The code that is really missing in POS: P14 sync-up (0 of 77), P24 fiscal journal client (0 of 45), P20 cloud reporting (0 of 48), P15 and P17 branch server (0 of 68 and 0 of 53), P18 hint client (0 of 50), P08 discounts, P11 returns, P19 reporting views, P25 failover, P21, P23.
- The checkout of the user (`CC_SUIT_POS`) is on `feature/pos-terminal-customer-facing-till` for the design rework of the terminal. The run uses its own worktrees under `.factory-worktrees/par/`.
- The "baseline not green" of several tasks (`verify:fast`) came from stale `node_modules` in a checkout (`@aws-sdk/client-ssm` is in the lockfile). Result of a clean `npm ci` plus `verify:fast` on `par/base`: see section 5.

## 2. Lanes started now (4 builders, 1 with a database)

| Lane | Change | Owned paths | Needs Docker | Waits for design |
|---|---|---|---|---|
| `par-p14` | P14 `pos-terminal-sync-up`, sections 0 to 9 | `packages/sync-core/src/client/**` | no | the `sync-status` screen (section 10) |
| `par-p24` | P24 `pos-terminal-signing-journal-client`, sections 0 to 6 | `packages/fiscal-client/**`, the fiscal journal in `store-sqlite` | no | none in this range |
| `par-p20` | P20 `pos-cloud-reporting`, sections 0 to 4 | `services/reporting/**`, `services/sync/db/changelog/reporting/**` | yes, one | none |
| `par-ver` | ceremony of P02, P03, P01 and the leftovers of P07 and P10 | docs and tests of `store-sqlite`, `replica-client`, `pos-core/conformance/sale` | no | none |

Paths are disjoint by `ownership.json` (L9, L15, L17 and the docs of L1 and L2). One POS database lane at a time: `db:up` and `db:destroy` act on one Compose project, so P15 (`services/branch-server`, database `pos_branch`) starts when P20 stops.

## 3. Queue, in dependency order

| Next | Depends on | Parallel with |
|---|---|---|
| P18 hint client (`packages/sync-core/src/hint`) | P14 merged, P16 gateway (built) | P25, P15 |
| P25 failover client, P19 reporting views | P24 merged (P19 UI: after the design rework) | P18, P15 |
| P15 branch server relay, then P17 heartbeat (DB) | P12 and P05 (built), P16 (built); the database slot freed by P20 | P18, P25 |
| P08 discounts, suspend, recall; P11 returns; customer-facing till; navigation menu | the design rework of the terminal; P07 (built) | the cloud lanes |
| Ceremony of P12, P13, P16 (database) | the database slot | none: it takes the slot |
| P21 fleet e2e, then P23 acceptance (serial, Docker exclusive) | everything above | none |

## 4. Activities that let agents run in parallel

### 4.1 Business (decide, or confirm the default; none blocks the lanes now)

| # | Decision | Default taken | Who confirms | Blocks if different |
|---|---|---|---|---|
| B1 | Business day timezone of reports (OQ-P20-1) | `UTC`, as a query parameter | the user | the dashboard figures of every Chilean customer: set `America/Santiago` as the tenant default before P20 is shown to a customer |
| B2 | Who may read reports (OQ-P20-2) | roles `tenant_admin` and `pos_report_viewer` | the user | role names in TENANT_ADMIN |
| B3 | Thresholds of the `BEHIND` state and the retention of acknowledged entries (OQ-P14-1, OQ-P14-2) | 3 failures, 120 s and 600 s; 30 days | the user and the accountant for retention | constants only |
| B4 | Upload to the cloud while the branch server is down (OQ-P14-4) | no failover: entries wait | the user | a rule in P25 |
| B5 | Latency targets (Q8, OQ-16) and the 20 s price budget (OQ-23) | labelled placeholders | the user | the acceptance run (P23) |
| B6 | Hardware list (Q7) and the desktop shell (OQ-14, PoC-4) | thermal ESC/POS printer, keyboard scanner, drawer by printer, browser and Android first | the user | only real hardware, not code |
| B7 | Branch-server hardware (PoC-1, OQ-P15-5) | PostgreSQL in Docker, software-sealed key, 7-day lease | the user | P15 disk sizing, P17 |
| B8 | Tax statements still UNCONFIRMED against the SII (OQ-2, 3, 4, 5, 6, 17) | the user's round 3 answers | the accountant | M-lane policy data, not POS code |
| B9 | Card data and region (Q12) | no card data stored, region undecided | the user | a real deployment of P10 |

### 4.2 Design (the terminal design rework is in progress; code that does not touch screens runs now)

| # | Activity | Why it matters for parallel work |
|---|---|---|
| D1 | Say which branch and which commit carry the design rework, and when it merges into `qa` | UI sections of P14 (10), P08, P11, P19, P17, P18, customer-facing till and the navigation menu are written after it, so they do not collide with it |
| D2 | A list of the terminal screens that still have no design: sync status, discount, suspend and recall dialogs, return flow, supervisor approval, reports views, customer-facing display, receipt and ticket layouts, peripheral settings | The agents build behaviour and tests first; the design decides the template |
| D3 | The shared UI contract (`shared/ui` tokens, dialog, table, banner) as the rework leaves it | One set of components for all lanes; today every lane would make its own |
| D4 | Decisions OQ-NM1 to OQ-NM4 of `pos-terminal-navigation-menu` (hide or disable entries, shortcuts, bar or rail, destination of "Venta") | The menu change is proposed and waits for the rework |
| D5 | Catalogue console: the price test page shows nothing (reads `data` as a quote, hides the failure status, suggests `IVA`) | Three defects, a change of its own; not POS, but it hides price problems during POS tests |

### 4.3 Technical and orchestration

| # | Activity | State |
|---|---|---|
| T1 | A green base to branch from | `par/base` from `origin/qa`, clean `npm ci`; `verify:fast` result in section 5 |
| T2 | One owner of `package-lock.json`, `tsconfig.base.json`, `vendor/**` | the orchestrator; a lane that needs a dependency stops and reports |
| T3 | One database lane at a time in POS; 6 GB for Docker, 12 cores, 16 GB | rule in `par-rules.md` |
| T4 | Merge order into an integration branch `par/integration`: `par-ver`, `par-p24`, `par-p14`, `par-p20`; `package-lock.json` regenerated, never merged by hand | the orchestrator after each lane report |
| T5 | Pushes to `qa` only with the explicit OK of the user; the pipeline of `ccsuite-possync-qa-release` reacts to every push to `qa` | rule |
| T6 | The specs workspace is shared and uncommitted: each lane writes only inside its own change folder | rule in `par-rules.md` |
| T7 | Remove stale worktrees after each wave (`.factory-worktrees/par/*` when merged) | after merge |

## 5. Baseline of `par/base`

Clean `npm ci` (1,402 packages, 55 s, Node 22.22.3) and `npm run verify:fast` on `par/base` (`origin/qa` at `077741f`), 2026-12-22:

| Step | Result |
|---|---|
| typecheck of every workspace (terminal, gateway, reporting, sync and the packages) | green |
| lint | 0 errors, 1 warning |
| check:secrets, check:service-changelogs, check:vendor, check:vectors, check:no-key-deps | green |
| check:shared-drift | **red**: `test-support/SHARED_MANIFEST.sha256` is stale for `.githooks/DISABLED`, `pre-commit` and `pre-push` |

Cause of the red step: the commit `5e756d0` ("algunos cambios hooks", 2026-12-22) changed the hooks in POS only. `DISABLED` is identical in the four repositories, but `pre-commit`, `pre-push` and `commit-msg` of POS now differ from the three siblings (design D1 asks for byte-identical shared files). Nothing else fails. The stale `node_modules` of a checkout, not the repository, explains the earlier "baseline not green" notes (`@aws-sdk/client-ssm` is in the lockfile).

Decision for the user: either regenerate the POS manifest (`bash scripts/check-shared-drift.sh --write`, POS only) or copy the POS hooks into ADMIN, MAESTRA and TENANT_ADMIN and regenerate there too. Until then `verify:fast` is red on `qa` at this single step; the lanes are not affected (they run the tests of their own workspaces). The unit tests of `verify:fast` did not run because the chain stops at that step.
