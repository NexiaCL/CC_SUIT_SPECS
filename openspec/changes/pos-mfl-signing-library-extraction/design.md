# Design: MFL signing library extraction (M01)

## Context

`architecture.md` D-2 chose a package inside `CC_SUIT_MFL` created by copying from the bridge, with vectors and a parity script (guards 1 to 4). The bridge on `main` is 4,546 lines in `src/services` and `src/utils`; the signing path is `signDocument(request, certificate, { clock, logger })` in `src/services/sign-document.service.ts` (155 lines): validate payload, check totals, parse the CAF, build the TED, build the document bytes, sign `Documento` enveloped, then three verifications (stamp against the CAF key, schema, XML signature) and a PDF417 barcode. The key material enters only as a `LoadedCertificate` (`certificatePem`, `privateKeyPem`, `certificateBase64`) and as the CAF XML in the payload. The bridge loads the certificate from S3 and Secrets Manager (`certificate.service.ts`, not copied).

## Goals / Non-Goals

**Goals**: byte-identical signing with the bridge for the same inputs; proof by committed vectors and by a parity script; a seam that lets key-bearing adapters (M06, M07) hand material to the library without any other package seeing it.
**Non-Goals**: envelope signing, dispatch, status, SII authentication and upload (the bridge keeps them; K8 is unchanged); modernising the signature profile (never); loading certificates from S3 (the MFL has its own custody); the XSDs.

## Decisions

### D1. File set and layout

Same relative layout as the bridge under `packages/signing-cl/src/`, so the copies need no import edit and `identical` means byte-identical.

| Class | Files (bridge path under `src/`) | Lines |
|---|---|---|
| identical, signature profile | `utils/signature-profile.ts` | 192 |
| identical, services | `services/ted.service.ts` 76, `caf.service.ts` 162, `sign-document.service.ts` 155, `document-builder.service.ts` 281, `document-validation.ts` 419, `schema-validation.service.ts` 179, `ted-barcode.service.ts` 141, `totals.ts` 73 | 1,486 |
| identical, models | `models/document.model.ts` 136, `models/certificate.model.ts` 26 | 162 |
| identical, helpers | `utils/encoding.ts` 93, `xml-bytes.ts` 84, `errors.ts` 146, `rut.ts` 72, `clock.ts` 59, `logger.ts` 197, `validate.ts` 113 | 764 |
| adapted | `utils/config.ts`: the bridge file (132 lines) reads queue names, buckets and secret ARNs from the environment. The copy keeps only `MAX_INLINE_RESPONSE_BYTES` (4 * 1024 * 1024) and `responseInlineThresholdBytes()` (default 3 * 1024 * 1024, env `RESPONSE_INLINE_THRESHOLD_BYTES`) that `sign-document.service.ts` imports | 14 |

Total: 18 identical files (1 + 8 + 2 + 7) and 1 adapted file, 19 files. Identical lines: 192 + 1,486 + 162 + 764 = 2,604. The manifest test asserts the manifest, not this prose.

Not copied (and a test lists them as absent): `services/envelope.service.ts`, `dispatch.service.ts`, `status-query.service.ts`, `sii-auth.service.ts`, `sii-upload.service.ts`, `archive.service.ts`, `notification.service.ts`, `certificate.service.ts`, `certificate-password.ts`, `router.ts`, every `handlers/*`, `utils/{http,outbound,container-state}.ts`. A test fails if any copied file imports `@aws-sdk/*` or `https` or `node:http(s)` (no SII or AWS network code in the package).

Finding F-1: `architecture.md` D-2 lists 13 files and "the helpers they import (`encoding`, `xml-bytes`, `errors`, `rut`, `clock`)". `sign-document.service.ts` also imports `utils/logger.ts` and `utils/config.ts`, and `utils/encoding.ts` imports `iconv-lite`. Defaults: copy `logger.ts` as is (no external import), adapt `config.ts`, add the `iconv-lite` pin.

### D2. Parity manifest and script

`PARITY_MANIFEST.json`: `{ bridgeCommit, copiedAt, files: [{ path, class, sha256OfBridgeOriginal, sha256OfCopy, reason? }] }`. `check-bridge-parity.sh` (bash with `shasum -a 256`, no Node dependency, runs in `verify:fast`):

1. For each `identical` entry: `sha256(copy)` must equal `sha256OfCopy` and equal `sha256(../DTE-SII-BRIDGE/src/<path>)`. Output names the file and which of the two comparisons failed (`COPY_CHANGED` or `BRIDGE_CHANGED`).
2. For `adapted` entries: only `sha256(copy)` against the manifest, and a check that the bridge original still exists.
3. Missing sibling directory: prints `WARN: ../DTE-SII-BRIDGE not found, parity not checked` and exits 0. With `PARITY_REQUIRE_SIBLING=1` it exits 2. QA and P23 set the variable.
4. `BRIDGE_CHANGED` does not mean the MFL is wrong: it means a propagation change is due (contract `dte-signing-profile`). The message says so and names the procedure in `packages/signing-cl/README.md`: re-run the generator, review the vector diff, recopy, update the manifest in one commit.
5. A tracked or untracked file that exists in `packages/signing-cl/src/` and is in neither the manifest nor the allowed own-file list (`key-use.ts`, `verify.ts`, `index.ts`, `utils/config.ts`, and everything under `test-support/`) fails (`UNLISTED_FILE`).

The script is wired into `verify:fast` by E6 (task 9.7); this change only replaces its body.

### D3. Vectors and seeded keys (OQ-M01-2, OQ-M01-3)

Committed files must hold no private key (`ownership` rule 4 of the plan, secret scan). A vector therefore stores inputs and outputs, and the keys are regenerated at run time from seeds.

- `src/test-support/seeded-keys.ts` (in the package, test-only export path `@cc-suit/mfl-signing-cl/test-support`, excluded from the production build by `tsconfig.build.json`): `seededRsaKeyPair(seed: string, bits = 1024)` calls `forge.pki.rsa.generateKeyPair({ bits, e: 0x10001, prng })` with a `prng` whose `getBytesSync(n)` returns bytes of `SHA-256(seed || counter)` in counter mode. 1,024 bits as in the bridge helpers `tests/helpers/certificates.ts` and `caf.ts` (fast, the profile not the modulus is asserted). A failing test first: two calls with one seed give equal moduli and a different seed gives a different one; if `node-forge` ignores `prng` the test fails and the fallback applies (D3.1).
- `seededTestCertificate(seed)` and `seededTestCaf({ seed, tipoDTE, desde, hasta, rutEmisor })` build a self-signed certificate (serial `01`, validity 2026-01-01 to 2027-01-01 as the bridge helper) and a CAF XML, with fixed text fields; same structure as the bridge helpers.
- Fixed clock `2026-03-10T14:05:06Z` (`PINNED_SIGNING_INSTANT` of the bridge test helper).
- `scripts/generate-bridge-vectors.mjs` bundles the bridge sources with `esbuild` (devDependency of the package) from `../DTE-SII-BRIDGE/src/services/sign-document.service.ts` into a temporary directory under `os.tmpdir()`, resolving imports through the MFL `node_modules` (`nodePaths`), so nothing is installed in or written to the bridge. It runs the bundle with the seeded material and writes `packages/signing-cl/vectors/<id>.json`.

#### D3.1 Fallback if seeded generation is unavailable

The vectors then hold only what does not depend on the key (unsigned `Documento` bytes, TED `DD` block, canonical forms) plus a **dual-run test** that runs bridge and copy in one process with the same random key pair and compares all bytes (RSA PKCS#1 v1.5 is deterministic for a key). The dual-run test runs when the sibling exists and is skipped with a warning otherwise. Recorded in the report if used.

### D4. Key-use seam (answers OQ-E6-4)

E6 gives `KeyCustody.open(ref): KeyHandle` (opaque brand) and `Signer.sign({ document, legalEntityRef, environment, now, keys })`. The library needs a certificate and a CAF covering the folio. No E6 port changes: the handle is opaque to `mfl-core`, and what it holds at run time is the library's business.

```ts
// packages/signing-cl/src/key-use.ts (new, not a bridge file)
export interface SigningMaterial { readonly certificatePem: string; readonly privateKeyPem: string; readonly certificateBase64: string; readonly cafXml: string }
export interface MaterialQuery { readonly typeCode: string; readonly series: string | null; readonly number: number }
export type MaterialLoader = (query: MaterialQuery) => Promise<SigningMaterial>;   // implemented by custody adapters (M06, M07)
export function createKeyHandle(loader: MaterialLoader): KeyHandle;                // registers the loader in a module-private WeakMap
export function useSigningMaterial<T>(handle: KeyHandle, query: MaterialQuery, use: (material: SigningMaterial) => Promise<T>): Promise<T>;
```

`useSigningMaterial` throws `KeyUnavailableError` (E6 class, re-declared structurally, `code: 'KEY_NOT_FOUND'`) for a handle it did not create (for example a fake handle), calls the loader, passes the material to `use`, and drops its own reference when `use` settles (the loader's cache policy is the adapter's). The returned value of `use` is never the material (a test passes a function that returns the material and the wrapper rejects it: it deep-compares the result for the PEM markers, split in the source). `signDocument` is called inside `use` with `certificate` built from the material and the CAF placed in the payload. Only `country-cl` and the two instance services import this package (E6 D10 boundary); `mfl-core` never does.

### D5. Vectors (14) and what they assert (OQ-M01-4)

| # | Type | Why |
|---|---|---|
| V01 to V03 | 39 boleta, 1, 3 and 40 lines | the receipt case of the supermarket, line count edge |
| V04 | 41 exempt boleta | exempt path |
| V05 to V06 | 33 invoice, 1 and 2 tax lines | receiver data |
| V07 | 34 exempt invoice | |
| V08 | 61 credit note with reference | correction path |
| V09 | 56 debit note | the bridge supports it (`DTE_TYPES`); the port has no such kind (E7), kept to prove the copy |
| V10 | 52 dispatch guide | same remark |
| V11 | non-ASCII text (accents, `ñ`), the 40-character stamp truncation | ISO-8859-1 pipeline |
| V12 | CAF with CRLF layout | the bridge's `layout: crlf` helper case |
| V13 | maximum folio of the CAF range | boundary |
| V14 | a rejected input: folio outside the CAF range | expected error code `CAF_ERROR` and `details` as the bridge gives |

Each success vector stores: `input` (payload without `caf`), `seeds`, `clock`, `expected.tedBase64`, `expected.frmt`, `expected.signedDocumentBase64`, `expected.documentSha256`, `expected.verifications` (`stamp`, `schema`, `schemaMode`, `signature`). The vector test signs with the copy and compares bytes; it then verifies the committed signed document with `verifyEnveloped` and `verifyTedBytes` (the three checks of the bridge: `stamp`, `schema`, `signature`) and flips one byte to prove each check can fail. 13 success vectors, 1 error vector. Count recomputed: 14 files; 13 byte comparisons; 13 x 3 = 39 verification assertions; 13 x 3 = 39 tamper assertions.

### D6. Dependency and boundary rules

Exact pins as in the bridge `package.json` (see proposal). Test: `packages/signing-cl/package.json` dependency versions equal the bridge's for the six names (read from the sibling when present, from the manifest `bridgeCommit` record otherwise). The package is not in the shippable allow-list of E6 D10 (it must never reach POS). `SHA-1` and `RSA-SHA1` stay in `utils/signature-profile.ts` only; a test greps the package for `sha1` and `rsa-sha1` outside that file and outside vectors (zero hits).

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| `forge` ignores `prng` | no seeded keys | D3.1 dual-run fallback, recorded |
| Bridge changes the profile | MFL signs differently | parity script fails with `BRIDGE_CHANGED`; propagation change |
| Vectors give false confidence about the SII | a wrong profile ships | every vector is labelled "internal consistency only"; `schemaMode: structural` is stored; the SII acceptance is Phase 2G |
| Generator bundles bridge code at a different commit than the manifest | wrong vectors | generator refuses when `git -C ../DTE-SII-BRIDGE rev-parse HEAD` differs from `PARITY_MANIFEST.bridgeCommit` unless `--update-manifest` |
| Timezone of the host changes `formatSiiDateTime` | non-reproducible bytes | the bridge pins `America/Santiago` itself; a test runs under `TZ=UTC` and `TZ=Asia/Tokyo` |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M01-1 | File set beyond D-2 | D1 (adds logger, adapted config, iconv-lite) |
| OQ-M01-2 | Seeded keys through `prng` | D3, fallback D3.1 |
| OQ-M01-3 | Run bridge TS without installing in it | esbuild bundle into a temp dir |
| OQ-M01-4 | Vector count | 14 (D5) |
| OQ-M01-5 | CAF split between instances needs library support | No. The library signs one folio with the CAF it is given. Whether the SII allows the split is UNCONFIRMED (OQ-3, user round 3 statement); fallback: one authorization per instance (M04) |

Finding F-2 (found at build, lane l3 run 1): `services/document-validation.ts` imports `utils/validate.ts` (113 lines, imports only `utils/errors`), which D1 listed as not copied, so the copy could not compile. `validate.ts` joins the identical helpers (18 identical files, 2,604 lines, 19 manifest entries). `services/schema-validation.service.ts` reads `SCHEMA_VALIDATION_MODE` (absent or other than `xsd` gives `structural`); the "No switch" scenario names it. `utils/logger.ts` reads no environment variable. The bridge `tsconfig.json` sets `exactOptionalPropertyTypes: false`; the package `tsconfig.json` does the same so the byte-identical copies compile.
Finding F-3: pure-JavaScript seeded generation of a 1,024-bit pair measured 3 to 7 s on the build host (not under 5 s); the test bound is 15 s and pairs are memoised per seed in the process. Vectors share two seeds (one certificate, one CAF) to keep the generator and the vector test under a minute.

Finding F-4 (found at build of M02, lane l3): `DocumentSigner.verify` of the Chile plug-in needs the three checks on signed bytes, and `country-cl` declares no `node-forge` dependency. The package gains the own file `src/verify.ts` (`verifySignedDocument(bytes)`: stamp against the CAF public key found in the TED, structural gate, signature against the `KeyInfo` certificate; type code and number from the stamp), exported from `src/index.ts`, tested by `tests/verify.test.ts`, and the own-file list of the parity script and D2 includes it. The test-only entry `@cc-suit/mfl-signing-cl/test-support` is the file `packages/signing-cl/test-support.ts` (outside `src/`, so the parity script ignores it); no `tsconfig.paths.json` change is needed because deep imports resolve through the workspace link.
