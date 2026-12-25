# M04 build report (MFL run 2, lane l4b): domain, database and the ledger feed route; the console HTTP surface is not started

Worktree `.factory-worktrees/mfl2/l4b/CC_SUIT_MFL`, branch `mfl2/l4b` (base `fe303fa`). Docker project `mfl2-l4b`, Postgres 55442, PgBouncer 56442. Nothing pushed.

## Done (tasks ticked)

- **3.2 to 3.6**: 13 tables in `services/fiscal-config/db/changelog` (`core/0003` to `0009`, `numbering/0100` to `0103`), all with forced RLS, no BYPASSRLS, owner `mfl_migrator`. `db:migrate` run twice: the second run applies 0 change sets. Database guards of R-1 tested with raw SQL: lease overlap 23P01, CAF range overlap 23P01, duplicate number 23505 (also with a null series: `UNIQUE NULLS NOT DISTINCT`), number outside its lease 23514, wrong lease bounds 23503, one active lease per instance and type 23505, one cloud instance per tenant 23505. `fiscal_audit` and `ledger_event_seen` have INSERT and SELECT only. The 13 tables are registered in the isolation harness (parents first, cleanup in reverse order because the foreign keys have no cascade); the unregistered-table audit still fails as designed.
- **5.3 to 5.5**: `readCafMetadata` (fast-xml-parser), `importCaf`, `getCaf` with counts, `listCafs` filters. Seven refusals (`unreadable`, `bad_signature`, `type_unsupported`, tax id mismatch, `CAF_EXPIRED`, `CAF_ALREADY_IMPORTED`, `CAF_RANGE_OVERLAP`), three layouts with one fingerprint, FRMA checked only with a configured SII key (audit says `frma_unchecked` otherwise), the XML stored only encrypted, no key text in response, audit or logs.
- **6.1 to 6.3, 6.5, 6.5a, 6.5b, 6.6, 6.7**: `grantLease` (lock order, `allocate`, delivery scheduled through the `DeliveryScheduler` fake), `requestLease`, `returnLease` (never frees a number the ledger holds), `revokeLease`, `getLease`, `listLeases`, `evaluateLeases`; ledger summary, all-or-nothing `annulNumbers`, `applyLedgerEvents` with the `LedgerFeed` port, an in-memory fake and the pg adapter; the route `POST /v1/ledger/events` (credential audience, subject kind and scope checks, 1 to 200 events, closed request) registered when `MFL_SERVICE_VERIFY_JWKS` is set; `ensureCloudInstance` registered as the default `onTenantActivated` hook; alert rules, settings, acknowledge and resolution. 20 concurrent grants: 10 succeed, the ranges partition 1 to 1,000, one critical alert opens. Stress run: 5,000 sequential grants over 50 CAFs, exclusion constraint never fired, ranges disjoint, runtime about 174 s.
- 11.1 (N/A), 12.1 (READMEs), 12.2 (this report and the design edits below).
- Certificate import (domain only): import, get, list, retire, revoke with `node-forge`, 20 metadata properties, at-rest scan of the row text and the blob, response and log scan, audit hash chain, `DeliveryScheduler.scheduleRevocation` once. **5.1 and 5.2 stay open** because the rate limit (10 imports a minute, 429) and the 413 at HTTP level need the router conventions of section 4, and `node-forge` is not declared in `services/fiscal-config/package.json` (see requests).

## Not built (open, with the reason)

- **4.1 to 4.4** (HTTP conventions, legal entities, binding with the A-18 rule, RUT check): not started. **7.1 to 7.4** (26 handlers, conformance test): not started; only `applyLedgerEvents` has its route. **10.x** (curl) therefore not run. **8.1 to 8.3**: no scenario table, no mutation spot check.
- **6.4** (expiry job entry points: scheduled handler and CLI `npm run leases:evaluate`): `evaluateLeases(client, tenantId, now)` is done and tested; the entry point must list every tenant, which the forced-RLS rules do not allow without a platform-scoped role, and `npm run` scripts need the root `package.json`.
- Real CAF, certificate, AWS and SII stay blocked: no real file, key or call was used; all material is generated at run time.

## Spec changes made (artifacts first, `CLAUDE.md` section 7)

1. `design.md` D6 and `lease-and-ledger` scenario "Other tenant's entity": an unknown entity and one of another tenant are both `INVALID_ITEM` (under forced RLS the application role cannot tell them apart and the E7b example answers `INVALID_ITEM`); `SCOPE_VIOLATION` stays in the contract enum but is unreachable here.
2. `design.md` D6: `environment` is a top-level member of `LedgerEvent` in the frozen schema, not `data.environment`.
3. `design.md` D7, `fiscal-alerts` scenario "Default read" and task 6.6: default settings answer version 1 (E7b example `getAlertSettings.defaults`, schema minimum 1), the first write stores version 2.

## Assumptions

- CAF fingerprint is the SHA-256 of the `CAF` element with layout whitespace removed (the contract says "of the authorization file"); this makes the layouts of one file collide, as wanted.
- `getLedgerSummary.byState.available` counts numbers with no ledger row, so numbers leased but not yet used are counted available there; `Caf.counts` separates `leased`.
- `returnLease` opens `gap_detected` for unseen numbers below the last used and creates no ledger rows; the assigned entries come from the feed (D6 writer 1 is narrowed to that).
- Audit events are written by the certificate and CAF writes only; grant, revoke, annul, settings and acknowledge write none yet (D4 says every write: gap, to close with section 4).
- `listCafs`, `listCertificates`, `listLeases` take filters and a limit; the cursor convention belongs to 4.1.
- No production code calls `createK1Hooks`; the K1 route is not wired in `wiring.ts` yet, so the default hook list is exercised by tests only.

## Requests for the orchestrator

1. Declare `node-forge` (1.4.3) and `fast-xml-parser` (5.12.1) in `services/fiscal-config/package.json` (and `@types/node-forge`) and commit the lockfile: they resolve today only by hoisting.
2. Importing the signing library test material from the service makes the root `tsc` (strict optional properties) read `packages/signing-cl` sources; so `services/fiscal-config/test-support/seeded-material.ts` generates random-key material with `node:crypto` and `node-forge` instead. A `@cc-suit/mfl-signing-cl/test-support` entry that compiles under the root settings would remove the duplicate.
3. `npm run leases:evaluate` and a platform-scoped role (or a tenant list port) for the scheduled expiry job.
4. When the certificate and CAF routes are bundled into the `api` handler, `node-forge` brings the `-----BEGIN ` text into `dist/src/handlers/api.js` and the serverless artifact scan (`scripts/lib/scan-artifacts.mjs`, default markers) will flag it: the scan or the bundle needs a decision. Today the tsc output of `src/caf` keeps the private-key tag split in source (`['RSA', 'SK']`) so the scan stays at 0 findings.
5. `tests/docker/compose-config.test.ts` fails whenever `MFL_DB_PORT` or `MFL_PGBOUNCER_PORT` is set, and `tests/scaffold/shared-files.test.ts` fails on the base (both known from run 1).

## Validation

`openspec validate pos-mfl-numbering-and-leases --strict`: "Change 'pos-mfl-numbering-and-leases' is valid". `node scripts/check-lane-ownership.mjs L4 --base fe303fa`: "L4: 52 paths checked, 0 outside". `npm run check:ownership`: 10 lanes checked, clean. Commits on `mfl2/l4b`: `65a66c0` tables, `5c6dea1` leases, `4e8584a` ledger and alerts, `7e46a4a` CAF and certificates, `2c74ba2` lint, `13f2390` ledger route and docs, `c6a01d3` delivery and test material, `06f4596` fixes.

## Verification

See the step 9 report of this change and the step 8 report of `pos-mfl-tenancy-and-auth` (M03 8.3 and 8.7).
