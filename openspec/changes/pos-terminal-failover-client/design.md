# Design: POS terminal failover client (P25)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L15, wave 4. Sources: `docs/pos-platform/02-technical-architecture.md` sections 7.6.1 (the hazard and the five cases), 7.6.3 (ADR-007 layers 1 to 8), 7.8 (levels N0 and N1, no N2), 7.10 (device registration, last steps), 8.5 (instance lease); `docs/pos-platform/04-roadmap.md` section 7 (2S.7, criteria 4 and 7); `architecture.md` (R-2, "N2 contingency", "Sale without a document"); E7 design D4.3 (`registryCheck`), D4.4 (`consult`), D6 (guarantees, registry rule 7), D7 (errors); E7b `instance-companion-api` (health, status, `registerDevice`, `renewDeviceRegistration`) and the registry fetch; M10 design D2 and D3 (which instance answers `KEY_SIGNED_ELSEWHERE`, which entry is active), M11 design D1 and D2 (levels and stability time); P24 design D2 to D5; P10 design D3. Numbers are labelled placeholders for the acceptance run. Whether a duplicate can be corrected, and how, is UNCONFIRMED (OQ-5, OQ-17) and belongs to the registry and the plug-in, not to this change.

## Context

P10 calls one gateway: `sign`, then, on an unknown outcome, `consult`, then `sign` again with the same frozen body. P24 gave that gateway one instance. The hazard is that a `sign` committed on one instance and its answer was lost, and the retry reaches another instance that assigns a second number. Four defences live on the terminal: the key is the same everywhere (P01), the terminal asks the instances by key before asking for a new number, a resend to another instance says `inDoubt: true` (an instance with the `registry-check` capability asks the central registry before assigning a number whatever the flag says; the flag is what lets the tenant's fail-closed option refuse an unchecked signing instead of signing with `registryCheck: "unchecked"`, E7 D6.7), and the terminal stays on the fallback once it has moved. The instance order is local, then standby, then cloud (doc 3 section 7.6.3 layers 2 and 7).

## Goals / Non-goals

**Goals**
- A lost answer never causes a second number when any instance can still tell the terminal about the first.
- When it can, the cost is a second document that the registry and the outbox catch (M10), never a silent one: the resend is flagged and counted.
- The terminal does not flip between instances, and it says which level it is on.
- No instance reachable means no document and a blocked, suspendable sale.

**Non-goals**
- The registry, the hold window, pair detection, annulment (M10). Standby promotion and replication (M08). Probing the network for levels on the server (M11). Any fiscal rule. N2.

## Decisions

### D1. Shape

`packages/fiscal-client/src/`: `order.ts` (instance order and stickiness), `failover.ts` (`createFailoverGateway`), `resolution.ts` (the protocol and the synthetic responses), `registration.ts`, `counters.ts`. The gateway satisfies `FiscalGateway` structurally (P24 D1) and is provided by `supervisor.providers.ts` in place of the single client when more than one target is configured; with exactly one target the P24 client is provided unchanged.
```ts
createFailoverGateway(deps: {
  targets: { kind: 'local' | 'standby' | 'cloud'; client: FiscalClient; fetchCentral?: (key) => Promise<CentralFetchResult> }[];
  journal: Pick<FiscalJournalRepository, 'get' | 'markInDoubt'>;   // reads the explicit state; marks IN_DOUBT at an unknown outcome (A-6)
  clock: ClockPort;
  recordEvent: (e: { type: SigningEventType; discriminator: string; payload: object }) => Promise<void>;   // the app writes SIGNING_JOURNAL events with deterministic ids (P01)
  config: { stabilitySeconds: number };     // 120
}): FiscalGateway & { level(): ReadSignal<Level>; counters(): Counters }
```
`fetchCentral` is the cloud call `fetchDocumentBySigningKey` of E7b (bearer token of the device, `terminal` role), built by the provider; it is absent for a terminal with no cloud target.

### D2. Order, readiness and stickiness

Targets are ordered by kind: `local`, `standby`, `cloud` (a kind configured twice is a configuration error). The **primary** is the first target (the local instance; the cloud for a store with no local instance, which is then the normal path and its level is `N0`).
`candidates()` for a **new request** returns the targets starting from the sticky one when a sticky state exists, else from the primary, skipping a target whose last probe is fresh (30,000 ms) and not ready, and always including the others at the end (a stale probe is not a reason to skip, the call is the real test).
**Sticky rule** (ADR-007 layer 7, anti-flapping): when a `sign` succeeds on a target that is not the primary, `sticky = { kind, since }`. While `sticky` is set, new requests start from the sticky target. It is cleared when the primary's probe has been `ready` continuously for `stabilitySeconds` (120, placeholder equal to M11's default, OQ-P25-2); any probe that is not ready resets the count. Sticky is memory only: after a restart the terminal starts from the primary and the first failure moves it again (a restart costs at most one extra attempt).
**Level** (terminal view): `N0` when the instance in use is the primary (or the only normal-path instance), `N1` when it is a fallback, `BLOCKED` when no target is ready. `level()` also exposes `warnSupervisor` true at `N1` and `BLOCKED`. Anti-flapping property: with the primary alternating ready and down every 30 s for 10 minutes while a fallback stays ready, the terminal moves to the fallback once and never returns (the primary is never ready for 120 s in a row). Recomputed: 10 minutes at 30 s is 20 observations, a maximum of 1 consecutive ready observation, which is 30 s of continuous readiness, below 120 s.
There is no level `N2` in this code or in any value this change emits.

### D3. `sign` across instances

For one `sign(request)` call, with `inDoubt = request.inDoubt === true || suspect(signingKey) || journal.get(signingKey)?.state === 'IN_DOUBT'` (the explicit journal state of S-1 amendment A-6: P24 marks it with `markInDoubt` at the expiry of the bounded wait and at the start-of-app recovery pass, and this gateway marks it at an unknown outcome (item 7), so the flag survives a crash without any age rule):
1. For each candidate in order, call `client.sign({ ...request, inDoubt })`.
2. `ok`: record the used kind; if it is not the primary set `sticky`; if the response says `registryCheck: 'unchecked'` and `inDoubt` was true write `SIGN_UNCHECKED`; if the target is not the first candidate or `inDoubt` was set by a previous unknown outcome write `SIGN_RESENT_IN_DOUBT`; if the target differs from the primary write `SIGN_FAILED_OVER`. Return the response.
3. An error whose `retryHint` is `other_instance` (nothing was stored, E7 D6.3: `LEASE_EXPIRED`, `LEASE_EXHAUSTED`, `INSTANCE_UNAVAILABLE`, `INSTANCE_REVOKED`, `CLOCK_ANOMALY`, `CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`, `NO_INSTANCE` from a relay): continue with the next candidate with the **same** `inDoubt` value (a definite error stores nothing, so it does not make the request in doubt).
4. For a `local` or `standby` target, `UNAUTHENTICATED` and `DEVICE_REVOKED` mean this terminal is not registered or was revoked there: nothing was stored (errors 1 to 21 are before commit), the target is flagged `NOT_REGISTERED` (D6), and the call continues with the next candidate. For the cloud the same answer is a token problem and is returned (`retryHint none`, P10 classes it definite).
5. `REGISTRY_UNREACHABLE` (with `inDoubt` true and the tenant option fail-closed, enforced by the instance) stops the loop and is returned (`same_instance`): P10 shows "retrying", no other instance is asked, no document is issued; this is layer 4's "fail closed" arm (M-4). `RATE_LIMITED` continues with the next candidate when one exists, else is returned.
6. `KEY_SIGNED_ELSEWHERE` (409): the registry knows another instance signed the key. The terminal resolves it by `resolveElsewhere` (D5) and returns a synthetic response, or returns the error (`RETRYABLE` in P10) when it cannot.
7. An error with `retryHint: consult_first` (`REQUEST_TIMEOUT`, `TRANSPORT_ERROR`, `INTERNAL_ERROR`, `INVALID_RESPONSE`): the outcome is **unknown**. The loop stops, `suspect(signingKey)` records the kind that was asked, `journal.markInDoubt(signingKey, { at: now, reason: 'UNKNOWN_OUTCOME' })` is called (first reason wins, E4 amendment A-6: when P24 already marked the entry, for instance `WAIT_EXPIRED`, this call is a no-op and the stored `inDoubtAt` and `inDoubtReason` stay as the first call set them; the gateway never reads the reason back to decide anything), the event `SIGN_IN_DOUBT` is written (idempotent, P24 D5), and the error is returned unchanged so that P10 calls `consult`.
8. An error with `retryHint: none` is returned (definite).
9. When every candidate failed with `other_instance` errors, the call returns `NO_INSTANCE` (origin `client`, `details.tried` listing kind and code), the event `SIGN_BLOCKED` is written, and the sale stays blocked and suspendable.
The bounded wait of every attempt is P24's `signMs` (5,000 ms). A call that visits three instances with definite errors costs at most three quick answers; one that ends unknown costs the time of that attempt.

### D4. `consult` across instances (ADR-007 layer 2 and the start of layer 3)

`consult(request)` is what P10 calls after an unknown outcome and what the journal recovery (P24 D5) calls for an old entry. Order: the instance of the unknown attempt first (from `suspect`, else the primary), then the others in order. The first instance gets the full bounded query of P24 (3 attempts, at most 11,000 ms); each other instance gets **one** attempt (3,000 ms). Worst case: 11,000 + 2 x 3,000 = **17,000 ms**; with the 5,000 ms of the original `sign` the cashier waits at most 22,000 ms before an unresolved outcome (announced on the pay screen).
Aggregation:
- Any instance answers `signed` with a `payloadHash` equal to the journalled document's: return it (a success `PortResult`), write `SIGN_RESOLVED` `{via: 'CONSULT', instanceKind, number}`, clear `suspect`.
- Two instances answer `signed` for the key (a pair already exists): fetch the central active document (`fetchCentral`) and return that one; when the central is unreachable return the first in order and write `SIGN_PAIR_SUSPECTED` `{kinds, numbers}`; the registry and the outbox (M10) hold and resolve the pair.
- An instance answers `known_elsewhere` with `elsewhere` (`instanceKind`, `number`): `resolveElsewhere` (D5).
- Every configured instance answers `not_found`: return `ok` with status `not_found` (nothing was signed anywhere; the retry may go to any instance) and clear `suspect`.
- Some instances answer `not_found` and some are unreachable or silent: return `ok` with status `not_found` **and keep `suspect`** so that the next `sign` carries `inDoubt: true` and the fallback checks the registry. This is the case "primary down after a lost answer" and is the only place where a second document can still be issued (the primary may have committed and published nothing); the cost is bounded by the registry (layer 3), the hold and the pair detection (M10).
- No instance answers at all: return an error with code `NO_INSTANCE` (`origin: client`, `retryHint: none`) so P10 gives `IN_DOUBT_UNRESOLVED` and the sale stays blocked; nothing is resent.
- A payload hash that differs from the journalled document: return `ok` with status `signed` is **not** done; the error `PAYLOAD_HASH_DIFFERS` is raised by P10's check, and this change writes `SIGN_RECONCILE_DIFFERENCE`.

### D5. Resolving "signed elsewhere" (`resolveElsewhere`)

Input: `elsewhere` from a `known_elsewhere` consult or from the `details` of `KEY_SIGNED_ELSEWHERE` (`instanceId`, `instanceKind`, `kind`, `series`, `number`). Steps: (1) if a target of that `instanceKind` is configured and ready, `consult` it (one attempt); `signed` is used. (2) Otherwise, or when (1) fails, `fetchCentral(signingKey)` (`fetchDocumentBySigningKey`, which returns the **surviving** document by the registry's active-entry rule, M10 D2) and its `document` view is used; `registryState: 'pair_open'` writes `SIGN_PAIR_SUSPECTED`. (3) If neither works the result is the original error, which P10 treats as `RETRYABLE`; the cashier waits and the retry tries again. The synthetic success returned to P10 has the shape of a `sign` response: `{ apiVersion: "1", requestId, result: "replayed", registryCheck: "checked", instance: { id, kind, portVersion }, nonFiscal, signingKey, payloadHash, document, resolvedVia: "CONSULT" | "FETCH" }` (an extra response member is allowed by E7 D3, "responses are open"). The journal then records this object, so the receipt is printed from the original document and a reprint never signs.
The payload hash of the fetched document must equal the journalled request's; a difference is `PAYLOAD_HASH_DIFFERS` (definite) and `SIGN_RECONCILE_DIFFERENCE`.

### D6. Device registration and lease with the local instance and the standby

E7b: a terminal authenticates to a local-kind instance with the K2 token plus the LAN proof and, since E7b, must also be **registered** there (the instance checks that the proof key's thumbprint equals the registered `keyThumbprint` and that the registration is `active`). The registration is done once per local-kind instance (local and standby) with a one-time code.
`registerWithInstance({ target, code })`: normalise the code (upper case, remove spaces and hyphens, 12 characters of `A-Z` and `0-9`; the instance validates the alphabet), read the public JWK with `KeyStorePort.getPublicKey(alias)` (S-1 amendment A-5; the alias is read from `DeviceCredentialRecord.deviceKeyAlias` (P04 exports no other accessor); there is no `<alias>:public-jwk` secret), call `POST {baseUrl}/instance/v1/devices/registrations` (`registerDevice`) with body `{ code, devicePublicKey }` through the fetch from `createLanFetch({ deviceAuth, baseFetch, recoverOn401: false })` of P04 (`recoverOn401` defaults to true there; this change always passes false for a local MFL instance): P04 hashes the final body for `bh` and builds the proof signed with the key being registered, and this change builds no proof, hashes no body and registers nothing at the branch server (A-2; the branch server key is P04's `registerLanKey`). The member name `devicePublicKey` and the code `DEVICE_KEY_MISMATCH` (422, thumbprint of the body key differs from `cnf.jkt`) are the same as for the branch server (A-1). Once registered, every later call to a local instance (standby included) uses a fetch created with `recoverOn401: false`, because the key of a local instance is registered by `registerDevice`, not by the branch server route `PUT /lan/v1/device-keys/self` that `recoverLanAuth()` calls (A-1); a 401 from the local instance (internal reason `KEY_UNKNOWN`, the uniform answer) is returned to the caller, which flags the target `NOT_REGISTERED` (readiness `UNKNOWN`, detail `REGISTRATION`) so the supervisor registers again with a new code. A cloud instance does not use this fetch (bearer). `201` returns `DeviceRegistration` (`registrationId`, `terminalId`, `keyThumbprint`, `state`, `registeredAt`, `expiresAt`, `renewAfter`, `lastSeenAt`); the registration summary (`registrationId`, `expiresAt`, `renewAfter`, `state`, no secret) is stored in the key store secret `fiscal:registration:<kind>` (OQ-P25-5: E4 has no registration store and the data is device-local; the key store is the one place that survives with the credential). Errors: `REGISTRATION_CODE_INVALID` (one text for every cause: unknown, used, expired, locked), `DEVICE_KEY_MISMATCH` and `DEVICE_KEY_REJECTED` (defects, reported), `SCOPE_VIOLATION`, `RATE_LIMITED` (countdown), `AUTH_UNAVAILABLE` and 5xx (retry), a timeout (retry).
**Renewal**: the lease is 7 days (604,800 s) and `renewAfter` is 80 percent of it, 483,840 s after the registration or the last renewal (E7b). The terminal calls `POST {baseUrl}/instance/v1/devices/{terminalId}/renewals` when `now >= renewAfter` and the instance is reachable, at most once every 300 s while it keeps failing (placeholder), with the LAN headers; success replaces the stored summary. A registration whose `expiresAt` has passed is `EXPIRED`: the terminal cannot renew (E7b: a new code is needed) and flags the target `NOT_REGISTERED`. A `DEVICE_REVOKED` answer sets `REVOKED` (nothing signs there; the administrator re-issues a code).
**Effect on failover**: a target flagged `NOT_REGISTERED` is skipped for signing (D3 item 4) and its readiness reads `UNKNOWN` with `detail` `REGISTRATION`; the level becomes `N1` through the cloud; the supervisor attention view shows "register with the signing service" (P19 item). Registration of the cloud instance does not exist (tokens only).
**Screen** `supervisor/register`: choose the target (local or standby), type the code in groups of four (`XXXX-XXXX-XXXX`, the field formats as typed), Enter registers; the result shows the dates; a list of registrations with state, `expiresAt` and the renew button; keyboard-first; loading and error states; disabled buttons while running; a double Enter runs once; announcements; permission `approval.grant` (a supervisor or manager) to register, `report.sync` to look.

### D7. Counters (ADR-007 layer 8)

Events (`SIGNING_JOURNAL` kind, deterministic ids by `deterministicEventId('SIGNING_JOURNAL', type + ':' + signingKey)` so repeats are idempotent): `SIGN_IN_DOUBT` (P24), `SIGN_FAILED_OVER`, `SIGN_RESENT_IN_DOUBT`, `SIGN_UNCHECKED`, `SIGN_PAIR_SUSPECTED`, `SIGN_RESOLVED` with `via` (`CONSULT`, `FETCH`), `SIGN_BLOCKED`, `SIGN_RECONCILE_DIFFERENCE` (P24). `counters(events)` returns counts per type in a window and per instance kind; P19 shows them and the cloud counts them per store and tenant from the uploaded events (M10 central metrics). Payloads hold identifiers, kinds and numbers only.

### D8. Fault matrix and the harness (risk R-2, terminal half)

`packages/fiscal-client/tests/matrix/`: three instances from `createTestSigner` with separate leases (`local` 1 to 10,000, `standby` 10,001 to 20,000, `cloud` 20,001 to 30,000) behind in-memory fetches, each with `stop()` and `slow(ms)`, and a **registry shim** that wraps the `standby` and `cloud` handlers: it records every committed (key, instance, number) when the local handler's publish is enabled (`publish: 'on' | 'delayed' | 'lost'`), answers `KEY_SIGNED_ELSEWHERE` (409, details) to a `sign` with `inDoubt: true` for a known key, answers `consult` with `known_elsewhere` for a known key, answers `REGISTRY_UNREACHABLE` (when `failClosed`) or forwards with `registryCheck: "unchecked"` (when not) while its `unreachable` switch is on, serves `fetchDocumentBySigningKey` with the surviving document, and keeps a list of **pairs** (two documents for one key). The shim simulates the contract of E7 D6.7 and the registry rule of M10; the proof with the real registry is P23 and the MFL matrix. The matrix runs P10's `requestDocument` over the failover gateway, so the whole terminal path is under test.
Cases (each asserts the number of documents issued per instance for the key, the final journal state, the events and the outcome):

| # | Case (doc 3 section 7.6.1) | Script | Expected |
|---|---|---|---|
| S1 | a: request never reached the primary | local `stop()` before the sale | the probe says not ready, `sign` goes to the standby with `inDoubt` false (nothing was sent to the local), 1 document on the standby, level `N1`, sticky set |
| S2 | a2: primary dies mid-request, nothing committed | local transport error before commit | unknown outcome, consult: local unreachable, standby and cloud `not_found`, `suspect` kept; `sign` resent to the standby with `inDoubt` true; registry unknown; 1 document; `SIGN_RESENT_IN_DOUBT` written |
| S3 | b: primary committed, answer lost, primary still up | `dropResponseAfterCommit` on local | consult local `signed` after the second attempt; sale completes with the local's number; 0 documents elsewhere; no `inDoubt` resend |
| S4 | b2: committed, answer lost, primary then down, publish succeeded | local drops the answer and then `stop()`; shim `publish: on` | consult: local unreachable (3 attempts), standby answers `known_elsewhere` (local, number N); `resolveElsewhere`: local unreachable, central fetch returns the local's document; 1 document, `SIGN_RESOLVED` `via: FETCH` |
| S5 | b3: as S4 but the publish was lost | shim `publish: lost` | consult: local unreachable, standby and cloud `not_found`, `suspect` kept; resend to the standby with `inDoubt` true; registry unknown; a **second document** exists, the shim lists a pair when the local later comes back and publishes; the terminal's journal holds the standby's document; events `SIGN_IN_DOUBT`, `SIGN_RESENT_IN_DOUBT`; this is the residual window that M10 closes after the fact (the test asserts the flag, the event and the pair, not a single document) |
| S6 | d: primary slow, commits after the terminal moved on | local `slow(7,000)` | `REQUEST_TIMEOUT` at 5,000 ms; consult local not yet committed (`not_found`), standby and cloud `not_found`; resend to the standby with `inDoubt` true; later the local commits and publishes; the shim lists the pair; same assertions as S5 |
| S7 | e: lagging standby promoted | standby serves as the new primary with its own lease | numbers differ by lease (10,001 and up against the local's), no duplicate number ever; otherwise as S6 |
| S8 | registry unreachable, option off | shim `unreachable`, `failClosed` false, local down | resend to the standby with `inDoubt` true answers with `registryCheck: "unchecked"`; the event `SIGN_UNCHECKED` and the counter rise; 1 document |
| S9 | registry unreachable, option on | shim `unreachable`, `failClosed` true | `REGISTRY_UNREACHABLE`, no document anywhere, `RETRYABLE`; when the shim recovers the retry succeeds with 1 document |
| S10 | no instance | all three stopped | `NO_INSTANCE`, `SIGN_BLOCKED`, no document, the sale suspendable and recallable later |
| S11 | not registered | local answers `UNAUTHENTICATED` | the target is flagged, the call continues to the standby or cloud, `N1`, nothing stored on the local |
| S12 | sticky and anti-flapping | the local alternates ready and down every 30 s for 10 minutes | 1 transition to `N1`, 0 returns; after 120 s of continuous readiness the sticky state clears and `N0` returns |
Property run: 500 random fault scripts (seeded: for each of 20 sales a random choice of S1 to S6 faults on random instances) must satisfy: no number is assigned twice by one instance, no sale ends `COMPLETED` without an answered journal entry whose totals matched, every sale with two documents has `SIGN_RESENT_IN_DOUBT` in its events and appears in the shim's pair list, and every sale with a single document has none unless `S2`.

### D9. End-to-end specs (written by P23, listed here)

`failover-to-standby-n1`, `lost-answer-resolved-by-consult`, `signed-elsewhere-fetched`, `no-instance-blocks-sale`, `register-with-local-instance`, `registration-expired-uses-cloud`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| A resend creates a second document (S5, S6, S7) | Two legal documents for one sale | the `inDoubt` flag (so fail-closed can refuse an unchecked signing), the registry check at the fallback, counters, the pair list, the hold and annulment of M10; the window is stated, not hidden |
| Terminal flips between instances | Many unflagged splits | Sticky rule, anti-flapping property test |
| Long wait (22 s) at the till | Queue grows | Announced, cart suspendable, numbers are placeholders measured in P23 |
| An unregistered terminal blocks | No sales on a LAN day | Item 4 of D3 falls over to the cloud, supervisor notice |
| Fail-closed option makes the lane stop | Lost sales speed | It is the tenant's choice (default off), message tells the cashier it is waiting for the registry |
| Registry shim differs from the real one | Green tests, wrong behaviour | The shim is written from E7 D6.7 and M10 D2 and D3, and P23 runs the real instances |
| `IN_DOUBT` not yet marked after a crash (the app restarted before the first recovery pass) | A resend without the flag | P24 runs its recovery pass at app start before the sale screen accepts a tender and marks every expired entry; a wrong flag only costs a registry lookup |

## Resolved by S-1 amendments and remaining notes

1. **`REGISTRATION` storage.** (Not changed by the amendments.) E4 has no registration repository. The summary is kept in key store secrets (D6). A `DeviceRegistrationRepository` would be cleaner.
2. **Instance endpoints.** Resolved by S-1 amendment A-27: the local, standby and cloud base URLs are `TerminalConfig.fiscal` (`{ local, standby, cloud }`, each a URL or null) of P04. This change keeps no configuration object and no reader; the registration screen writes no address (the advanced section of the enrolment screen, owned by P04, does), so the earlier need for a P04 configuration writer is withdrawn.
3. **A multi-instance `consult`** is the terminal's reading of "queries the primary, then the standby, before the cloud" (doc 3 section 7.6.3 layer 2); the port has only a per-instance `consult`. No contract change is needed.
4. **`KEY_SIGNED_ELSEWHERE` details** (`instanceKind`, `number`) and `fetchDocumentBySigningKey` are read as E7 D7.2 and E7b describe them; M10 is the producer and is not an S-1 contract.
5. **Counters for the attention view** are consumed by P19, which is written after this change in the lane; its attention table needs the items `SIGNING_UNCHECKED` and `SIGNING_PAIR_SUSPECTED` (added to P19 by this report).
6. **No cross-terminal knowledge:** another terminal's journal is not visible; pairs across terminals are the central registry's.
7. **Registration proof and key.** Resolved by S-1 amendments A-1 and A-2: registration at the local MFL instance uses `registerDevice` with `devicePublicKey` (the same member name and error code `DEVICE_KEY_MISMATCH` as the branch server key registration); the proof builder, the body hash and the 401 recovery belong to P04 (`createLanFetch`, `lanHeaders`, `recoverLanAuth`); the public key is read with `KeyStorePort.getPublicKey` (A-5) instead of a `<alias>:public-jwk` secret.
8. **In-doubt flag.** Resolved by S-1 amendment A-6: the flag follows the explicit journal state `IN_DOUBT`; the journal age rule and `inDoubtAfterMs` are removed from this change (P24 owns the wait expiry).
9. **First reason wins between P24 and P25.** Resolved (E4 amendment A-6, scenario in `in-doubt-resolution`): `markInDoubt` is the same call from both; the first reason stored stays (`WAIT_EXPIRED` from P24 or `UNKNOWN_OUTCOME` from this change), a second call with another reason is a no-op. The earlier open point whether the gateway should overwrite the reason is closed: it does not.
10. **Which fetch for which instance.** Resolved with A-1: `recoverOn401` is false for every local instance call (registration, renewal, health, status, sign, consult), and `recoverLanAuth()` stays the branch server's recovery only.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P25-1 | Order and the standby's place | local, standby, cloud | Configuration order |
| OQ-P25-2 | Stability time before returning to the primary | 120 s (M11) | Constant |
| OQ-P25-3 | Where the fail-closed option is read | By the instance (it answers `REGISTRY_UNREACHABLE`) | A terminal setting |
| OQ-P25-4 | Query order after a lost answer | Instance of the attempt, then the others in order | Parallel queries |
| OQ-P25-5 | Where the registration summary lives | Key store secret | An E4 repository |
| OQ-P25-6 | Unregistered terminal | Skip the target, use the next | Block until registered |
| OQ-P25-7 | Renewal retry interval | 300 s | Constant |
