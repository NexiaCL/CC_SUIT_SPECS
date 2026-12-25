# Handoff par8 clk (2026-12-24)

- Worktree `.factory-worktrees/par8/clk/CC_SUIT_POS`, branch `par8/clk`, commit `ee43105` (on `ebe4bbc`). Not pushed.
- Change `pos-terminal-real-clock-binding` (specs repo, validated `--strict`, all tasks ticked, report in `reports/`). Uncommitted in the specs repo.
- Done: `createSystemClock` in `packages/device-ports/src/real/clock.ts`, exported from the package root (not a `/real` entry: no path-mapping edits; `runClockContract` needs `advance`, so the tests assert the properties with injected sources). `CLOCK_PORT` bound to it with the smallest edit of `core/ports.providers.ts` (the file says no lane edits it; no feature owns the clock, so an override would hide it from other consumers). `FakeClock` untouched.
- Regression: `checkout.service.real-clock.spec.ts` with the QA records unchanged in `testing/qa-snapshot.fixture.ts`: 2900 with the system clock at 2026-12-24, `PRICE_UNAVAILABLE` under a fake clock at 2026-01-01.
- Tests fixed by explicit injection: none (no test relied on the fake default). `core/ports.spec.ts` now expects the clock not to be a fake.
- Gate: device-ports jest 117 passed; `terminal:test` 830 passed (96 files); typecheck, lint (0 errors), `terminal:build`, `check:i18n` pass; `verify:fast` only known reds `workspaces` and `shared-files`. `check-lane-ownership` not run (no ownership lane in the brief).
- Other `FakeClock` or fixed dates in non-test code: only the test helper `operator-login.testing.ts`.
- Other fake ports and what the user sees: printer (nothing prints), drawer (never opens), scanner (type the code), scale (a weighing without label weight times out), payment terminal (external card payment throws INJECTED_FAULT; cash works), key store, store encryption and local store (in memory: reload goes back to enrolment), secure random (WebCrypto, not a seeded fake). Details in the report.
- Glossary `build.py` ran (38 changes); not published.
- Left: browser run needs the user's enrolment code and PIN; the user should confirm a scan prices in the dealer tenant.
