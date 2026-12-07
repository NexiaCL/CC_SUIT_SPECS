# POS terminal failover client (P25): instance order, sticky failover, in-doubt resolution, device registration

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P25 of `architecture.md`. Roadmap increment 2S.7 (failover and in-doubt handling, terminal half). Phase 2S acceptance criteria 4 (failover, one active document per sale) and 7 (no instance reachable: no document, sale blocked). Risk R-2 (one sale, two legal documents), ADR-007 layers 2, 7 and 8 on the terminal.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2S.7 (terminal side). The registry, the hold and the annulment are `pos-mfl-indoubt-registry` (M10).
- **Wave**: 4. Lane L15 (second of P24, P25, P19).
- **Depends on**: P24 (single-instance clients, probe, journal recovery, events), E7b (health, status, `registerDevice`, `renewDeviceRegistration`, `fetchDocumentBySigningKey` in the terminal API file), E7 (port, `KEY_SIGNED_ELSEWHERE`, `REGISTRY_UNREACHABLE`, `registryCheck`, `inDoubt`), P10 (the request flow that calls the gateway), P04 (single owner of the LAN proof: `createLanFetch` with `recoverOn401` false for local instances, `lanHeaders`, `recoverLanAuth`, `TerminalConfig.fiscal`; S-1 amendments A-2 and A-27), P01 (`FiscalGateway`).
- **Depended on by**: P19 (counters and levels for the attention view), P23 (criterion 4 of Phase 2S and the R-2 matrix with the real instances).
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-mfl-fiscal-port` (E7): `sign` with `inDoubt`, `consult` statuses (`signed`, `not_found`, `known_elsewhere` with `elsewhere`), error catalogue (`KEY_SIGNED_ELSEWHERE`, `REGISTRY_UNREACHABLE`, `NO_INSTANCE`, `LEASE_EXPIRED`, `INSTANCE_UNAVAILABLE`, `INSTANCE_REVOKED`), `registryCheck` (`checked`, `unchecked`, `not_applicable`), design D6.7 (registry rule), `retryHint` meanings, the test signer with `startLease` and its fault control.
  - `openspec/changes/pos-mfl-admin-api-contracts` (E7b): operations `getLocalHealth`, `getLocalStatus`, `getCloudHealth`, `getCloudStatus`, `registerDevice` (body `{code, devicePublicKey}` with the member name `devicePublicKey` shared with the branch server key registration, S-1 amendment A-1; authenticated by the device token and an `X-Device-Proof` over that body, built by P04; `DeviceRegistration` with `registrationId`, `terminalId`, `keyThumbprint`, `state`, `registeredAt`, `expiresAt`, `renewAfter`, `lastSeenAt`; 7 days lease, `renewAfter` at 483,840 s), `renewDeviceRegistration`, `fetchDocumentBySigningKey` (`FetchedDocument` with `registryState` `active` or `pair_open`), error codes `REGISTRATION_CODE_INVALID`, `DEVICE_KEY_MISMATCH` (422, thumbprint of the body key differs from `cnf.jkt`, added to the E1 D13 list by A-1), `DEVICE_REVOKED`, `RATE_LIMITED`.
  - `openspec/changes/pos-mfl-indoubt-registry` (M10, group C, written in parallel; not an S-1 contract) D1 to D4: the registry lookup rule that makes a fallback answer `KEY_SIGNED_ELSEWHERE` and the "active entry" rule of the document to fetch.
  - `openspec/changes/pos-mfl-contingency-levels` (M11, group C, parallel) D1 and D2: the meaning of `N0`, `N1` and `BLOCKED` and the 120 s stability time that the terminal's sticky rule matches.
  - `openspec/changes/pos-terminal-store-contract` (E4): `FiscalJournalRepository` (state `REQUESTED` | `IN_DOUBT` | `ANSWERED`, `markInDoubt`, `get`; amendment A-6), `KeyStorePort` (`putSecret`, `getSecret`, and `getPublicKey(alias)` of amendment A-5, used to read the device public key), `ClockPort`.
  - Same-repo changes of earlier waves and of the lane: `pos-terminal-signing-journal-client` (P24: `createFiscalClient`, `probe`, `readiness`, `recoverJournal`, `deterministicEventId` usage), `pos-terminal-tender-and-receipts` (P10), `pos-terminal-sale-domain` (P01), `pos-terminal-enrolment-and-identity` (P04: `createLanFetch`, `lanHeaders`, `recoverLanAuth`, `DeviceAuth`; P25 only declares a structural port type for them and builds no proof).
- **Owned paths** (lane L15, `parallel-plan.md` section 6): `packages/fiscal-client/**` (new files: `failover.ts`, `order.ts`, `resolution.ts`, `registration.ts`), `apps/terminal/src/app/features/supervisor/**` (registration screen, the failover slot updates), the i18n key `supervisor`.

## Why

With one instance the terminal's job is easy: ask, wait, query, ask again. With a local instance, a hot standby and a cloud instance, a lost answer can turn into two legal documents for one sale (doc 3 section 7.6.1). The roadmap's mitigation has layers on both sides; the terminal's are: the sale-derived key travels to every instance, a bounded query by key before any resend, a query of the other instances before a new number is asked for, a resend flagged `inDoubt` (from the explicit journal state `IN_DOUBT`, amendment A-6) (the fallback checks the central registry, and the flag lets the tenant's fail-closed option refuse an unchecked signing), sticky failover so the terminal does not flip back and forth, and counters. This change builds those, plus the device registration with the local instance that the LAN rule of E7b needs.

## What Changes

- **Instance order and stickiness**: attempt order local, standby, cloud; `retryHint` decides whether to move on; once a sale failed over the terminal stays on the fallback until the primary has been ready for 120 s (placeholder equal to M11's); a pure level function for the terminal (`N0`, `N1`, blocked) and the signing level slot.
- **In-doubt resolution** (ADR-007 layers 2, 3 on the terminal, 4, 7, 8): query the same instance by key, then the other instances in order, then resend with `inDoubt: true`; `KEY_SIGNED_ELSEWHERE` fetches the surviving document; `registryCheck: 'unchecked'` is marked and counted; the tenant option fail-closed refuses to resend when the registry is unreachable; no instance gives `NO_INSTANCE` and a blocked, suspendable sale.
- **Device registration**: the supervisor screen takes the one-time code of the local instance and calls `registerDevice` with the body `{code, devicePublicKey}` (the key from `KeyStorePort.getPublicKey`, the proof built by P04); renewal at 80 percent of the lease; expiry and revocation states; the recovery path when the local instance answers `DEVICE_REVOKED`.
- **Fault matrix** (risk R-2, terminal half): the six cases of doc 3 section 7.6.1 and the unreachable-registry case, run against three test-signer instances with a registry shim that simulates the contract of E7 D6.7; exactly one active document per sale in each.
- **Counters** (ADR-007 layer 8): in-doubt, unchecked, resolved-by-consult, resolved-by-fetch, resent, blocked, as `SIGNING_JOURNAL` events that P19 and the cloud can count.

No registry, hold, pair detection or annulment (M10), no standby promotion (M08), no change to the port, no N2 (the code has no such level).

## Capabilities

### New Capabilities

- `failover-ordering-and-stickiness`: order, retry decisions, sticky rule, level, counters.
- `in-doubt-resolution`: the protocol per case, `KEY_SIGNED_ELSEWHERE`, unchecked, fail-closed, blocked.
- `device-registration-and-lease`: registration, renewal, expiry, the screen.
- `failover-fault-matrix`: the R-2 matrix with the three-instance harness.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. The failover client composes P24 clients; it adds no network library and no key code.
- The registry shim of the harness is a test double of the contract; the proof with the real registry is P23 and the MFL fault matrix (M10).

## Open questions and findings (defaults in `design.md`)

OQ-P25-1 the order and the standby's place; OQ-P25-2 the stability time; OQ-P25-3 the fail-closed tenant option source; OQ-P25-4 the query order after a lost answer; OQ-P25-5 where the registration is stored; OQ-P25-6 what a terminal does when it is not registered.
Findings resolved by S-1 amendments (A-1, A-2, A-5, A-6) and the notes that remain: see `design.md` section "Resolved by S-1 amendments and remaining notes".
