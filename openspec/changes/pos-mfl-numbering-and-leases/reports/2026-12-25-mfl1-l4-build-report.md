# M04 build report (MFL run 1, lane l4): stopped at a section boundary

Commits on `mfl1/l4`: `2ed515d` packages/numbering; `5d5d0dd` envelope encryption; `305f9d5` btree_gist test.

## Done (tasks ticked)

- 0.1 to 0.3 (port overrides of the run rules: 55440, 56440, `mfl1-l4`).
- Section 1, all of it: `FolioRange`, `size`, `subtract`, `allocate`, `overlaps`; `nextLeaseState` (5 x 4, 8 legal moves of 20) and `nextLedgerState` (8 states x 7 events, 9 legal moves); `gapsOf`; seeded property model (`test-support/prng.ts`, xorshift32; `test-support/model.ts`). Real run: 1,000 scenarios, 111,168 operations, I1 to I4 checked after every operation; the overlapping mutant fails at least one scenario; the same seed repeats the same operations and final state. `packages/numbering` unit: 6 suites, 94 tests in the workspaces run.
- Section 2, all of it: `EnvelopeCipher` and `KeyWrapService` port with a software fake (7 tests: round trip of 10,000 bytes, distinct IV and ciphertext, moved blob, tamper of ciphertext, tag and wrapped key, zeroing, only `encrypt` and `withPlaintext` on the class, log scan).
- 3.1: `btree_gist` is available to the migrator and an exclusion constraint on `(tenant_id =, int8range &&)` raises 23P01 (`services/fiscal-config/src/db/btree-gist.db.test.ts`); no fallback needed.

## Not started (remaining sections)

3.2 to 3.6 (13 tables, changesets `core/0003` to `0009`, `numbering/0100` to `0103`, harness registrations), 4 (conventions, legal entities), 5 (certificates, CAF; needs `node-forge` and `fast-xml-parser`, which are not dependencies and cannot be added in a lane: request for the orchestrator), 6 (leases, ledger, alerts), 7 (HTTP surface), 8 to 12 (review, run, curl, docs).

## Assumptions

Ledger events are `assign`, `skip`, `orphan`, `submit`, `accept`, `reject`, `annul`; `skip` is the gap found at lease return and moves `available` to `skipped`. The property model keeps `held` as one range per lease and treats an annulled skipped number as a ledger state only (it stays inside the held range), so I3 counts it as held.
