# Handoff par5-e8 (E8 pos-shared-drift-siblings)

Branch `par/e8` in `.factory-worktrees/e8/CC_SUIT_<REPO>`, from `origin/qa`, not pushed.
- ADMIN `1102e0c` (list, `--require-all`, extra rule line, 17 new cases, docs). Shared tests 100, unit 1829 passed.
- MAESTRA `eef4ccf6` (script and test copied from ADMIN, docs). Shared 96, unit 1718 passed.
- TENANT_ADMIN `db12bb2` (same plus K9 consumer dedup by real path, 5 K9 cases). Shared 110, unit 1807 passed.
- typecheck and lint ok in the three; `npm run verify` not run (database). ADMIN `check:secrets` fails on an untouched e2e file (pre-existing).
- Design differences recorded in `design.md` Update (lane par5-e8): sibling paths are `../../CC_SUIT_X`, the scripts and tests were not identical, the accepted-deviations file exists. Report: `reports/2026-12-24-e8-build.md`.
- Left: tasks 2.3, 3.4, 4.6, 6.2, 6.3, 6.4, 7.1 (verify with database, five-repo real run once POS is on `qa` and MFL exists; `--require-all` fails until MFL exists). The glossary was rebuilt, not published.
- Merge note: the three scripts and test files change together; merge order does not matter, no shared file changed.
