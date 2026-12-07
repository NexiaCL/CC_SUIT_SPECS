# MFL admin API contracts (E7b): OpenAPI for fiscal-config, provisioning, outbox and registry, instance companion routes

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E7b of `architecture.md`. Roadmap increment 2S base. S-1 part 2. **Contracts only: OpenAPI files, a machine-readable error catalogue, examples and the tests that police them. No handler, no database, no server code.**

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S base (the contract half of 2S.2, 2S.7, 2S.8, 2S.10).
- **Wave**: 0, lane 0B, third change after E6 and E7 (order E6, E7, E7b).
- **Depends on**: E6 `pos-mfl-scaffold` (empty `services/*/openapi/` folders, `scripts/lint-openapi.mjs`, the key-property deny list, `ports` in `packages/mfl-core`) and E7 `pos-mfl-fiscal-port` (types and error codes this change reuses by name).
- **Depended on by**: M04 (fiscal-config, ledger feed consumer), M09 and M10 (outbox, registry, ledger producer), M12 (provisioning, delivery, rotation, cloud bundle), M06 and M07 (instance companion routes, cloud provisioning source), M03 (second audience of `instanceCredential`), P15 (names the `PUT /lan/v1/device-keys/self` body member after `registerDevice`), M13 (console, with fakes made from these files), P20 (POS reporting reads submission status), P25 (failover client reads the health and fetch routes).
- **Frozen inputs** (read, never edited):
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): `design.md` D3 (field rules), D4.3 (`SignedDocumentView`, `registryCheck`), D4.4 (`consult`, `known_elsewhere`), D4.7 (`submissionStatus` item and status values), D7.2 (error codes of origin `submission`), the section "Needed but not in an S-1 contract" (the three items this change answers, plus its item 4) and `specs/fiscal-port-operations/spec.md` (five operations, no export operation).
  - `openspec/changes/pos-device-credential-k2-extension/` (E1): `design.md` D1 (device key, credential, access token), D3 (ES256 P-256 JWK, `jkt`), D4 (the issuer routes `mfl-fiscal-config` may call for `node_type: branch_server`), D5 (device access token claims: `node_type`, `store_id`, `generation`, `cnf.jkt`, role `branch-relay` or `terminal`), D6 (exchange).
  - `openspec/changes/pos-mfl-scaffold/` (E6): the instance ports `RegistryClient`, `Submitter`, `KeyCustody` (`SealedPackage`) and the lint rules.
  - `../DTE-SII-BRIDGE/docs/api-spec.yml`: `components.schemas.ErrorCode` (names), `getEnvelopeStatus` (status by track id, no resend), `resultNotification` (outcome values). Read only.
  - `docs/pos-platform/02-technical-architecture.md` sections 7.4 (leases, alerts, ledger states), 7.6.3 (layers 3 to 6, AN-1, AN-2), 7.7 (outbox), 7.10 (provisioning), 8.1, 8.2 (permissions); ADR-004, ADR-007.
- **Owned paths** (lane 0B, `parallel-plan.md` section 6, restricted to this change): `services/fiscal-config/openapi/**`, `services/outbox/openapi/**`, `services/local-instance/openapi/**`, `services/cloud-instance/openapi/**`, `scripts/openapi-keyword-allowlist.json`, `scripts/extract-terminal-api.mjs`, `tests/openapi/**`, and the one generated file `packages/fiscal-port/terminal-api/terminal-api.v1.json` (S-1 review; the folder, the vendor list and the release gate stay E7's). It touches no other path. In particular it does not touch any other file of `packages/fiscal-port/**` (E7), `packages/mfl-core/src/ports/**` (E6; a mismatch is a spec update, design D8) or any `src/` folder of a service.

## Why

Five later lanes build against an API nobody has written yet. M04 and M12 build the fiscal-config service, M09 and M10 the outbox and registry, M06 and M07 the instances, and M13 builds a console from fakes before any of those exist (`parallel-plan.md` section 3.3 row 5: "Fiscal console (M13), POS reporting (P20), M04, M09, M10, M12"). If each lane invents its paths and fields, the console meets five dialects. The plan freezes the HTTP surface first and releases it once.

The writer of E7 also found three gaps that the port cannot fill (`pos-mfl-fiscal-port/design.md`, "Needed but not in an S-1 contract", items 1 to 4). This change answers each:

1. **A document held by another instance or by the central outbox after `KEY_SIGNED_ELSEWHERE`** (doc 3 section 7.6.3 layer 3): route `fetchDocumentBySigningKey` on the outbox. For a reachable other instance the port's own `consult` already returns the document, so that case adds no route.
2. **A health and version probe** for failover decisions and the "update required" display: routes `getLocalHealth`, `getLocalStatus`, `getCloudHealth` and `getCloudStatus` on both instance kinds, under `/instance/v1/` so the rule "any other route under `/fiscal/v1/` answers `UNKNOWN_OPERATION`" of the port stays true.
3. **Device registration of terminals to the local instance by a one-time code** (doc 3 section 7.2 first row of the API table, section 7.10 last two steps): routes on the local instance. The registration binds the terminal's device key to the instance. **No certificate is issued** (design D6).
4. **Tenant configuration of fail-closed (M-4) and of the hold window**: routes `getOutboxSettings` and `putOutboxSettings`.

The S-1 amendments register of the S-3 pass (`factory/jobs/027-phase2-pos-and-signing/s1-review.md`, section "S-1 amendments (S-3 pass, 2026-12-04)") adds seven further items to this change, all additive, contract version still `1.0.0` because no tag exists yet:

5. **A-1, LAN device key source**: `registerDevice` keeps the body member `devicePublicKey` and the code `DEVICE_KEY_MISMATCH`; the branch-server route `PUT /lan/v1/device-keys/self` of P15 uses the same member name and code (the route is P15's, not an operation of this change).
6. **A-16, cloud instance provisioning path**: `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` (envelope-encrypted items only, no key export, `instanceCredential` audience `mfl-fiscal-config`).
7. **A-17, ledger feed from the outbox**: `applyLedgerEvents`, idempotent per `eventId`.
8. **A-18, issuer data on `LegalEntity`**: `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`, and a 422 `VALIDATION_FAILED` with `details.missing` on `bindStoreToLegalEntity` for the Chile profile.
9. **A-19, fail-closed setting readable by instances**: a `settings` member on the 200 answers of `relayDocuments` and `publishRegistryEntries`.
10. **A-23, two audiences of `instanceCredential`**: `mfl-outbox` and `mfl-fiscal-config`.
11. **A-24, issuer data readable by instances and the outbox**: `getLegalEntityIssuer` (`GET /v1/legal-entities/{legalEntityId}/issuer`, `IssuerData`, ETag; `deviceAccessToken` `branch_server` for the entity bound to its store, or `instanceCredential` audience `mfl-fiscal-config` subject kind `outbox` or `cloud`), `EnvelopeItem.legalEntityId`, `LedgerEvent.environment` (required for the four number events) and any alert type of the catalogue on `AlertRaised` (including `clock_anomaly`). Round 1 found that `getLegalEntity` is `userToken` only and no instance or service could read the issuer data.

## What Changes

- **74 operations in 5 OpenAPI 3.1 files** plus one components-only file, under `services/*/openapi/` of `CC_SUIT_MFL`:

  | File | Operations | Contents |
  |---|---|---|
  | `services/fiscal-config/openapi/fiscal-config.v1.yaml` | 26 | legal entities and store binding, certificate metadata, CAF import, leases, ledger, alerts |
  | `services/fiscal-config/openapi/provisioning.v1.yaml` | 21 | provisioning codes, instances, signing environment, certificate rotation (11 console operations), and the instance- or service-facing claim, sealed deliveries, lease requests, the cloud provisioning bundle with its acknowledgement, the ledger feed and the issuer read (10 operations) |
  | `services/outbox/openapi/outbox.v1.yaml` | 18 | outbox status and retries, SII_IN_DOUBT queue, sale-key pairs, settings, instance relay and registry, central document fetch |
  | `services/local-instance/openapi/instance.v1.yaml` | 7 | health, status, registration codes, device registration, renewal, revocation, listing |
  | `services/cloud-instance/openapi/instance.v1.yaml` | 2 | health, status |
  | `services/fiscal-config/openapi/components.v1.yaml` | 0 | shared schemas (components only) |

- **A machine-readable error catalogue** `services/fiscal-config/openapi/error-codes.v1.json` (60 codes) and the `x-error-codes` extension on each operation.
- **Examples**: one success example per operation and one example per error code, under `services/*/openapi/examples/`, validated against the schemas.
- **Conventions**: OpenAPI 3.1, closed requests and open responses, tenant from the token, cursor pagination, `ETag` and `If-Match`, `Idempotency-Key`, one error envelope, one permission per console operation (13 working permission names), uniform answers that do not reveal why a code or key was refused.
- **No-export rule, made testable**: no operation returns a private key, a certificate, a CAF or their bytes in the clear. Two response schemas carry key-bearing data and both are encrypted: `SealedDelivery`, encrypted to the registered key of one branch-server instance, and `EnvelopeItem` (cloud instance only), encrypted under the managed key service; neither is reachable with a console token. The lint of E6 is extended with an inventory test (design D7).
- **Parity tests** with E7 (`SignedDocumentView`, the `submissionStatus` item, error code names) and E6 (`RegistryClient`, `Submitter`).

## Capabilities

### New Capabilities

- `admin-api-conventions`: files, versions, security schemes, permissions, errors, pagination, concurrency, idempotency, limits, the no-export rule, lint inventory.
- `fiscal-config-api`: legal entities, store binding, certificate metadata and import, CAF import, leases, ledger, alerts.
- `provisioning-api`: provisioning codes, instances, signing environment, certificate rotation, claim, sealed delivery, lease request and return.
- `outbox-registry-api`: outbox, in-doubt queue, sale-key registry and pairs, settings, relay, statuses, central document fetch.
- `instance-companion-api`: health, status, device registration by one-time code, renewal, revocation.
- `contract-examples-and-parity`: examples, parity with E6 and E7, error catalogue checks.

### Modified Capabilities

None.

## Impact

- New contract `pos-mfl-admin-api` (owner `cc-suit-mfl`, consumers: the MFL console, the MFL services themselves and, for 7 terminal-facing operations, `cc-suit-pos`, which receive them as `terminal-api.v1.json` inside the `fiscal-port` vendor set, generated by `scripts/extract-terminal-api.mjs`). POS lanes consume frozen files only through `vendor/**`, and the E7 export script ships only the two packages `fiscal-port` and `test-signer` (E6 guard `assertShippable`). The 7 operations that a terminal calls are marked `x-terminal-facing: true` in the files (`getLocalHealth`, `getLocalStatus`, `getCloudHealth`, `getCloudStatus`, `registerDevice`, `renewDeviceRegistration`, `fetchDocumentBySigningKey`). How they reach POS is a finding for the S-1 reviewer (F-A in `design.md`); nothing here copies them. None of the operations added or changed by the S-1 amendments (A-1, A-16 to A-19, A-23) is `x-terminal-facing`, so the extract stays at 7.
- Unblocks M04, M06, M07, M09, M10, M12, M13, P20 and P25 with the file paths of section "What Changes".
- Tax statements: every Chile tax or SII statement is tagged UNCONFIRMED unless a source id of `docs/pos-platform/sources.md` is cited. Document type codes, validity periods of authorizations and the legal form of AN-1 and AN-2 are data of the country profile and are not asserted by this contract. The user's round 3 statements (local signing allowed, regularisation within about one month, a CAF can be split between instances) are recorded as user statements and appear only as the existence of sub-range leases.
- Reports to the S-1 reviewer, not added here: the role names of the permission map and the E6 type changes made to match (`design.md` "Needed but not in an S-1 contract"). The credential of the cloud instance toward the outbox is resolved by S-1 amendment A-23 (two audiences) and A-16.

## Open questions (defaults taken, see `design.md` section "Open questions")

OQ-AP-1 role names; OQ-AP-2 OpenAPI 3.1 against the 3.0.3 of the siblings; OQ-AP-3 key import through the console; OQ-AP-4 pinned device key against a store-local CA; OQ-AP-5 cloud instance credential format (audiences decided by A-23); OQ-AP-6 hold window and retry numbers; OQ-AP-7 audit read API; OQ-AP-8 store and terminal existence checks; OQ-AP-9 production gate flag; OQ-AP-10 `/instance/v1` against `/fiscal/v1`; OQ-AP-11 standby health semantics.
