# Tasks — DTE SII Bridge (TypeScript)

Requirements live in `specs/*/spec.md`; the approach and its rationale live in `design.md`.
TDD applies throughout: write the failing test first, then the implementation.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Create the working branch from `main`. When this change is implemented through the Software Factory, the factory already creates `factory/<job-id>` in a worktree and that branch is the one to use — do not create a second branch. Outside the factory, create `feature/dte-sii-bridge-typescript-backend`.
- [ ] 0.2 Verify branch creation and current branch status

## 1. Service Scaffold

- [ ] 1.1 Create the service layout per `docs/backend-standards.md`: `src/handlers/`, `src/services/`, `src/utils/`, `src/models/`, `tests/unit/`
- [ ] 1.2 Add `package.json` with Node.js 22 engines, TypeScript strict `tsconfig.json`, Jest config and esbuild bundling
- [ ] 1.3 Add `serverless.yml`: `arm64`, one function per operation plus the queue consumer, no VPC, stage config carrying no secrets
- [ ] 1.4 Add the response helpers (`buildResponse`, `buildErrorResponse`) and the error classes for the taxonomy in `dte-bridge-invocation` (`VALIDATION_ERROR`, `CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`, `SII_REJECTED`, `SII_UNAVAILABLE`, `DUPLICATE_FOLIO`, `INTERNAL_ERROR`, `UNKNOWN_OPERATION`)
- [ ] 1.5 Add the structured JSON logger with the redaction allowlist that strips `certificate`, `caf` and signed-document bodies (test: a logged invocation event contains no password, seed, private key or CAF)
- [ ] 1.6 Add the injectable clock abstraction used for `TmstFirma` (design D12)
- [ ] 1.7 Add `.gitignore` entries and a CI check asserting no `config.*.json` with credentials is committed

## 2. SII Certification Reference Data (BLOCKS 4 AND 5)

- [ ] 2.1 Confirm the certification emitter, certificate and password, and a certification CAF for each type in scope (39, 41, 33, 34, 52, 56, 61)
- [ ] 2.2 Run the existing Java service against SII certification and capture, per document type: input data, signed XML, TED, PDF417 payload and SII response
- [ ] 2.3 Store the captured pairs as golden fixtures under `tests/fixtures/golden/` with the signing timestamp recorded for each
- [ ] 2.4 Record in `openspec/changes/dte-sii-bridge-typescript/reports/YYYY-MM-DD-golden-fixture-capture.md` which types were captured and which could not be, with the reason

## 3. Certificate Handling (`dte-certificate-handling`)

- [ ] 3.1 Write failing tests for PKCS#12 parsing from a fixture keystore: certificate and private key extracted from the first alias
- [ ] 3.2 Implement the S3 load plus `node-forge` PKCS#12 parse
- [ ] 3.3 Write failing tests for the legacy password decryption (3DES/ECB/PKCS#5, key = first 24 bytes of MD5 of the seed, Base64 input) against vectors produced by the Java implementation
- [ ] 3.4 Implement the legacy decryption and the plain-password path, rejecting payloads that supply both
- [ ] 3.5 Write failing tests for certificate validity checks: expired rejected, near-expiry warned
- [ ] 3.6 Implement the expiry check and the RUT extraction from the certificate subject, including the failure when no RUT is present
- [ ] 3.7 Write failing tests for the per-container cache: reuse on same ETag, reload on changed ETag, nothing written to disk
- [ ] 3.8 Implement the bounded in-memory cache

## 4. Document Signing (`dte-document-signing`)

- [ ] 4.1 Write failing tests for payload validation per document type, including type 52 without transfer data and the unsupported-type rejection
- [ ] 4.2 Implement the TypeScript model and builders for boleta (39, 41) and DTE (33, 34, 52, 56, 61), assembling `IdDoc`, `Emisor`, `Receptor`, `Totales`, line items, references and payments from the payload only
- [ ] 4.3 Implement the `N<folio>T<tipo>` document identifier and the totals-consistency check that rejects rather than corrects mismatches, using the rounding tolerance stated in `specs/dte-document-signing/spec.md`
- [ ] 4.4 Source the official SII XSDs from the SII (they are not available locally; they shipped inside the retired `OpenLibsDte` jar) and vendor them into the repo, recording their version and origin
- [ ] 4.5 Add XSD validation against those schemas; pin the native dependency for the function architecture or ship `xmllint` in a layer (design D4), and record which option was taken
- [ ] 4.6 Write failing tests for TED generation against the golden fixtures: folio outside the CAF range and CAF type mismatch both rejected
- [ ] 4.7 Implement `DD` assembly and `FRMT` signing with the CAF private key (SHA1withRSA)
- [ ] 4.8 Write failing tests asserting the signature algorithm URIs are exactly SHA-1 digest, RSA-SHA1 signature and `REC-xml-c14n-20010315` canonicalisation
- [ ] 4.9 Implement the enveloped XMLDSig signer with `xml-crypto`, `KeyInfo` carrying `KeyValue` and `X509Data`, isolated in one module
- [ ] 4.10 Write failing tests for the ISO-8859-1 byte pipeline using emitter, receiver and item descriptions containing `ñ`, `á` and `°`
- [ ] 4.11 Implement the Buffer-only encoding pipeline with `iconv-lite` and remove every string round trip from assembly to transmission
- [ ] 4.12 Implement the three verifications (stamp, schema, signature) as a gate before returning, each with its own failing test
- [ ] 4.13 Assert byte equality against every golden fixture with the timestamp pinned; document any type that cannot reach parity and why

## 5. SII Authentication (`sii-authentication`)

- [ ] 5.1 Write failing tests for the seed-to-token flow with a mocked SII: token returned, seed failure, token response without a token element
- [ ] 5.2 Implement seed retrieval and the signed `getToken` request posted as `application/xml` in ISO-8859-1
- [ ] 5.3 Implement explicit `environment` selection (`certification` / `production`), rejecting an absent value rather than defaulting
- [ ] 5.4 Write failing tests for the token cache: reuse within lifetime, refresh near expiry, single retry after a token rejection
- [ ] 5.5 Implement the per-container token cache and the bounded single retry on transport failure
- [ ] 5.6 Verify the full round trip against SII certification with a real certificate and record the result in `openspec/changes/dte-sii-bridge-typescript/reports/YYYY-MM-DD-sii-token-roundtrip.md`

## 6. Envelope Dispatch (`dte-envelope-dispatch`)

- [ ] 6.1 Write failing tests for envelope assembly: SII copy with receiver `60803000-K`, receiver copy, and per-type subtotals in the `Caratula`
- [ ] 6.2 Implement `EnvioDTE` and `EnvioBOLETA` assembly and envelope signing
- [ ] 6.3 Add the FIFO dispatch queue and its dead-letter queue to `serverless.yml`
- [ ] 6.4 Write failing tests for deduplication: the first dispatch of an emitter/type/folio claims the folio, a second dispatch of the same tuple is answered `DUPLICATE_FOLIO` without enqueueing, and different folios both pass
- [ ] 6.5 Implement the folio claim as a conditional S3 write on the archive key (`If-None-Match`), which fails when the key already exists, recording the claiming `correlationId` on the object
- [ ] 6.6 Write failing tests for claim resumption: enqueue failure returns a retryable `INTERNAL_ERROR` without deleting the claim, a retry with the same `correlationId` enqueues and succeeds, a different `correlationId` gets `DUPLICATE_FOLIO`, and a retry whose predecessor was delivered is collapsed by queue deduplication
- [ ] 6.7 Implement enqueueing with `MessageDeduplicationId = sha256(environment|rutEmisor|tipoDTE|folio)` and `MessageGroupId = rutEmisor` as the second, in-window layer of protection
- [ ] 6.8 Implement the S3 archive of the exact submitted bytes under the deterministic key, with the collision behaviour the spec requires
- [ ] 6.9 Write failing tests for the consumer with a mocked SII: multipart fields, `TOKEN` cookie scoped to the upload host, trackId captured, response without trackId treated as a rejection
- [ ] 6.10 Implement the consumer submission
- [ ] 6.11 Write failing tests for retry behaviour: transport failure retried with backoff, retry limit sends to the dead-letter queue, business rejection never retried
- [ ] 6.12 Implement retry, dead-letter handling and result publication to the notification topic, plus the optional `callbackUrl` POST whose failure does not suppress the notification
- [ ] 6.13 Implement the `signDocument` dispatch flag so signing stays side-effect free unless dispatch is requested explicitly

## 7. Status Queries (`sii-status-query`)

- [ ] 7.1 Write failing tests for `getEnvelopeStatus`: state, glosa and counts parsed; unknown trackId reported as `SII_REJECTED`; malformed response reported as an error instead of throwing; missing counts reported as absent rather than zero
- [ ] 7.2 Implement `getEnvelopeStatus` with XML parsing, replacing the unchecked regular-expression extraction of the legacy implementation
- [ ] 7.3 Write failing tests for `getDocumentRegistryInfo`, including the rejection when the query targets a boleta type
- [ ] 7.4 Implement `getDocumentRegistryInfo` with endpoints resolved from `environment` and no filesystem WSDL reference
- [ ] 7.5 Add a test asserting both operations perform no writes, no enqueueing and no resubmission

## 8. TED and PDF417 (`dte-ted-barcode`)

- [ ] 8.1 Write failing tests for `extractTed` against the golden fixtures, including the document-without-TED rejection
- [ ] 8.2 Implement TED extraction with the legacy whitespace cleaning, returned in ISO-8859-1
- [ ] 8.3 Write failing tests for `generateTedBarcode`: SII parameters applied, caller-supplied parameters ignored, decode round trip returns the original TED
- [ ] 8.4 Implement PDF417 generation with `bwip-js` using module width 0.008in, row height 3× module width, quiet zone 0.25in, EC level 5, 14 columns, bitonal at 300 dpi
- [ ] 8.5 Derive the field list the `.jrxml` layouts consume once, commit it as a fixture, and add a test asserting the signing response carries every one of those fields, so the frontend needs no second call and the test never reads a legacy repo at runtime

## 9. Invocation Contract (`dte-bridge-invocation`)

- [ ] 9.1 Write failing tests for the operation catalogue: every listed operation routes, anything else returns `UNKNOWN_OPERATION`, and no encryption-oracle or seed-debug operation exists
- [ ] 9.2 Implement the operation router and the per-operation payload validators
- [ ] 9.3 Write failing tests for `correlationId` propagation: echoed when supplied, generated when absent, present in logs, queue messages and notifications
- [ ] 9.4 Implement correlation handling
- [ ] 9.5 Write failing tests for the caller-obligation rules: missing folio rejected without deriving one, trackId never retained
- [ ] 9.6 Implement the claim-check path: `documentS3Ref` accepted in place of an inline body, `signedDocumentS3Ref` returned above the size threshold
- [ ] 9.7 Configure access control: IAM-only Lambda invoke, private API Gateway route with an API key, and a production CORS origin that is not `*` (test asserts the production configuration)
- [ ] 9.8 Add a test asserting the deployed service declares no database client, no database credentials and no VPC attachment

## 10. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 10.1 Review every test added in steps 3 to 9 against the scenarios in `specs/*/spec.md` and add the ones not yet covered
- [ ] 10.2 Verify each spec scenario maps to at least one test, and record any scenario deliberately left untested with its justification
- [ ] 10.3 Confirm coverage meets the 80% lines and branches target for the service layer

## 11. Run Unit Tests and Verify State (MANDATORY)

- [ ] 11.1 Capture the pre-test baseline: S3 fixture objects, queue depths, and the fact that no database is involved
- [ ] 11.2 Run the targeted unit tests for signing, certificate handling and dispatch
- [ ] 11.3 Run the full Jest suite and record totals, failures and runtime
- [ ] 11.4 Verify the post-test state: no fixture object, queue message or SII submission left behind, and restore anything that changed
- [ ] 11.5 Create `openspec/changes/dte-sii-bridge-typescript/reports/YYYY-MM-DD-step-11-unit-test-and-state-verification.md` with commands, results, the pre/post comparison and cleanup actions
- [ ] 11.6 Mark this step complete only after the suite passes and the report exists

## 12. Manual Endpoint Testing (MANDATORY - AGENT MUST EXECUTE)

- [ ] 12.1 Deploy the service to the certification stage and confirm the functions, queues and topic exist
- [ ] 12.2 Invoke `getToken` against SII certification with curl through the private API route and verify a token is returned
- [ ] 12.3 Invoke `signDocument` with `dispatch: false` for a type 39 boleta and verify the signed XML, TED and the three verifications pass; confirm nothing was enqueued
- [ ] 12.4 Invoke `signDocument` with `dispatch: true`, verify the queue message, the S3 archive object and the result notification, then delete the archive object to restore state
- [ ] 12.5 Invoke `dispatchEnvelope` twice with the same folio and verify the second answer is `DUPLICATE_FOLIO` and only one submission occurred
- [ ] 12.6 Invoke `getEnvelopeStatus` with the trackId from 12.4 and verify the SII state
- [ ] 12.7 Invoke `getDocumentRegistryInfo` for a type 33 document and verify the events are returned
- [ ] 12.8 Test the error cases: missing folio, folio outside the CAF range, wrong certificate password, unsupported document type, absent `environment`, unknown operation
- [ ] 12.9 Verify no request or response logged the certificate password, the encryption seed or the CAF
- [ ] 12.10 Document every curl command and response in `openspec/changes/dte-sii-bridge-typescript/reports/YYYY-MM-DD-step-12-endpoint-testing.md` and confirm the environment is back to its pre-test state

## 13. E2E Testing with Playwright MCP (NOT APPLICABLE)

- [ ] 13.1 Record in the step 12 report that this change introduces no frontend surface, so no Playwright E2E run applies; PDF rendering is a separate frontend change

## 14. SII Certification Acceptance (RELEASE GATE)

- [ ] 14.1 Submit one document of each type in scope (39, 41, 33, 34, 52, 56, 61) to SII certification
- [ ] 14.2 Obtain and record an accepted state for each type, with its trackId and SII glosa
- [ ] 14.3 Create `openspec/changes/dte-sii-bridge-typescript/reports/YYYY-MM-DD-sii-certification-acceptance.md` with one row per document type
- [ ] 14.4 Treat any type without an accepted state as blocking for that type's cutover

## 15. Update Technical Documentation (MANDATORY)

- [ ] 15.1 Write the service `CLAUDE.md`: operations, payload contracts, caller obligations, SII protocols, the encoding and signature constraints, and the secret-handling rules
- [ ] 15.2 Document the operation contracts in `docs/api-spec.yml`
- [ ] 15.3 Update `docs/data-model.md` to state that the `dte_*` data belongs to the platform and that the bridge holds none of it
- [ ] 15.4 Confirm the `factory/config.yaml` entry for the service is current (repo, agent, kind, stack, base branch, and the `dte-bridge-invocation` contract it owns); it was registered when the repo was created, so leave `consumers: []` until the consuming platform exists as a repo
- [ ] 15.5 Build the graphify knowledge graph for the new service and set its entry in `factory/config.yaml`
- [ ] 15.6 Record the cutover and rollback procedure, and the preservation of the `.jrxml` templates, `DocumentoDTEModel` and the SII XSDs as frontend reference material before the Java repos are retired
