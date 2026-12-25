## 0. Create Feature Branch

- [x] 0.1 Work on branch `par8/clk` of `CC_SUIT_POS` (worktree `.factory-worktrees/par8/clk`), from `par8/ft`; never push

## 1. Real clock adapter (design D1, D2)

- [x] 1.1 Tests first: `packages/device-ports/src/real/clock.test.ts` (moves, monotonic, ISO parses, fallback without `performance`; `runClockContract` needs `advance` so it does not apply)
- [x] 1.2 Implement `createSystemClock` and its export from the package root

## 2. Terminal binding (design D3, D4)

- [x] 2.1 Tests first: `core/ports.spec.ts` asserts `CLOCK_PORT` is not a fake and the other nine still are
- [x] 2.2 Bind `CLOCK_PORT` to the system clock; fix by explicit injection any test that relied on the fake default

## 3. Regression (specs of this change)

- [x] 3.1 Fixture trimmed from the QA snapshot and the end-to-end scan test in `features/checkout`
- [x] 3.2 Report the other `new FakeClock` and hard-coded 2026-01-01 in non-test code, and the other fake ports with what the user sees

## 4. Review and Update Existing Unit Tests (MANDATORY)

- [x] 4.1 Run the terminal and device-ports tests; fix tests that depended on the fake default clock

## 5. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 5.1 Run `npm run terminal:test`, device-ports tests, typecheck, lint, `terminal:build`, `check:i18n`, `verify:fast`; write `reports/YYYY-MM-DD-step-5-unit-test-and-state-verification.md`; no database is involved, state is the working tree

## 6. Manual Endpoint Testing with curl (N/A with reason)

- [x] 6.1 Record N/A in the report: no endpoint or server is added

## 7. E2E Testing with Playwright MCP (N/A with reason)

- [x] 7.1 Record in the report: a real-browser run needs the user's enrolment code and operator PIN; the regression is covered by the end-to-end service test

## 8. Update Technical Documentation (MANDATORY)

- [x] 8.1 Update the header of `core/ports.providers.ts` and the README of `packages/device-ports`
