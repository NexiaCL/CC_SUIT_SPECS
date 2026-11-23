# Escalation — 001-dte-sii-bridge-typescript

Stage: `needs-human`. Round 2 of 2 (`defaults.maxReviewRounds`), so the orchestrator stopped rather
than resuming the builder a third time. **Worktrees are kept** for inspection:
`/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`
(branch `factory/001-dte-sii-bridge-typescript`, 13 commits, nothing merged).

| Review | Verdict |
|---|---|
| code (`ecc:typescript-reviewer`) | CHANGES — 6 high, several medium |
| domain (`dte-bridge-agent`) | CHANGES — 1 demonstrated blocker, 11 further findings |
| security (`factory-security-reviewer`) | CHANGES — 3 deploy blockers, 4 medium |
| ux | PASS (n/a, no frontend repo in scope) |

## The one that decides everything

**Domain F-1 — every signed document fails verification once it is inside its envelope.** The
envelope root declares `xmlns:xsi`; the document was signed before insertion, without that
declaration in scope. Under inclusive canonicalisation the in-scope namespace declarations of
ancestors are part of the signed octets, so the signature breaks on insertion. The reviewer's probe
printed `outer true`, `inner-in-envelope false`, and `inner with xsi ns removed from envelope root
true`.

The legacy Java pre-declares `xmlns:xsi` **before** signing for exactly this reason:
`DTE-SERVERLESS-JAVA/dte-sls-create-dte/src/main/java/cl/catena/dte/util/BoletaUtil.java:74` and
`:144`, and `DocumentoUtil.java:75-76`.

The existing envelope test cannot see it: it extracts the inner document and verifies it standalone.

Unverified against the SII, but the expectation is that **every submission would be rejected**. This
is the failure mode the golden-fixture strategy existed to catch, and it was caught by reading the
Java instead, because the fixtures could not be captured (U-1).

## Why QA passed and the reviewers did not

QA verified the specification: 43 requirements, 107 scenarios, nine round-1 defects fixed and
re-attacked. The reviewers attacked what the specification does not say. Both passes were necessary;
neither was redundant.

Three findings exist only because the test fixtures are synthetic:

- **F-1** above — the envelope test verifies the document standalone.
- **Code H1** — a CAF containing newlines fails verification, because the CAF is signed as supplied
  while `cleanTedWhitespace` strips whitespace before the stamp is re-verified
  (`src/services/ted-barcode.service.ts:33,44`). The fixture CAF is built by joining strings with no
  whitespace (`tests/helpers/caf.ts:57-68`); real SII CAF downloads are indented.
- **Domain F-2** — boletas are built with DTE shapes (`TasaIVA` present, `Totales` ordered as for a
  DTE). Unconfirmed, because the official XSDs are not vendored (U-5).

## Decision required

1. **Authorise a remediation round** (the recommendation). Every finding is fixable in the existing
   worktree, and the alternative is a manual review of 12,792 lines. Suggested order: F-1, code H1,
   code H3 (`environment` absent from the folio ledger key), security B-1 and B-2, code H2/H4/H6,
   domain F-2 to F-4, then the rest. `/factory rework 001-dte-sii-bridge-typescript <note>`.
2. **Review manually** and merge as is with the findings recorded as debt — not advisable while F-1
   stands, since the service would reject every document at the SII.
3. **Abandon** and reconsider the approach.

## Independent of the decision

- `package-lock.json` is untracked because `~/.gitignore_global:4` excludes it globally, while
  `buildspec.yml` runs `npm ci`, which fails without a lockfile (security B-3). This affects every
  Node repository on this machine, not just this job.
- Nothing has been merged. `DTE-SII-BRIDGE` is still at `254854c`; the legacy Java repos are
  unmodified.
