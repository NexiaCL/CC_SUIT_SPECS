# Shared drift check lists POS and MFL as siblings (E8)

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E8 of `architecture.md`. Gate change of wave 5.

- **Target repos**: `../CC_SUIT_ADMIN`, `../CC_SUIT_TENANT_ADMIN`, `../CC_SUIT_MAESTRA` (one lane, one repo at a time). Domain agents: `cc-admin-agent`, `cc-tenant-admin-agent`, `cc-maestra-agent`.
- **Roadmap increment**: gate (the five repositories of the platform share files by copy, `architecture.md` D-3 and risk R-12).
- **Wave**: 5 (orchestrator lane "Orch" of `parallel-plan.md` section 4, no Docker). **Depends on**: E3 (POS has `scripts/check-shared-drift.sh` and `test-support/SHARED_MANIFEST.sha256`) and E6 (same for MFL), both merged. **Depended on by**: the P23 acceptance run (its gate requires "sibling drift checks green with all siblings present").
- **Frozen inputs** (read only): S-1 changes `pos-terminal-scaffold` (spec `pos-workspace-monorepo` requirement "shared files", the shared-files decision and the vendor table row `vendor/k9/` of its design.md) and `pos-mfl-scaffold` (spec `mfl-drift-and-key-guard` requirement "Shared files are byte-identical with the Phase 1 repositories", design D2). Their default sibling lists stay as built (the three Phase 1 paths). Code read on `main`: `../CC_SUIT_ADMIN/scripts/check-shared-drift.sh` (identical in `../CC_SUIT_MAESTRA`), `../CC_SUIT_TENANT_ADMIN/scripts/check-shared-drift.sh` (adds the K9 section), the three `tests/shared/check-shared-drift*.test.ts`.
- **Owned paths** (amends the plan row E8, which names only the script list): in each of the three repos `scripts/check-shared-drift.sh`, `tests/shared/check-shared-drift.test.ts`, and for TENANT_ADMIN also `tests/shared/check-shared-drift-k9.test.ts`; the sibling sentence in `docs/dev-environment.md` (ADMIN, TENANT_ADMIN, MAESTRA) and in `docs/onboarding-new-unit.md` where it lists the siblings. The plan row should name the tests and docs, because a change to a script without its test breaks the TDD rule.

## Why

The three Phase 1 repos list only each other in `DEFAULT_SIBLINGS` (`../CC_SUIT_ADMIN ../CC_SUIT_MAESTRA ../CC_SUIT_TENANT_ADMIN`). POS and MFL copy the shared set (`tsconfig.base.json`, `eslint.config.mjs`, `jest.config.base.cjs`, the three check scripts, `.githooks/*`, `test-support/tenant-isolation/**`) from MAESTRA, and their own scripts compare against the three. The reverse direction does not exist, so a change to a shared file in a Phase 1 repo that is not copied to POS and MFL is not caught by the Phase 1 repo's `npm run verify`; it is caught only when someone runs POS or MFL verify. The check is also one-sided in a second way: `list_shared_files` of a sibling can hold a file that the own manifest does not have ("only in"), so an extra hook added in POS alone fails the Phase 1 repo only after E8.

R-12 of `architecture.md` (shared code drift across five repos) names this: five repos now carry the files. Listing POS and MFL is the cheap control.

## What Changes

1. `DEFAULT_SIBLINGS` of the script becomes `(../CC_SUIT_ADMIN ../CC_SUIT_MAESTRA ../CC_SUIT_TENANT_ADMIN ../CC_SUIT_POS ../CC_SUIT_MFL)` in the three repos. The repo itself is still skipped by real path. Explicit arguments still override the list.
2. A missing sibling is still a warning and not a failure (a lone clone and every factory worktree, where siblings are not beside it, keep verifying). The acceptance run requires all five present: a new option `--require-all` makes a missing default sibling exit 1 (used by the P23 gate and the wave 5 gate, not by `verify`).
3. TENANT_ADMIN only: the K9 consumer loop is `"${siblings[@]}" "${K9_DEFAULT_CONSUMERS[@]}"`. With POS now in both lists a K9 consumer would be compared twice and print its line twice. The loop is de-duplicated by real path. The behaviour for POS stays "skipped silently unless it has a `contracts/k9` folder"; E3 places the K9 copy in `vendor/k9/`, whose drift is checked by POS's own `scripts/check-vendor-drift.sh`, so no K9 comparison of POS happens here (see `design.md` D3).
4. Tests and docs follow (TDD: the tests come first).

No shared file changes content. No manifest changes. POS and MFL scripts are not edited (their lists are S-1 frozen; the comparison is transitive, `design.md` D2).

## Capabilities

### New Capabilities

- `shared-drift-sibling-list`: the five-entry default list, the warning for a missing sibling, `--require-all`, extra files in a new sibling.
- `shared-drift-consumer-dedup`: the K9 consumer loop compares each real path once.

### Modified Capabilities

None as a delta file. They refine the behaviour specified by `pos-platform-dev-environment` (shared files, design D1) which is not edited.

## Impact

- Three scripts, three or four test files, up to six doc sentences. No dependency, no contract, no shared-set content.
- `npm run verify` of the three repos: with five siblings present it also compares POS and MFL; with fewer it prints warnings only. A factory lane (worktree) sees warnings, not failures.
- Risk: a legitimate file that POS or MFL adds to the shared set paths (for example `.githooks/pre-push-lanes`) now fails three repos. Mitigation in `design.md` D4: the rule is unchanged (a new shared file is added to all five at once).
