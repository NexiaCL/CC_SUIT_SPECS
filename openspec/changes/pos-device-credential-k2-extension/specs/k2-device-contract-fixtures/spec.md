# Capability: k2-device-contract-fixtures

Files in `CC_SUIT_ADMIN/contracts/k2/` that freeze the device credential and device access token contract, and their
copies in the consumers. POS (P04, P16) and MFL (M03) copy them later from the release tag. Design D5 and D9.

## ADDED Requirements

### Requirement: The claims schema lists the device claims and stays closed
`access-token-claims.v1.schema.json` SHALL add optional `store_id`, `node_type`, `generation` and `cnf`, keep
`additionalProperties: false` and `ver` 1, and add the conditional rules of design D5.

#### Scenario: Golden device claims validate
- **WHEN** the payloads of golden tokens `terminal-valid` and `branch-server-valid` are validated
- **THEN** both SHALL pass

#### Scenario: Conditional rules
- **WHEN** a payload has `node_type` `terminal` with roles `["branch-relay"]`, or `node_type` without `store_id`, `generation`, `cnf` or `scopes`, or `generation` 0, or `cnf.jkt` of 42 characters, or `cnf` with a second member, or a terminal with only a `store` scope, or a branch server with a `terminal` scope, or `aud` `platform-admin` with `node_type`
- **THEN** each SHALL fail validation

#### Scenario: Device members without node_type
- **WHEN** a payload has `store_id`, `generation` or `cnf` but no `node_type`
- **THEN** it SHALL fail validation (this is the Phase 1 shape of the master and the dev credential of TENANT_ADMIN, which nobody may issue any more)

#### Scenario: Earlier tokens remain valid
- **WHEN** the tenant and staff tokens issued by the existing tests of `tests/contracts/k2-contract.test.ts` are validated
- **THEN** they SHALL pass unchanged

### Requirement: Request, response and proof schemas
The folder SHALL contain closed schemas for the exchange request and response, the proof, the issue request and
response and the revoke request, each with at least one valid and one invalid example checked by a test.

#### Scenario: Every example validates
- **WHEN** the contract test validates each file of `examples/` against its schema
- **THEN** all valid examples SHALL pass, and the invalid variants (unknown member, missing member, `d` in the key, credential of 35 or 37 characters in the prefix, proof longer than 2,048 characters) SHALL fail

#### Scenario: One key everywhere
- **WHEN** the test computes the RFC 7638 thumbprint of `examples/device-public-key.json`
- **THEN** it SHALL equal `cnf.jkt` of the golden terminal token, of the issue response example and of the exchange response token, and the issue request example SHALL carry that key

#### Scenario: The proof example verifies
- **WHEN** the proof of `examples/device-token-request.json` is verified with the example key at its `iat`
- **THEN** the signature SHALL verify, `ath` SHALL equal the SHA-256 of the example credential, and header and payload SHALL equal the decoded `examples/device-pop-proof.json`

### Requirement: The LAN proof has a schema and a verifiable example
The folder SHALL contain a closed schema `device-lan-proof.v1.schema.json` for the header (`alg` `ES256`, `typ` `k2-device-lan-pop+jwt`) and the payload (`aud` `cc-suit-device-lan`, `iat`, `jti`, `ath`, `htm`, `htu`, `bh`) of the LAN proof of design D13, and an example that verifies with the example device key.

#### Scenario: LAN proof example verifies
- **WHEN** the proof of `examples/device-lan-proof.json` is verified with the example key at its `iat`
- **THEN** the signature SHALL verify, `ath` SHALL equal the SHA-256 of the golden terminal token string, `bh` SHALL equal the SHA-256 of the example body, and the thumbprint of the key SHALL equal `cnf.jkt` of that token

#### Scenario: Exchange proof is not a LAN proof
- **WHEN** the proof of `examples/device-pop-proof.json` is validated against the LAN schema and the LAN example against the exchange proof schema
- **THEN** both SHALL fail (different `typ` and `aud`)

### Requirement: Golden tokens with a JWKS that can verify them
`examples/device-golden-tokens.json` SHALL hold the 12 tokens of design D9 with `verifyAt` and the expected result of a
device verifier and of a user verifier, and `examples/jwks.json` SHALL be a valid published set that verifies them.

#### Scenario: The reference verifier agrees with every entry
- **WHEN** a reference device verifier (the `TokenService` of ADMIN extended with device rules, using only the public JWKS and the entry's `verifyAt` as the clock) runs over the 12 entries
- **THEN** entries 1 and 2 SHALL be accepted and entries 3 to 12 SHALL be refused, each for its stated reason

#### Scenario: Every entry fails a user verifier
- **WHEN** the same 12 tokens go through the user-token verification of ADMIN (`TokenService.verify` with audience `cc-suite`)
- **THEN** all 12 SHALL be refused (entries 1 and 2 because `node_type` marks a device token)

#### Scenario: Retiring key
- **WHEN** entry 2 (signed by `k1`) is verified against the JWKS example in which `k1` is `retiring`
- **THEN** it SHALL be accepted

#### Scenario: Fixed clock
- **WHEN** the golden file is read
- **THEN** every `verifyAt` SHALL be an integer number of seconds near `iat` 1893456000 (2030-01-01T00:00:00Z) and no test SHALL depend on the system clock

### Requirement: No private key or live secret in the folder
The generator SHALL create keys in memory, write only public keys, tokens and proofs, and drop the private keys. No
credential in the folder SHALL ever have been valid.

#### Scenario: Scan
- **WHEN** the contract test scans every file of `contracts/k2/` and the consumer copies
- **THEN** none SHALL contain `PRIVATE KEY`, `BEGIN`, a JWK member `d`, or a credential random part that is not the documented placeholder, and `npm run check:secrets` SHALL stay green in all three repos

#### Scenario: Fixtures are static
- **WHEN** the unit tests run
- **THEN** none SHALL execute `scripts/generate-k2-golden.ts` and none SHALL write into `contracts/k2/`

#### Scenario: Regeneration is visible
- **WHEN** the generator is run and the output differs from the committed files
- **THEN** `MANIFEST.json` SHALL change, the consumer drift tests SHALL fail until the copies are refreshed, and the change SHALL be a deliberate commit that cites this spec

### Requirement: Manifest and consumer copies
`contracts/k2/MANIFEST.json` SHALL list every schema and example with its SHA-256 and the commit of ADMIN. TENANT_ADMIN
and MAESTRA SHALL hold a copy in `contracts/consumed/k2/` with their own `MANIFEST.json` naming that commit.

#### Scenario: Manifest matches the files
- **WHEN** the test hashes every file of the folder
- **THEN** the hashes SHALL equal `MANIFEST.json` and a missing or extra file SHALL fail the test

#### Scenario: Consumer copy matches without the sibling
- **WHEN** `provider-k2-fixtures.test.ts` runs in TENANT_ADMIN and in MAESTRA with no sibling clone
- **THEN** the hashes of the copy SHALL equal the copy's manifest, every example SHALL validate against the copied schemas, and the test SHALL print that the sibling comparison was skipped

#### Scenario: Consumer copy matches the sibling
- **WHEN** `CC_SUIT_ADMIN_CONTRACTS` points at `../CC_SUIT_ADMIN/contracts/k2`
- **THEN** every file of the copy SHALL equal the provider byte by byte, and with `CONTRACTS_REQUIRED=1` an absent sibling SHALL fail the test

#### Scenario: Release for POS and MFL
- **WHEN** group A1 is merged on the integration branch of ADMIN
- **THEN** the orchestrator SHALL tag it `k2-device-v1.0.0`, and later copies into `CC_SUIT_POS` and `CC_SUIT_MFL` SHALL be commits of the orchestrator from that tag, never edited by a lane

### Requirement: Documentation of the contract
`docs/contracts.md` of ADMIN SHALL describe the device section of K2, and the claims table, lifetimes, error codes and the
revocation bound SHALL match this spec.

#### Scenario: Docs name the files
- **WHEN** the K2 section of `CC_SUIT_ADMIN/docs/contracts.md` is read
- **THEN** it SHALL list each file of D9, the golden entries, the regeneration command, the tag, the claims table and the revocation bound, and it SHALL no longer say that 1.0 issues the tenant scope only
