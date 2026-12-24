# Design: shared drift check lists POS and MFL (E8)

Sources: `../CC_SUIT_ADMIN/scripts/check-shared-drift.sh` (identical to MAESTRA's, `diff` empty), `../CC_SUIT_TENANT_ADMIN/scripts/check-shared-drift.sh` (the K9 section, `K9_DEFAULT_CONSUMERS=(../CC_SUIT_POS)`), `../CC_SUIT_ADMIN/tests/shared/check-shared-drift.test.ts` (identical in MAESTRA), `../CC_SUIT_TENANT_ADMIN/tests/shared/check-shared-drift-k9.test.ts`, `architecture.md` D-3 rule 2 ("a missing sibling prints a warning so one checkout still verifies, and the Phase 2 acceptance run requires all siblings present") and risk R-12, `pos-terminal-scaffold` design.md (shared files decision, vendor table) and `pos-mfl-scaffold` design.md (shared files decision, section D2). No tax or SII statement.

## Context: how the script decides

For each sibling, the script (1) compares every line of its own `test-support/SHARED_MANIFEST.sha256` with the sibling's file bytes, and (2) lists the sibling's own shared files and reports any that the own manifest lacks ("only in <sibling>"). The shared set is computed by `list_shared_files`: `test-support/tenant-isolation/**`, `scripts/check-commit-msg.mjs`, `check-secrets.sh`, `check-changelog.mjs`, `tsconfig.base.json`, `eslint.config.mjs`, `jest.config.base.cjs`, and every file directly in `.githooks/`. `scripts/check-shared-drift.sh` itself is not in the set (the TENANT_ADMIN copy differs from the other two by the K9 section). A missing sibling directory prints a warning and is skipped.

## Goals / Non-goals

Goals: the three Phase 1 repos detect drift against POS and MFL; one checkout still verifies; an acceptance run can demand all five; no double output.
Non-goals: editing POS or MFL scripts (S-1 frozen, see D2), changing the shared set, moving the script into the shared set (it differs by repo today; unifying it is a separate proposal, OQ-E8-3), a K9 comparison of `vendor/k9` (POS's own vendor check does that).

## D1. The default list

`DEFAULT_SIBLINGS=(../CC_SUIT_ADMIN ../CC_SUIT_MAESTRA ../CC_SUIT_TENANT_ADMIN ../CC_SUIT_POS ../CC_SUIT_MFL)` in the three scripts. Order is the order of output. The repo's own entry is skipped by the existing real-path test (`[ "$sibling_real" = "$ROOT" ] && continue`).

Effect with the five repos side by side: each Phase 1 script prints four `identical to` lines. With only the three Phase 1 repos: two lines and two warnings (`sibling ../CC_SUIT_POS not found, skipped`, same for MFL), exit 0.

## D2. Why POS and MFL scripts stay as they are

The comparison is a byte equality of a fixed set of files. If ADMIN equals MAESTRA, TENANT_ADMIN, POS and MFL on that set (both directions of "only in"), then POS equals MFL on it too. Equality is transitive, so the POS and MFL scripts do not need each other in their lists. Their S-1 specs fix the three-path call (`mfl-drift-and-key-guard` scenario "Npm script uses the three siblings"), and the P23 gate runs the Phase 1 scripts with all siblings present. UNCONFIRMED only in one case: a file that exists in POS and MFL but in none of the Phase 1 repos is reported "only in" by every Phase 1 script, so it is caught as well.

## D3. The K9 consumer loop

`"${siblings[@]}" "${K9_DEFAULT_CONSUMERS[@]}"` iterates the explicit or default siblings and then the K9 defaults (`../CC_SUIT_POS`). After D1, POS is in both, and a repository that has a `contracts/k9` folder would be compared and reported twice. Fix: build a list of real paths, skip a path already seen, then loop. A consumer without `contracts/k9` is skipped silently as today.

Fact to record, not to change: E3 puts the K9 copy at `vendor/k9/contracts/k9/...` (source-relative paths under the vendor folder, vendor table of `pos-terminal-scaffold` design.md, row `vendor/k9/`), so `../CC_SUIT_POS/contracts/k9` does not exist and the K9 section never compares POS. The comparison of that copy with TENANT_ADMIN is done by POS's `check-vendor-drift.sh`, which also checks `vendor/k9/contracts/k9/SHARED_MANIFEST.sha256` against the POS manifest. A K9 comparison from TENANT_ADMIN into `../CC_SUIT_POS/vendor/k9` would duplicate that and is OQ-E8-2 (default: no).

## D4. `--require-all`

`bash scripts/check-shared-drift.sh --require-all [<sibling>...]` behaves as the default call but a sibling path that is not a directory is an error (exit 1, message `required sibling not found: <path>`). It applies to the explicit list when one is given and to the default list otherwise. Without the flag nothing changes. It is not wired into `verify`: lanes run in worktrees without siblings. The P23 gate and the wave 5 gate call it. `--write` combined with `--require-all` is refused (usage error). Arguments are parsed so that `--require-all` may come first or last.

## D5. Extra files in a new sibling

A hook or script added to a shared path in POS or MFL alone is reported by every Phase 1 script as `<file> (only in ../CC_SUIT_POS)` and exits 1. This is the intended behaviour: a new shared file is added to the five repositories at once (the rule of `pos-terminal-scaffold` requirement "Never edited in POS alone"). The error text gets one extra line naming the rule: `a shared file is added to all five repositories together; see docs/dev-environment.md, Shared files`.

## D6. Documents

`docs/dev-environment.md` "Shared files" of the three repos: the command and the five-entry default list, the warning rule, `--require-all`. `docs/onboarding-new-unit.md` of ADMIN and TENANT_ADMIN, where it says `CC_SUIT_POS` keeps only a README, is not edited by E8 beyond the sibling list sentence (the file is a Phase 1 onboarding note; a larger rewrite is not E8).

## Risks and trade-offs

| Risk | Mitigation |
|---|---|
| A lane worktree sees two more warnings | Warnings only; the lane check of the factory ignores them |
| POS or MFL have a pending shared-file change when E8 merges | Wave 5 gate runs the five-repo check before the merge; a mismatch is fixed in the repo that moved first |
| The TENANT_ADMIN script differs from the other two, so a fix to the dedup is not copy-paste | The dedup is only in TENANT_ADMIN; the other two have no K9 section; the three diffs are different by design and the test of each is its own |
| `--require-all` forgotten in the acceptance run | P23 task group 1 runs it and a test in P23 greps the gate script for the flag |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-E8-1 | Should POS and MFL default lists also name each other and the Phase 1 repos | No (D2). S-1 frozen, transitive |
| OQ-E8-2 | Compare `../CC_SUIT_POS/vendor/k9` from TENANT_ADMIN | No (D3). POS's vendor check does it |
| OQ-E8-3 | Move `check-shared-drift.sh` itself into the shared set | No, a separate proposal. The three copies differ on purpose (K9 section) |

## Update 2026-12-24 (decided by the user: option A, build now without MFL)

- **E6 is not built.** `../CC_SUIT_MFL` has no `scripts/check-shared-drift.sh` (MFL waits, "POS first"). The five-entry default list of D1 stays: a missing MFL is the warning already specified, exit 0. `--require-all` (D4) fails until MFL exists, which is the intended gate for P23.
- **Paths.** In ADMIN, TENANT_ADMIN and MAESTRA the script, its tests and `test-support/` live under `backend/` (`backend/scripts/check-shared-drift.sh`, `backend/tests/shared/`); docs stay under `docs/` of the repo. Read every path of this change with that prefix.
- **D1 of shared-files (2026-12-23) already aligned the shared files** (`eslint.config.mjs`, `scripts/check-secrets.sh`) in the four repos, so with POS beside them the four-repo comparison must print `identical to` for POS once the siblings are on `qa` at `824b20e` or later. Expected lines with the four repos side by side: three `identical to` and one warning for MFL.
- Task expectations of "four `identical to` lines" (3.3, 4.5, 7.1) read "three `identical to` lines and the MFL warning" until MFL exists.

## Update 2026-12-24 (build lane par5-e8: differences found against `origin/qa`)

- **Sibling paths read `../../CC_SUIT_X`.** The scripts run with the backend folder as root, so the default list is `../../CC_SUIT_ADMIN ../../CC_SUIT_MAESTRA ../../CC_SUIT_TENANT_ADMIN ../../CC_SUIT_POS ../../CC_SUIT_MFL` and every message prints that spelling (`identical to ../../CC_SUIT_POS`, `required sibling not found: ../../CC_SUIT_MFL`, `(only in ../../CC_SUIT_POS)`). Read every `../CC_SUIT_X` of the specs and tasks as `../../CC_SUIT_X`. Tests for the default list use a nested fixture (`<parent>/CC_SUIT_X/backend/...`).
- **The scripts and tests are not identical today.** ADMIN and MAESTRA scripts differ in their two-entry default lists (each omits itself); the TENANT_ADMIN list has three. The new list is the same five entries in all three, so after E8 the ADMIN and MAESTRA scripts are identical and TENANT_ADMIN differs by the K9 section only. The ADMIN test file also holds the "accepted deviations" cases that the MAESTRA and TENANT_ADMIN files lack, so the copy to MAESTRA and the edit in TENANT_ADMIN bring them in; TENANT_ADMIN keeps its own K9 test file.
- **Accepted deviations.** The scripts read `scripts/shared-drift-accepted.txt` (accepted differences print `accepted deviation:` and do not fail). The extra rule line of D5 is printed only with an unaccepted drift report. The accepted file is not changed.
- **K9 default consumer** is `../../CC_SUIT_POS`; the K9 consumer check also accepts `backend/contracts/k9`. The de-duplication key is the real path after that adjustment.
- Baseline is `origin/qa` (ADMIN `e484205`, MAESTRA `9a7df87d`, TENANT_ADMIN `8cdaf2f`), not `main`.
