# Section 10 report - terminal feature `sync-status` (lane scr, run 6, 2026-12-24)

Worktree `.factory-worktrees/par6/scr/CC_SUIT_POS`, branch `par6/scr`, base `19e76d6`. No MFL dependency: the screens show the status of the upload client as built.

## Tests (Vitest through the Angular test builder, 0 skipped)

| File | Tests | Covers |
|---|---|---|
| `age-text.spec.ts` | 9 | 59 s, 60 s, 3,599 s, 3,600 s, 86,400 s, both languages |
| `sync-status.service.spec.ts` | 7 | status signal, single manual cycle, working flag, failure on BACKOFF, BLOCKED, HOLD and throw |
| `sync-status.providers.spec.ts` | 15 | started once per injector, stop on destroy and on destroy before start settles, waiting for enrolment (kick within 5.5 s), 3 valid config cases, 3 refused configs, real client gives `CONFIG` with no request, slot registration members, no `LOCAL_STORE` or `DEVICE_AUTH`, no `setItem` |
| `sync-status-slot.component.spec.ts` | 9 | four states, depth and age, age hidden under 60 s, announcement on state change only, quarantine item and link, keyboard link, isolated failure |
| `sync-status-page.component.spec.ts` | 9 | blocked page, disabled while working, failed retry, update required without button, never succeeded, cashier can read, no entry data |
| `quarantine-view.component.spec.ts` | 18 | supervisor loads, cashier / no operator / no context denied without a read, sign-out clears, every code has a text in both languages, restored-terminal wording, 230 total, no action controls, no write calls, golden export, copy and copy failure, keyboard walk, R reload, focus trap, loading, load error, empty, caption and headers |
| `sync-catalogue.spec.ts` | 6 | same 71 `sync` and 10 `fleet` keys, non-empty, same placeholders, sorted |

`npm run terminal:test`: 65 files, 616 tests, all passed. `npm run lint`: 0 errors (1 warning in `replica-status`, not this lane). `npm run typecheck` in `apps/terminal`: clean. `npm run check:i18n`: consistent. A temporary copy of the catalogues with `sync.quarantine.close` and `fleet.state.S3` removed from `en.json` fails `check-i18n --src` naming both keys (by hand, exit 1). `npm run terminal:build` and `npm run check:terminal-build`: ok; no Ajv, `receiver-http` or test-signer text in the bundle. Initial bundle 607.16 kB raw (171.12 kB transfer) against 550.52 kB (155.04 kB) at the base: +56.64 kB raw; the 500 kB budget warning already existed at the base.

## Differences and open scenarios

Differences are listed in `design.md` D12 ("Build differences of the screen lane"). Open by dependency: task 10.7 (no Playwright dependency or configuration; a spec under `src` would be compiled and run by Vitest; needs a configuration change outside lane L9) and the axe scenarios of 10.3 and 10.5 (no axe package installed; installing is not allowed). The scenario "language switch does not announce again" is covered only by the construction (the live region holds the state text and the text comes from a computed of the catalogue; no test switches language at run time). `grep cc-suit.sync-config` over `packages/sync-core/src/client` and the feature: 0 matches.
