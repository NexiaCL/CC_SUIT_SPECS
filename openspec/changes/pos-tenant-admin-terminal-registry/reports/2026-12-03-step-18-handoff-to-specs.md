# Step 18 Report - Hand-off to the specs workspace (task 18.4)

- Date: 2026-12-03
- Change: pos-tenant-admin-terminal-registry
- Agent: cc-tenant-admin-agent (factory job 009-pos-tenant-admin-terminal-registry)
- Repository: `CC_SUIT_TENANT_ADMIN`, branch `factory/009-pos-tenant-admin-terminal-registry`

In the specs workspace this change touched only `tasks.md` (ticks) and this `reports/` folder. No spec text was changed: no spec bug was found. The items below are for the owner of the specs.

## OQ-S2 and OQ-S6 of the store registry, answered for terminals

| Id | Answer as built |
|---|---|
| OQ-S2 (closing a store that has terminals; roles) | Closing a store is not blocked by its terminals (OQ-T6 default). A closed store refuses new terminals (409 `STORE_CLOSED`) and every enrolment (uniform 401, reason `STORE_CLOSED` in the audit). Its existing terminals keep their state: they are not retired automatically, and their credentials are not revoked. Only the role `tenant_admin` is read for terminal writes (OQ-T10). Store-scoped roles are still open with the users and roles change |
| OQ-S6 (what counts against the limit) | Pending and enrolled terminals of all stores of the tenant count against `max_terminals`. Retired terminals do not, so a retirement frees a place. A limit lowered below the current count refuses new terminals and touches none of the existing ones (`src/terminals/create-terminal.ts`, tests in `create-terminal.db.test.ts` and `retire-terminal.db.test.ts`) |

Still open for the owner: should closing a store retire its terminals or revoke their credentials? This change does neither (OQ-T6).

## K1 `max_terminals` field name check

- The name is `max_terminals`, a flat key under `payload.entitlements`. That matches the `CC_SUIT_ADMIN` golden examples `tenant-activated.json`, `tenant-entitlements-changed.json` and `tenant-state.json` (commit `a9b2043`, `max_terminals` 24) and the specs of `pos-admin-tenant-lifecycle` (`tenant-entitlements`, `platform-events-k1`).
- The consumer copies in `test-support/fixtures/k1/` are byte-identical to `CC_SUIT_ADMIN/contracts/k1/` (`diff -q`, no output).
- The K1 schemas do not name the key: `entitlements` accepts any key with an integer from 0 or a boolean. Only the examples and the specs pin the name `max_terminals`. Proposal for `pos-admin-tenant-lifecycle`: list `max_stores` and `max_terminals` as named properties of the entitlements, so a rename breaks the contract test instead of silently giving `TENANT_NOT_PROVISIONED` here.
- This unit reads `max_terminals` as a whole number from 0. It rejects -1, 1.5 and "24" as `INVALID_ENVELOPE`. An event without the key keeps the stored value (null for a new tenant, which fails closed with `TENANT_NOT_PROVISIONED`).

## Issuer extension needed in `pos-admin-tenant-lifecycle` (OQ-T2)

The device credential comes from the port `DeviceCredentialIssuer` (`src/ports/terminal-ports.ts`). Only a test fake and a development adapter exist. The real issuer needs a K2 extension that `pos-admin-tenant-lifecycle` (or the owner of the POS device identity) must specify:

- `issue({ tenantId, storeId, terminalId, devicePublicKey, generation }) -> { credential, expiresAt }`. The ids and the generation come from this registry, never from the device. The issuer may refuse the public key; that is not an outage. The call must answer within `ISSUER_TIMEOUT_MS` (default 5000).
- `revoke({ tenantId, terminalId, generation })`, called on a reissue of an enrolled terminal and on retirement (inside their transactions, so a failure rolls them back). It is also called best-effort when the tenant was suspended or the store closed while the issuer was being called.
- Gap against the design (Risks table, "Credential issued but commit fails: best-effort revoke"): no task or spec scenario covers it, and the code does not revoke a credential whose exchange transaction fails to commit after `issue` succeeded. The terminal stays pending with the old `credential_generation`, so the next successful exchange is issued the same generation number as the orphan credential, and revocation by generation cannot tell the two apart. Proposed fix: add a scenario and a task (best-effort revoke on a commit failure, or a generation that is raised in its own committed step before `issue`). Not built in this job.
- To be decided by the owner:
  - the credential format and lifetime (the dev adapter uses an opaque string, 30 days);
  - renewal;
  - how a terminal proves possession of the private key;
  - the service authentication between this unit and the issuer.

## Other open questions after the build

| Id | Status | Note |
|---|---|---|
| OQ-T1 | Open, for the user | Built as the default: the PIN alone, single-use exchange, M1 to M10, no approval step. Risk summary in `CC_SUIT_TENANT_ADMIN/docs/security-pin.md` |
| OQ-T3 | Default built | Code `^[A-Z0-9-]{1,20}$` (stored in upper case), unique per store case-insensitively, retired codes never reused |
| OQ-T4 | Default built | Socket remote address, turned into an HMAC key (`SOURCE_KEY_SECRET`). Behind the AWS gateway this must change (port `SourceKeyer`) |
| OQ-T5 | Default built | HMAC-SHA-256 with a key id; rotation with `PIN_HASH_PREVIOUS_KEY` |
| OQ-T7 | Default built | A lost exchange response is not retryable; the administrator reissues |
| OQ-T8 | Default built | Values of design D9 as configuration (`.env.example`) |
| OQ-T9, OQ-T10, OQ-T11 | Default built | No attributes beyond code and name; `tenant_admin` only; K1 snake_case, K3 camelCase as for stores |
