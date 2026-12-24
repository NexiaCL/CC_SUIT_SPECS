APPROVE

Scope of approval: merge `factory/001-dte-sii-bridge-typescript` into `main` of DTE-SII-BRIDGE as "implementation complete, SII-unverified" (spec 2.9, rule 4). It is not "SII-ready", and it authorises no deployment, no per-type cutover and no platform wiring.

## Basis

- QA round 5 is PASS. After the Defect 1 fix (`7b69882`), `tsc --noEmit` exits 0 and Jest passes 45 suites, 1072 tests, 0 failed, 10 todo. The orchestrator re-ran both. The spec-scenario mapping covers 118 of 118 scenarios.
- Round-5 code, domain, security and UX reviews are all PASS. No blocker or high finding is open. The domain reviewer could not re-run Jest (120 s tool timeout) and relied on QA and on the orchestrator's re-run.
- The earlier blockers are closed and re-attacked by mutation: envelope signature broken by `xmlns:xsi` (F-1), CAF whitespace (H1), the folio ledger, the write-ahead marker, the token-less answer that burned a folio (B-1), upload STATUS 5/9 (N-2), receiver copy dispatch (N-5), and no `failed` result on the last delivery (Defect 1).
- Nothing is deployed and `main` holds only `README.md` and `.gitignore`. Merging adds code and changes no running system. The legacy Java services are unmodified.
- The job passed `maxReviewRounds=2` with user authorisation (rounds 3 to 5).
- Every SII-dependent criterion (U-1 to U-11) is declared `UNVERIFIED` with a reason, as the spec requires. None is reported as PASS.

## Conditions on the merge

1. The merge message, the README and `CLAUDE.md` must say "SII-unverified" and must not say "SII-ready". The orchestrator writes the platform reports for the U-items (golden-fixture capture lists all seven types as `NOT CAPTURED`).
2. `package-lock.json` must be tracked on the branch. `~/.gitignore_global:4` excludes it, and `buildspec.yml` runs `npm ci`. Check `git ls-files package-lock.json` before merging. If the lockfile is missing, add it with `git add -f`. This was security B-3 in the escalation, and I could not confirm in the files I read that it was fixed.
3. Merge no-fast-forward or squash, so the 15+ commit history stays reviewable. Do not delete the worktree until the merge is confirmed.

## Open human decisions (none blocks this merge, all block production)

| Item | What is open | Needed before |
|---|---|---|
| F-4.5 retired-folio rule | Whether a folio that the SII rejects stays retired in the ledger or can be released and reused. The current behaviour retires it, which is the safe default because the SII may have taken the file. | Any certification run that submits real folios. The Java comparison and the SII's own rules decide. |
| CAF `FA` expiry (U-10) | The bridge does not check the CAF authorisation date. The SII rejects an expired CAF, so the cost is a burned folio, not a compromise. Whether the `FRMA` covers the indented or the compact `DA` is also unknown. | The first run with a real CAF. Decide whether to enforce `FA` locally. |
| U-10 numbering and CAF authenticity | The bridge cannot verify the CAF signature without the SII public key. | Certification. |
| Security H-1 (TED not checked in `signEnvelope`) | Deferred by the security reviewer. The caller is SigV4-authenticated and the worst case is a burned folio and an SII rejection. | The wiring change. Revisit if `signEnvelope` is ever exposed to a wider set of principals. |

## Follow-ups (non-blocking, ordered)

1. Run the token spike (U-4) first when certification access arrives, before any byte-parity work (U-1). Record the raw answers for a stale token and for STATUS 5 and 9 (U-6). The marker-clearing on 401/403/5/9 depends on them. After the run, compare `getDocumentRegistryInfo` for the folio.
2. Obtain the official XSDs (U-5, U-11), including the boleta `IdDoc` order, and run `validateDocument` against them. Capture golden fixtures for the seven types (U-1, U-2).
3. Deploy to a stage (U-8) and run the manual checks in `qa.md`: sign for all seven types on Node 22 arm64, an unsigned API request returns 403, duplicate dispatch returns `DUPLICATE_FOLIO`, kill the consumer between upload and outcome and expect `IN_DOUBT`, and a forced STATUS 9 to the retry limit produces a `failed` result. Set `callbackHostAllowlist` per stage.
4. Small code items: route the generic last-delivery path through `publishLastDeliveryFailure` (code N-1). Guard `clearAttempt` failure on the STATUS 5/9 and 401 branches (domain M-1). Add a test that pins `SiiUnavailableError` after `recordAttempt` to STATUS 9 only (security N-1). Distinguish a not-found from a failure in `callbackUrlFor`. Raise a tag-write failure to `error` with the `trackId`. Delete the stale `caf.service.ts` comments.
5. Consider a distinct error code for a permanently unauthorised certificate (domain M-3). A boleta `estado` of 5 or 9 may collide with the DTE STATUS mapping (domain M-2). Settle both with the captured upload answers.
6. For the wiring change, not this job: the folio-counter mismatch (R-10), the recovery procedure for a claimed folio (R-8 is resolved by same-`correlationId` resumption), a lifecycle policy on the archive bucket (none must be added), and the `dte-bridge-invocation` consumer registration.

## Reasoning

Every acceptance criterion that can be checked with synthetic fixtures is covered and mutation-tested. The ones that need the SII are declared UNVERIFIED, as the spec allows. No reviewer conflicts remain and no security risk is unresolved. The residual risks (STATUS table from memory, CAF expiry and authenticity, element order) are recorded with the evidence needed to close them. They can only be resolved with external access, and merging code to an undeployed `main` does not expose them.
