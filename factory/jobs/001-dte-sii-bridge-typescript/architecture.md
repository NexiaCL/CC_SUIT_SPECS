# Architecture — 001-dte-sii-bridge-typescript

Source of truth: `openspec/changes/dte-sii-bridge-typescript/` (proposal, design D1–D12, 7 specs, tasks 0–15).
Manifest: `factory/config.yaml`. Child paths resolve as `CC_SUIT_SPECS/../<repo.path>`.

## Scope

```yaml
targetRepos:
  - dte-sii-bridge
```

- **dte-sii-bridge** (`../DTE-SII-BRIDGE`, base `main`, agent `dte-bridge-agent`): greenfield. HEAD `254854c` holds only
  `README.md` and `.gitignore`. Every file is new: `package.json`, `tsconfig.json`, `serverless.yml`,
  `src/handlers/*`, `src/services/*`, `src/utils/{logger,http,clock}.ts`, `src/models/*`, `tests/unit/**`,
  `tests/fixtures/golden/**`, `CLAUDE.md`. No graphify graph and no `.claude/memory/MEMORY.md` exist yet.
  `.gitignore` already ignores `config.*.json`, `.env*` and `graphify-out/`, so task 1.7 only needs the CI check.

**Platform-repo edits (CC_SUIT_SPECS, not a child repo, so not in `targetRepos`).** Tasks 2.4, 5.6, 11.5, 12.10,
14.3 (reports), 15.3 (`docs/data-model.md`), 15.4–15.5 (`factory/config.yaml`) write to the platform repo. The
orchestrator commits these on the platform branch, not in the bridge worktree. See "Notes for the spec writer" for
the path fix.

## Out of scope

| Repo | Verdict | Reason |
|---|---|---|
| `cc-suite-services` (`16-CC_SUITE_SERVICES`) | **Not touched** | No code calls the bridge, and none can: the contract is new. There is no `InvokeCommand` to a DTE function. The existing `InvokeCommand` calls in `integracion-api-ventas/src/api/stepVentas/ventasFin.ts` and `recepcion-api/src/api/propuestasNc/*.ts` go to notification/SAP lambdas. The `DTE` matches in `recepcion-api/src/api/recepciones/facturaToSap.ts` parse a third-party (Facele) response for *received* invoices, not issuance. Wiring the platform to the bridge is a later change. See Risk 9 for the folio counter that change must reconcile. |
| `cc-frontend` (`03-frontEnd`) | **Not touched** | PDF rendering is explicitly deferred to a separate frontend change (proposal "Out of scope"; tasks 13.1). The POS currently gets boletas from a third-party WebSocket provider (`src/app/core/services/boleta-websocket.service.ts`), not from the bridge. No file has to change for the bridge to ship. |
| `dte-ftn-sii` (`DTE-FTN-SERVERLESS-JAVA`) | **Not touched (read-only)** | Legacy. Stays deployed and unmodified until migration step 9. The builder may read it for protocol reference only. Its document-building/PDF417 code is unreachable (design Context), so it is **not** the golden-fixture source. |
| `DTE-SERVERLESS-JAVA` (not in manifest) | **Not touched (read-only)** | Legacy. It is the only live signer (`dte-sls-create-dte/.../util/BoletaUtil.java`, `DocumentoUtil.java`), so it is the golden-fixture source (task 2.2) and the `.jrxml` reference for task 8.5. No edits, no redeploys. |

## Shared contracts touched

| Contract | Owner in scope | Consumer | Verdict | Reason |
|---|---|---|---|---|
| `dte-bridge-invocation` (lambda-invoke) | `dte-sii-bridge`: **yes, created by this job** | none registered | **compatible (vacuous)** | The contract is born in this job and has no callers. No deployed code invokes it, so nothing can break. |
| `dte-bridge-invocation` | `dte-sii-bridge` | *future*: consuming platform (likely `cc-suite-services` POS/ventas) | **later: propagate in the wiring change** | Not a repo or registered consumer today. When it registers, the architect of that job must evaluate it against the v1 contract frozen here. Task 15.4's "register as an owner consumed by the platform" stays `consumers: []` until the platform repo exists. Do not invent a consumer entry. |
| `sii-dte-issuance` (api) | `dte-ftn-sii`: **no** | none registered | **not touched** | Its owner is out of scope and unmodified. The bridge supersedes it *functionally*, but the contract is retired only at migration step 9, which is not part of this job. No propagation now. The manifest comment already records the supersession. |

**Contract-freeze obligation (because future consumers will propagate against it):** treat the following as the v1
public surface. Changing any of them later is a breaking change for the platform:
- The operation names (exactly 9).
- The `certificate` shape: `{bucket,key,password}` XOR `{bucket,key,encryptedPassword,encryptionSeed}`.
- The required `environment` (no default).
- The required `folio`.
- `dispatch` defaults to false.
- `documentS3Ref` / `signedDocumentS3Ref` claim-check fields.
- The error-code set.
- The result-notification fields (`correlationId`, rutEmisor, tipoDTE, folio, outcome, trackId?, estado?, glosa?).

Missing counts must be **absent, not 0**. Write this down in `docs/api-spec.yml` (task 15.2) before group 12.

## Propagation required

None in this job. Every downstream propagation (platform invoking the bridge, the folio/CAF reconciliation in
`cc-suite-services`, frontend PDF rendering from the bridge response) is deferred to separate changes.

## Placement decisions

- **Bridge logic stays local to `DTE-SII-BRIDGE`.** Do not use the `16-CC_SUITE_SERVICES/layers/*` database/utils
  layers. They pull in Sequelize/MySQL and would violate D1 and scenario "No database connection exists".
  Re-implement `buildResponse`/logger/error classes locally, following the shape in `docs/backend-standards.md`.
- **Do not copy `buildResponse` verbatim.** The standards template defaults `Access-Control-Allow-Origin` to
  `process.env.CORS_ORIGIN ?? '*'`. That violates "Production CORS". The production stage must fail deploy or
  startup when `CORS_ORIGIN` is unset.
- **One envelope across two transports.** Direct Lambda invoke (primary, D9) returns `{data,message}` /
  `{message,code}` as the invoke result. The private API Gateway route wraps the *same* body in
  `APIGatewayProxyResult`. Use one router and two thin adapters, so the envelope cannot drift between transports.
- **The signature-algorithm configuration lives in a single module** (D5) with a URI-assertion test. The
  encoding pipeline lives in a single module (D6). The redaction allowlist lives in the logger, and every
  publisher (SQS, SNS, callback, error builder) must go through it.
- **Stack deviation from standards is intentional:** Node 22 + Serverless Framework + esbuild + arm64 (D11)
  versus the standards' Node 18/20 + SAM. The design wins. Reviewers must not flag it.
- **Contract docs** belong in the bridge repo (`DTE-SII-BRIDGE/docs/api-spec.yml`) because the bridge owns the
  contract. Platform `docs/data-model.md` gets only the ownership statement (15.3). Do not merge the bridge's
  operations into the CC Suite REST `docs/api-spec.yml`; it describes a different system.

## Build sequencing: the external-access blocker

The bridge's own correctness can be built and unit-tested offline. **SII acceptance cannot.** These tasks need
external access the builder probably lacks:

| Need | Blocks |
|---|---|
| Certification emitter + certificate + password (2.1) | 2.2, 5.6, 12.x, 14.x |
| Certification CAF per type 39/41/33/34/52/56/61 (2.1) | 2.2, 4.12, 14.x |
| Ability to run deployed `DTE-SERVERLESS-JAVA` against certification (2.2) | 2.3, 4.5 (golden part), 4.12, 8.1 (golden part) |
| Java-produced 3DES vectors (3.3) | parity half of 3.3/3.4 |
| Official SII XSDs (**not on disk**: neither legacy repo nor `DTE-SERVERLESS-JAVA/lib/*.jar` contains them; they lived inside the dead `OpenLibsDte` jar) | 4.4, 4.11 schema gate |
| AWS account/stage to deploy (12.1) | 12.x |

**If that access is unavailable, the job proceeds as follows, and does not stop:**
1. Build groups 1, 3, 4.1–4.11, 5.1–5.5, 6, 7, 8, 9, 10, 11 against **synthetic fixtures**: a self-generated
   test PKCS#12, a locally generated RSA key pair standing in for the CAF key, and synthetic payloads with
   `ñ/á/°`. Pin the signing timestamp through the clock. Synthetic material is generated by the test setup and
   committed only as clearly-named test fixtures, never derived from real emitters.
2. Assert everything provable without the SII: TED `FRMT` verifies against the CAF public key, XMLDSig verifies,
   algorithm URIs are exact, bytes are ISO-8859-1 with no UTF-8 round trip, and PDF417 decodes back to the TED.
   **Self-consistency is not parity.** A signature that verifies with xml-crypto proves nothing about SII
   acceptance.
3. For XSDs: if the official schemas cannot be obtained from the SII, ship the schema gate wired but fed by
   whatever XSDs are present, and fail closed. Record it as unverified. Do not hand-write substitute XSDs and
   call them official.
4. Write `reports/<date>-golden-fixture-capture.md` (task 2.4) listing every type as **NOT CAPTURED**, with the
   missing input named.

**Must be reported as UNVERIFIED, never as passed or skipped silently** (QA and the approver gate on this list):
- 4.12 byte parity against legacy output, per type (scenario "Byte equivalence with the legacy output")
- 4.5/8.1 golden-fixture assertions
- 3.3 parity of the legacy 3DES decryption with Java-produced vectors (an algorithm-derived vector is acceptable
  for unit coverage but must be labelled as such)
- 4.4 the official-XSD conformance, and which native option (libxmljs2 vs xmllint layer) actually loads on
  Lambda arm64
- 5.6 seed→token round trip on SII certification (migration step 1, the spike: "if the signature profile is not
  accepted here, nothing downstream matters")
- 6.7/6.8 the real multipart upload and `TOKEN` cookie host scoping
- 7.x the real `getEstUp` / registro-reclamo response shapes
- all of group 12 (deploy + curl) and group 14 (certification acceptance; this is the release gate and blocks
  every per-type cutover)

A job with these open can be merged as "implementation complete, SII-unverified". It cannot be reported as
"SII-ready" and must not be cut over. Tests that need missing fixtures must be `it.todo`/explicitly skipped with
a reason string that names the missing input. Never use a vacuous pass.

**Ordering when access arrives:** run 5.6 (token spike) **before** investing in 4.12 parity debugging. A rejected
token means the D5 profile or the certificate is wrong, and every downstream failure is noise.

## Risks

1. **ISO-8859-1 byte pipeline (D6). Severity: critical, silent.**
   - *Breaks:* any `Buffer→string→Buffer` hop, template literal, `xmlbuilder2` `.end()` to string,
     `fast-xml-parser` re-serialisation, `xml-crypto` operating on a JS string, `FormData` appending a string,
     or `TextEncoder` (UTF-8 only). Each one changes digests for any `ñ/á/°`.
   - *Input:* accented emitter, receiver, address or item text, which is most real documents.
   - *Detect:* golden byte-compare. Until goldens exist, compute the digest independently over the
     iconv-encoded bytes and compare it to `DigestValue`. Grep CI for `toString('utf8')`/`TextEncoder` in
     `src/`. Watch `xml-crypto`: it canonicalises a string DOM. The digest input must be the ISO-8859-1 bytes of
     the c14n output, which the builder must prove explicitly. This is the most likely place where "verifies
     locally, rejected by SII" happens.
2. **Hardcoded SHA-1 / RSA-SHA1 (D5). Severity: critical.**
   - *Breaks:* a dependency upgrade that defaults SHA-1 off, or that changes c14n to exclusive c14n
     (`xml-exc-c14n`). Also a reviewer or linter "modernising" to SHA-256. Node 22 / OpenSSL 3 may refuse
     SHA-1 signing under some security levels.
   - *Detect:* a test asserting exact URIs (`xmldsig#sha1`, `xmldsig#rsa-sha1`, `REC-xml-c14n-20010315`).
     Pin `xml-crypto` exactly, not with a caret. Run a smoke sign on the Lambda runtime in group 12. The TED
     `FRMT` uses SHA1withRSA via `node:crypto` or `node-forge`; it needs the same test.
3. **Secret leakage: `certificate` (password, encryptionSeed) and `caf` (contains the CAF RSA private key
   `RSASK`). Severity: critical, compliance.**
   - *Breaks:* logging the raw event at handler entry, an error built with `JSON.stringify(payload)`, the SQS
     message body carrying the original invocation, the SNS/callback payload, Lambda's own error serialisation of
     a thrown object, or `LogType: 'Tail'` on callers.
   - *Detect:* use allowlist redaction, not a denylist. Test every emitter path (logger, error builder, SQS, SNS,
     callback) with a payload whose secrets are sentinel strings, and assert that no output contains them.
     Also: the dispatch queue message must carry the *signed envelope* (or its S3 ref) plus a certificate
     *reference*, never the password. The consumer needs a token, which means it needs the key. Decide how
     (see spec note) without putting the password in SQS at rest. The full signed document is also on the
     no-log list.
4. **Native XSD validation on Lambda arm64 (D4). Severity: high.**
   - *Breaks:* `libxmljs2` prebuilt binaries missing or ABI-mismatched for Node 22 arm64 (the package is poorly
     maintained). An esbuild bundle that inlines a `.node` file. An `xmllint` layer built for x86_64.
   - *Detect:* the build must mark the native module `external` and package it per architecture. Group 12 must
     actually invoke `validateDocument` on the deployed function. If it is not viable, take the documented
     fallback (CI gate + runtime structural assertion) and record it in 4.4. That is a declared loss of the
     "Schema verification fails" runtime scenario.
5. **Golden fixtures unobtainable. Severity: high, schedule.** See the sequencing section. It removes the only
   proof of parity.
6. **Payload must carry the token-signing key to the queue consumer. Severity: high.** `dispatchEnvelope` →
   SQS → consumer → `getToken` needs the certificate private key, but D3 forbids certificate secrets in queue
   messages. Unresolved in the design. See spec note 3.
7. **FIFO dedup window is 5 minutes (D7). Severity: medium.** A retry of the same folio after the window is
   enqueued again. The SII rejects it and the bridge must surface `SII_REJECTED` with the glosa, never success.
   Also, "second invocation answered with `DUPLICATE_FOLIO`": SQS FIFO `SendMessage` silently *accepts* a
   duplicate and returns success. It does not report the duplicate. Detecting it to return `DUPLICATE_FOLIO`
   needs extra mechanism. A conditional S3 put on the deterministic archive key (`If-None-Match: *`) does this
   without a database. Spec writer must pick one; task 6.4 cannot pass as written otherwise.
8. **Response-size cap. Severity: medium.** A synchronous invoke response is also capped at 6 MB. A signed doc
   plus TED plus PDF417 PNG base64 plus the full print field set (8.5) can grow large. The claim-check threshold
   must account for the base64 PNG.
9. **Future integration: folio counter without CAF binding. Severity: medium, not this job.**
   `cc-suite-services` branch `feature/pos-punto-de-venta-backend` (not on `main`) adds `sale_folio_reserva` /
   `FolioReserva.reservar()` (`layers/*/nodejs/node_modules/database/src/model/models/folioReserva.model.ts`).
   It starts at folio 1 and is keyed by `{sucuId,cajaId,tipvId}`, not by emitter+SII type+CAF range. Fed to the
   bridge, it will produce `CAF_ERROR` (folio outside the range) or cross-terminal collisions with SII folios.
   Record this for the wiring change; do not fix it here.
10. **Legacy committed credentials and real personal data. Severity: medium, compliance.**
    `config.*.json` in both Java repos and `plantillas_xml/*.xml` hold real credentials and personal data. The
    builder must not copy any of it into fixtures, tests or docs. Captured goldens (task 2.3) carry real RUTs and
    names from certification. Store only certification-emitter data, and review them before committing.
11. **Clock injection gap (D12). Severity: medium.** `TmstFirma`, Caratula `TmstFirmaEnv` and TED `TSTED`
    all carry timestamps. If only one goes through the clock, parity fails for an untraceable reason.

## Notes for the spec writer

1. **Report paths are wrong in tasks.md.** `specs/dte-sii-bridge-typescript/reports/` does not exist. The
   platform convention is `openspec/changes/dte-sii-bridge-typescript/reports/` in CC_SUIT_SPECS (as in
   `pos-punto-de-venta/reports/`). Use that.
2. **Branch naming:** task 0.1 says `feature/dte-sii-bridge-typescript-backend`. The factory uses
   `branchPrefix: factory`. The factory branch wins for the job worktree. Do not create both.
3. **Resolve the consumer-credential gap (Risk 6)** before group 6. Options compatible with D1/D3:
   - (a) The queue message carries `certificate.{bucket,key}` and a pre-obtained token or token-cache key. The
     password goes into a short-TTL encrypted field (KMS) rather than plaintext.
   - (b) `dispatchEnvelope` obtains the token synchronously and enqueues it. Note that tokens expire.
   - (c) Secrets Manager reference (D3's future option).

   SQS-at-rest plaintext password is not acceptable under securityRules ("never log full request bodies") and
   D3.
4. **Resolve the `DUPLICATE_FOLIO` detection mechanism (Risk 7).** FIFO alone cannot return it.
5. **Statelessness invariants that are testable:** no DB client in `package.json`, no `vpc:` in
   `serverless.yml`, no `/tmp` writes (spy on `fs`), no persisted trackId. Each one is a test (9.8, 3.7,
   9.5).
6. **The no-default rules are contract, not convenience:** `environment` is absent → `VALIDATION_ERROR`; `folio`
   is absent → `VALIDATION_ERROR`; both password forms present → `VALIDATION_ERROR`; caller barcode params are
   ignored; caller algorithm params do not exist. Do not let defaults creep in. A defaulted `environment` is
   how production documents get sent to certification, or the reverse.
7. **Amounts are never recomputed (D10).** Consistency checks compare and reject. The SII rounding tolerance
   must be stated numerically in the spec, or 4.3 is untestable.
8. **Task 8.5 depends on the `.jrxml` files** in `DTE-SERVERLESS-JAVA` (30 files) / `DTE-FTN-SERVERLESS-JAVA`
   (10 files). Derive the field list once and commit it as a fixture, so the test does not read a legacy repo
   at runtime.
9. **Official SII XSDs must be sourced and vendored** into the bridge repo with their version and source
   recorded. They are not available locally.
10. **Every SII-dependent criterion has a named UNVERIFIED state** in the QA report (list above). QA must not
    accept "skipped" without the reason string.
11. **15.4:** the service is already registered in `factory/config.yaml`. Only the graphify note (15.5) remains.
    Leave `dte-bridge-invocation.consumers: []`.
12. **complianceDomain in the manifest is still TODO.** Reviewers should apply the SII rules from design and
    `dte-bridge-agent.md` (byte-exact acceptance, folio custody, never resubmit) as the compliance baseline for
    this job.
