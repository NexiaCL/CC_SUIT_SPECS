# POS terminal checkout UI (P07): scan, search, quantity, weighted items, void line, keyboard-first, timing, 200 offline sales

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P07 of `architecture.md`. Roadmap increment 2.3 (checkout core). Acceptance criteria 1 (200 offline sales), 3 (stamps on screen), 8 (speed, target labelled), 10 (stale replica warning and block, screen half).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.3 (first acceptance test: scan-to-line timing and the 200-sale offline test).
- **Wave**: 2. Lane L7 (with P08).
- **Depends on**: P01 (domain, catalogue reader, context contracts, and the shared amount formatter `formatDecimal` of `packages/pos-core/src/checkout/format.ts`, S-1 amendment A-14), P02 (SQLite adapter, used by the 200-sale run), P03 (replica status service and client, with `ReplicaCursorState.appliedSeq` of amendment A-3 and the `HttpPort`-based fetch type of A-8), P04 (single owner of `DeviceAuth`, `lanHeaders`, `createLanFetch`, `registerLanKey` and `recoverLanAuth`, amendment A-2; P07 only assembles). Soft: P06 provides the operator and the gate in wave 3; until then the fail-closed defaults of P01 apply.
- **Depended on by**: P08, P23 (criteria 1, 8), and the screens of P10 and P11 that start from the cart.
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-terminal-store-contract` (E4, as amended by S-1 A-3, A-8 and A-10): `LocalStore`, `SaleRepository`, `ReplicaCursorState` (with `appliedSeq`), `HttpPort`, `ScannerPort`, `ScalePort`, `ClockPort`, `SecureRandomPort`, fakes and tokens (`LOCAL_STORE`, `SCANNER_PORT`, `SCALE_PORT`, `CLOCK_PORT`, `SECURE_RANDOM_PORT`), `createInMemoryStore`.
  - `openspec/changes/pos-sync-upload-contract` (E5): the in-memory sync server and the reference driver of `@cc-suit/sync-core/conformance` (used to prove that 200 sales arrive once).
  - `openspec/changes/pos-mfl-fiscal-port` (E7): the test signer (`@cc-suit/test-signer`), only in the test helper of the 200-sale run.
  - `openspec/changes/pos-terminal-scaffold` (E3): routes `checkout` and `checkout/pay`, `STATUS_SLOT`, `shared/ui` loading and error components, `check:i18n`, the lane check.
  - `vendor/pos-domain` (barcode resolution and price engine, through P01), `@cc-suit/pos-core` `formatDecimal` and `packages/pos-core/conformance/sale/format-vectors.json` (P01, amendment A-14; imported, never copied), `vendor/k4/contracts/k4/consumer/*.expect.json`.
  - Same-repo changes of earlier waves: `pos-terminal-sale-domain` (P01), `pos-terminal-local-store-sqlite` (P02), `pos-sync-replica-client` (P03), `pos-terminal-enrolment-and-identity` (P04).
- **Owned paths** (lane L7, `parallel-plan.md` section 6): `apps/terminal/src/app/features/checkout/**` and the i18n key `checkout` of both catalogues. `features/checkout/testing/**` holds the test helpers. This change owns no amount formatter: `formatDecimal` is owned by P01 (`packages/pos-core/src/checkout/format.ts`) and is imported from `@cc-suit/pos-core`.

## Why

The checkout is where a cashier spends the day. It must take a scan, show a line, and keep up with a queue, with the network cut and with a keyboard (a mouse is a fallback). Criterion 1 is the proof that a full shift can be sold offline and arrive once; criterion 8 asks for a measured scan-to-line time. The domain rules are in P01; this change is the screen, the keyboard, the wiring of the replica and the two scripted proofs.

## What Changes

- **Checkout page** at route `checkout`: always-focused scan field (keyboard wedge and `ScannerPort`), cart grid, totals, key hints, quantity prefix `3*code`, search overlay, inline quantity edit, void line with permission and approval, weighted items through `ScalePort` with a typed fallback, unknown-code feedback and audit event, draft written after each line, draft recovery at start.
- **Start gate**: replica freshness (`canSell` of P03), the `SaleStartGate` of P06, the till (`TillContext` of P09) and the lease, with a visible reason; a sale in progress may be finished.
- **Wiring** in `checkout.providers.ts`: the replica client (`REPLICA_CLIENT` of P03) over the HTTP transport, with `createLanFetch` of P04 as the fetch for the branch server and the bearer token for the master, a fixed-interval trigger (a stop-gap until P18), the catalogue cache refresh on apply, `OperatorContext`, `TillContext` and `ApprovalRequester` read with fail-closed defaults.
- **Speed proof**: scan-to-line timing test with p50, p95, max, in memory and on the Node SQLite adapter (the 150 ms target is a labelled placeholder, measured in the browser by P23).
- **200 offline sales**: a scripted run through the real workflow with the network cut, a test completion helper over the test signer, queue drained through the E5 in-memory server, exactly 200 on the server, on the in-memory store and on SQLite.
- **Strings** `checkout.*` in es-CL and en, amounts and quantities formatted by `formatDecimal` imported from P01 (no formatter of its own), with one parity test over the P01 vector file.

No discounts menu (P08, which adds the `F4` flow), no suspend and recall (P08), no tender or receipt screens (P10), no till screens (P09), no return flow (P11), no peripherals (P22).

## Capabilities

### New Capabilities

- `checkout-scan-and-lines`: the screen and the line operations.
- `checkout-start-gate-and-wiring`: the gate, the providers, the replica trigger.
- `checkout-speed-and-offline-run`: timing and the 200-sale proof.
- `checkout-accessibility-and-i18n`: keyboard map, announcements, formats, strings, UX states.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written, inside one feature folder. Vitest through `ng test` for components, Jest for nothing (the pure logic is in P01).
- The 200-sale test uses the SQLite Node adapter of P02 and the E5 reference driver; both exist at the wave 2 base.

## Open questions and findings (defaults in `design.md`)

OQ-P07-1 key map; OQ-P07-2 replica poll interval until P18; OQ-P07-3 the stale rule for a sale in progress; OQ-P07-4 typed weight fallback; OQ-P07-5 timing numbers; OQ-P07-6 the test completion helper duplicates the flow of P10.
Findings resolved by S-1 amendments (A-3, A-14) and the notes that remain: see `design.md` section "Resolved by S-1 amendments and remaining notes".
