# Capability: signing-key-use-seam

`packages/signing-cl/src/key-use.ts`. Normative detail in `design.md` D4. Answers OQ-E6-4 with no change to the E6 port types.

## ADDED Requirements

### Requirement: Key material exists only inside a scoped callback
The package SHALL export `createKeyHandle(loader)` and `useSigningMaterial(handle, query, use)`. The material (certificate PEM, private key PEM, CAF XML) SHALL be passed to `use` only. `useSigningMaterial` SHALL reject a handle it did not create with code `KEY_NOT_FOUND`, and SHALL reject a result of `use` that contains a PEM private-key marker or the `RSASK` marker.

#### Scenario: Scoped use
- **WHEN** a handle is created with a loader and `useSigningMaterial` is called with a function that signs V01
- **THEN** the signed bytes SHALL equal the committed vector and the loader SHALL be called once with the query

#### Scenario: Foreign handle
- **WHEN** `useSigningMaterial` is given the handle of the E6 fake custody
- **THEN** it SHALL reject with `KEY_NOT_FOUND`

#### Scenario: Material cannot be returned
- **WHEN** the callback returns the material object
- **THEN** the call SHALL reject and the rejection message SHALL contain no marker and no key text

### Requirement: Handle exposes nothing
The runtime object returned by `createKeyHandle` SHALL have no enumerable own property and no method, and `JSON.stringify`, `util.inspect` and a heap-snapshot string search SHALL not reveal the loader or the material.

#### Scenario: Serialisation
- **WHEN** a test calls `JSON.stringify`, `util.inspect(handle, { showHidden: true })` and `String(handle)` on a handle after a successful use
- **THEN** none SHALL contain a PEM marker, `RSASK` or the certificate base64

### Requirement: No key or CAF in logs and errors
No log line written to the injected logger and no error message or `details` thrown by the package SHALL contain the private key, the CAF private key, the certificate password or the CAF XML.

#### Scenario: Log scan
- **WHEN** the 13 success vectors and V14 run with a recording logger
- **THEN** no recorded string SHALL contain a marker, a base64 run of 200 or more characters from the key, or the CAF text

#### Scenario: Import boundary
- **WHEN** the E6 boundary lint runs
- **THEN** `@cc-suit/mfl-signing-cl` SHALL be imported only from `packages/country-cl`, `services/local-instance`, `services/cloud-instance` and `services/fiscal-config`, and `packages/mfl-core` SHALL NOT import it
