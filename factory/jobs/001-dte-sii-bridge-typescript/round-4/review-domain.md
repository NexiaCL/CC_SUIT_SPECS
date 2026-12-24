VERDICT: PASS

Domain review, job `001-dte-sii-bridge-typescript`, round 4. Worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, branch `factory/001-dte-sii-bridge-typescript`, HEAD `155a6e0`. Paths are relative to that worktree unless they start with `DTE-SERVERLESS-JAVA/` (legacy, read-only).

What I did: read the signing, envelope, TED, CAF, builder, validation, totals, upload, auth, archive, dispatch and consumer code against the round-2 findings and the Java; re-ran `npx tsc --noEmit` (exit 0) and `npx jest` (44 suites, 1002 passed, 10 todo, 0 failed; working tree clean). I changed nothing. Nothing here was observed against the SII; every "the SII will..." sentence is domain judgement and is labelled.

Result: all twelve round-2 findings are closed in code or have a recorded decision. I found no blocker. I found one probable schema-order defect in the boleta `IdDoc` (N-1) and one upload-status classification gap (N-2) that I recommend fixing before the first certification submission, but both sit inside the already-declared SII-unverified area (U-11, U-4/U-6), so they are non-blocking. The job is still "implementation complete, SII-unverified", not SII-ready.

---

## Verification of earlier findings

| # | Finding | Status | Evidence |
|---|---|---|---|
| F-1 | `xmlns:xsi` missing at signing, every enclosed signature fails in the envelope | **Closed** | `src/services/document-builder.service.ts:195` declares `xmlns` and `xmlns:xsi` on the `DTE`/`BOLETA` root before signing. The envelope root declares the same two namespaces (`envelope.service.ts:110-113`), and `SetDTE` declares none, so the in-scope namespace set for `Documento` is identical standalone and enclosed. `xsi:schemaLocation` is an attribute, not a namespace node, so inclusive C14N of the `Documento` subtree does not carry it. `buildEnvelope` now verifies the outer signature and every enclosed `Documento` signature by `referenceUri` before returning (`envelope.service.ts:130,185-197`), and `dispatchEnvelope` repeats it before the claim (`router.ts:388`). Tests verify in place: `envelope.service.test.ts:106-139`, `envelope-integrity.test.ts:37`, `router.test.ts:637`, boleta case in `qa-round3.test.ts`. Residual: the same library signs and verifies, so a shared C14N bug would not show. I checked the namespace argument by hand (above) rather than by an independent canonicaliser. |
| F-2 | Boleta shape built from DTE shapes | **Closed, order UNVERIFIED** | Separate boleta/DTE builders for `IdDoc`, `Emisor` (`RznSocEmisor`, `GiroEmisor`), `Receptor` (no `GiroRecep`, no `Contacto`), `Totales` (`MntNeto, IVA, MntExe, MntTotal`, no `TasaIVA`), `Referencia` (`NroLinRef, CodRef, RazonRef`) at `document-builder.service.ts:35-143`. `IndServicio` required and bounded (`document-validation.ts:363-380`), DTE-only fields refused on a boleta, `FchVenc = FchEmis` emitted. See N-1 for the order of `FchVenc` and `IndServicio`. |
| F-3 | Documents the SII refuses were signed and a folio spent | **Closed** | 56/61 need `referencias` and `CodRef` in 1..3 (`document-validation.ts:312-355`); type 52 `IndTraslado` in 1..9 (`:412`); DTE needs `GiroEmis`, `Acteco` (1..4), `GiroRecep`, `DirRecep`, `CmnaRecep` (`:393-420`); RUT modulus 11 with zero body refused (`rut.ts`); whole-peso integers (`validate.ts:42`); IVA vs `tasaIva` agreement and "net without IVA" refusal (`:226-275`); exempt types 34/41 refuse net/IVA; boleta exempt and net+IVA cross-checks (`totals.ts:36-56`); CAF bound to the emitter RUT and non-numeric/inverted range rejected (`caf.service.ts:92-140`). All run before any CAF key use (`router.ts:207-214`). Amounts are still never recomputed (D10). |
| F-4 | Folio ledger | **Closed; F-4.5 is a recorded human decision** | (1) Key is `<environment>/<normalised RUT>/<tipo>/<folio>.xml`, no date, RUT normalised (`archive.service.ts:49-50`); the queue dedup id derives from the same tuple (`dispatch.service.ts:49-50`). (2) `assertEnvelopeMatchesIdentity` verifies the envelope and ties emitter, type and folio to the bytes, one document per call, before the claim (`router.ts:387-409`). (3) `correlationId` mandatory for dispatching operations (`router.ts:201,415`). (4) A `HeadObject` failure on the claim owner is a retryable `INTERNAL_ERROR`, not `DUPLICATE_FOLIO` (`archive.service.ts:152-170`). (5) Retired-folio rule documented as pending a human decision in `CLAUDE.md:212`. |
| F-5 | R-1 submission guarantee | **Closed** | Write-ahead `attempting` tag written before the upload (`dispatch-consumer.handler.ts:321`); a redelivery that finds it publishes `in_doubt` and does not upload (`:253-285`); a marker read failure is retryable, never "no marker" (`archive.service.ts:330-345`); tag writes merge and a terminal outcome is never replaced, so a duplicate's rejection cannot overwrite `accepted` (`archive.service.ts:283-310`); every outbound call has `AbortSignal.timeout` and `redirect: 'error'` (`outbound.ts:36-38`); a timeout or socket error after the body went out is `SII_IN_DOUBT`, not retryable (`sii-upload.service.ts:90-99`). `CLAUDE.md:169` now says "at most once and never repeated on ambiguity; result delivery at least once". The trade (a stuck folio instead of a possible second legal document) is the right one for this domain. |
| F-6 | Rejection classification | **Closed for the cases listed; see N-2 for one more** | No-trackid answers are a rejection only when the body parses as an SII answer; unparseable bodies, 5xx, 408/425/429 are `SII_IN_DOUBT`; 401/403 are `SiiTokenRejectedError`, the consumer calls `auth.invalidate`, clears the `attempting` marker (the SII refused the token before taking the file) and retries (`dispatch-consumer.handler.ts:359-371`). A non-zero `STATUS` with a trackid is a rejection (`sii-upload.service.ts:130-137`). |
| F-7 | Upload parity | **Closed** | Java `User-Agent` string on seed, token, upload and status calls (`outbound.ts:44`); part content type `application/octet-stream`; no `Referer`; part named `ENV<SetDTE id>.xml` (`dispatch-consumer.handler.ts:332`); the cookie comment no longer claims host scoping beyond one URL. |
| F-8 | Document id prefix | **Closed** | `N<folio>T<tipo>` for every type (`document-validation.ts:43-44`), as `DocumentoDteDAO` and `BoletaDteDAO` do. |
| F-9 | CAF | **Closed; expiry remains the open human decision** | `RE` compared with the emitter, numeric and ordered range, `\s+` between tags removed once in `normaliseCafElement` so the signed `DD`, the embedded CAF and the printed TED are the same octets (`caf.service.ts:59`). `FA` expiry is U-10, not a blocker. |
| F-10 | Dropped Java fields | **Closed** | `Telefono`, `CorreoEmisor`, up to four `Acteco`, `RUTSolicita`, `DescuentoPct` separate from `DescuentoMonto`, zero quantity/price omitted, vendor/authorising-service/solicitor print fields now reach `printFields`. Element order is U-11. |
| F-11 | Caratula | **Unchanged, correct** | See N-5 for one gap. |
| F-12 | Timezone claim | **Closed** | `clock.ts:19-26` no longer says the Java emitted Chilean time, and says byte parity of timestamps is settled by U-1. |

---

## Non-blocking findings (recommended before the first certification run)

### N-1 (medium, probable). Boleta `IdDoc` order: `FchVenc` before `IndServicio`

`src/services/document-builder.service.ts:44` emits `TipoDTE, Folio, FchEmis, FchVenc, IndServicio`. `tests/unit/services/boleta-shape.test.ts:75-80` asserts exactly that order "as the Java did".

The Java output is not evidence of order. `DTE-SERVERLESS-JAVA/dte-sls-create-dte/.../BoletaDteDAO.java:79-80` calls `xsetFchVenc` and then `setIndServicio` on an XMLBeans type, and XMLBeans serialises in schema order, not call order. To my knowledge of `BOLETA_v11.xsd`, the `IdDoc` sequence is `TipoDTE, Folio, FchEmis, IndServicio, IndMntNeto, PeriodoDesde, PeriodoHasta, FchVenc`, so `FchVenc` comes last. If that is right, every boleta fails the SII schema check (a rejection before any signature check), and the test locks the mistake in. UNVERIFIED: the XSD is not in the repo (U-5, U-11 names these two elements). I could not find a copy in the legacy repos either.

Fix: emit `IndServicio` before `FchVenc` (two-line swap and the test's expected order), or drop `FchVenc`, which is optional. Settle with `BOLETA_v11.xsd` when it is vendored. Not a blocker because U-11 declares the order unverified and certification acceptance (U-9) is the release gate, but it is the cheapest likely-rejection left in the code.

### N-2 (medium). DTE upload `STATUS` 5 and 9 are a permanent rejection

`src/services/sii-upload.service.ts:116-137`. The classic `DTEUpload` answers HTTP 200 with `<STATUS>n</STATUS>`. As I recall the SII manual, 0 is OK, 1 sender not allowed, 2/3 size errors, 5 "not authenticated", 6 company not authorised, 7 schema invalid, 8 signature invalid, 9 system blocked. Status 5 (stale or revoked token) and 9 (system blocked) are not judgements of the document, yet any non-zero numeric status, or any parseable answer without a trackid, becomes `SiiRejectedError`, a permanent `rejected` marker and a retired folio inside the bridge. `invalidate` is wired only to HTTP 401/403 (`:109`). The token lifetime is an assumed 6 h (`sii-auth.service.ts:29`, U-4), so a warm consumer holding a token the SII has already expired is a plausible path to a folio retired for no document reason. UNVERIFIED: the status table is from memory, not from a captured response.

Fix: map `STATUS` 5 to `SiiTokenRejectedError` (invalidate, clear the marker, retry) and 9 to a retryable "SII unavailable" with the marker cleared, keep 7 and 8 as rejections. Confirm the table on first certification upload (U-6).

### N-3 (medium, UNVERIFIED). DTE-family seed and token calls look like REST, the SII endpoints are SOAP

`src/utils/config.ts:49-56,72-79` points the DTE family at `CrSeed.jws` and `GetTokenFromSeed.jws` and `sii-auth.service.ts:148-215` does a plain `GET` for the seed and a plain XML `POST` of the signed `getToken`. As I understand it, those two `.jws` resources are Axis SOAP services (the seed comes back as escaped XML inside a SOAP envelope, and the token request wraps the signed XML in `pszXml`). The boleta family (`*.sii.cl/recursos/v1/boleta.electronica.*`) is REST and is what the Java used (`DteUtil.java:99-106,525-560`). The Java's DTE tokens went through `cl.nic.dte` `ConexionSii`, which is outside the repo. The config comment already says the DTE hosts and paths need confirmation. I am adding that the question is the protocol, not only the host. If I am right, types 33/34/52/56/61 fail at `getToken` with `SII_REJECTED` ("no TOKEN element"); boletas are unaffected. Settled by U-4 on certification. Worth one line in `CLAUDE.md` section 11 so U-4 is not read as "host check only".

### N-4 (low). Boleta `Detalle` can carry `DescuentoPct`

`document-builder.service.ts:130` emits `DescuentoPct` for any class. To my knowledge the BOLETA `Detalle` has `DescuentoMonto` but no `DescuentoPct`. `boleta-shape.test.ts:158-161` only covers the case where the percentage is absent. Refuse or drop it for boletas in `validateBoletaShape`. UNVERIFIED (U-11).

### N-5 (low). `dispatchEnvelope` does not check that the envelope is the SII copy

`router.ts:387-409` ties emitter, type and folio to the bytes but not `Caratula/RutReceptor`. `signDocument` with `receiverCopy: true` returns an envelope addressed to the document receiver (`router.ts:274,364`); a platform that dispatches that copy by mistake claims the folio, uploads, and is refused by the SII, and the folio is retired. Require `RutReceptor` to equal the SII RUT (`60803000-K`) in `assertEnvelopeMatchesIdentity`.

### N-6 (low). Two double-fault paths end in `in_doubt` with the trackId only in the log

If `recordSubmission` fails (best effort, `archive.service.ts:236-250`) after the SII accepted, and the following publish also fails on a cold container, the redelivery finds `attempting` and publishes `in_doubt` for a document the SII holds. This errs in the safe direction (no second upload) and is a double fault, but the trackId from the first publish attempt is then only in the structured log. Also, an error thrown after `recordAttempt` and before the request leaves the socket (for example `siiEndpoints` or `splitRut` throwing inside `uploadEnvelope`) leaves an `attempting` marker for an upload that never happened. Neither needs code now; both belong in the operator runbook for resolving `in_doubt` with `getDocumentRegistryInfo`.

### N-7 (low). Totals tolerance is applied per figure

`totals.ts:25-26,46-56` and `document-validation.ts:268` accept one peso of drift on each of net, exempt, total and IVA independently, so up to three pesos can separate the figures in one document, while `CLAUDE.md` describes one peso. Either tighten to a single budget per document or reword the doc. The IVA-vs-rate check also uses `Math.round`, where the SII rounds half up on the positive amount; for non-negative amounts these agree.

### N-8 (informational). Tag merge is read-modify-write

`archive.service.ts:283-310` reads, merges, writes. Two concurrent writers for one folio could still interleave. The FIFO queue serialises one message group and the claim is single-owner, so I see no path to it today; it matters only if the consumer's concurrency or group id changes.

---

## Not defects (checked)

- SHA-1 and RSA-SHA1 hardcoded in one module (`signature-profile.ts:17-25`); ISO-8859-1 `Buffer` from build to upload, with the canonical-form digest taken from the decoded DOM; `FormData` part is a `Blob` of raw bytes, not a string.
- TED: `DD` order `RE, TD, F, FE, RR, RSR, MNT, IT1, CAF, TSTED`, `FRMT algoritmo="SHA1withRSA"`, CAF spliced as bytes, stamp re-verified against the key rebuilt from `RSAPK`.
- No folio is assigned, derived or reserved; no database; amounts copied, not recomputed.
- Boleta `Receptor` writes empty `DirRecep/CmnaRecep/CiudadRecep` as the Java did.
- `MntPagos` placement and the DTE `Emisor`, `Receptor`, `Totales`, `Detalle` sequences match the SII order as I know it.

## What would settle the unverified items

- N-1, N-4, F-2 shapes: the official `BOLETA_v11.xsd`, `DTE_v10.xsd`, `EnvioBOLETA_v11.xsd`, `EnvioDTE_v10.xsd` through `xmllint --schema` for one document per type (U-5, U-11).
- F-1: one certification submission per family; also an independent C14N of an enclosed `Documento` (for example `xmlsec1 --verify` on the produced envelope) to remove the shared-library residual.
- N-2, N-3: one certification run of the DTE seed, token and upload, recording the raw answers (U-4, U-6).
- Byte parity: golden capture from the legacy service (U-1, U-2).
