# Phase 2 and Phase 2S acceptance (P23): criteria, propagation report, skew matrix, folio and in-doubt runs

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P23 of `architecture.md` (roadmap: all increments of Phase 2 and 2S). Verification-heavy: it builds test harness and scripts, no product code.

- **Target repos**: `../CC_SUIT_POS` (primary, agent `cc-pos-agent`: harness, Phase 2 criteria, skew matrix, stack script) and `../CC_SUIT_MFL` (agent `cc-mfl-agent`: Phase 2S criteria, folio property, in-doubt matrix). `../CC_SUIT_TENANT_ADMIN`, `../CC_SUIT_MAESTRA`, `../CC_SUIT_ADMIN` are run, not edited (their own suites and servers are started by the stack script; the fleet end-to-end of P21 runs from TENANT_ADMIN).
- **Roadmap increment**: gate of Phase 2 (`04-roadmap.md` section 6, criteria 1 to 13) and Phase 2S (section 7, criteria 1 to 10). Phase 2G (fiscal certification) is not part of it and is not claimed.
- **Wave**: 6, serial, exclusive Docker (`parallel-plan.md` section 4, "Wave 6, integration"). **Depends on**: everything above (all 47 other changes, with P22 allowed to be absent), E8 (`--require-all` drift check) and E0 (green baseline). **Depended on by**: the Phase 3 start and Phase 2G entry.
- **Frozen inputs** (read only; any difference found is a spec update against the owning change):
  - S-1: `pos-sync-upload-contract` (routes, ack levels, reject codes, alerts `COUNTER_ROLLBACK`, `KEY_REUSED_DIFFERENT_PAYLOAD`, `UUID_MISMATCH`, `LOST_SEQUENCE`, chaos suite scenarios), `pos-terminal-store-contract` (repositories, device fakes), `pos-mfl-fiscal-port` (63-case conformance suite, test signer, error codes, `apiVersion` "1"), `pos-mfl-admin-api-contracts` (OpenAPI, registry and outbox queue), `pos-device-credential-k2-extension` (device credential, token lifetime, revocation bound), `pos-terminal-scaffold` and `pos-mfl-scaffold` (scripts, ports, lane files).
  - Other S-2 changes by name (not yet written when this spec was written; their scenarios are read at build time): P01 to P21, P24, P25, M01 to M13, E0, E2, E8. Where this spec says "per P09" or "per M10" the build reads that change's requirement for the exact value.
  - Phase 1 code and docs: `../CC_SUIT_MAESTRA/src/feed/versions.ts` (K4 negotiation), `../CC_SUIT_TENANT_ADMIN/src/fleet-contract/version.ts` (K9 negotiation), `openspec/changes/pos-tenant-admin-fleet-dashboard/design.md` D5 and D7 (store rule, propagation report), `docs/pos-platform/02-technical-architecture.md` section 6.12 (PP-1).
- **Owned paths** (new; `parallel-plan.md` section 6 has no P23 row, wave 6 is "orchestrator". This amendment adds it): POS `tests/acceptance/**`, `tests/skew/**`, `scripts/acceptance/**`, `docs/acceptance.md`; MFL `tests/acceptance/**`, `scripts/acceptance/**`, `docs/acceptance.md`; this change's `reports/**`. No product source, no contract, no vendor file, no `package.json` script outside the two added entries (`acceptance:*`, listed in design D10) is edited. The scripts section of each root `package.json` is owned by lane 0A/0B; P23 runs after those lanes ended and touches only the `acceptance:*` lines, which is a plan amendment (OQ-P23-6).

## Why

Every earlier change proves its piece against fakes, in-memory servers or one container. Nothing has yet shown that the pieces work together under the roadmap's numbers: 200 offline sales exactly once, 1,000 baskets with matching totals, a price visible in 20 seconds, 50,000 fiscal numbers with no duplicate, a primary killed after commit. The architecture lists four risks as P23 guards: R-1 (folio duplication), R-2 (in-doubt matrix), R-3 (exactly-once chaos), R-4 (version skew) and R-7 (propagation). P23 is where each is run end to end, with a number, and where a failure goes back as a spec update instead of a quiet patch.

## What Changes

1. **Harness** (`acceptance-harness`): one stack script, one teardown, a memory budget, a fixed run order, seeds and a single targets file with every placeholder labelled, safety rules (certification test mode only, no real certificate or authority, no production endpoint).
2. **Phase 2 criteria 1 to 13** in three groups: sales and sync (1 to 4), till, returns, credentials, speed, isolation, stale replica (5 to 10), propagation, enrolment, fleet (11 to 13). Each has a run recipe, numeric thresholds, an independent oracle where a number is computed, and a mutation or positive control that proves the check can fail.
3. **Phase 2S criteria 1 to 10**, including the 50,000-request uniqueness run, the folio duplication property test run against the real ledger, 100 random kills, the key-material scans, the failover and in-doubt fault matrix (R-2), annulment, outbox, contingency without N2, port conformance, numbering administration and signature profile.
4. **Skew matrix** (R-4): 11 contract edges by 3 skews, each cell labelled REAL (two released versions exist) or SYNTHETIC (one version released, the neighbour is a negotiation fixture).
5. **Reports** (`acceptance-report`): one report per criterion, the propagation report, the skew matrix report and a summary, with verdicts MET, NOT MET, PARTIAL, NOT MEASURED or BLOCKED, never without a measured number, and a list of what the run does not prove.

## Capabilities

### New Capabilities

- `acceptance-harness`, `phase2-sales-and-sync-criteria`, `phase2-till-credentials-store-criteria`, `phase2-propagation-enrolment-fleet-criteria`, `phase2s-signing-criteria`, `version-skew-matrix`, `acceptance-report`.

### Modified Capabilities

None.

## Impact

- Tests, scripts and reports only, in two repos. Runs for a long time (design D9 gives the estimate) and alone on the machine.
- A failing criterion produces a finding with a seed and a command, and a spec update against the owning change. P23 never edits product code to pass.
- Honest limits (stated in every report): one host with loopback networking (latency lower bound, no clock skew between hosts), headless terminal harness for the 200-sale and 1,000-basket runs plus Playwright for the UI, no real hardware (P22 gated), a bridge double instead of the authority, certification mode only, placeholders for latency targets.
