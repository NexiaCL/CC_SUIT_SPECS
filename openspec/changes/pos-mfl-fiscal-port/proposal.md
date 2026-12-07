# POS MFL Fiscal Port v1 (increment 2.9 and part of 2S.1)

## Why

The terminal never signs. It sends a request to a signing instance (local, standby or cloud) and prints
what comes back (Document 3 sections 7.2 and 7.3, decisions D1, D2, D6). Seven later changes build on
that request and response (checkout totals check P01 and P10, returns P11, journal and failover clients
P24 and P25, instance core M05, Chile plug-in M02) and three kinds of implementation must behave the
same way: a test signer used by POS to finish Phase 2 with no real signing, the MFL local instance and
the MFL cloud instance. Risk R-4 (version skew) and risk R-2 (one sale, two documents) both start at this
boundary. The plan therefore freezes it first and releases it alone (`parallel-plan.md` section 3.3,
row 1; S-1 of `parallel-plan.md` section 1).

Roadmap row 2.9: "Fiscal port with test signer. The port contract test suite that Phase 2S must also
pass". Roadmap row 2S.1: the six country plug-in ports (Document 3 section 7.11).

## What Changes

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`). **Domain agent**: `cc-mfl-agent`.
- **Roadmap increment**: 2.9 and the interface half of 2S.1 (the Chile implementation is M02).
- **Wave**: 0, lane 0B (`parallel-plan.md` section 4). Released as MFL tag `fiscal-port-v1.0.0`, then one
  orchestrator copy commit into `CC_SUIT_POS/vendor/fiscal-port/`.
- **Depends on**: E6 `pos-mfl-scaffold` (workspace stubs of `packages/fiscal-port` and
  `packages/test-signer`, the shared files, `verify`). No dependency on E1 or E4: those two S-1 changes are
  written in parallel by other authors and this change neither defines nor assumes their contents.
- **Frozen inputs**: none from the S-1 set. The only external fact files are
  `../DTE-SII-BRIDGE/docs/api-spec.yml` (error code names `DUPLICATE_FOLIO`, `SII_IN_DOUBT`,
  `SII_REJECTED`, `SII_UNAVAILABLE`, `CAF_ERROR`, `CERTIFICATE_ERROR`, `SIGNATURE_ERROR`,
  `INTERNAL_ERROR`, `UNKNOWN_OPERATION`, `VALIDATION_ERROR`, quoted at `components.schemas.ErrorCode`) and
  `../CC_SUIT_MAESTRA/src/feed/canonical.ts` (the canonical JSON rule that this change reuses by copy of the
  rule, not of the file).
- **Owned paths** (lane 0B of `parallel-plan.md` section 6, restricted to this change):
  `packages/fiscal-port/**`, `packages/test-signer/**`, `scripts/export-fiscal-port.mjs`,
  `scripts/check-fiscal-port-frozen.mjs` and their tests. This change does not touch
  `packages/mfl-core/src/ports/**` (E6), `services/*/openapi/**` (E7b) or any CC_SUIT_POS path.

What the change delivers, all inside `packages/fiscal-port` unless stated:

1. **Port v1**: five operations (sign, consult by sale key, folio status, reconcile, submission status),
   each with a request and a response JSON Schema (draft 2020-12, closed requests), the TypeScript types,
   the error envelope, an HTTP binding (routes, status mapping, pure encode and decode helpers and a
   `createHttpFiscalPort` client with an injected `fetch`).
2. **Error code catalogue**: one machine-readable file with 32 codes, each with HTTP status, origin, retry
   hint and detail schema. It includes `NO_INSTANCE`, `LEASE_EXPIRED`, `KEY_REUSED_DIFFERENT_PAYLOAD` and the
   codes the architecture names (`DUPLICATE_FOLIO`, `SII_IN_DOUBT`, `SII_REJECTED`, `SII_UNAVAILABLE`,
   the limit, clock, scope and registry cases of Document 3 sections 7.2, 7.4 and 7.6).
3. **Six country plug-in interfaces** as TypeScript: `DocumentBuilder`, `NumberingPolicy`,
   `DocumentSigner`, `DocumentSubmitter`, `OfflinePolicy`, `CorrectionPolicy`, grouped by `CountryPlugin`.
   Types only. No key material type and no crypto code.
4. **Test signer** (`packages/test-signer`): deterministic, no key, every document marked non-fiscal, a
   `ZZ` test country plug-in (its correction policy lists exactly the five standard credit-note reason codes), scriptable faults, passes the suite in process and through the HTTP binding.
5. **Conformance suite** (`packages/fiscal-port/conformance`): 63 numbered cases that the test signer, the
   MFL local instance (M06) and the MFL cloud instance (M07) must pass, plus 13 plug-in cases that the
   `ZZ` plug-in and the Chile plug-in (M02) must pass, plus 10 mutants of the test signer that prove the
   suite fails when the contract is broken.
6. **Standard credit-note reason codes** (S-1 amendment A-15, S-3 pass 2026-12-04): `@cc-suit/fiscal-port`
   exports the constant `STANDARD_CREDIT_NOTE_REASON_CODES` (`src/credit-note-reasons.ts`): `DEFECTIVE`,
   `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER`, each with a description. The `CorrectionPolicy.reasonCodes`
   of every plug-in must include all five (a plug-in may add more); the plug-in conformance case FP-P13 fails a
   plug-in that omits one. The terminal (P11) reads the constant; the instance validates `reference.reasonCode`
   against its own plug-in. Additive, contract version stays `1.0.0` because no tag exists yet.
7. **Vendoring and freeze**: version rules, a contract manifest with a release record, an export script, a
   self-contained manifest verifier that travels with the copy, and the requirements the POS drift check
   must meet for `vendor/fiscal-port/` (the POS script itself is owned by E3).

Not built here: any instance (M05 to M07), the Chile plug-in (M02), the HTTP server of an instance, device
registration and credential issue (E1, M06), health probes, the failover and journal client (P24, P25), the
OpenAPI of the admin APIs (E7b), the registry and the outbox (M09, M10). Mexico code and vectors are out of
scope (user decision, round 7). N2 does not exist: with no instance reachable no document is issued and the
sale is blocked.

## Capabilities

### New Capabilities

- `fiscal-port-operations`: the five operations, request and response schemas, key and payload rules,
  numbering and time guarantees, HTTP binding, version negotiation.
- `fiscal-port-errors`: the error envelope and the error code catalogue.
- `country-plugin-interfaces`: the six plug-in interfaces and the `CountryPlugin` aggregate.
- `fiscal-test-signer`: the deterministic non-fiscal implementation.
- `fiscal-port-conformance`: the suite, its targets, its capability tags and its mutants.
- `fiscal-port-vendoring`: semantic versioning, frozen-release record, export, manifest and drift check.

### Modified Capabilities

None. No existing spec in `openspec/specs/` describes the port.

## Impact

- New contract `pos-fiscal-port` (owner `cc-suit-mfl`, consumer `cc-suit-pos`; `architecture.md`, manifest
  proposal). Propagation: one copy commit into `CC_SUIT_POS/vendor/fiscal-port/`.
- Unblocks P01, P10, P11, P24, P25, M02, M05, M06, M07 (their tasks cite the files by path and do not
  restate them).
- No effect on `dte-sii-bridge`. The bridge contract K8 is unchanged and no bridge file is read at run time.
- Tax statements: all Chile tax or SII statements in this change are tagged UNCONFIRMED unless a source id
  of `docs/pos-platform/sources.md` is cited. The user's round 3 statements (local signing allowed,
  regularisation within about one month, a CAF can be split between instances) are recorded as user
  statements and are not asserted here.
