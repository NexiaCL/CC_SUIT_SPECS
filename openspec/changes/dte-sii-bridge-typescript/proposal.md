# DTE SII Bridge — TypeScript

## Why

Chilean electronic tax documents (DTE) are issued today by `DTE-SERVERLESS-JAVA` and
`DTE-FTN-SERVERLESS-JAVA`: 5 Maven modules, ~57k lines of Java 8 on the deprecated `java8`
Lambda runtime, bound to a PostgreSQL schema of ~30 `dte_*` tables, and depending on three
dead or private libraries — `cl.nic.dte:OpenLibsDte:2.8-jdk8` (the SII XML object model, XMLBeans
generated), `cl.catena.components:catena-reports:0.0.5-SNAPSHOT` (JasperReports) and
`cl.catena.components:catena-utils`. None of them can be upgraded, and the runtime is no longer
supported by AWS.

A new platform is being built and needs to issue DTEs. Rebuilding the same database-coupled design
would carry the coupling forward, so this change delivers instead a **stateless TypeScript bridge**:
a transversal utility service that receives everything it needs per invocation — certificate
location, certificate password, CAF, assigned folio and document body — signs and stamps the
document, enqueues it for the SII, and reports back. It owns no database and no business state.

## What Changes

- **New standalone serverless service** in TypeScript (Node.js 22, strict mode) that replaces the
  live surface of both Java repos. It is invoked by the platform (Lambda invoke or private API
  Gateway) and is reusable by any caller.
- **No database.** Every value the Java code read from PostgreSQL (`dte_empresa`, `dte_folio`,
  `dte_propiedad`, `dte_sucursal`, `dte_documento`, `dte_detalle`, `dte_referencia`, `dte_pago`,
  `dte_tipo_documento`) arrives in the invocation payload. The platform owns those tables in MySQL;
  the bridge does not connect to them. **BREAKING** relative to the Java services, whose handlers
  take a `documentoId` and resolve everything from the DB.
- **Certificate by reference**: the caller passes an S3 key for the PKCS#12 certificate plus its
  password in the payload. The bridge loads it, caches it per warm container, and never logs either.
- **The platform assigns folios.** The bridge receives the folio and the CAF and refuses to invent
  either. Folio sequencing, CAF custody and CAF exhaustion stay with the platform.
- **Signing and stamping in TypeScript**: TED/timbre generation with the CAF private key, enveloped
  XMLDSig (SHA-1 / RSA-SHA1, C14N, ISO-8859-1) and the three verifications the Java code performs
  (`verifyTimbre`, `verifyXML`, `verifySignature`) reimplemented without `cl.nic.dte`.
- **Document types in v1**: boletas 39 and 41, and DTE 33, 34, 52, 56, 61.
- **Dispatch through a queue**: signing returns the signed XML immediately and enqueues the envelope;
  a consumer sends it to the SII and publishes the result (trackId or failure) for the platform to
  reconcile. Deduplication is keyed on emitter + document type + folio, so the same folio can never
  be submitted twice.
- **SII authentication and status queries**: seed → signed token with environment switching
  (certification vs production) driven by the payload, token cached for its lifetime, plus envelope
  status (`getEstUp`) and the registro/reclamo queries.
- **TED and PDF417 exposed, PDF not rendered.** The bridge returns the TED string and a PDF417
  image so the frontend can render the printed document. JasperReports, PDFBox rasterisation and
  ESC/POS ticket generation are **not** ported.
- **Out of scope, deferred to v2**: PDF rendering in this service, the SII exchange mailbox over IMAP
  (`LeerCasillaSiiHandler`), acuses de recibo, AEC/cesión, libros, and consumo de folios (RCOF).
- Debug surfaces present in the Java repos are **not** carried over: `/encriptar/{key}`,
  `/desencriptar/{key}` (a decryption oracle for the system seed) and `getSemilla` (which has a
  hardcoded production document id).

## Capabilities

### New Capabilities
- `dte-bridge-invocation`: the stateless invocation contract — operations, payload shape, response
  envelope, error taxonomy, correlation and the rule that the service holds no business state.
- `dte-certificate-handling`: loading the PKCS#12 certificate from S3, decrypting the certificate
  password, per-container caching, and the secret-handling rules (never logged, never echoed).
- `dte-document-signing`: building the DTE/boleta XML from the payload, generating the TED with the
  CAF, applying the XMLDSig signature, and verifying stamp, schema and signature before returning.
- `dte-envelope-dispatch`: assembling `EnvioDTE`/`EnvioBOLETA`, enqueueing it, submitting it to the
  SII, folio-level deduplication, failure handling and result publication.
- `sii-authentication`: seed retrieval, signed token request, certification/production environment
  selection and token caching.
- `sii-status-query`: envelope status (`getEstUp`) and the registro/reclamo queries for a document.
- `dte-ted-barcode`: extracting the TED from a signed document and producing a PDF417 image that
  satisfies the SII's printing parameters.

### Modified Capabilities

None. `openspec/specs/` holds no capability specs yet, so no existing requirement changes.

## Impact

- **New code**: a standalone service repository (`handlers/`, `services/`, `utils/`, `tests/`),
  Serverless Framework deployment, Node.js 22, TypeScript strict, Jest.
- **New AWS resources**: dispatch queue plus dead-letter queue, result notification topic, S3 bucket
  for certificates and signed XML, IAM role scoped to those resources only. No VPC and no RDS,
  because the service holds no database connection.
- **Dependencies replaced**: `OpenLibsDte` → own SII XML model and signer (`xml-crypto`,
  `node-forge`, `fast-xml-parser`/`xmlbuilder2`, `iconv-lite`); `barcode4j` → `bwip-js`;
  `catena-reports` → dropped (PDF moves to the frontend).
- **Retired on cutover**: `DTE-SERVERLESS-JAVA` (17 deployed functions across 4 modules) and
  `DTE-FTN-SERVERLESS-JAVA` (9 functions). Both stay deployed until the new service is verified
  against the SII certification environment.
- **Caller obligations**: the platform must assign folios, custody CAFs, persist trackId and
  document state, and reconcile queue results. Documented as part of `dte-bridge-invocation`.
- **Risk concentration**: SII acceptance is byte-exact. ISO-8859-1 encoding, canonicalisation and
  SHA-1 digests must match the Java output exactly, so a certification-environment round trip is a
  release gate, not a final check.
- **Security debt addressed**: credentials committed in `config.*.json` and real personal data in
  `plantillas_xml/*.xml` are not carried over; the affected credentials need rotation independently
  of this change.
