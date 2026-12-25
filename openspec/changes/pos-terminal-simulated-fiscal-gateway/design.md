# Design: POS terminal simulated fiscal gateway (P26)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lanes L8 then L15. Sources read: `packages/pos-core/src/checkout/context.ts` (`FiscalGateway`, `FiscalReadiness`, `UNAVAILABLE_FISCAL_GATEWAY`, `orDefault`), `packages/pos-core/src/payments/request-document.ts` (P10 design D3), `apps/terminal/src/app/features/{tender,returns,reports,supervisor}/*.providers.ts`, `features/tender/tender.tokens.ts` (`FISCAL_POLICY`), `features/tender/testing/test-signer-gateway.ts`, `vendor/fiscal-port/fiscal-port/{src,schemas/v1,examples/v1,conformance}`, `vendor/fiscal-port/test-signer/{README.md,src}`, `packages/fiscal-client/src` (P24, P25), `packages/pos-core/src/receipt/{model,render}.ts`, `packages/pos-core/src/reporting/{attention,sync-report}.ts`, `packages/store-ports/src/{records,repositories}.ts`, `packages/store-sqlite/src/migrations/fiscal/700-fiscal-journal.ts`, `packages/sync-store-pg/src/body-validator.ts`, `packages/pos-core/src/identity/config.ts`, `contracts/k5/sale-body-expectation.json`, `pos-mfl-country-plugin-chile` (type codes 39, 33, 61; series always null).

## Context

- `FiscalGateway` has three members: `sign`, `consult`, `readiness`. P10's `requestDocument` journals the request, calls `sign`, on an unknown outcome calls `consult` and signs again on `not_found`, journals the answer, checks the fiscal grade when `DocumentPolicy.requireFiscalGrade` is true, compares totals and completes the sale. P11 calls it with `credit_note` and a `CorrectionReference`.
- No app provider binds `FiscalGateway` yet (`supervisor/README.md`: P24 tasks 2.2, 2.4, 4.4 and P25 tasks 1.5, 1.6, 3.3, 5.1 are open), so both factories get `UNAVAILABLE_FISCAL_GATEWAY` and every sale is blocked.
- The port schema ties `nonFiscal: true` to `instance.kind: 'test'` in both directions, and `assertFiscalGrade` refuses either. `FISCAL_POLICY` defaults to `{ requireFiscalGrade: true }`. A non-fiscal document therefore completes only when the same switch also relaxes the policy.
- The vendored test signer cannot be reused in the app: `signer.ts` imports `node:crypto` by default, `tender-static.spec.ts` forbids any import of it from a feature, and its README forbids production use. The vendor folder is frozen (`check:vendor`).
- The fiscal journal states are `REQUESTED`, `IN_DOUBT`, `ANSWERED` (E4 `FiscalJournalState`, SQLite CHECK in migration 700); `requestDocument` short-circuits on `ANSWERED` and `listUnanswered` drives P19. The repository cannot list answered entries.
- The web build keeps the whole `LocalStore` in memory (`createInMemoryStore`); the native shell opens the SQLite store (`provideTerminalLocalStore`).
- The receipt renderer already prints `labels.nonFiscal` in bold at the top and the bottom of any document with `nonFiscal` or instance kind `test`, then the fiscal block with `printLines`, the barcode (format `text` prints as text) and `verificationText`. The goldens use labels from `receipt.test-support.ts`, not from the i18n catalogue.
- The upload body of a sale copies `document` (`signingKey`, `kind`, `issuedAt`, `series`, `number`, `typeCode`, `documentHash`, `instanceKind`, `nonFiscal`). The ingest validator reads only the body `kind` and the identity members; the K5 mapper reads no document member.
- The only build signal is `DEVELOPMENT_BUILD` (`isDevMode()`, `features/enrolment/enrolment.tokens.ts`). `ng build` defaults to the production configuration; the QA runs of 2026-12-22 used `npm start` (development). No tenant or country environment reaches the terminal (no member in `TerminalConfig`, `CountryProfile`, identity or K2).

## Goals / Non-Goals

**Goals**
- A development build completes sales, invoices and returns end to end with no MFL, through the unchanged P10 and P11 flows.
- Every simulated document says so on paper and in data, and can never be taken for a fiscal document or collide with a real folio.
- A switch to MFL changes no sale or return flow: only the binding of `FiscalGateway` and `FISCAL_POLICY` changes.
- A build that is not a development build can never simulate.

**Non-Goals**
- No network call, no tax authority, no MFL instance, no CAF file, no certificate.
- No `folioStatus`, `reconcile` or `submissionStatus` (the gateway contract has none; P25 recovery and reconcile only run against MFL targets).
- No change to the vendored port, the journal states, the upload contract, cloud ingest, P20 or K5.
- No submission of simulated documents after the switch (OQ-S1). No UI toggle of the mode (OQ-S4).
- The P24 and P25 app wiring itself (the MFL branch stays empty here).

## Decisions

### D1. Layout

L8, `packages/pos-core/src/payments/` (an existing L8 area, so `ownership.json` needs no new path):
- `fiscal-mode.ts`: `FiscalMode = 'SIMULATED' | 'MFL'`, `FiscalModeState { mode; configured: FiscalMode | null; refused: 'SIMULATION_NOT_ALLOWED' | null }`, `resolveFiscalMode({ configured, developmentBuild })`.
- `simulated-document.ts`: the constants (`SIMULATED_MARKER` = `SIMULADO - SIN VALOR TRIBUTARIO`, `SIMULATOR_INSTANCE_PREFIX` = `pos-simulator-`, `SIMULATED_TYPE_CODES` = `{ receipt: 'SIM39', invoice: 'SIM33', credit_note: 'SIM61' }`, the series rule), `isSimulatedDocument({ nonFiscal, typeCode })`, `isSimulatorInstance(instance)`, `sequenceOfSigningKey(key)`.
- `simulated-gateway.ts`: `createSimulatedFiscalGateway({ terminalId, sha256Hex? })` returning `Members<FiscalGateway>`.
- Test helper `payments/testing/faulty-gateway.ts` (D7), never imported by a source outside `testing/` and specs.

L8, terminal: `features/tender/tender.tokens.ts` gets `FISCAL_MODE`; `features/tender/tender.providers.ts` binds `FiscalGateway` and `FISCAL_POLICY` (D4); `features/returns/returns.providers.ts` passes the mode to the service (D9).

L15: `pos-core/src/reporting/simulated.ts` (counts, D12), additions to `attention.ts`, `sync-report.ts`, `till-report.ts`; `features/supervisor/fiscal-mode.provider.ts` (D3, D10), `features/supervisor/fiscal-mode-status.component.ts` (D10), additions to the reports pages.

Alternative rejected: a new top-level folder `pos-core/src/fiscal-simulation/` (needs an `ownership.json` row and a new lane path for 3 small files).

### D2. The simulated document (what `sign` answers)

`sign(request)` validates (D6), then builds a response that is a pure function of the request and the terminal id:

| Member | Value |
|---|---|
| `instance` | `{ id: 'pos-simulator-' + terminalId, kind: 'test', portVersion: '1.0.0' }` (id at most 64 characters: 14 + 36) |
| `nonFiscal` | `true` (schema: required with kind `test`) |
| `result` | `signed` on the first call of a key in this session, `replayed` after (D5) |
| `registryCheck` | `not_applicable` |
| `payloadHash` | `sha256Hex(canonicalJson(request.document))` (the port's payload hash rule) |
| `document.kind` | the request kind |
| `document.typeCode` | `SIM39`, `SIM33`, `SIM61` by kind (port limit 8; the Chile plug-in uses `39`, `33`, `61`) |
| `document.series` | `SIM` + the first 5 hex characters of the terminal id, upper case, for example `SIMA1B2C` (port limit 8; the Chile plug-in series is always null, so a simulated folio can never equal a real one) |
| `document.number` | the sale sequence parsed from the signing key `SIGN:<terminalId>:<sequence>:<uuid>` (D3) |
| `document.issuedAt` | `request.document.issuedAt` (frozen by P10 at journal time, so a resend gives the same document) |
| `document.environment` | `test` |
| `document.currency`, `document.totals` | from the request draft (so `verifyDocumentAgainstSale` matches) |
| `document.signed` | `{ mediaType: 'application/json', encoding: 'base64', data: base64(canonicalJson({ marker, typeCode, series, number, payloadHash })) }` |
| `document.documentHash` | `sha256Hex` of that JSON text |
| `document.representation.printLines` | `[{ label: 'Documento', value: 'SIMULADO - SIN VALOR TRIBUTARIO' }, { label: 'Folio simulado', value: '<typeCode> <series>-<number>' }]` |
| `document.representation.barcode` | `{ format: 'text', encoding: 'utf8', data: 'SIMULADO|<typeCode>|<series>|<number>' }`: a text line, never a PDF417, so it cannot pass for a TED |
| `document.representation.verificationText` | `SIMULADO - SIN VALOR TRIBUTARIO` |

The marker therefore sits in the instance id, the type code, the series, the signed payload, the print lines and the verification text, and the terminal's `DocumentState` keeps `instanceKind: 'test'`, `nonFiscal: true`, `typeCode`, `series` (no new member). `isSimulatedDocument` is `nonFiscal === true && typeCode in SIMULATED_TYPE_CODES`. Hashing uses `defaultSha256Hex` of `@cc-suit/store-ports` (Web Crypto in the browser, as P10 already does for the journal event), never `node:crypto`.

### D3. Numbering: the simulated CAF is the terminal's sale sequence

One simulated range per kind: `{ kind, typeCode, series, first: 1, last: 9007199254740991 }`, and the number is the sale's own sequence. Why: the sequence is already unique and monotonic per terminal (E4 `createDraft`, `raiseSequenceFloor` after a restore), a return is its own sale record with its own sequence (P11 D2), and a resend under the same key gets the same number, so the simulator needs no counter, no storage and no restart rule. Numbers within one kind have gaps where another kind or a cancelled draft took a sequence; nobody checks contiguity of a simulated range.
Alternative rejected: a counter per kind. In memory it restarts at 1 on a reload of the native shell and reprints numbers that the P11 lookup by document (`series` and `number`) would then confuse; persisted it needs a store or `localStorage` write-ahead that no contract provides. Decided (OQ-S5, 2026-12-24): numbers come from the sale sequence.
Uniqueness across a reload of the web build is the sale key's own rule: re-enrolment gives a new terminal id (so a new series), and P14 raises the sequence floor from the cloud high-water mark (`recoverSequenceFloor`, wired in `sync-status.providers.ts`); a sale made between a reload and the first sync could reuse a sequence exactly as its upload key would (decided, OQ-S5).
A signing key whose terminal part differs from the simulator's terminal id is refused (`VALIDATION_ERROR`, `/signingKey`, rule `simulated_terminal`): the range is per terminal.

### D4. Binding: one switch for gateway and policy

`FISCAL_MODE` is an `InjectionToken<FiscalModeState>` in `features/tender/tender.tokens.ts` whose default factory is `resolveFiscalMode({ configured: null, developmentBuild: inject(DEVELOPMENT_BUILD) })` (fail closed: no configuration and a non-development build give `MFL`). L15 provides the configured value (D10). `tender.providers.ts` adds:
```ts
{ provide: FiscalGateway, useFactory: () => {
    const runtime = inject(CHECKOUT_RUNTIME);
    return inject(FISCAL_MODE).mode === 'SIMULATED'
      ? createSimulatedFiscalGateway({ terminalId: () => runtime.identity().terminalId })
      : null; } },
{ provide: FISCAL_POLICY, useFactory: () => ({ requireFiscalGrade: inject(FISCAL_MODE).mode !== 'SIMULATED' }) },
```
The tender and returns factories are unchanged: they still call `orDefault(inject(FiscalGateway, { optional: true }), UNAVAILABLE_FISCAL_GATEWAY)`, so `MFL` with no P24/P25 wiring is exactly today's blocked behaviour. The identity is read at the first `sign` (the gateway takes `terminalId: () => string`), because the terminal may enrol after the injector is created.
P24 and P25 wiring must return its gateway from the `MFL` branch of this factory, not register a second `FiscalGateway` provider (a later provider would also win in `SIMULATED`): finding F-1.

### D5. Replay, consult and the in-doubt case

The gateway keeps an in-memory map `signingKey -> { payloadHash, response }` for the session:
- same key and same payload: the stored response with `result: 'replayed'`;
- same key, other payload: `KEY_REUSED_DIFFERENT_PAYLOAD` with both hashes (port behaviour);
- `consult(key)`: `signed` with the stored `payloadHash` and document, or `not_found`; never `known_elsewhere`.
After a reload the map is empty: `consult` answers `not_found`, P10 signs again and gets the identical document (D2 is a pure function), so the in-doubt path ends in the same number without any stored state. This is how the real port behaves from the terminal's view; no level `N1` or `N2` exists for the simulator (it is in process).

### D6. Validation (what the simulator refuses)

In order, each with the port's error code and `errorFor` details:
1. `apiVersion` other than `1`: `UNSUPPORTED_API_VERSION` (`supportedVersions: ['1']`).
2. Signing key not of the form `SIGN:<uuid>:<positive integer>:<uuid>`: `VALIDATION_ERROR` at `/signingKey`, rule `simulated_key_format`; other terminal: rule `simulated_terminal`.
3. Kind rules of the ZZ test plug-in, which P10 and P11 were built against: `invoice` needs a receiver (`/document/receiver`, `required`); `credit_note` needs a reference (`/document/reference`, `required`) whose `originalSeries` is a simulated series (rule `simulated_original_required`), so a simulated credit note never corrects a real document.
4. `checkTotals(draft)`: `TOTALS_MISMATCH` with `check`, `declared`, `computed`.
Structural JSON-schema validation is not done at run time (Ajv needs `unsafe-eval`, which the terminal CSP forbids); the tests validate every request and response the flows produce against the vendored schemas instead (D8).

### D7. Faults for tests only

The production gateway has no fault API. `payments/testing/faulty-gateway.ts` wraps any `Members<FiscalGateway>` with a script: `noInstance` (offline, `NO_INSTANCE`), `timeoutAfterCommit` (calls the inner `sign`, then answers `REQUEST_TIMEOUT`: the in-doubt case), `error(code)` for any catalogue code (`RATE_LIMITED`, `LEASE_EXHAUSTED`, `INTERNAL_ERROR`), and `consultFails`. The existing static specs (`tender-static.spec.ts`, the pos-core static tests) already refuse any import of `/testing/` from a source.

### D8. Proof of valid port responses

Tests (Node, Jest) load `createSchemaValidators` of `vendor/fiscal-port/fiscal-port/conformance/validators.ts` and validate: every `SignRequest` the P10 and P11 flows send, every response and error the simulator returns, in the 200-sale run of D9 and in the fault cases. The full conformance suite is not a target here: it needs control hooks (lease, clock, limits, scope, revocation) a simulator of one terminal does not have; MFL instances run it.

### D9. Sale flows, receipts, returns, upload body

- **Sales and invoices**: the pay screen is unchanged; with the simulated gateway readiness is `{ ready: true, reason: 'OK', instanceKind: 'test', level: 'N0', detail: null, updateRequired: false }`, so the pre-flight passes and `requestDocument` completes with `FISCAL_POLICY` relaxed.
- **Receipt marker**: `receipt.label.nonFiscal` becomes `SIMULADO - SIN VALOR TRIBUTARIO` in `es-CL` and `SIMULATED - NO TAX VALUE` in `en`. In the app every non-fiscal document is a simulated one (the test signer cannot reach the bundle), so the existing banner (top and bottom, bold, centred) is the marker; `render.ts` and the sale goldens are unchanged. New goldens: one simulated receipt and one simulated credit note at 48 columns built with the real `es-CL` labels.
- **Reprint**: unchanged (the journal holds the response, no gateway call).
- **Returns**: `startReturn` gets `fiscalMode: FiscalMode` and refuses an original whose `isSimulatedDocument(document)` differs from `fiscalMode === 'SIMULATED'` with `ORIGINAL_FISCAL_MODE_DIFFERS`, before tenders or approval (OQ-S6). The credit note flows through `requestDocument` unchanged; the simulator checks the reference (D6.3).
- **Upload body**: unchanged. A simulated sale uploads as a `SALE` item whose `document` has `nonFiscal: true`, `instanceKind: 'test'`, `typeCode` `SIM39`/`SIM33`/`SIM61` and series `SIM…`. A test runs the ingest body validator (`createBodyValidator` of `@cc-suit/sync-store-pg`) and the K5 body expectation on such a body (both accept). Marking simulated sales in cloud read models is finding F-2.
- **200-sale run**: 200 generated baskets (sales, invoices, returns) through the real flows with the simulated gateway, on the in-memory store and on SQLite: all `COMPLETED`, all `MATCH`, numbers equal the sequences, no two documents share kind, series and number, every request and response schema-valid.

### D10. The switch, the guard and the banner (L15)

- **Configuration**: `TerminalConfig.fiscal` gets an optional member `mode` (`'SIMULATED' | 'MFL'`, absent means not configured); `validateTerminalConfig` accepts it and refuses any other value with `CONFIG_MEMBER_UNKNOWN` naming `fiscal.mode` (a one-line edit of P04's `identity/config.ts`, D14).
- **Provider**: `supervisor/fiscal-mode.provider.ts` provides `FISCAL_MODE` as `resolveFiscalMode({ configured: <stored fiscal.mode or null>, developmentBuild })`. Rules of `resolveFiscalMode`: a non-development build always gives `MFL`, with `refused: 'SIMULATION_NOT_ALLOWED'` when `SIMULATED` was configured; a development build gives the configured mode, or `SIMULATED` when none (the default "for now").
- **Banner (decision S3, amended by the L15 build)**: at the base the shell hides the status bar and the menu on `/checkout` and `/checkout/pay` because the shopper reads them, so a status slot alone cannot "always show". A banner component rendered by `app.ts` (one line, outside lane ownership, named in the L15 report) shows on every route: in `SIMULATED` the permanent banner `MODO SIMULADO - SIN VALOR TRIBUTARIO` with an icon and text (never colour alone), `role="status"`, not dismissible; with `refused` a blocking alert `Modo simulado no permitido en esta compilación` (`role="alert"`). A `STATUS_SLOT` `fiscal-mode` shows `Fiscal: MFL` only in `MFL` without refusal, where the status bar shows (never in the shopper's view, never a second banner). A failed close shows an alert in the same component. Strings under `supervisor.fiscalMode.*`.
- **Close on switch (disposition)**: the provider keeps the last applied mode in storage key `cc-suit.fiscal-mode.applied` (the same `Storage` the enrolment config uses). At start, when the applied mode is `SIMULATED` and the resolved mode is `MFL`, it writes one `AUDIT_EVENT` `FISCAL_SIMULATION_CLOSED` `{ terminalId, throughSequence: lastSequence, disposition: 'DISCARDED', closedAt }` through `recordUploadedEvent` with `deterministicEventId('AUDIT_EVENT', 'FISCAL_SIMULATION_CLOSED:<terminalId>:<throughSequence>')`, then stores `MFL`. The payload holds `closedAt`, so a repeat with another `closedAt` under the same id would be refused by the event log (`KEY_REUSED_DIFFERENT_PAYLOAD`): the close first looks for an existing close event and writes none when no simulated document is left pending, so a stop between the two writes still gives one event. The close runs in an `APP_BOOTSTRAP_LISTENER` (after every start-up initializer, so a native store is open) and reads the terminal id from the stored device credential; with no credential it only stores the mode. Every simulated document of a sequence at or below `throughSequence` is `SIMULATED_DISCARDED`; any later or uncovered one is `SIMULATED_PENDING_SUBMISSION`. Nothing is submitted (OQ-S1).
- **What a switch does to work in progress**: a sale with an unanswered journal entry is signed by the next gateway (MFL), which is the "replace without changes" path. A sale whose journal entry was already answered by the simulator but not completed (a stop between the journalled answer and the completion) is completed **before** the close event, by `requestDocument` with `requireFiscalGrade` false: the entry is `ANSWERED`, so no gateway is called and the paid customer's sale is not stranded under the MFL policy. A return of a simulated sale is refused (D9).

### D11. Where simulated documents live

Exactly where real ones do: the request and the response in the fiscal journal entry (`ANSWERED`), the document members in the sale's `DocumentState`, the `SIGN_REQUESTED` and `SIGN_ANSWERED` events in the event log and their upload entries. On the web build the whole `LocalStore` is in memory, so they are lost on a reload together with the sales (anything already uploaded is kept in the cloud); on the native shell they live in the SQLite store. The gateway itself keeps only the per-session replay map of D5. `SIMULATED_PENDING_SUBMISSION` is therefore a derived state (D12), not a stored journal or outbox state: E4 `FiscalJournalState` and the CHECK of SQLite migration 700 are frozen, `requestDocument` short-circuits on `ANSWERED`, and no queue would ever drain it.

### D12. Reports and the supervisor view (L15)

- **Simulated state** (derived, never stored, D11): `SIMULATED_PENDING_SUBMISSION` or `SIMULATED_DISCARDED` (D10). The journal state stays `ANSWERED`.
- **Counts** `simulatedDocuments(events)` in `reporting/simulated.ts` over the events the sync report already reads (the 31-day lookback of P19): `SIGN_ANSWERED` events whose `instance` is the simulator (`isSimulatorInstance`), the kind taken from the `SIGN_REQUESTED` event of the same signing key (`UNKNOWN` when it is outside the window), the sequence from the key, the state from the `FISCAL_SIMULATION_CLOSED` events. Result: `{ total, byKind: { receipt, invoice, credit_note, UNKNOWN }, pending, discarded, firstAt, lastAt }`.
- **Sync report**: a new section `simulated` with those counts and the current mode; a failing read is the section's own error, as the other sections.
- **Till detail**: `simulatedDocuments` (count of the till's completed records with `isSimulatedDocument(body.document)`) next to the sales count; the frozen `closeBody` is not changed.
- **Attention list**: `AttentionDeps.fiscalMode?: () => FiscalModeState`; item `FISCAL_SIMULATED` (`HIGH`, count = pending simulated documents, shown in `SIMULATED` even at count 0, an explicit exception to "count zero is omitted") and item `FISCAL_SIMULATION_REFUSED` (`HIGH`) when `refused` is set. Enter opens `/reports/sync#simulated`.
- **Signing input**: in `SIMULATED` the provider supplies `REPORT_SIGNING` = `{ level: 'N0', instanceKind: 'SIMULATED', updateRequired: false, registrations: [] }` (its `instanceKind` is free text); in `MFL` it supplies nothing (P24 and P25 will).

### D13. Lane plan

| Lane | Sections of `tasks.md` | Owned paths (`ownership.json`) | Starts | Gate |
|---|---|---|---|---|
| L8 | 0, 1 (mode and constants), 2 (gateway), 3 (flows, receipts, returns), 6 to 12 for L8 | `packages/pos-core/src/{payments,receipt,returns}/**`, `apps/terminal/src/app/features/{tender,returns}/**`, `packages/store-sqlite/tests/store/payments-200.sqlite.test.ts`, keys `receipt`, `returns` | first | `check-lane-ownership.mjs L8` |
| L15 | 4 (switch and banner), 5 (reports), 6 to 12 for L15 | `packages/pos-core/src/reporting/**`, `apps/terminal/src/app/features/{reports,supervisor}/**`, keys `reports`, `supervisor` | after the L8 hand-off commit (task 3.2: sections 1, 2 and the binding of task 3.1; L15 needs `FISCAL_MODE`, the predicates, the gateway and the binding); merges after L8 | `check-lane-ownership.mjs L15` |

Both lanes need no Docker and no network. The sections 6 to 12 (mutation checks, review of tests, run and state, curl N/A, E2E listed, documentation, lane gate) are run per lane.

### D14. Paths outside both lanes

- `packages/pos-core/src/identity/config.ts` and its test (P04): the optional `fiscal.mode` member. Done by L15, named in its report (precedent: P11 finding 8, `nav.returns`).
- `apps/terminal/src/app/features/tender/tender.providers.spec.ts` asserts the blocked default and `requireFiscalGrade: true`; it is L8's own file and changes to assert both modes.
- No edit of `core/providers.ts`, `core/ports.providers.ts`, `angular.json`, `vendor/**`, `store-ports`, `store-sqlite`, `sync-*`, `services/**`.

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| A simulated document handed out as a real boleta | Marker at top and bottom of every document, in print lines, verification text, type code, series and signed payload; text barcode instead of a PDF417 |
| Simulation running on a production artifact | `resolveFiscalMode` gives `MFL` on any non-development build (tested), the policy stays `requireFiscalGrade: true` there, and a configured `SIMULATED` shows a blocking alert |
| A simulated folio equal to a real one | Series `SIM…` (real Chile series is null) and type codes `SIM39`/`SIM33`/`SIM61` |
| Two terminals with the same simulated series (5 hex characters) | Probability about 0.1 % for 50 terminals of one tenant; the receipt prints the terminal short id; only the local P11 lookup reads series and number, and it reads this terminal only |
| Simulated sales counted as revenue in the cloud | Recognisable by `document.nonFiscal` and `typeCode`; finding F-2 for P20 and K5 consumers |
| A later P24 provider overriding the simulation in every mode | Finding F-1: bind through the `MFL` branch of the D4 factory |
| Number gaps per kind | Accepted for a simulation (D3, OQ-S5) |

## Migration Plan

Nothing to migrate: no schema, no stored state, no contract change. Rollback is removing the two providers of D4 (the app falls back to the blocked default). Switching a terminal to MFL is setting `fiscal.mode` to `MFL` in its stored configuration; the first start writes the close event (D10).

## Findings for the orchestrator

OQ-S1 to OQ-S8 are decided (see Open Questions); wherever D1 to D14 or the specs say "OQ-Sn asks", the recommended answer is the decision.

- **F-1**: P24 task 2.2 and `supervisor/README.md` item 3 say the wiring "provides `FiscalGateway`". With this change it must return its gateway from the `MFL` branch of `tender.providers.ts` (D4). Documents first: update P24 and P25 before their app wiring is built.
- **F-2**: cloud read models (P20 cloud reporting, `sync-store-pg`, K5 events) treat a simulated sale as a normal sale. They can tell it apart by `document.nonFiscal` and `document.typeCode`; no change is planned here.
- **F-3**: the Chile plug-in requires a receiver for `credit_note` (`requiresReceiver` true for type 61), while P11 sends `receiver: null` and the ZZ plug-in does not require one. The simulator follows the ZZ rule so returns work now; the real MFL will refuse P11 credit notes until P11 or the plug-in is aligned (OQ-S7).
- **F-4**: `DEVELOPMENT_BUILD` is the only build signal. A QA artifact built with `ng build` (production configuration) cannot simulate (OQ-S2).
- **F-5**: CLAUDE.md section 8 asks for `glossary/changes.json` and `in-progress.json` entries for a new change; the brief of this proposal forbade glossary edits, so the orchestrator adds P26.

## Open Questions

Decided by the user on 2026-12-24 ("si a todo"): every recommendation below is accepted, S1 to S8. The column "Recommendation" is now the **Decision**; the last column is the route if the decision is ever reversed. Nothing in D1 to D14 changes.

| Id | Question | Decision (accepted 2026-12-24) | If reversed later |
|---|---|---|---|
| OQ-S1 | On the switch to MFL, submit the simulated documents in order, or discard them? | **DECIDED, discard**: close them as `SIMULATED_DISCARDED` with one audit event, keep them in reports, never submit. Simulation only runs on development builds, so its sales are test sales; a submission would issue real documents with other numbers and later dates than the paper the customer holds, and the time rule of the port (`CLOCK_ANOMALY`) and the legal effect of late issuance are unconfirmed | A new change: re-sign each simulated sale under a new key (`RESUBMIT:`) in sequence order through MFL, with supervisor approval and a reference to the simulated number |
| OQ-S2 | Which builds may simulate? | DECIDED: Development builds only (`isDevMode()`), which is how QA runs today (`npm start`) | Add an Angular `qa` configuration with a `define` flag and a `SIMULATION_ALLOWED` token; the production configuration stays refused |
| OQ-S3 | How does the terminal know a tenant or country profile is production? | DECIDED: It does not: no such member reaches the terminal. The banner is shown for every tenant in `SIMULATED`, which covers the production tenant case | A tenant environment member delivered by ADMIN (K2 credential or tenant config), then a stricter rule |
| OQ-S4 | Who sets `fiscal.mode`? | DECIDED: The stored terminal configuration (`cc-suit.terminal-config`), no UI toggle; absent means the default | A supervisor toggle with approval, or a tenant setting from TENANT_ADMIN |
| OQ-S5 | Simulated numbers from the sale sequence (gaps per kind; unique exactly as the sale keys are, D3) | DECIDED: Yes (D3) | A persisted counter per kind |
| OQ-S6 | Returns across modes | DECIDED: Refuse both ways (`ORIGINAL_FISCAL_MODE_DIFFERS`) | Allow a real credit note for a simulated sale (needs an MFL rule for a simulated reference) |
| OQ-S7 | Credit note receiver for Chile (F-3) | DECIDED: Simulator follows the ZZ rule (no receiver) | P11 sends a receiver, simulator requires it |
| OQ-S8 | Cloud ingest must also **mark** simulated sales (F-2): accepted unchanged today, but cloud read models count them as real | DECIDED: A follow-up change in the sync and reporting lane (not one of the two lanes here): P20 and the K5 consumers derive the mark from `document.nonFiscal` true plus a `SIM*` type code and show or exclude those sales; no upload contract change | An explicit body member `fiscalMode` (E5 and P01 contract change, fixtures and goldens) |
