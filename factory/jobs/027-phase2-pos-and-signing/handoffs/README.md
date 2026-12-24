# Handoff index: POS parallel run of 2026-12-22

Four lanes ran in parallel from `par/base` (= `origin/qa` at `077741f`) in worktrees under `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/<lane>/CC_SUIT_POS`. Nothing was pushed. The lane briefs and rules are in `../briefs/par-*.md`; the activities that allow the run are in `../parallel-run-2026-12-22.md`.

| Lane | Branch | HEAD | Commits | State | Handoff |
|---|---|---|---|---|---|
| P14 sync-up client | `par/p14` | `15ca22f` | 9 | sections 0 to 9 done; 10 to 16 open | `par-p14.md` |
| P24 fiscal journal client | `par/p24` | `93514cc` | 6 | range closed except 2.2, 2.4, 4.4; integration patch ready | `par-p24.md` |
| P20 cloud reporting | `par/p20` | `b3386b4` | 6 | sections 0 to 4 done except 4.5 (load test red) | `par-p20.md` |
| ver (ceremony of built changes) | `par/ver` | `4d2594d` | 6 | ceremony mostly closed; `verify:fast` boxes open | `par-ver.md` |

## What the orchestrator must do before merging into `qa`

1. ~~Fix the L1/L2 ownership overlap~~ **Done on `par/integration`** (2026-12-22): `ownership.json` now excludes `packages/store-sqlite/tests/repositories/device-credential.sqlite.test.ts` from L2, which L1 owns; the plan table (section 6 of `../parallel-plan.md`) was updated first. `npm run check:ownership` exits 0 (133 tests). The fix must travel with the merge into `qa`, because `qa` still has the overlap.
2. **Decide `check:shared-drift`** (red on the base since the hooks commit `5e756d0`): regenerate the POS manifest, or copy the POS hooks to the three siblings.
3. **Apply the P24 integration patch** (`pos-terminal-signing-journal-client/reports/3.4-integration.patch`, 7 files, `git apply --check` passes on `par/p24`): it includes a real defect in `src/adapter/wipe.ts` (a wipe of a store with a fiscal journal row fails with `FISCAL_JOURNAL_APPEND_ONLY`).
4. **Merge order** into `par/integration`: `par/ver`, `par/p24` (then the patch), `par/p14`, `par/p20`. `package-lock.json` is regenerated, never merged by hand. Run `npm run verify:fast` after each merge.
5. **Push to `qa` only with the explicit OK of the user** (a push triggers `ccsuite-possync-qa-release`).
6. **Decide the P20 load test** (see `par-p20.md`): a stored `completed_at` column on `sync_item` (a P12 table) or a different limit.

## How to resume a lane

Start a new `cc-pos-agent` (stopped agents cannot be resumed), give it `../briefs/par-rules.md`, the lane brief, the handoff file of the lane and the section range under "Left to do". Use the same worktree and branch (the worktree keeps `node_modules`; if it was removed, clone it with `cp -Rc` from another worktree after one `npm ci` on a clean tree). Node 22: `/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin`. Commit types: `feat fix docs test refactor chore build ci perf revert` only (the hook rejects `wip`). Only `p20` uses Docker, `COMPOSE_PROJECT_NAME=par-p20`, always through `scripts/with-docker-slot.sh`.

## Integration branch (local, not pushed)

`par/integration` in `.factory-worktrees/par/integration/CC_SUIT_POS`: `par/base` plus `par/ver`, `par/p24`, `par/p14`, `par/p20` merged in that order with no conflicts (167 files), then the P24 integration patch and the wipe test in one commit (`b414b8d`, 8 files). Not applied there: the L1/L2 ownership fix, the shared-drift decision, the P20 load-test decision. Independent re-run by the orchestrator on the lane branches: `sync-core` 64 suites, 822 tests; `fiscal-client` 18 suites, 158 tests; typecheck and lint of both green. Verification of the integration branch itself: see the log of the orchestrator run (`typecheck`, `lint`, `store-sqlite` unit and conformance).

## Merged into `qa` (2026-12-22)

`par/integration` was pushed to `qa` of `CC_SUIT_POS` as a fast-forward: `077741f..7518a60`, 36 commits (the four lanes, the P24 patch, and the orchestrator fixes below). Orchestrator fixes in that push: the L1/L2 ownership overlap (`0e8e23f`); `check:shared-drift` (`249edc4`: manifest refreshed, siblings that keep their sources in `backend/` are read there, the three hooks that `cd` into the layout are not compared between repositories); the skeleton tests brought to the built features, the hooks fixture without `DISABLED`, and a test that pins `DISABLED` (`cd0f9cd`); the lint ignores `**/dist/**` and `**/.serverless/**` (`7518a60`).

`npm run verify:fast` after the merge (Node 22, from the worktree): typecheck, lint, check:secrets, service-changelogs, vendor, vectors, no-key-deps, shared-drift, ownership and i18n pass; the unit run has 5 failing tests of 643 (635 pass, 3 skipped), all from causes that exist on the base:
- `workspaces` (the sibling `.nvmrc`) and `shared-files` (the three siblings): look for repositories next to the clone and fail in a worktree layout.
- `serverless-package` of the gateway: `tsc -p tsconfig.build.json` exits 2 (TS6059, `rootDir` against `packages/cloud-kit`). The same failed build leaves 26 `.js` files in `packages/cloud-kit/src` and `vendor/k9/src`, which makes `vendor/k9` ("no junk") and `verify-chain` (the vendor step) fail when the whole unit run goes through. Fix: package the gateway as `sync` and `reporting` do (`scripts/bundle.mjs`, esbuild), which belongs to P16.
- Open items that do not need the lanes: the P20 load test (4.5), the decision of the timezone and report roles, the two files that really drifted between POS and the three siblings (`eslint.config.mjs`, `scripts/check-secrets.sh`) and that the three siblings differ from each other.

## Run 2 (2026-12-22/23): P15, P17, P18, P25

Lanes (briefs `briefs/par2-*.md`, handoffs `par2-p15.md`, `par2-p17.md`, `par2-p18.md`, `par2-p25.md`): `par/p15` (P15 then P17, same branch, lane L10), `par/p18` (L9), `par/p25` (L15). Base `origin/qa` `6c923bb`. Integration: branch `par2/integration`, worktree `.factory-worktrees/par/integration2/CC_SUIT_POS`, local, NOT pushed (35 commits over qa).

Orchestrator fixes on top of the lanes: `tests/db/migrate.db.test.ts` (probe copy leaves out the real changesets; a second run applies nothing), `tests/db/changelog-roles.db.test.ts` (counts the `--changeset` headers), `packages/pos-core/src/identity/lan-surface.test.ts` (the LAN verifier `services/branch-server/src/lan/` may name the proof; `android` build output skipped), `package-lock.json` (`ws` of the branch server).

Independent verification (integration2): `verify:fast` red only for `workspaces` and `shared-files` (siblings not next to a worktree, same at the base); `terminal:build`, `check:terminal-build`, `check:image`, root `test:db` (52) all green; branch-server unit 359, database project 172 (`npx jest --selectProjects db --runInBand` in the service); sync-core 1,066; fiscal-client 289 (the agent said 290: a miscount of the report). Containers of project `par2-int` destroyed.

Open for the user: the F-10 finding of P15 (task 11.4), `npx --yes esbuild@0.28.1` in the image build (no lockfile integrity), commit `90fcf01` without the Co-Authored-By trailer, P25 edits to P24 files (`client.ts`, `types.ts`, `journal-entry.ts`, `index.ts`), P18 task 9.3 (frozen contracts), P18 `DeviceAuth` cannot force a token renewal.
