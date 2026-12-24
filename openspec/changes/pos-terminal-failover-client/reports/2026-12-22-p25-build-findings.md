# Build findings of lane p25 (par run 2, 2026-12-22)

Change `pos-terminal-failover-client`, worktree `.factory-worktrees/par/p25/CC_SUIT_POS`, branch `par/p25`, sections 0 to 4, 6 and 7 of `tasks.md` (section 5 and the terminal UI parts left open on purpose). The artifacts were edited first (CLAUDE.md section 7); each difference below is now in `design.md`, a `spec.md` or `tasks.md`.

| # | Finding | Where the artifact changed |
|---|---|---|
| 1 | The vendored `RegisterDeviceRequest.code` pattern is `XXXX-XXXX-XXXX` (hyphenated, alphabet without `I L O 0 1`). The spec said the body code is `ABCD1234EFGH`. The code is normalised to 12 characters and sent hyphenated. | `design.md` D6, `specs/device-registration-and-lease/spec.md` (Code normalisation), `tasks.md` 3.1 |
| 2 | D3 item 2 wrote `SIGN_RESENT_IN_DOUBT` when "the target is not the first candidate". A definite failover (`LEASE_EXHAUSTED`) would then write a resend event for one document and break the matrix property "one document and no S2 fault has no resend event". The event is written when `inDoubt` was true. | `design.md` D3 item 2 |
| 3 | The P24 client had only the three-attempt `consult`; D4's 17,000 ms bound needs a single attempt on the other instances. `FiscalClient.consultOnce` was added (additive; P24's tests stay green). | `design.md` D4 |
| 4 | "Two instances signed" could not hold with "Signed on the primary: other instances not asked". A `signed` from the instance asked first is returned at once; a pair is detected when the first instance did not answer `signed`. | `design.md` D4, `specs/in-doubt-resolution/spec.md` (Two instances signed) |
| 5 | `FetchedDocument` has no `portVersion`; the synthetic response of a fetch uses the constant `FETCHED_PORT_VERSION` `"1.0.0"` and `nonFiscal: false`. | `design.md` D5 |
| 6 | The registration summary needs `terminalId` (the renewal URL carries it). | `design.md` D6 |
| 6b | Error mapping of the registration: `VALIDATION_FAILED` reads as an invalid code, other 4xx are definite refusals, a renewal `404` flags the target (found by review; tests added). | `design.md` D6, `specs/device-registration-and-lease/spec.md` |
| 7 | The anti-flapping property of S12 has no `sign` between the probe observations, so a probe that finds the primary down and a fallback ready also sets the sticky state; a target that failed in a call (unknown outcome, consult without answer) is tried last for 30,000 ms so the resend after a lost answer does not return to the instance that just failed. | `design.md` D2 |
| 8 | The matrix path is `src/tests/matrix/` (the package tsconfig and lint cover `src`, not `tests/`; the house location of the P24 tests). | `design.md` D8, `specs/failover-fault-matrix/spec.md`, `tasks.md` 1.1, 4.1 |
| 9 | The first four matrix properties hold for a gateway that resends without consulting (a pair is then listed and flagged); a fifth property was added: a sale whose first commit stayed visible to a consult ends with exactly one document. The mutant fails it. | `design.md` D8, `specs/failover-fault-matrix/spec.md`, `tasks.md` 4.4 |
| 10 | S10 said the sale is "suspended through P08" after the tender. A tendered sale is `AWAITING_DOCUMENT`, which P08's state machine cannot suspend. The suspend and recall are tested before the first tender, where P10's preflight refuses with `NO_SIGNING_SERVICE`; a tendered sale stays awaiting its document and the retry completes it. | `design.md` D8 (S10 row), `specs/failover-fault-matrix/spec.md` (S10) |

## Differences not written into the artifacts
- `markInDoubt` rejects for a missing or answered entry; the gateway catches it and keeps the flag in memory through the suspect set, so the unknown outcome is never lost to a store error.
- A failed `recordEvent` removes the event from the written set so the next pass writes it again; it never fails the call that already holds a signed answer.
- The test harness uses a synchronous SHA-256 (`node:crypto`) for P10 and the gateway: the WebCrypto default settles from a thread pool and let fake time pass while a digest was pending, which made S6 flaky (7,000 ms, 18,000 ms and 44,000 ms of fake time were seen for one sale).

## Edits of P24 files (deviation from the brief's frozen-input rule, for the orchestrator)
`packages/fiscal-client/src/client.ts` and `types.ts` gain `FiscalClient.consultOnce` (3 lines; needed by the 17,000 ms bound of design D4, recorded there); `journal-entry.ts` widens `JournalEvent.type` to `SigningEventType | 'SIGN_INSTANCE_ONLY'` (a type-only change; it could be a union local to this change if the orchestrator prefers); `index.ts` exports the new API. No P24 test changed and all pass.

## Open for the lane gate and later sessions
Section 5 (provider wiring, bundle check, hand mutations of 5.3), 1.5 (status slot rendering), 1.6 (the `recordEvent` wiring), 3.3 (`supervisor/register` screen), 8 to 11.
