# POS skeleton review (E3 task 17.3), 2026-12-09

Reviewer: Opus, read-only, against parallel-plan.md section 3.1 and section 6. Skeleton: branch `factory/027a-wave0-pos-skeleton` (E3, E4, E5 code).

Rows 1 to 14: OK for 1, 3, 4, 5, 6, 7, 9, 10, 11, 13, 14. RISK for 2 (no `@cc-suit/k2` alias; fiscal-port aliases are known guesses), 8 (nothing defines how migration files reach the bundle) and 12 (`vendor/k2` and `vendor/fiscal-port` still PENDING).

Ownership: no two lanes of the same wave own the same path. L15 is wave 4 and L17 wave 5 in ownership.json (the brief said 2 to 3), no conflict.

Verdict: FIX FIRST.
1. Migrations: per-area manifest files, each owned by its area lane, so that no lane edits a central list in the same wave (identity split between L1 6xx and L9 650 to 699). Document the rule in `packages/store-sqlite/README.md` and `docs/onboarding-lanes.md`.
2. `vendor/k2` and a `@cc-suit/k2` alias before wave 1 (needs E1 contract files, section A1 of lane 0C).
3. `ownership.json`: L5 gets the exclude `services/sync/db/changelog/reporting/**` (L17's). Optional, taken: L2 excludes the range guard and `stub-fails/**` of store-sqlite.

Status of the fixes: see the lane 0A fix-up session and lane 0C below in the board notes.
