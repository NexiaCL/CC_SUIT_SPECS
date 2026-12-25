# Capability: caf-and-certificate-import

`services/fiscal-config/src/{certificates,caf}/`. Operations: `importCertificate`, `listCertificates`, `getCertificate`, `retireCertificate`, `revokeCertificate`, `importCaf`, `listCafs`, `getCaf`. Detail in `design.md` D4. Test material is generated at run time (seeded material of M01); nothing secret is committed. SII validity and signature statements are UNCONFIRMED where stated.

## ADDED Requirements

### Requirement: Certificate import stores metadata in clear and the secret encrypted
`importCertificate` SHALL accept a request of at most 262,144 bytes with a decoded PKCS#12 of at most 65,536 bytes, SHALL return `Certificate` with exactly the 20 metadata properties of E7b D4 and state `pending`, and SHALL store `{ pkcs12Base64, passphrase }` only inside an envelope-encrypted blob. No list or get operation SHALL select the blob.

#### Scenario: Valid import
- **WHEN** a seeded PKCS#12 with its passphrase is imported
- **THEN** the answer SHALL be 201 with `state` `pending`, `fingerprintSha256` equal to the SHA-256 of the DER certificate, and no property outside the 20

#### Scenario: Refusals
- **WHEN** the passphrase is wrong, the file has no private key, `notAfter` is in the past, or the same fingerprint is imported twice
- **THEN** the codes SHALL be `CERTIFICATE_INVALID` (`wrong_passphrase`), `CERTIFICATE_INVALID` (`no_private_key`), `CERTIFICATE_EXPIRED` and `CERTIFICATE_ALREADY_IMPORTED` with `details.certificateId`, and `details` SHALL never contain the passphrase

#### Scenario: Size and rate
- **WHEN** the decoded file is 65,537 bytes, or 11 import attempts of one credential arrive within one minute (refused attempts count, and each leaves an audit entry `refused;<code>`)
- **THEN** the answers SHALL be 413 `PAYLOAD_TOO_LARGE` and 429 `RATE_LIMITED` with `Retry-After`, and another credential of the tenant SHALL not be limited

#### Scenario: Secret at rest
- **WHEN** the database file content of the `certificate` table is scanned (database test, `COPY ... TO` into memory) for the passphrase, `PRIVATE KEY` and the PKCS#12 bytes
- **THEN** none SHALL be found in clear

#### Scenario: Never out
- **WHEN** a test calls every operation of the file and scans each response and each log line for the passphrase and the PKCS#12 base64
- **THEN** none SHALL be found

#### Scenario: Transitions
- **WHEN** `retireCertificate` is called on `pending`, then `revokeCertificate` on `retired`, then `retireCertificate` on `revoked`
- **THEN** the first two SHALL succeed and the last SHALL be 409 `CERTIFICATE_STATE_CONFLICT`, and revoke SHALL call `DeliveryScheduler.scheduleRevocation` once

### Requirement: CAF import reads metadata, checks the key pair and stores the file encrypted
`importCaf` SHALL read `RE`, `TD`, `D`, `H` and `FA`, SHALL verify that the private key matches the public key of the CAF, SHALL verify the `FRMA` signature only when `SII_CAF_PUBLIC_KEY_PEM` is configured (and record `frma_unchecked` in the audit event otherwise), SHALL reject a `RE` that differs from the legal entity tax id, SHALL compute `expiresAt` from `cafValidityMonths` of the profile (default 6, `[V S-SII-14]`, not reconciled with `[U S-SII-12]`) or null, and SHALL store the XML only encrypted.

#### Scenario: Valid CAF
- **WHEN** a seeded CAF for type 39, range 1 to 5,000 and the entity's tax id is imported
- **THEN** the answer SHALL be 201 with `rangeFirst` 1, `rangeLast` 5,000, `state` `stored`, the counts of `Caf` and the 15 properties only

#### Scenario: Refusals
- **WHEN** the CAF is unreadable XML, has a non-matching key pair, has `TD` outside the supported list, belongs to another RUT, is past its computed expiry, repeats a fingerprint, or overlaps another CAF of the same entity, environment, type and series
- **THEN** the codes SHALL be `CAF_INVALID` (`unreadable`), `CAF_INVALID` (`bad_signature`), `CAF_INVALID` (`type_unsupported`), `CAF_INVALID`, `CAF_EXPIRED`, `CAF_ALREADY_IMPORTED` and `CAF_RANGE_OVERLAP`

#### Scenario: Key text never returned or logged
- **WHEN** the response, the audit entry and the logs of an import are scanned for `RSASK`
- **THEN** none SHALL contain it

#### Scenario: Layouts
- **WHEN** the seeded CAF is imported in `indented`, `compact` and `crlf` layouts
- **THEN** each SHALL give the same metadata and the same range

### Requirement: Numbers of the authorization are exposed as counts, not as secrets
`getCaf` SHALL return counts per state computed from leases and the ledger, and `listCafs` SHALL support the filters of the contract.

#### Scenario: Counts
- **WHEN** a CAF of 5,000 numbers has a lease of 1,000 and 10 annulled numbers
- **THEN** the counts SHALL satisfy available 3,990, leased 1,000, annulled 10 and total 5,000
