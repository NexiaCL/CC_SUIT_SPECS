## Context

`ClockPort` has `nowIso()` and `monotonicMs()` (never decreases). `packages/device-ports/adapters/` is reserved for hardware adapters gated on Q7 (a test enforces that it holds only a README), so the clock, which needs no hardware, lives in `src/real/`.

## Decisions

- D1: `createSystemClock(sources?)` returns a `ClockPort`. `nowIso` is `new Date(now()).toISOString()` from `Date.now`. `monotonicMs` uses `performance.now()` when `globalThis.performance` exists; otherwise it falls back to `Date.now() - start` clamped to never decrease (the last returned value is the floor). Both sources are injectable so tests are deterministic. `performance` is read through `globalThis` so the package needs no DOM or Node types.
- D2: Exported from the root of `@cc-suit/device-ports` (like `jwkThumbprint`, a real function already there), so no path mapping changes. The clock contract suite needs `advance()`, which a real clock cannot offer, so the tests assert the same properties directly with injected time sources.
- D3: The binding is the smallest edit of `core/ports.providers.ts` (one line and one import), because no feature owns `CLOCK_PORT` and a feature override would hide the default from every other consumer. The file header says "no lane edits this file"; this change is the named exception.
- D4: `core/ports.spec.ts` expects every token to be a fake. The clock is excluded from that check explicitly and asserted to be non-fake.

## Risks

A real clock makes tests that rely on the default binding time-dependent; each such test must inject a `FakeClock` (listed in the report).
