## Why

The web terminal binds `CLOCK_PORT` to `FakeClock`, which starts at 2026-01-01T00:00:00Z and never moves. Pricing uses `clock.nowIso()`, so a price list valid from 2026-12-01 is not in force and every scan fails with `PRICE_UNAVAILABLE`. The same frozen clock also stamps sales, till movements, receipts, leases, token expiry and sync times (diagnosed on 2026-12-24 against the QA data of tenant dealer).

## What Changes

- Add a real `ClockPort` adapter (`createSystemClock`) to `packages/device-ports` under `src/real/`, with no Node-only and no DOM import.
- Bind it as the default of `CLOCK_PORT` in `apps/terminal/src/app/core/ports.providers.ts`. `FakeClock` stays for tests, which inject it explicitly.
- Add a regression test in `features/checkout`: a QA-shaped snapshot prices 2900 with the real clock and fails with `PRICE_UNAVAILABLE` under a fake clock at 2026-01-01.

Out of scope: every other port stays a fake (listed in the report).

## Capabilities

### New Capabilities
- `terminal-real-clock`: the terminal's default clock is the system clock.

### Modified Capabilities
None.

## Impact

`packages/device-ports/src/real/`, `apps/terminal/src/app/core/ports.providers.ts` and its specs. No contract, API or dependency change.
