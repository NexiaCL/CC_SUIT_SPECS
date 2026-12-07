# POS terminal sale domain (P01): sale aggregate, line stamps, idempotency keys, totals check, permissions

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P01 of `architecture.md`. Roadmap increments 2.3 and 2.4 (domain half). Phase 2 acceptance criteria 3 and 4, risks R-3 (producer side), R-9, R-10.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.3 (checkout core, domain rules), 2.4 (idempotency key allocation and atomic completion).
- **Wave**: 1. Lane L1 (with P04).
- **Depends on**: E4 `pos-terminal-store-contract` (ports and the in-memory store, with `ReplicaCursorState.appliedSeq` for `masterVersion`, amendment A-3), E5 `pos-sync-upload-contract` (key string, body root member `kind`, amendment A-12), P06 only by name (`policyTableFrom` builds the policy table from `roleDefinitions`, amendment A-4; no code dependency), E3 `pos-terminal-scaffold` (workspaces, vendor copies, lane guard). Uses the vendored fiscal port types of E7 (`vendor/fiscal-port`) for the totals check, copied at the end of wave 0.
- **Depended on by**: P04 (shares lane L1, no code dependency), P06, P07, P08, P09, P10, P11, P14, P19 (`formatDecimal`), P24.
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-terminal-store-contract` (E4): `LocalStore`, `SaleRepository`, `EventLogRepository`, `UploadQueueRepository`, `FiscalJournalRepository`, `ReplicaCursorState.appliedSeq` (A-3), `RoleDefinition` (A-4, type only), `createInMemoryStore`, `FaultPlan`, `runStoreConformance`, error codes (`SALE_ALREADY_COMPLETED`, `SALE_IMMUTABLE`, `KEY_REUSED_DIFFERENT_PAYLOAD`), `canonicalJson`, `ClockPort`, `SecureRandomPort`.
  - `openspec/changes/pos-sync-upload-contract` (E5): the key string `kind:terminalId:sequence:uuid` (design D4), `contracts/sync-v1/vectors/keys.json`, the four kinds, the body root member `kind` `SALE` or `RETURN`, `SALE_BODY_KINDS`, `BODY_KIND_INVALID` and the conformance fixture `saleKindValidator` (A-12).
  - `openspec/changes/pos-mfl-fiscal-port` (E7): `DocumentDraft`, `Totals`, `TaxLine`, `Line`, `SignResponse.document.totals`, the `signingKey` alphabet (design D3 and A-3), the test signer (design D9 item 8).
  - `vendor/pos-domain` (copy of `../CC_SUIT_MAESTRA/packages/domain`): `resolvePrice`, `totalise`, `toBaseQuantity`, `Decimal`, `PriceQuote`, `CountryProfile`, `DocumentTotals`.
  - `vendor/k4/contracts/k4/consumer/terminal-sale.expect.json` (fields a terminal needs for a sale).
  - `openspec/changes/pos-sync-sale-events-k5` (P13, group B, written in parallel, not an S-1 contract) D3 and D7: the root paths of the sale upload body and of the `AUDIT_EVENT` body that the K5 mapper reads, and `contracts/k5/sale-body-expectation.json` (owned by P13): the single source of the sale body paths and a frozen input of the P01 tests (a missing file fails the test). A return body has positive line amounts and total and negative tender amounts (amendment A-28).
  - `openspec/changes/pos-device-credential-k2-extension` (E1) by name only: `terminalId` is the K2 node id.
- **Owned paths** (lane L1, `parallel-plan.md` section 6): `packages/pos-core/src/{sale,checkout,idempotency,permissions}/**` (including `checkout/format.ts`, the shared amount formatter, amendment A-14) and `packages/pos-core/conformance/sale/**` (including `format-vectors.json`). This change does not touch `identity/` (P04) and builds no LAN proof (amendment A-2: P04 owns `DeviceAuth`, `lanHeaders`, `createLanFetch`, `registerLanKey`, `recoverLanAuth`).

## Why

Everything above the store needs one definition of a sale: what a line stamps (criterion 3), which states exist, how the key of a sale is formed, how a sale is completed exactly once (L2 of the duplicate layers), and whether the total on the screen is the total of the document (criterion 4, R-10). Seven later changes (P06 to P11, P14, P24) call these functions. If each wrote its own, the 200-sale test, the exactly-once chain and the totals check would test different things.

## What Changes

- **Sale aggregate and state machine** in `pos-core/src/sale`: six states, nine allowed transitions, mapping onto the four store statuses of E4, immutable completed sale.
- **Line operations** in `pos-core/src/checkout`: add a line from a resolved presentation (fixed or weighted), edit quantity, void a line, manual line discount; every line stamps presentation id, entered quantity, base quantity, price list, price version, tax category and rate, master version (criterion 3, contract C5). The butter case, 3 packs of 250 g, stamps base quantity 0.750000 kg.
- **Idempotency** in `pos-core/src/idempotency`: sale key, key string, signing key (a pure function, the one `architecture.md` "Notes for the spec writer" item 3 names), the atomic completion transaction (sale, event log entry and upload queue entry together), the upload body projection that the K5 mapper of P13 reads, `recordUploadedEvent` and `recordUnknownCodeScan` for the other three upload kinds (so P07, P09 and P24 share one key rule), the sequence recovery rule.
- **Totals and the port** in `pos-core/src/sale`: document totals from the vendored `totalise`, the builder of the fiscal port `DocumentDraft`, and `verifyDocumentAgainstSale`, which compares the totals computed here with the totals the port echoes. A mismatch blocks the document.
- **Permission evaluation** in `pos-core/src/permissions`: roles to permissions and limits, `ALLOW`, `REQUIRES_APPROVAL`, `DENY`.
- **Context contracts** in `pos-core/src/checkout/context.ts`: `OperatorContext`, `SaleStartGate`, `TillContext`, `ApprovalRequester` and `FiscalGateway` as abstract classes with fail-closed defaults, so lanes in one wave and later waves share them without importing each other's feature folders.
- **Catalogue reader** in `pos-core/src/checkout/catalogue`: the in-memory `ReplicaPort` and `PricingSnapshot` built from the replica repository.
- **Amount formatting** in `pos-core/src/checkout/format.ts`: `formatDecimal(amount, minorDigits, locale)` for `es-CL` and `en`, string arithmetic only, half away from zero, with the vector file `conformance/sale/format-vectors.json` (24 value cases and 14 error cases) that P07 and P09 run against their re-exports (amendment A-14).
- **Golden sale bodies** in `pos-core/conformance/sale/fixtures/` that P12, P13 and P14 can use as sample payloads.

No UI, no SQLite, no HTTP, no clock read (the caller passes time), no tender, no receipt (P10), no till (P09), no return rules (P11).

## Capabilities

### New Capabilities

- `sale-state-machine`: states, transitions, store mapping, immutability, body version.
- `checkout-lines-and-stamps`: add, edit, void, discount, line stamps, weighted items, the butter case.
- `sale-idempotency-and-completion`: keys, signing key, atomic completion, upload body projection, events that travel up, sequence recovery.
- `sale-totals-and-port-check`: totals, document draft, comparison with the port echo, 1,000 baskets.
- `permission-evaluation`: roles, permissions, limits, approvals.
- `terminal-context-contracts`: the five abstract classes and their defaults (design D12).
- `catalogue-reader`: the synchronous in-memory view of the replica for `resolveBarcode` and `resolvePrice` (an addition the architecture list does not name, see design D6).
- `amount-formatting`: `formatDecimal`, its rounding and grouping rules and the vector file (amendment A-14, design D13).

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. `pos-core` stays pure: no `node:*`, no `window`, no network, no clock (an ESLint boundary of E3 already forbids them; a test here repeats it for the five areas).
- The cost module of the vendored library stays unused (D-3 rule 4 of `architecture.md`).

## Open questions and findings (defaults in `design.md`)

OQ-P01-1 how a manual discount interacts with a master price override; OQ-P01-2 rounding-difference allocation to lines when the profile rounds at document level; OQ-P01-3 role names and limits (resolved by amendment A-4: the tenant table comes from `roleDefinitions` through P06; `DEFAULT_POLICY_TABLE` stays the fail-closed default); OQ-P01-4 the card-approved-but-no-document case; OQ-P01-5 whether the signing key equals the sale key string verbatim.
Resolved by S-1 amendments A-2, A-3, A-4, A-12 and A-14 and the remaining open items: see `design.md` section "Resolved by S-1 amendments and still open".
