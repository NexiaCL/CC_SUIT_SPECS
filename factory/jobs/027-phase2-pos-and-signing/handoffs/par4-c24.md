# Handoff par4-c24: ceremony of P24 (`pos-terminal-signing-journal-client`) and P25 (`pos-terminal-failover-client`), no database

Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/c24/CC_SUIT_POS`, branch `par/c24`, base `824b20e`, HEAD `a2955d1`, 3 commits (`686ab40` test, `ca67dfd` docs P24 and README, `a2955d1` docs P25), clean. Not pushed, not merged. `check-lane-ownership L15 --base 824b20e`: 4 paths, 0 outside. Specs workspace: ticks and reports only, nothing committed there. Glossary `build.py` ran (35 changes, 3 in progress); `in-progress.json` untouched, nothing published. No Docker, no AWS, no process of mine left (the jest seen in `ps` is lane c20's).

## Done
- P24 ticked: 7.1 to 7.3, 8.1 to 8.4, 8.6 to 8.8, 10.1, 10.2, 11.1, 11.3, 11.4, 12.1, 12.2. P25 ticked: 5.3, 9.1, 9.2, 10.1, 10.3, 10.4, 11.1, 11.2. Reports in each change's `reports/` (P24 two files, P25 one file plus a correction under the step-7 report). Design edits first: P24 `design.md` items 10 to 12 (`FISCAL_POLICY` already declared by P10 with a production default; `consultOnce`), P25 `design.md` section "Differences found by the build".
- Docs: `packages/fiscal-client/docs/fiscal-client.md`, `docs/failover.md`, provider part of `apps/terminal/src/app/features/supervisor/README.md` (says plainly the provider is not built).
- New test `cadence-constants.test.ts` (2 tests): the 10 s probe and 60 s recovery cadence had none.

## Verified (real)
fiscal-client unit 29 suites, 291 tests, 0 skipped (289 before the new file: the "290" of the P25 report was a miscount, corrected); store-sqlite conformance 94, unit 42 suites 366, `check:store-migrations` ok; terminal 53 files 508; tsc and eslint exit 0; `terminal:build` and `check:terminal-build` ok, bundle test 9 of 9 on a real dist. 7 new P24 mutations and the 5 P25 mutations each fail the suite, restored.

## Open, with reason
P24 2.2, 2.4, 4.4, 11.2 and P25 1.5, 1.6, 3.3, 5.1, 5.2, 10.2 (screens, provider timer, wiring: design rework; `supervisor.providers.ts` still `[]`). P24 9.1 and P25 8.1 (MFL on 3401 not running). P24 8.5 and P25 0.2 (`verify:fast` exit 1 at the root `test:unit`: `workspaces` and `shared-files`, known red; `store-sqlite` `migrate-kill` red too).

## Risks and decisions needed
- 5.1 order: build it only after the user's rework fixes the screen signals; a provider without the probe timer reads BLOCKED forever.
- P24 8.8 is ticked while 8.5 is open (brief lists 8.8); say if you want it unticked.
- `apps/terminal/dist` exists in the worktree from the build (git-ignored).
