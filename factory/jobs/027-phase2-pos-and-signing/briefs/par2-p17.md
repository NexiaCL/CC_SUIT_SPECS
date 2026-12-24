# Lane par2-p17: branch server hint and heartbeat (P17, `pos-branch-server-hint-heartbeat`), the lane with a database

Worktree `.../par/p15/CC_SUIT_POS` (the SAME worktree and branch `par/p15` as P15: both are lane `L10`, `services/branch-server/**`; P15 is already committed there, HEAD `4fa71ac`). Do not create a branch. Ownership lane `L10`.

| Session | tasks.md sections of `openspec/changes/pos-branch-server-hint-heartbeat` | Note |
|---|---|---|
| S1 (now) | 0 to 7 (configuration and the budget rule, cloud socket, hint to the LAN, heartbeats, acceptance in process, review of existing unit tests, run tests and verify the database state) | |
| later | 8 to 11 (curl, E2E N/A, docs, lane gate) | not now |

Differences from `par2-rules.md`: you are the only lane with containers now and your Docker project is `COMPOSE_PROJECT_NAME=par-p17` (not `par-p15`); the handoff goes to `handoffs/par2-p17.md`; the ownership check is `L10`. Frozen inputs: the relay of P15 (just committed on this branch; read its handoff `handoffs/par2-p15.md` first), the gateway of P16 and the K9 simulator, all in the base. Known base failures you do not fix: `tests/scaffold/workspaces.test.ts`, `tests/shared/shared-files.test.ts` (siblings not next to a worktree). The root `tests/db/migrate.db.test.ts` counts changesets of the branch-server: the orchestrator updates it at integration, do not edit it; run the branch-server database project from the workspace (`--runInBand`), the root `test:db` does not run it. Commit trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` on EVERY commit.

Done when: sections 0 to 7 ticked (or each unticked line named with its reason), unit and database tests green, typecheck and lint of `services/branch-server` clean, database state equal to its baseline, containers destroyed, ownership check `L10`.
