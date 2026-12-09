# Lane L1 brief: sale domain and terminal identity (job 027d-wave1-L1-sale-identity)

Repo: CC_SUIT_POS (agent cc-pos-agent). Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-L1/CC_SUIT_POS`, branch `factory/027-L1`, from the tag `027-wave-1-base` of the integration branch `factory/027-phase2-pos-and-signing`. Node 22. No Docker needed. First thing: `npm ci` in the worktree (keep node_modules out of git). Siblings for read-only reference through `VENDOR_SIBLINGS_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-siblings`.

Changes, in this order. Paths: `openspec/changes/<change>/` in the specs workspace.
| Session | Change | tasks.md sections (unchecked lines) |
|---|---|---|
| S1 | pos-terminal-sale-domain (P01) | 0 to 3 (21) |
| S2 | P01 | 4 to 5 (20) |
| S3 | P01 | 6, 7, 7b, 7c, 8 (25) |
| S4 | pos-terminal-enrolment-and-identity (P04) | 0 to 3 (24) |
| S5 | P04 | 4, 4b, 5, 6 (18) |
| Gate | P01 sections 9 to 13, P04 sections 7 to 11 once; sections 14 and 12 are the orchestrator's |

Owned paths: `packages/pos-core/src/{sale,checkout,idempotency,permissions,identity}/**`, `packages/pos-core/conformance/sale/**`, `apps/terminal/src/app/features/enrolment/**`, `packages/store-sqlite/src/repositories/device-credential.sqlite.ts` and `src/migrations/identity/devices.index.ts` (the L1 identity manifest, range 600 to 649). Everything else is read-only; check with `node scripts/check-lane-ownership.mjs L1 --base 027-wave-1-base`.

Frozen inputs (never edit): E4 `@cc-suit/store-ports`, `@cc-suit/device-ports`; E5 `@cc-suit/sync-core` contract; `vendor/pos-domain`, `vendor/k4`, `vendor/fiscal-port` (port types for the totals check, test signer), `vendor/k2/contracts/k2/examples/**` (golden tokens, proofs). Amendments already in the task text: A-2 (P04 owns the LAN proof builder: `DeviceAuth`, `lanHeaders`, `createLanFetch`, `registerLanKey`, `recoverLanAuth`), A-3, A-5, A-8, A-11, A-14 (P01 owns `formatDecimal` and its vectors), A-25. The E1 issuer is not merged yet: P04 verifies against the K2 fixtures and a fake issuer.

Lane gate: root `npm run verify` green, lane ownership 0 outside, conformance green, mutation spot checks of P04 section 6. Report: `reports/lane-L1-gate.md`.
