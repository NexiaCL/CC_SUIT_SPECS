VERDICT: CHANGES

Domain review, job `001-dte-sii-bridge-typescript`, round 2. Worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, HEAD `32c9d9a`. All paths below are relative to that worktree unless they start with `DTE-SERVERLESS-JAVA/` (the legacy reference, read-only).

What I did: read the TypeScript signing, envelope, TED, CAF, dispatch, archive, consumer and upload code against the legacy Java; read the job spec with both addenda, QA round 2 and CLAUDE.md sections 6, 7 and 11. I ran one probe (below) bundled with esbuild from the scratchpad; I changed nothing in the worktree and did not re-run the Jest suite. Nothing here was observed against the SII. Every "the SII will reject" statement is my domain judgement and is labelled UNVERIFIED where I could not demonstrate it.

Summary: one demonstrated defect that very probably makes the SII reject every envelope (F-1), one document-shape family that produces schema-invalid BOLETA output (F-2), validation gaps that let a document be signed and a folio consumed for a document the SII will refuse (F-3), a folio-ledger hole (F-4), a submission-guarantee that is weaker than CLAUDE.md states (F-5, F-6), and a set of Java behaviours not carried over (F-7 to F-12). None of this is covered by the ten `it.todo` entries, so none of it is "known unverified"; it is unexamined.

---

## BLOCKING

### F-1. Every enclosed document's signature fails to verify once it sits inside the envelope (inclusive C14N and `xmlns:xsi`)

Demonstrated, not inferred. `src/services/envelope.service.ts:103-117` splices each already-signed `DTE`/`BOLETA` (signed standalone, root declares only `xmlns`) into an `EnvioDTE`/`EnvioBOLETA` whose root declares `xmlns:xsi` (`envelope.service.ts:108-113`). The document signature uses `REC-xml-c14n-20010315` (inclusive, `src/utils/signature-profile.ts:21,85-100`). Inclusive C14N renders every in-scope namespace on the apex of the referenced element, so the `Documento` digest recomputed in the envelope includes `xmlns:xsi`, which the digest computed at signing time did not.

Probe (scratchpad `probe.ts`, built with the worktree's esbuild, using the repo's own `signDocumentForTest`, `facturaPayload`, `buildEnvelope`, `verifyEnveloped`):

```
outer true
inner-in-envelope false                         <- verifyEnveloped(env, cert, { referenceUri: '#F777T33' })
inner with xsi ns removed from envelope root true
```

So the envelope signature verifies and the document signature inside it does not; removing only `xmlns:xsi` from the envelope root restores it. That isolates the cause. The existing test "preserves the signature of each enclosed document" (`tests/unit/services/envelope.service.test.ts:93-104`) extracts the inner XML back out and verifies it standalone, so it proves only that the bytes were not altered, which is the one thing that was never in doubt. No test anywhere verifies an enclosed document in its envelope context (`grep referenceUri tests` is empty).

The Java does not have this problem because it builds the document with the xsi namespace in scope: `DTE-SERVERLESS-JAVA/dte-sls-create-dte/src/main/java/cl/catena/dte/util/DocumentoUtil.java:75-76,90-95,107-108` and `BoletaUtil.java:72-75,103-108` put `"xmlns:xsi"` into the save/load namespace maps before the document is signed, and the envelope plus its documents are then re-parsed and signed together.

Consequence: the SII validates each `DTE` signature in the envelope. I expect "firma de documento incorrecta" on every submission, for every type. UNVERIFIED against the SII, but a standard XMLDSig verifier (xml-crypto) already says false, and this is the failure the spec's R-1/R-2 describe as "verifies locally, rejected by the SII".

Required: sign `Documento` in the namespace context it will be verified in (declare `xmlns:xsi` on the document root at signing, as the Java does, or otherwise guarantee the in-envelope canonical form equals the signed one), keep the TED/`DD` bytes untouched, and add a test that verifies every enclosed document signature inside the envelope for both `EnvioDTE` and `EnvioBOLETA`. This also changes the standalone signed document returned by `signDocument`; U-1 golden comparison must be taken after the fix.

### F-2. BOLETA (39/41) output is not shaped like a BOLETA; the builder applies DTE shapes to boletas

The Java builds boletas through BOLETA-specific code (`BoletaDteDAO.java:72-139,141-183`). `src/services/document-builder.service.ts` shares most builders between the two classes and only branches on `IndServicio` and `Emisor`. The structural gate does not catch any of it (`schema-validation.service.ts:55-159` checks presence of a handful of fields only). The official XSDs are not vendored (U-5), so these are domain-knowledge findings that the vendored XSD would settle; the Java output is the evidence for the ones with a Java line cited.

1. `Totales` order and members. `document-builder.service.ts:85-92` always emits `MntNeto, MntExe, TasaIVA, IVA, MntTotal`. That is the DTE sequence. In the BOLETA schema the sequence is `MntNeto, IVA, MntExe, MntTotal`, and `TasaIVA` does not exist. Java: `BoletaDteDAO.java:130-139` sets `MntNeto`/`IVA` for type 39 only, then `MntExe`, then `MntTotal`, never `TasaIVA`. A boleta with an exempt amount, or with `tasaIva` in the payload, is out of sequence or carries an unknown element. Fix: separate boleta and DTE totals builders; for boletas omit `TasaIVA` and emit in schema order.
2. `IdDoc` for boletas. `document-builder.service.ts:36-48` also emits `TipoDespacho`, `IndTraslado`, `FmaPago` and `MntPagos` for a boleta if the payload carries them; those are DTE-only. Java sets none of them for boletas (`BoletaDteDAO.java:75-80`). Reject or drop, do not emit.
3. `Receptor` for boletas. `document-builder.service.ts:73-82` emits `GiroRecep`; the BOLETA receptor has no `GiroRecep`. Java: `BoletaDteDAO.java:121-127` sets RUT, name, address, comuna, ciudad only.
4. `Referencia` for boletas. `document-builder.service.ts:113-121` emits `TpoDocRef, FolioRef, FchRef`. Java emits only `NroLinRef, CodRef, RazonRef` for a boleta (`BoletaDteDAO.java:170-181`), and note it puts the referenced folio in `CodRef`, which looks like a legacy bug that the TS rightly does not copy; but the BOLETA reference has no `TpoDocRef`/`FolioRef` either, so the TS is invalid for the boleta family in the other direction. Needs the BOLETA XSD to settle which of the four to keep.
5. `IndServicio` is mandatory for a BOLETA and is not validated. `document-validation.ts:41-91` never requires it, and `document-builder.service.ts:38` silently omits the element when absent. The Java hardcodes `3` (`BoletaDteDAO.java:80`). A boleta payload without `indicadorServicio` signs, verifies, passes the structural gate and is refused by the SII. Require it for 39/41 (and bound it to the SII's allowed values), or default exactly as the Java does and document the default.
6. `FchVenc` is dropped. Java emits `FchVenc = FchEmis` for boletas (`BoletaDteDAO.java:79`); the TS never emits it (`document-builder.service.ts:33-49`). It is optional in the schema, so this is a parity gap, not a rejection, but it is a byte difference that U-1 will report on every boleta and the spec asks for parity.

### F-3. Documents the SII will refuse are signed and stamped, which spends a CAF folio

Folios are finite. These payloads pass `validateSignDocumentPayload` (`document-validation.ts:35-127`) and `assertTotalsConsistent` (`totals.ts:28-60`), get a TED signed with the CAF key, and are returned as ready to dispatch:

1. Types 56 and 61 with no `referencias`. SII requires a reference with `TpoDocRef`, `FolioRef`, `FchRef` and, for credit/debit notes, `CodRef` (1 annul, 2 correct text, 3 correct amounts). Only type 52 gets a type-specific rule (`document-validation.ts:85-91`). `ReferencePayload.codigo` is optional (`models/document.model.ts:68-74`). The spec asks for "56/61 references" to be mandatory; they are not enforced.
2. Type 52 `indicadorTraslado` is only checked as a positive integer (`document-validation.ts:86`); the SII allows 1 to 9. Out-of-range values are signed.
3. Type 33/34/56/61 emitter and receiver mandatory fields. For DTEs the emitter `GiroEmis` and `Acteco` and the receiver `GiroRecep`, `DirRecep`, `CmnaRecep` are required by the SII for 33; none is validated (`document-validation.ts:67-76` requires only emitter RUT, name, address, comuna). `acteco` is a single optional number (`document.model.ts:23`) whereas the Java emits up to four (`DocumentoDteDAO.java:218-231`). The Java also sends empty strings for a missing receiver address, comuna and ciudad (`DocumentoDteDAO.java:292-294`) while `textElement` drops empty values (`xml-bytes.ts:37-38`); that is a deliberate choice, but for a type 33 it yields an invalid document with no error.
4. IVA is never cross-checked. `totals.ts:54-58` checks `montoTotal = neto + exento + iva` only. A type 33 with `montoNeto: 1190, iva: 0, montoTotal: 1190` or any IVA/rate mismatch that preserves the sum passes and is signed as a tax document with no VAT on an affected sale. Design D10 forbids recomputing and correcting; it does not forbid rejecting a declared IVA that disagrees with `tasaIva`. `TasaIVA` and `IVA` are not required when `montoNeto` > 0.
5. Type/amount coherence is not enforced: 34 and 41 carrying `montoNeto`/`iva`, 33/39 with no IVA, or a 41 with non-exempt lines. The boleta branch (`totals.ts:35-40`) checks only the total against the line sum; it does not check `montoExento` against exempt lines or the net against affected lines (the DTE branch does, `totals.ts:41-52`).
6. Amounts and quantities are not validated as integers. `isFiniteNumber` (`document-validation.ts:30,74,79`) lets `montoTotal: 1190.5` or `0.1+0.2` through; `textElement` then emits `String(value)` (`xml-bytes.ts:38,63`). Pesos must be integers. Combined with the 1-peso tolerance applied independently to net, exempt and total (`totals.ts:25-26,46-56`), up to 3 pesos of drift between figures is accepted, not "exactly 1 per document" as CLAUDE.md section 1 says.
7. RUT check digit (modulus 11) is not validated for emitter or receiver. A wrong DV is signed and refused.
8. `FchEmis`, `FchResol` format are passed through; the shape is only asserted after signing (`schema-validation.service.ts:42-43,120-123`), where a failure aborts after the CAF key already signed.
9. CAF is not bound to the emitter (see F-9).

None of these can be fixed by the SII afterwards: a stamped folio that the SII rejects must be re-issued by the platform, and CLAUDE.md section 6 / F-4 says the bridge will refuse it.

### F-4. Folio ledger: the claim key is not the folio, and a rejection permanently burns the folio inside the bridge

1. The claim key is `<rutEmisor>/<year>/<month>/<tipoDTE>/<folio>.xml` (`archive.service.ts:43-46`), built from the caller's `fechaEmision` and raw `rutEmisor` string (`router.ts:243-248,341-347`). Folio uniqueness is (emitter, type, folio) and does not depend on the date. The same folio dispatched with a different issue month, a different date string (`fechaEmision` in `dispatchEnvelope` is only checked for presence, `router.ts:345`, and `split('-')` on garbage yields `undefined/undefined` path segments), or a differently formatted RUT (`76.935.371-2` against `76935371-2`, lower-case `k`) lands on a different key. No `DUPLICATE_FOLIO`, and the FIFO deduplication id is `sha256(rutEmisor|tipoDTE|folio)` on the raw RUT string too (`dispatch.service.ts:34-35`), so it does not catch it either, and in any case lasts 5 minutes. This defeats the one protection the design relies on after the FIFO window. Fix: key on `<normalised rut>/<tipoDTE>/<folio>` only, normalise the RUT, validate `fechaEmision` format, and take the date out of the key.
2. `dispatchEnvelope` trusts the identity fields. `handleDispatchEnvelope` (`router.ts:336-377`) takes `rutEmisor`, `tipoDTE`, `folio` from the request and the envelope bytes from `documentBase64`/`documentS3Ref`, and never checks that the envelope actually carries that identity, nor that it is a signed envelope at all. A caller can claim folio 10 while submitting the envelope for folio 11 (never claimed, so the claim for folio 11 is missing) or submit unrelated bytes. Parse the `Caratula`/`Documento` and require identity equality, and the emitter in the envelope to equal the claimed emitter.
3. Resumption depends on the caller supplying `correlationId`. `router.ts:500-502` generates a random UUID when it is absent, so a retry of a failed enqueue (the exact case R-8 was closed for) is a different correlation id and gets `DUPLICATE_FOLIO`, stranding the folio claimed and never queued. Require `correlationId` for every dispatching operation.
4. `claimOwner` swallows every error (`archive.service.ts:132-139`) and returns `undefined`; the caller then throws `DUPLICATE_FOLIO` (`archive.service.ts:110-127`). A transient `HeadObject` failure during a legitimate resumption becomes `DUPLICATE_FOLIO` for the same correlation id: the stranded-folio outcome the addendum meant to eliminate, now caused by a read error. A read failure must be a retryable `INTERNAL_ERROR`, not "someone else owns it".
5. A rejection is permanent inside the bridge. A `rejected` marker (`dispatch-consumer.handler.ts:280-297`) plus the claim object means a later dispatch of that folio, even a corrected document, is `DUPLICATE_FOLIO`, and the bucket must never be expired (CLAUDE.md section 6 point 4). Which rejections release a folio is an SII rule (a document rejected for schema or signature errors does not use up the folio the way an accepted one does), and the bridge has no release or supersede path. Given F-1 and F-3 produce exactly those rejections, the first certification run will burn folios in the ledger that the SII would still let the emitter use. Needs a decision: either an explicit, audited "supersede a rejected claim" path (new correlation id, previous marker is `rejected`, never `accepted`), or a documented platform rule that a rejected folio is retired and a new CAF folio is drawn. As written the choice is made silently, in the more expensive direction.

---

## SUBMISSION GUARANTEE (priority 3, the R-1 judgement)

### F-5. R-1 is understated, and the reasoning in CLAUDE.md section 6 is not sound as written

QA recorded R-1 as "tag write fails AND publication fails AND redelivery lands on a cold container". That is not the only path, and not the likely one. The path that needs a single fault:

- The consumer uploads (`dispatch-consumer.handler.ts:261-272`) with no timeout. `fetch` is called without an `AbortSignal` anywhere (`sii-upload.service.ts:73`, `grep AbortSignal src` is empty) and the consumer Lambda timeout is 120 s with a 300 s queue visibility timeout (`serverless.yml:120,138`). If the SII accepts the file and the response is slow, or the container is killed (timeout, OOM, deploy, throttled network) between the SII's answer and `recordSubmission` (`dispatch-consumer.handler.ts:276-278`), nothing was recorded. SQS redelivers after 300 s, almost always to a cold or different container (no in-memory record), the tag is absent, and the envelope is uploaded a second time. One fault, no tagging failure.
- A `fetch` rejection or a status >= 500 is classified `SII_UNAVAILABLE`, retryable (`sii-upload.service.ts:83-97`, `errors.ts:93-94`), but a transport error or a 5xx after the request body was sent does not mean the SII did not process it. Retry of an ambiguous failure is exactly the "speculative resubmission" CLAUDE.md section 1 forbids.
- `submissionRecord` treats a failed tag read as "no marker" and proceeds to upload (`archive.service.ts:227-231`, test `qa-round2.test.ts:347-354` locks it in). A transient S3 read error therefore also defeats the marker.

What the duplicate does to the platform: the second upload for a folio the SII already holds is answered with a rejection (duplicate), the consumer publishes `rejected` (`dispatch-consumer.handler.ts:280-297`) and overwrites the marker: `PutObjectTagging` replaces the entire tag set (`archive.service.ts:193-199`), so the `submission=accepted` plus `trackid` of the first, successful submission is lost. A platform that reconciles on `rejected` can re-issue the sale under a new folio: two legal documents for one sale and a lost trackId. That, not the extra trackId, is the real harm.

Judgement: not acceptable as recorded. The residual is wider than documented, the "submission is exactly once" heading in CLAUDE.md section 6 overstates (it is at most once on the happy path, and at least once on ambiguity), and the stated reason for not closing it is a false dichotomy. "A pre-upload marker would strand a folio" is true only if the marker is terminal. A write-ahead marker that records an attempt, plus a rule that a redelivery that finds an attempt with no outcome does not blindly upload (it alerts / goes to the DLQ for an operator, or for DTE types asks `getDocumentRegistryInfo` by folio before deciding), converts a possible duplicate into a deliberate, visible stop. That is a trade the SII domain favours: a stuck message is cheaper than a duplicate legal document. Whatever is chosen, the following are not optional and are cheap:

1. A client-side timeout well below the Lambda timeout, with a timed-out request classified as "outcome unknown", not "SII unavailable".
2. Never let a `rejected` write replace an `accepted` marker. Use a separate, conditionally created object (`If-None-Match: *`) for the outcome instead of an overwriteable tag set, so the first recorded outcome wins atomically.
3. Treat a failed marker read as "unknown, do not upload", not "no marker".
4. Re-word CLAUDE.md section 6 so it no longer says "exactly once".

### F-6. Rejection classification marks documents rejected that the SII never judged

`uploadEnvelope` throws `SiiRejectedError` (non-retryable) for any answer without a `trackid`, whatever the status (`sii-upload.service.ts:99-105`). A 401/403 from an expired or stale token, a 408/429, or an HTML maintenance page with HTTP 200 all become a permanent `rejected` marker (`dispatch-consumer.handler.ts:284-296`), published to the platform as an SII rejection of the document, and F-4(5) then blocks the folio. The consumer never invalidates the cached token: `SiiAuthService.invalidate` is defined (`sii-auth.service.ts:93`) and called nowhere in `src/`, although CLAUDE.md section 7 states the token is "invalidated and refreshed once on an invalid-token answer". The cache is per container and lives 6 h (`sii-auth.service.ts:22,112`), so a revoked or short-lived token is a plausible path to a burned folio with no SII involvement. A business rejection requires evidence the SII processed the document: a parseable SII answer with an error status for this envelope. Anything else is transient (and, per F-5, possibly ambiguous). Also: the outcome label `accepted` is applied when a `trackid` is returned, which means received, not accepted by the SII (the SII evaluates afterwards: EPR, RPR, RCH). Naming it `accepted` in the notification invites the platform to treat the document as accepted. Rename to `received`/`submitted` or document it prominently in `docs/api-spec.yml`.

---

## Fidelity to the legacy signer, not already listed above

### F-7. Upload protocol differences that the SII may care about (U-6 is the only coverage)

Java upload: `BoletaUtil.java:367-398`. TypeScript: `src/services/sii-upload.service.ts:57-82`.

- User-Agent. Java sends `Mozilla/4.0 (compatible; PROG 1.0; Windows NT 5.0; YComp 5.0.2.4)` on the upload (`BoletaUtil.java:396-397`) and on `getToken` (`DteUtil.java:548-550`). The TS sends `dte-sii-bridge/1.0` on the upload (`sii-upload.service.ts:79`) and no User-Agent at all on the token POST (`sii-auth.service.ts:175-184`), so Node's default applies. The SII front ends are known to be picky about this header; the Mozilla string is the one that is accepted today. Use it exactly, on both calls, until the SII proves otherwise. This is the cheapest high-value parity fix in the service.
- File part content type. Java: `ContentType.DEFAULT_BINARY` (`application/octet-stream`, `BoletaUtil.java:381`); TS: `application/xml` (`sii-upload.service.ts:67`). Match Java.
- `Referer: https://<host>` is sent by the TS (`sii-upload.service.ts:78`) and not by the Java.
- Cookie "host scoping" is a plain `Cookie` header on one URL (`sii-upload.service.ts:77`). The Java cookie is `Secure`, `Path=/`, domain-bound (`BoletaUtil.java:384-394`). With a single URL the effect is the same, but the comment overstates; if the SII redirects to another host the header is not host-scoped.
- Upload file name. Java names the part `<SetDTE ID>.xml`, for example `ENVN33T39.xml` (`CrearDocumentoHandler.java` `enviarBoletaSII`, `xmlName`); the TS builds `ENV<rutEmisor>_<tipo>_<folio>.xml` (`dispatch-consumer.handler.ts:269`). Probably harmless; listed for parity.
- Both flows use the same multipart for DTE (`TRACKID`/`STATUS` XML) and boleta (JSON). `parseUploadResponse` for DTE accepts any `TRACKID` other than `0` and ignores `STATUS` (`sii-upload.service.ts:162-166`); the Java treats a non-zero `STATUS` as the rejection (`DteUtil.java` around 740-760). A non-zero `STATUS` that also carries a `TRACKID` would be recorded as accepted here.

### F-8. Document ID prefix

Java uses `N<folio>T<tipo>` for every type, DTE included (`DocumentoDteDAO.java:95`, `BoletaDteDAO.java:72`). The TS uses `F` for DTEs (`document-validation.ts:32-33`, doc comment line 23). The spec only fixes the boleta form (AC-31, `dte-document-signing/spec.md:34`), and the SII treats the value as an `xs:ID`, so this is not a rejection risk. It is a deliberate difference from the legacy bytes that makes U-1 fail for every DTE type and should be either reverted to `N` or written down as an intended divergence.

### F-9. CAF handling

- The CAF `RE` is read (`caf.service.ts:102`) and never compared with the document emitter RUT. A CAF issued to another taxpayer, which the platform could send by mistake, is accepted, stamps the document and is refused by the SII. Compare the normalised RUTs and reject with `CAF_ERROR`.
- Range gating is not NaN-safe: `Number()` of a non-numeric `D`/`H` gives `NaN` and `request.folio < NaN || request.folio > NaN` is false, so the folio passes (`caf.service.ts:77-78,91-96`). `requireText` only rejects empty text. Validate that `desde`/`hasta` are positive integers with `desde <= hasta`.
- No authorisation date or expiry check (`FA`). The SII limits the validity of CAFs for several types; I cannot confirm the exact rule per type from the repo, so this is a question for the SII documentation, not an asserted defect.
- Positive: type gating, key presence, and the TED self-check against the CAF public key rebuilt from `RSAPK` (`ted.service.ts:62-76`, `caf.service.ts:112-117`) correctly catch a private key that does not match the CAF. The CAF is taken only from the payload and extracted verbatim (`caf.service.ts:42-50,108`). `DD` order (`RE, TD, F, FE, RR, RSR, MNT, IT1, CAF, TSTED`) and the `SHA1withRSA` `FRMT` are correct (`ted.service.ts:36-57`). One residual: a pretty-printed CAF would put whitespace into `DD`, which `extractTed` later strips (`ted-barcode.service.ts:33`), so the barcode TED would no longer match the signed `FRMT`. Real CAFs are single-line, so this is low; normalising the CAF element once in `parseCaf` would remove it.

### F-10. Detail-line and header fields the Java sets that the TS drops or reinterprets

- `descuento`: the Java stores a percentage and writes `DescuentoPct = det_descuento`, `DescuentoMonto = round(cantidad*precio) - subtotal` (`BoletaDteDAO.java:264-267`). The TS maps `descuento` to `DescuentoMonto` directly (`document-builder.service.ts:109`) and never emits `DescuentoPct`. A platform that migrates its legacy `det_descuento` value into this field will emit a percentage as a monetary amount. The payload contract needs to say which one it is, or carry both.
- Optional elements the Java emitted for DTEs and the TS does not: emitter `Telefono`, `CorreoEmisor` (`DocumentoDteDAO.java:272-280`), `RUTSolicita` (`DocumentoDteDAO.java:262-264`), up to four `Acteco`. Also `rutSolicitante`, `vendedor` and `servicioAutoriza` are read for the print field set (`document-builder.service.ts:164-168,193,203,207`) but removed by the payload sanitiser (`document-validation.ts:100-116`), so those three print fields are always `null` and the "print field set complete" test passes against a field that can never be filled.
- Quantities and unit prices: the Java emits `QtyItem` and `PrcItem` only when positive (`BoletaDteDAO.java:256-262`); the TS emits any defined value including `0`.
- Java skips `IndExe` ordering through the schema; the TS order `NroLinDet, CdgItem, IndExe, NmbItem, DscItem, QtyItem, UnmdItem, PrcItem, DescuentoMonto, MontoItem` matches the SII sequence. No finding.

### F-11. Envelope `Caratula`: matches in the main points; things to confirm

- Two envelopes: the Java builds one addressed to the SII (`Constantes.RUT_SII`) and one with `rutSII = null` that takes the document receiver's RUT (`BoletaUtil.java:207-211`, `CrearDocumentoHandler.java:139-142,182-185`). The TS reproduces this in `buildEnvelopeCopies` (`envelope.service.ts:133-144`), and sends only the SII copy to the queue (`router.ts:249-251`), returning the receiver copy to the caller. That matches the Java use of the two files. Note for the platform: the receiver copy is not archived by the bridge, it exists only in the response.
- `SetDTE ID = "ENV" + first document ID` (`envelope.service.ts:80`) matches `BoletaUtil.java:196`. `Caratula` element order and `SubTotDTE` per type match. The Java emits `SubTotDTE` in `HashMap` iteration order; the TS sorts by type, which is deterministic and harmless.
- `FchResol` and `NroResol` are passed through from the payload (`router.ts:231-232`) with no format or type validation; `FchResol` is validated structurally nowhere.
- `envelope.service.ts:12-13,16` hardcodes `60803000-K`, matching `Constantes.RUT_SII`.

### F-12. Dates and timezone

`formatSiiDateTime` pins `America/Santiago` (`clock.ts:24-55`), and `TSTED`, `TmstFirma` and `TmstFirmaEnv` all use the injected clock (`ted.service.ts:47`, `document-builder.service.ts:138`, `envelope.service.ts:89`). That is the right civil time and the DST edge (`hour === '24'`) is handled. The comment at `clock.ts:19-23` says the Java emitted Chilean time "with a server-local `SimpleDateFormat`"; a Lambda defaults to UTC unless `TZ` is set, so the legacy output may in fact have been UTC. Unverified either way (the Java formatter lives in the `cl.nic.dte` library, `Utilities.fechaHoraFormat`, not in the repo); do not present "same instant as the legacy service" as a fact. `FchEmis` is the caller's date string, never compared with the issue date or with `TmstFirma`.

---

## Is anything presented as verified that is not? (priority 4)

- `docs/spec-scenario-coverage.md` and QA mark criteria 32-36, 38-40 PASS on self-consistency. The "three verifications" gate (`sign-document.service.ts:87-107`) verifies the stamp against the CAF, a structural check and the document signature, all against self-generated keys; none runs in the envelope context, which is why F-1 passes the gate. CLAUDE.md section 11 says this in words; the sign-document test titles ("verified") and the `verifications: { stamp, schema, signature }` response field read as if they were SII-grade. The `schema` field is the structural fallback, not schema validation; the response should say `mode: structural` where the caller sees it (the `validateDocument` operation does, `router.ts:467-475`, `signDocument` does not).
- "Submission is exactly once" (CLAUDE.md section 6): see F-5.
- "token invalidated and refreshed once on an invalid-token answer" (CLAUDE.md section 7): not implemented, see F-6.
- The in-code claim that the cookie is "scoped to the upload host, as the SII expects" (`sii-upload.service.ts:76`) is asserted, not observed; U-6 covers the behaviour and is correctly an `it.todo` (`dispatch-consumer.test.ts:597`).
- The ten `it.todo` entries: I found all ten and the reason strings name the missing input. U-1 and U-2 are not just unverified, they are known to fail on F-2, F-8 and F-10 once goldens exist. Those findings (F-1 to F-3, F-6 to F-10) are not covered by any `it.todo`.

## Not defects (checked)

Hardcoded SHA-1/RSA-SHA1 and the C14N URIs (`signature-profile.ts:17-25`); ISO-8859-1 buffers with the UTF-8 canonical digest input (spec Addendum 2); no database; no PDF. The unrepresentable-character refusal (`encoding.ts:68-77`, `document-validation.ts:137-167`) is correct and better than the Java. Server-side secret handling (CAF/certificate redaction) I did not re-audit; QA covered it.

## What would settle the unverified items

- F-1: one certification submission of a single boleta after the fix, and a test that verifies each enclosed signature inside the envelope.
- F-2: the official `BOLETA_v11.xsd`, `DTE_v10.xsd`, `EnvioBOLETA_v11.xsd`, `EnvioDTE_v10.xsd` run through `xmllint --schema` for one document per type.
- F-3/F-9: SII documentation or a certification run for 56/61 reference rules, CAF expiry and `IndTraslado` range.
- F-7: a certification upload with the Mozilla User-Agent, then with the current one, to see whether the header matters.
- F-5: a fault-injection test that kills the consumer after the SII response and before `recordSubmission`, and one that returns a duplicate-folio answer for a folio previously accepted, asserting the first outcome survives.

## Required before this is called implementation-complete

F-1 (blocking, demonstrated), F-2 (1, 2, 3, 5), F-3 (1, 2, 4, 6, 7), F-4 (1 to 4), F-5 (1 to 4), F-6, F-7 (User-Agent, content type), F-9 (CAF RE, NaN range). F-4(5), F-8 and F-10 need a decision recorded, not necessarily code. The rest can be sequenced after certification access exists.
