# Screens report - operator login (lane scr, run 6, 2026-12-24)

Worktree `.factory-worktrees/par6/scr/CC_SUIT_POS`, branch `par6/scr`, base `19e76d6`. The page, the dialog and the providers were built in an earlier lane (tasks 5.1 to 5.5); this run adds the README and the build check.

## Task 5.6: build and bundle

`npm run terminal:build` ends ok and `npm run check:terminal-build` prints "ok (policy present, no cost markers, no conformance mutants)": no cost module and no test-signer text in the bundle. The vendored `@noble/hashes` code is the lazy chunk `scrypt` (13.97 kB raw, 4.85 kB transfer), loaded by the login page chunk; `operator-login-page-component` is 13.32 kB raw (3.73 kB) and `approval-dialog-component` 7.65 kB (2.65 kB). The size delta against a build without the whole P06 feature cannot be measured on this base because P06 is already in it; the figures above are the P06 additions. The initial bundle is 607.16 kB raw, 56.64 kB above the base because of the sync and fleet providers of this run (500 kB budget warning existed before).

## Task 11.1

`apps/terminal/src/app/features/operator-login/README.md` written: tokens, lockout numbers (placeholders), approval flow, how P07 and P08 use the contracts, the stated limit on offline PIN guessing.

## Task 10 (Playwright)

Scenarios to list for P23 (names from the specs): keyboard-only sign-in; 120 operators shows 50 and a count; lock countdown; expired snapshot; PIN cleared after a failure; approval dialog keyboard walk with Escape. The spec files are not written: `apps/terminal/e2e/` is outside the owned paths of L9, and the repository has no Playwright dependency or configuration. Traces must not hold credentials: the PIN and the credential are never typed into a recorded step (use the fake enrolment).

## Notes for other lanes (11.2)

`APPROVAL_GRANTED` is an uploaded `AUDIT_EVENT` with payload `{approvalId, permission, approverId, requesterId, scope, context, saleId, amount?, percent?}` (P19 reads it for the offline-approval list). `APPROVAL_REFUSED` is a plain event log entry with the reason code, not uploaded (P20 reads only the uploaded `AUDIT_EVENT` body).
