# Design — DTE SII Bridge (TypeScript)

## Context

Two Java repositories issue Chilean electronic tax documents today.

`DTE-SERVERLESS-JAVA` is the complete implementation: 5 Maven modules, 305 files, 57,433 lines,
17 deployed Lambda functions. It builds the document from PostgreSQL, stamps it with the CAF, signs
it, stores the XML in S3, renders a PDF with JasperReports, rasterises that PDF with PDFBox into
ESC/POS slices for thermal printing, and enqueues the envelope in a database table that a cron
drains towards the SII.

`DTE-FTN-SERVERLESS-JAVA` is a later, narrower cut: 9 functions, ~22.7k lines, which only transports
an already-signed XML to the SII and queries status. Its document-building, PDF and PDF417 code is
present but unreachable.

Both are blocked on the same three unmaintainable dependencies — `cl.nic.dte:OpenLibsDte:2.8-jdk8`
(the XMLBeans object model generated from the SII XSDs, plus `timbrar`, `sign` and the three
verification methods), `cl.catena.components:catena-reports:0.0.5-SNAPSHOT` (JasperReports) and
`catena-utils` — and both target the `java8` Lambda runtime, which AWS has deprecated. Neither has
a single test.

The new platform needs document issuance without inheriting ~30 `dte_*` PostgreSQL tables. The
bridge is therefore designed as a transversal utility: it signs, stamps and enqueues, and knows
nothing about the platform's data model.

Constraints taken as given: the bridge signs and stamps and sends to the queue; the platform assigns
folios; PDF rendering stays in the frontend; document types in v1 are 39, 41, 33, 34, 52, 56, 61;
the exchange mailbox, acuses, AEC and RCOF are deferred to v2; a SII certification environment is
available or can be provisioned. Project standards apply: Node.js 22 Lambda, TypeScript strict,
Jest, structured JSON logging, the `{ data, message }` / `{ message, code }` envelope, parameterised
everything, no secrets in code (`docs/backend-standards.md`).

## Goals / Non-Goals

**Goals:**

- One stateless service, invoked per operation with a self-contained payload, holding no business
  state and opening no database connection.
- Byte-exact parity with the legacy signed output, since SII acceptance is byte-exact.
- The same folio can never reach the SII twice, even under concurrent or repeated invocation.
- Certificate material and passwords never appear in logs, responses or queue messages.
- Reusable by any caller: the platform, the POS, a batch job, or a future tenant onboarding flow.

**Non-Goals:**

- PDF rendering, thermal ESC/POS ticket generation, and the ten JasperReports templates. The bridge
  returns the signed XML, the TED and the PDF417 image; the frontend renders.
- Folio assignment, CAF custody, document state, trackId persistence, reconciliation.
- The SII exchange mailbox (IMAP), acuses de recibo, AEC/cesión, libros, consumo de folios (RCOF).
- A MySQL schema. The platform owns the `dte_*` data; this service reads none of it.
- Porting the dead code paths of either Java repo, or their debug endpoints.

## Decisions

### D1 — Payload-driven, database-free

Every operation receives a self-contained payload. The ~60 DAO methods and ~30 tables of the Java
services collapse into payload fields, because the signing engine only ever needed: certificate,
certificate password, CAF, folio, resolution data, emitter, branch, receiver, totals, line items,
references, payments, and the testing-mode flag.

*Alternatives considered.* Keep a thin database for idempotency and audit — rejected: it reintroduces
VPC attachment, connection pooling, migrations and a schema owner, for a guarantee the queue already
provides. Port the schema to MySQL — rejected: it would make the bridge the system of record for a
platform that already owns that data.

*Consequence.* The bridge is a pure function plus two side effects (S3 archive, queue). That makes it
unit-testable without infrastructure, which is what makes byte-parity verification feasible at all.

### D2 — State ownership is explicit in the contract

The platform assigns folios, custodies CAFs, persists trackIds and reconciles results. The bridge
rejects an invocation without a folio rather than deriving one, and refuses a folio outside the
supplied CAF range. Dispatch outcomes are published, never stored.

*Alternative.* Let the bridge reserve folios — rejected: folio sequencing needs a transactional
store and a lock, which contradicts D1, and a folio is a finite legal resource whose custody should
sit with the system that owns the sale.

### D3 — Certificate by S3 reference, password in the payload

`certificate: { bucket, key, password }`, or `{ bucket, key, encryptedPassword, encryptionSeed }` for
the legacy 3DES form, so existing stored credentials can be migrated without re-encryption. The
keystore is parsed with `node-forge`, cached in the warm container keyed by S3 ETag, and never
written to disk.

A third form, `certificate.secretArn`, resolves the queue consumer's credential problem: the
consumer must authenticate against the SII minutes or hours after enqueueing, and D7 forbids a
password in a queue message. **Operations that enqueue therefore require the secret-reference form**;
purely synchronous operations accept any of the three. The consumer carries only the certificate
location and the secret reference, and reads the password with its own IAM identity.

*Alternatives considered for the consumer's credential.* KMS-encrypt the password into the queue
message — no per-tenant provisioning, but the password still travels and the ciphertext is as
long-lived as the message. Obtain the SII token synchronously at enqueue time and put the token in
the message — no certificate material in the queue at all, but tokens expire, so a dead-letter retry
hours later has no usable credential and the enqueue couples to SII latency. The secret reference was
chosen because it is the only option with nothing secret at rest in the queue and no expiry
coupling; its cost is one secret per certificate to provision and rotate.

*Alternatives considered for the synchronous path.* mTLS to the bridge — orthogonal, does not address
certificate custody.

*Mitigations for the password in the payload.* A redaction allowlist is applied before any logging of
the invocation event; `certificate` is stripped from every error, queue message and result
notification; CloudWatch retention is bounded; the service never echoes the field. The legacy
3DES/ECB/MD5 scheme is implemented for compatibility only and is documented as weak — it is not used
for anything the bridge itself encrypts.

### D4 — Own SII XML model, validated against the official XSDs

The `cl.sii.siiDte.*` XMLBeans classes are replaced by hand-written TypeScript types for the seven
document types in scope plus the two envelope types, built with `xmlbuilder2` and parsed with
`fast-xml-parser`. Correctness is enforced by validating every assembled document against the
official SII XSDs before signing.

*Alternatives considered.* Generate TypeScript from the XSDs — attractive, but the generators produce
unidiomatic output and the SII schemas use substitution patterns that defeat them; revisit if the
hand-written model grows beyond the types in scope. Keep the Java signer behind a thin Lambda —
rejected: it preserves the `java8` runtime and the dead dependency, which is the thing being retired.

*Risk carried.* XSD validation in Node needs a native library (`libxmljs2`) or an `xmllint` binary in
a Lambda layer. Whichever is chosen must be pinned for the function architecture. If neither proves
viable in the runtime, validation moves to a build-time and CI gate over golden files, and the
runtime check degrades to a structural assertion — a documented loss, not a silent one.

### D5 — Signature profile is fixed, not configurable

Enveloped XMLDSig, SHA-1 digest, RSA-SHA1 signature, `REC-xml-c14n-20010315` canonicalisation,
`KeyInfo` carrying `KeyValue` and `X509Data`, implemented with `xml-crypto`. The TED is assembled
and signed separately with the CAF private key using SHA1withRSA.

SHA-1 is obsolete cryptography, and it is what the SII validates. The algorithms are therefore
hardcoded and not exposed to callers, with a comment stating that this is a regulator requirement so
no future "security upgrade" silently breaks acceptance. `xml-crypto` must be configured to permit
SHA-1 explicitly; that configuration lives in one module with a test asserting the exact algorithm
URIs.

### D6 — ISO-8859-1 as a byte pipeline

Documents are handled as `Buffer` from assembly through digest, signature and transmission, encoded
with `iconv-lite`. No step converts to a JavaScript string for the purpose of producing bytes.

This is the single most likely cause of a silent port failure: any UTF-8 round trip changes the
digest for every document containing `ñ`, `á` or `°`, and the SII rejects it without explaining why.
A dedicated test suite signs documents with accented emitter names, receiver names and item
descriptions and asserts byte equality against golden files.

### D7 — Dispatch over a FIFO queue, deduplicated by folio

`dispatchEnvelope` writes one message to an SQS FIFO queue with
`MessageDeduplicationId = sha256(environment | rutEmisor | tipoDTE | folio)` (RUT normalised, no document date) and `MessageGroupId = rutEmisor`. A
consumer function drains the queue, obtains a token and uploads to the SII.

The deduplication id is the idempotency mechanism: two invocations for the same folio inside the
deduplication window produce exactly one submission, which is the guarantee that matters most in a
tax context. `MessageGroupId` per emitter serialises each emitter's submissions while allowing
emitters to proceed in parallel.

*Alternatives considered.* Standard queue plus a deduplication table — needs a database (contradicts
D1). Inline submission — no retry, no backpressure, and a 900 s Lambda waiting on the SII.
Step Functions — more moving parts than a queue plus a consumer for this flow.

*Correction found during architecture review.* FIFO deduplication alone cannot satisfy the
`DUPLICATE_FOLIO` requirement: SQS accepts a duplicate message silently and reports success, so the
second caller would be told the dispatch succeeded. The folio claim is therefore an **conditional S3
write on the deterministic archive key**, which fails when the key already exists and gives the
caller `DUPLICATE_FOLIO`. It is atomic, needs no database, and is not time-bounded. FIFO
deduplication stays as a second layer against in-window races.

*Trade-off.* The archive key becomes a folio ledger as a side effect, so the archive bucket must not
be lifecycle-expired without accepting that an expired key stops protecting its folio.

*Gap found during spec writing, and its resolution.* The claim precedes the queue send, so a send
failure would leave the folio claimed with nothing queued, and a naive retry would be told
`DUPLICATE_FOLIO` — a folio burned by an infrastructure hiccup, which is unacceptable for a finite
legal resource. The claim therefore **records the claiming `correlationId`**, and a retry carrying
that same id is a resumption that proceeds to enqueue; only a different id gets `DUPLICATE_FOLIO`.
If the first send had in fact succeeded, FIFO deduplication collapses the second, so the SII still
receives the envelope once. This needs no compensating delete and no new storage: the claim object
is both the ledger entry and the resumption token.

*Decision on the residual duplicate (domain review F-5).* A single fault — a slow SII answer, or a
Lambda killed after the SII answered — could upload an envelope twice. The chosen trade is a
write-ahead `attempting` marker: an in-doubt submission stops for an operator instead of being
repeated. A duplicate legal document is judged worse than a folio waiting on a manual check, because
the check is a status query and the duplicate is a filing. The cost is accepted: a transport failure
before the upload also leaves the folio in doubt, since the bridge cannot know whether the SII
received the bytes.

*Alternative considered.* Delete the claim object when the send fails — rejected: the compensating
delete can itself fail, which puts the folio back in the stranded state it was meant to prevent.

### D8 — Results published, never stored

Terminal outcomes go to an SNS topic carrying `correlationId`, emitter, document type, folio,
outcome, trackId, SII state and glosa. An optional `callbackUrl` in the original invocation receives
the same payload by POST; a callback failure never suppresses the topic notification.

*Alternatives considered.* EventBridge — equivalent, chosen against only because SNS is the smaller
dependency for one topic; the publisher is isolated behind one module, so swapping is cheap. Caller
polling of `getEnvelopeStatus` — kept as a supported fallback, since the platform may want it for
reconciliation sweeps, but not as the primary path.

*Gap found in QA round 2, and its resolution.* Making the upload exactly-once made result delivery
best-effort: a publication failure after a successful upload left the trackId only in the consumer's
memory, and redeliveries were consumed without publishing. The SII held a document whose identifier
the platform never learned — and the documented recovery, `getEnvelopeStatus`, needs that very
trackId, so it was circular.

Resolution: **the submission marker records the outcome and the trackId**, and a redelivery that
finds the marker skips the upload and publishes from it. Submission is exactly once; result delivery
is at least once; notifications are idempotent on `correlationId` and trackId.

This narrows the "bridge retains no trackId" rule of D1, which I wrote to stop the bridge becoming a
system of record. Recording it on the marker of an envelope the bridge already archives does not do
that: nothing reads it for business purposes and no query is exposed over it. Losing the identifier
of a document the SII has accepted is the worse failure, so the rule yields.

### D9 — Lambda invoke as the primary transport, with a claim check for large payloads

Primary invocation is a direct Lambda invoke under an IAM principal; a private API Gateway route
with an API key is offered for callers that cannot invoke directly. Both reject public access, and
production never sets a wildcard CORS origin.

Synchronous Lambda invoke caps the request payload at 6 MB. A batch of boletas can exceed that, so
the contract accepts `documentS3Ref` in place of an inline document body, and returns
`signedDocumentS3Ref` in place of inline XML above a configured size threshold. v1 callers are
expected to send one document per envelope; the envelope contract accepts 1..N so batching needs no
contract change later.

### D10 — Amounts are taken, never recomputed

The bridge uses the net, exempt, tax and total figures from the payload and verifies consistency
against the line items with a tolerance of **1 Chilean peso per document**, rejecting larger
mismatches instead of correcting them. The tolerance is numeric and in the spec because a
"within the SII rounding rules" phrasing is not testable; it reflects that SII tax amounts are whole
pesos. Task 4.3 asserts both the accepted 1-peso case and the rejected larger one. The legacy
`CrearBoletaBasicaHandler` derived the net from the total using an `IVA` database property and
string-built divisors (`"1." + propIva`); that arithmetic is a platform concern and is not carried
over.

### D11 — Deployment and packaging

Serverless Framework (consistent with `16-CC_SUITE_SERVICES`), Node.js 22, `arm64`, TypeScript
strict, bundled with esbuild, one function per operation plus the queue consumer, no VPC, IAM scoped
to the certificate bucket, the archive bucket, the queue and the topic. Stage configuration carries
only non-secret values; no `config.*.json` with credentials is committed, unlike both Java repos.

### D12 — Timestamps are injectable

The signing timestamp (`TmstFirma`) is supplied by a clock abstraction so a test can reproduce a
legacy document byte for byte. Without this, golden-file comparison is impossible and the parity
verification in D4 and D6 cannot exist.

## Risks / Trade-offs

- **Byte parity with the legacy signer is unverifiable without reference documents** → Before writing
  the signer, capture reference pairs from the certification environment using the existing Java
  service: input data, signed XML, TED, and the SII response. These become golden files. Stage 2 of
  the migration plan does not complete without them.
- **SHA-1 and C14N support in Node libraries is deliberately discouraged** → `xml-crypto` allows
  SHA-1 when configured explicitly; the configuration is isolated in one module with a test
  asserting the algorithm URIs, so a dependency upgrade that changes defaults fails the suite rather
  than production.
- **XSD validation needs a native dependency in Lambda** → Pin `libxmljs2` for the function
  architecture, or ship `xmllint` in a layer; if neither is viable, demote runtime validation to a CI
  gate and document the gap (D4).
- **ISO-8859-1 regressions are silent** → Buffer-only pipeline plus an accented-character golden-file
  suite (D6).
- **The CAF private key travels in the payload** → Same redaction rules as the certificate password;
  CAF is stripped from logs, errors, queue messages and notifications, and the payload contract
  documents that callers must transport it over TLS only.
- **A misbehaving caller could request the same folio twice** → FIFO deduplication prevents it inside
  the window; outside it, the SII rejects and the bridge reports `SII_REJECTED` with the SII glosa.
  The bridge never silently resubmits.
- **The SII is slow and intermittently unavailable** → Asynchronous dispatch with bounded exponential
  backoff and a dead-letter queue; business rejections are never retried.
- **PDF parity moves to the frontend** → The frontend must reproduce ten JasperReports layouts. The
  `.jrxml` files and `DocumentoDTEModel` (1,119 lines) are the only specification of those layouts
  and must be preserved as reference material when the Java repos are retired. The bridge guarantees
  every field those layouts consume is present in its response.
- **Two systems issuing documents during cutover** → Per-document-type cutover with the Java services
  still deployed, and a single switch per type in the platform, so rollback is a configuration change
  rather than a redeployment.

## Migration Plan

1. **Spike: authentication round trip.** Seed → signed `getToken` → token against SII certification,
   with a real certificate. If the signature profile is not accepted here, nothing downstream matters.
2. **Capture golden files.** Using the existing Java service against certification, record input,
   signed XML, TED and SII response for at least one document of each type in scope (39, 41, 33, 34,
   52, 56, 61).
3. **Signer parity.** Implement model, TED, signature and the three verifications; assert byte
   equality against the golden files with the timestamp pinned (D12).
4. **Dispatch.** Queue, consumer, deduplication, archive, retries, dead-letter queue, result
   publication.
5. **Status queries.** Envelope status and registro/reclamo.
6. **TED and PDF417.** Extraction plus barcode, with a decode round-trip test.
7. **Certification acceptance.** Submit one document of each type to certification and obtain an
   accepted state for each, documented per type.
8. **Cutover, type by type**, starting with boleta 39, with both stacks deployed.
9. **Retire.** Archive both Java repositories once every type has run in production, preserving the
   `.jrxml` templates, `DocumentoDTEModel` and the XSDs as reference material.

**Rollback.** Each cutover step is a per-type switch in the platform. The Java services stay deployed
and unmodified until step 9, so rollback is flipping that switch; no data migration is involved
because the bridge stores no state.

## Resolved During Architecture Review

- **How the queue consumer authenticates** — Secrets Manager reference (`certificate.secretArn`),
  required for any operation that enqueues. See D3.
- **The totals rounding tolerance** — 1 Chilean peso per document. See D10.
- **How `DUPLICATE_FOLIO` is produced** — conditional S3 write on the archive key, not FIFO
  deduplication. See D7.
- **How a folio claimed by a failed dispatch is recovered** — the claim records the claiming
  `correlationId` and a retry with that id resumes. See D7.
- **How the result of a submitted document survives a publication failure** — the submission marker
  records the outcome and the trackId, and a redelivery publishes from it. See D8.

## Open Questions

- Which emitter and certificate will be used for certification, and is a certification CAF available
  for each of the seven document types? Step 2 cannot run without them.
- Does the platform want the result notification as SNS, or does it already have an event bus the
  bridge should publish to instead (D8)?
- Should the bridge accept a batch of documents in one envelope in v1, or is one document per
  envelope sufficient until a batching need appears (D9)?
- Where does the SII resolution data (`FchResol`, `NroResol`) come from in the new platform, and is
  it per emitter or per branch?
- Who renders the printed document in the frontend, and does that team need the `.jrxml` layouts
  translated as part of this change or as a separate frontend change?
