# Lane L7 brief: checkout UI (job 027f-wave2-L7-checkout)

Repo: CC_SUIT_POS (agent cc-pos-agent). Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-L7/CC_SUIT_POS`, branch `factory/027-L7`, from the tag `027-wave-2-base` of the integration branch `factory/027-phase2-pos-and-signing`. Node 22 (`/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin`). No Docker. First thing: `npm ci` in the worktree (keep node_modules out of git). Siblings read-only through `VENDOR_SIBLINGS_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-siblings`.

Changes, in this order (specs in `openspec/changes/<change>/` of the specs workspace):
| Session | Change | tasks.md sections |
|---|---|---|
| S1 | pos-terminal-checkout-ui (P07) | 0 to 2 |
| S2 | P07 | 3 to 6 |
| S3 | pos-terminal-discounts-suspend-recall (P08) | 0 to 3 |
| S4 | P08 | 4 and 5 |

Owned paths: `apps/terminal/src/app/features/checkout/**`, i18n key `checkout.*`. Everything else is read-only (P01 `pos-core` sale, checkout, permissions are frozen inputs from lane L1, already merged). Check with `node scripts/check-lane-ownership.mjs L7 --base 027-wave-2-base`; if the lane id is missing in `ownership.json`, report it, do not edit it.

Orchestrator rules for this job (user decision): the lane gate sections (review of existing tests, full run, curl, E2E, docs, gate) are NOT part of this brief; skip them and leave them unticked. TDD per section, run only the tests you need, tick boxes with build notes in the specs repo, commit code in the worktree with English conventional messages ending with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. The machine is loaded by unrelated processes: timing tests can fail under load, rerun in isolation and record both, never relax a spec limit. If a task needs a file outside the owned paths, record it and stop that task.
