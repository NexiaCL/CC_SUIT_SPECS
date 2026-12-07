# Capability: signing-golden-vectors

`packages/signing-cl/vectors/`, `scripts/generate-bridge-vectors.mjs`, seeded test material. Normative detail in `design.md` D3, D5.

## ADDED Requirements

### Requirement: Vectors are generated from the bridge and hold no private key
`scripts/generate-bridge-vectors.mjs` SHALL bundle the bridge sources into a temporary directory outside both repositories, run `signDocument` with seeded test material and a fixed clock, and write 14 files `packages/signing-cl/vectors/V01.json` to `V14.json`. A vector SHALL hold inputs, seeds, the clock and expected outputs, and SHALL contain no private key, no CAF `RSASK` block and no PEM private-key header.

#### Scenario: Generator leaves the bridge untouched
- **WHEN** the generator runs with the sibling present
- **THEN** `git -C ../DTE-SII-BRIDGE status --porcelain` SHALL be empty before and after, and no file SHALL be created under `../DTE-SII-BRIDGE`

#### Scenario: Reproducible
- **WHEN** the generator runs twice
- **THEN** the 14 files SHALL be byte-identical between runs, under `TZ=UTC` and under `TZ=Asia/Tokyo`

#### Scenario: No key material in the vectors
- **WHEN** the repository secret scan and a vector-specific scan (markers `-----BEGIN`, `RSASK`, `privateKey`) run over `vectors/**`
- **THEN** both SHALL find nothing

#### Scenario: Wrong bridge commit
- **WHEN** the bridge `HEAD` differs from `PARITY_MANIFEST.bridgeCommit` and `--update-manifest` is absent
- **THEN** the generator SHALL exit non-zero before writing anything

### Requirement: The copy signs the same bytes
For each of the 13 success vectors the test SHALL regenerate the seeded certificate and CAF, sign with the copy and compare the signed document bytes, the TED bytes and the `documentSha256` with the committed values.

#### Scenario: Byte equality
- **WHEN** the vector test signs V01 to V13
- **THEN** every signed document and TED SHALL equal the committed bytes

#### Scenario: Error vector
- **WHEN** V14 (folio outside the CAF range) is signed
- **THEN** the copy SHALL throw the error class and code recorded in the vector (`CAF_ERROR`) with equal `details`

#### Scenario: Seeded keys are deterministic
- **WHEN** `seededRsaKeyPair('a')` is called twice and `seededRsaKeyPair('b')` once
- **THEN** the first two moduli SHALL be equal and the third SHALL differ

### Requirement: The three bridge verifications are asserted and can fail
Each committed signed document SHALL pass `stamp` (TED against the CAF public key), `schema` (in the mode stored in the vector, `structural` today) and `signature` (XML signature against the certificate). The test SHALL flip one byte in the signed document and confirm that `stamp` or `signature` then fails.

#### Scenario: Three checks pass
- **WHEN** the verifications run on V01 to V13
- **THEN** 39 assertions SHALL pass

#### Scenario: Tamper detection
- **WHEN** one byte of the TED area, one of the `SignatureValue` area and one of the document body are changed in turn
- **THEN** `stamp` SHALL fail for the first and `signature` for the other two (39 tamper assertions over 13 vectors)

### Requirement: Vectors say what they prove
Every vector SHALL carry `claim: "internal consistency with the bridge; not SII acceptance"` and the `schemaMode` it was produced in.

#### Scenario: Label present
- **WHEN** the test loads the 14 files
- **THEN** each SHALL have `claim` and `schemaMode`, and `schemaMode` SHALL be `structural` while `../DTE-SII-BRIDGE/src/schemas/PROVENANCE.md` states the XSDs are not vendored
