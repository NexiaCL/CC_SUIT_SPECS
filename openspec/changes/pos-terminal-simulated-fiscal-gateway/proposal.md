# POS terminal simulated fiscal gateway (P26)

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), user decision of 2026-12-24: the POS terminal web app must work end to end before the Signing Module (MFL) exists. Change id P26 (next free id after P25).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Lanes**: L8 (gateway, providers, receipts, returns rule) then L15 (switch, banner, supervisor and reports display). Two lanes, L15 starts at the L8 hand-off commit (task 3.2: mode, gateway and binding; design D13).
- **Depends on**: P10 `pos-terminal-tender-and-receipts` (`requestDocument`, `DocumentPolicy`, `FISCAL_POLICY`, receipt model and renderer), P11 `pos-terminal-returns-credit-notes` (`startReturn`, credit note reference), P19 `pos-terminal-reporting-views` (`attentionItems`, `syncReport`, till report, `REPORT_SIGNING`), P01 (`signingKeyOf`, `DocumentState`, the upload body), P04 (`TerminalConfig`), E7 `pos-mfl-fiscal-port` (vendored types, schemas, `checkTotals`, `canonicalJson`, `errorFor`).
- **Depended on by**: P24 and P25 app wiring (the MFL branch of the gateway binding, design D4), P23 acceptance (end-to-end runs without MFL).
- **Frozen inputs** (consumed, never edited): `vendor/fiscal-port/**` (port types, schemas, error catalogue, test signer), E4 `store-ports` (the fiscal journal states `REQUESTED`, `IN_DOUBT`, `ANSWERED` and SQLite migration 700), the E5 upload contract (`SALE` body, ingest validator).

## Why

Today `tender.providers.ts` and `returns.providers.ts` fall back to `UNAVAILABLE_FISCAL_GATEWAY` because no app wiring provides `FiscalGateway` (the P24 and P25 provider part is open), so the real terminal blocks every sale and every return. The only signer in the repo is the vendored test signer, which is test only (it imports `node:crypto`, a static spec forbids it in features, its README forbids production use). The user wants the till usable now, with documents that are clearly not fiscal, and a later switch to MFL that changes no sale flow.

## What Changes

- **Simulated gateway** (`packages/pos-core/src/payments/simulated-*.ts`): a `Members<FiscalGateway>` object, browser-safe, that answers `sign` and `consult` with valid fiscal port responses (instance kind `test`, `nonFiscal: true`, environment `test`), numbers each document from the sale sequence under a per-terminal simulated series and simulated type codes per kind (`SIM39` receipt, `SIM33` invoice, `SIM61` credit note) that can never equal a real Chilean folio, and stamps a text placeholder that cannot pass for a TED. It never makes a network call.
- **Fiscal mode** (`FISCAL_MODE`, values `SIMULATED` and `MFL`): one injection token decides both the bound gateway and `FISCAL_POLICY`. `SIMULATED` is the default on development builds; a build that is not a development build can never resolve to `SIMULATED`.
- **Marker**: every simulated receipt, invoice and credit note prints `SIMULADO - SIN VALOR TRIBUTARIO` at the top and bottom (the existing non-fiscal banner, label text changed) and carries it in its print lines, verification text and signed payload.
- **Returns**: a return whose original document was issued in the other mode is refused before any cash leaves (`ORIGINAL_FISCAL_MODE_DIFFERS`).
- **Switch and disposition**: `TerminalConfig.fiscal.mode` selects the mode; at the first start in `MFL` after `SIMULATED`, the simulated documents are closed as `SIMULATED_DISCARDED` by one audit event and are never submitted (decided 2026-12-24, OQ-S1).
- **Display**: a permanent status-bar banner in `SIMULATED`, a blocking banner when `SIMULATED` was configured on a non-development build, the supervisor attention item, `REPORT_SIGNING` for the simulated instance, and counts of simulated documents in the sync report and the till detail.

No change to the fiscal port, the journal states, the upload contract, the cloud ingest or any MFL repo. No submission of any document to a tax authority.

## Capabilities

### New Capabilities

- `simulated-fiscal-gateway`: the simulated instance behind `FiscalGateway`: validation, numbering, stamp, marker, replay, consult and in-doubt behaviour, readiness, no network.
- `simulated-documents-in-sale-flows`: binding by fiscal mode, the document policy, receipts and credit notes, the returns rule, the upload body.
- `fiscal-mode-switch`: the configuration member, the resolution and the production-build guard, the close of the simulation on a switch to MFL, the status-bar banner.
- `simulated-documents-reporting`: the attention item, the signing input, counts in the sync report and the till detail.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written: `packages/pos-core/src/{payments,receipt,returns,reporting}/**`, `apps/terminal/src/app/features/{tender,returns,reports,supervisor}/**`, `packages/store-sqlite/tests/store/payments-200.sqlite.test.ts`, i18n keys `receipt`, `returns`, `reports`, `supervisor`, and one file outside both lanes (design D14: `packages/pos-core/src/identity/config.ts` and its test, for `fiscal.mode`).
- The terminal app completes sales and returns with simulated documents on development builds. A non-development build behaves as today (blocked until P24 and P25 wiring).
- Downstream consumers (cloud sync store, P20 cloud reporting, K5 events) receive simulated sales as normal `SALE` items; telling them apart is possible from `document.nonFiscal` and `document.typeCode` and is not built here (finding F-2).

## Open questions and findings (defaults in `design.md`)

Decided on 2026-12-24 (all recommendations accepted): OQ-S1 discard on switch; OQ-S2 which builds may simulate; OQ-S3 production tenant signal; OQ-S4 who sets `fiscal.mode`; OQ-S5 numbering from the sale sequence; OQ-S6 returns across modes; OQ-S7 credit note receiver for Chile; OQ-S8 cloud marking of simulated sales. Findings F-1 to F-5 in `design.md`.
