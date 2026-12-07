# MFL signing library extraction (M01): copy from the bridge, golden vectors, parity script

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M01 of `architecture.md`. Roadmap increment 2S.1 (library half) and acceptance criterion 10 of Phase 2S. OQ-18 decision (round 7): the library is copied, the bridge is not touched.

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.1 (library), risk RK11 and R-8.
- **Wave**: 1, lane L3, first change of the lane (order M01, M02).
- **Depends on**: E6 `pos-mfl-scaffold` (stub `packages/signing-cl`, stub `scripts/check-bridge-parity.sh` printing `PENDING: M01`, npm script `check:bridge-parity`, the key-boundary guard). Does not depend on E7.
- **Depended on by**: M02 (Chile plug-in uses the library), M06 and M07 (custody adapters create key handles with it), M04 (CAF and certificate parsing at import time), M05 (swap of the fake signer at the end of the lane).
- **Frozen inputs** (read only):
  - `openspec/changes/pos-mfl-scaffold/` (E6): `design.md` D3 (`KeyCustody`, `KeyHandle`, `Signer`; OQ-E6-4), D10 (key guard, `@cc-suit/mfl-signing-cl` import boundaries), D11 (parity script stub) and D12 (script names).
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): `design.md` D8 `DocumentSigner` (consumed by M02, not by this change).
  - Sibling `../DTE-SII-BRIDGE` on `main` (commit `5d9d57c` at the time of writing): `src/utils/signature-profile.ts`, `src/services/{ted,caf,sign-document,document-builder,document-validation,schema-validation,ted-barcode,totals}.service.ts` (and `document-validation.ts`, `totals.ts`), `src/models/{document,certificate}.model.ts`, `src/utils/{encoding,xml-bytes,errors,rut,clock,logger}.ts`, `docs/api-spec.yml` (`x-contract-freeze.signature`), `tests/helpers/{certificates,caf,clock}.ts` (read as a pattern, not copied).
- **Owned paths** (lane L3, `parallel-plan.md` section 6, restricted to this change): `packages/signing-cl/**` and `scripts/check-bridge-parity.sh`, `scripts/generate-bridge-vectors.mjs`. The package `package.json` is the lane's own workspace manifest; the lockfile is the orchestrator's (the lane uses `worktreeDeps: install` and reports the new dependencies).

## Why

The signing code exists only inside the bridge. The MFL must sign byte-identically to it (the SII profile is fixed: SHA-1 digest, RSA-SHA1, inclusive C14N, `api-spec.yml` `x-contract-freeze.signature`), but the bridge is in production use and its contract is frozen. A copy with proof of equality gives the MFL a library it owns and the bridge no change. Without the proof, silent drift would produce documents the bridge's own checks would reject, found only at certification (RK11, R-8).

## What Changes

- **Package `@cc-suit/mfl-signing-cl`** at `packages/signing-cl/src/` with the same relative layout as the bridge, so the copied files are byte-identical (no import path changes). 17 files copied unchanged (2,491 lines), 1 adapted (`utils/config.ts`, reduced to the two exports the copy uses).
- **Parity manifest** `packages/signing-cl/PARITY_MANIFEST.json`: for each copied file its path, the SHA-256 of the bridge original at copy time and its class (`identical` or `adapted` with a reason).
- **`scripts/check-bridge-parity.sh`** (replaces the stub of E6): recomputes the hash of each bridge original and of each copy; fails on any `identical` file that differs from either the manifest or the bridge; a missing sibling is a warning (exit 0), as `check-shared-drift.sh`; the acceptance mode (`PARITY_REQUIRE_SIBLING=1`) turns the warning into a failure.
- **Golden vectors** `packages/signing-cl/vectors/*.json`: 14 vectors generated from the bridge code by `scripts/generate-bridge-vectors.mjs` with seeded test keys, a fixed clock and fixed inputs; expected TED, stamp and signed document bytes.
- **Vector tests** in the package: the copy signs each vector input and compares bytes; each signed document passes the three checks of the bridge (`stamp`, `schema`, `signature`); a negative test shows a changed byte fails.
- **Key-use seam** (`src/key-use.ts`, new, not a bridge file): `createKeyHandle(loader)` and `useSigningMaterial(handle, query, fn)`. The material (certificate PEM, private key PEM, CAF) exists only inside `fn`. This answers OQ-E6-4 without changing the E6 port types (design D4).
- **Log and message hygiene**: a test proves no key, CAF or certificate password reaches the injected logger or an error message.

Not built: any instance code, the Chile plug-in (M02), key custody adapters (M06, M07), CAF administration (M04), envelope signing and dispatch (the bridge keeps them, K8). No SII network code enters the package.

## Capabilities

### New Capabilities

- `signing-library-copy`: the copied file set, the adapted file, the manifest, the dependency pins and the boundary rules.
- `signing-golden-vectors`: the vector generator, the committed vectors, the vector tests and the three-check verification.
- `signing-parity-check`: the parity script, its modes and the way a bridge change is propagated.
- `signing-key-use-seam`: the handle and scoped-use API that keeps key bytes out of every other package.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. `../DTE-SII-BRIDGE` is read only; a test fails if the script leaves any untracked or modified file in it (`git status --porcelain` empty before and after).
- New dependencies in `packages/signing-cl/package.json`, pinned to the exact versions of the bridge `package.json`: `@xmldom/xmldom 0.9.12`, `bwip-js 4.11.4`, `fast-xml-parser 5.12.1`, `iconv-lite 0.7.3`, `node-forge 1.4.3`, `xml-crypto 6.4.0` (the bridge's own list; `iconv-lite` is used by `utils/encoding.ts` and is not named in `architecture.md` D-2: finding F-1).
- Contract `dte-signing-profile` (proposed in `architecture.md`, owner dte-sii-bridge, consumer cc-suit-mfl) is verified by the script and the vectors. The 14 vectors prove internal consistency only, never SII acceptance (UNCONFIRMED).
- Tax statements: the SII profile (SHA-1, RSA-SHA1) is a statement of the bridge code and of `api-spec.yml`; no SII page was opened by this job for it (doc 3 section 7.9: "UNCONFIRMED"). Schema validation in the copy runs in the bridge's `structural` mode because the official XSDs are not vendored (`../DTE-SII-BRIDGE/src/schemas/PROVENANCE.md`); `schemaMode` is carried in every vector.

## Open questions (defaults taken, see `design.md`)

OQ-M01-1 file set beyond `architecture.md` D-2 (adds `utils/logger.ts`, `utils/config.ts` adapted, `iconv-lite`); OQ-M01-2 seeded key generation in `node-forge`; OQ-M01-3 how the generator runs bridge TypeScript without installing in the bridge; OQ-M01-4 vector count; OQ-M01-5 whether the CAF split between instances needs library support (default: none, the library signs one folio with one CAF).
