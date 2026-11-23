# Handoff — 001-dte-sii-bridge-typescript

Written 2026-11-22. The build was interrupted by a usage limit mid-task; this note is what another
agent needs to continue without re-deriving anything.

## Where the work is

| | |
|---|---|
| Worktree (all work lives here) | `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge` |
| Branch | `factory/001-dte-sii-bridge-typescript`, 18 commits, tree clean |
| Primary repo, untouched | `/Users/adrianlogane/Desarrollo/06-ComercialCastro/DTE-SII-BRIDGE` at `254854c` |
| Base branch | `main`. **Nothing is merged.** |
| Board | `factory/board.json` — stage `build`, round 3 |

Round 3 is beyond `defaults.maxReviewRounds: 2`; the user authorised it with `/factory rework`. If
the next review round returns CHANGES, escalate to `needs-human` again rather than opening round 4
without asking.

## State of the suite, measured not assumed

`npx tsc --noEmit` → exit 0. `npx jest` → **17 failed, 739 passed, 10 todo, 766 total**, 34 suites.
The suite now takes ~36 s, past the 120 s tool timeout when combined with install, so run it in the
background.

The 17 failures split in two, and the distinction matters:

**A. Real work not yet done (6 failures)** — tests written first, implementation pending. These are
domain findings F-2 and F-10, the boleta shape:

- `boleta Totales (domain F-2.1)` — must emit `MntNeto, IVA, MntExe, MntTotal` in that order with no
  `TasaIVA`. Boletas are currently built with DTE shapes.
- `boleta IdDoc (F-2.2, F-2.5, F-2.6)` — `TipoDTE, Folio, FchEmis, FchVenc, IndServicio` as the Java
  emitted. `IndServicio` is mandatory for a boleta; the Java hardcodes 3.
- `boleta Emisor and Receptor (F-2.3)` — no `GiroRecep` or `Contacto`; the Java sent empty receiver
  elements when the payload had none.
- `boleta Referencia (F-2.4)` — only the elements the boleta reference carries.
- `line items (F-10)` — omit a zero quantity and a zero unit price, as the Java did.

Reference, read-only: `DTE-SERVERLESS-JAVA/dte-sls-create-dte/src/main/java/cl/catena/dte/dao/BoletaDteDAO.java`
(`completarBoleta`) and `src/main/resources/plantillas_xml/plantilla_boleta.xml`. **Do not invent the
BOLETA schema ordering from memory** — the official XSDs are not vendored, so XSD conformance stays
UNVERIFIED (U-5).

**B. QA assertions superseded by spec amendments (11 failures)** — the code is right, the tests
encode a rule that changed under them. Realign them; do not weaken them. Precedent: two earlier
rounds did exactly this, with the reason written into the test as a comment.

- `the folio ledger key is built from the caller-supplied emitter string as is (observation: no RUT
  normalisation)` — the key is now normalised and keyed on `environment` with no document date.
- `the claim carries no trackId` / `the trackId reaches only SNS` — the submission marker now records
  the outcome **and** the trackId on purpose (D8).
- The five `QA round 2 D-5` ordering tests — a write-ahead `attempting` tag is now written *before*
  the upload, so "the tag is written before the publish" has a third step in front of it.
- `QA AC-36: the digest is not the ISO-8859-1 digest` — **triage this one before touching either
  side.** `xmlns:xsi` is now declared before signing (F-1), so the canonical form changed and the
  test's hand-built canonicalisation may simply be incomplete. Recompute independently before
  deciding whether the test or the code is wrong.

## Findings still open, in the order the rework brief sets

Reviews: `round-2/review-code.md`, `review-domain.md`, `review-security.md`. Consolidated in
`escalation.md`. Brief: `rework-20261122T131753Z.md`.

1. Domain F-2, F-3 — boleta shape (above), plus references mandatory for types 56 and 61, DTE
   mandatory emitter/receiver fields, IVA cross-checked against the rate, integer amounts, RUT check
   digits (`src/utils/rut.ts` exists and is tested but is not wired into every path yet).
2. Security B-1 — `private: true` in `serverless.yml` only requires an API key, on an endpoint that
   accepts the certificate password and the CAF private key. Use a PRIVATE endpoint with a resource
   policy, or `aws_iam`. It also contradicts the "private route" wording already in
   `src/handlers/api.handler.ts` and `docs/api-spec.yml`.
3. Security B-2 — `callbackUrl` is only checked for `https:`. `fetch` follows redirects, so it can be
   bounced to an internal http target; no timeout, no host allowlist, and userinfo and query secrets
   are accepted and stored as S3 object metadata.
4. Code H5, H6 remainder — verify the envelope before the irreversible folio claim; full payload type
   validation at the boundary (amounts as strings, negative or fractional; `fechaEmision` unchecked
   and feeding S3 key segments; `dispatchEnvelope` takes the folio identity without tying it to the
   envelope; the CAF emitter is never compared with the document emitter; two `as never` casts).
5. Domain F-6..F-9 — upload parity with the Java (User-Agent on both token and upload, file-part
   content type, Referer, upload file name), `invalidate()` actually called on a stale token, DTE
   document ids use `F` where the Java uses `N`, CAF `RE` compared to the emitter RUT.
6. Security M-1..M-4 — SOAP XML injection through unescaped `trackId`, `rutEmisor` and `folio` in
   `src/services/status-query.service.ts:163,249`; unvalidated values feeding S3 keys; one shared IAM
   role for three functions; caller-supplied bucket and key not restricted to the permitted buckets,
   and `CERTIFICATE_BUCKET` set but never read.
7. Domain F-10 remainder, F-12, and the low hardening items at the end of the security review.

## Already closed, do not redo

- **Domain F-1** (`e61f66f`) — `xmlns:xsi` declared before signing, so a document still verifies
  inside its envelope. This was the blocker: without it the SII rejects every submission. The Java
  does the same at `BoletaUtil.java:74,144` and `DocumentoUtil.java:75-76`.
- **Code H1** (`ee663f6`) — an indented SII CAF now stamps and verifies. The fixture was
  whitespace-free, which is why 575 green tests never saw it.
- **Code H3 / domain F-4** (`bb363e0`) — the folio ledger, dedup id and in-memory key are keyed on
  `environment` plus normalised RUT, type and folio, with no document date.
- **R-1 / domain F-5** (`ac6ada0`) — write-ahead `attempting` marker, `IN_DOUBT` outcome, timeouts,
  transient-vs-permanent classification. The user chose this trade explicitly: a duplicate legal
  document is worse than a folio waiting on an operator's status query.
- **Security B-3** (`4d726e4`) — `package-lock.json` is tracked, forced past the machine's global
  gitignore (`~/.gitignore_global:4` excludes it while `buildspec.yml` runs `npm ci`).
- QA rounds 1 and 2: nine defects fixed and re-attacked, plus F-1 and E-1 from round 2.

## Things that will bite you

- **The UNVERIFIED contract is binding** (job `spec.md` §2.9, items U-1..U-9). Anything needing a real
  SII, certificate, CAF or the official XSDs is reported with the literal status `UNVERIFIED` and a
  reason naming the missing input. Never as passing, never silently skipped. A vacuously passing test
  counts as a failure. There are 10 `it.todo` entries; keep their reason strings.
- **Nothing here is evidence of SII acceptance.** Every signature verified so far was verified
  against keys generated in the test suite.
- **The capability specs are the source of truth**, not this note and not the job spec where they
  disagree: `openspec/changes/dte-sii-bridge-typescript/specs/*/spec.md`, 44 requirements and 110
  scenarios, with the decisions in `design.md` D1..D12. Three spec defects were found and fixed
  during the build (AC-36's digest wording, the certificate password contradiction, `DUPLICATE_FOLIO`
  being unimplementable with FIFO dedup) — if something looks unimplementable, say so rather than
  coding around it.
- **Commit often.** This job was interrupted by usage limits five times, four of them on uncommitted
  work.
- Do not modify the legacy Java repos. They are read-only references and they contain committed
  credentials and a real person's name and RUT in `plantillas_xml/*.xml` — none of it may reach
  source or fixtures.

## How to resume

The builder agent for this job still holds its context; resuming it is cheaper than a cold start.
Otherwise: read `rework-20261122T131753Z.md`, then the three round-2 reviews, then work the order
above. When the 17 failures are green, rerun QA (`factory-qa`) and then the full four-reviewer round
into `round-4/`.
