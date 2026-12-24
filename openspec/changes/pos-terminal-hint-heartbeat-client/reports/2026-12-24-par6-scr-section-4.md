# Section 4 report - terminal feature `fleet-heartbeat` (lane scr, run 6, 2026-12-24)

Worktree `.factory-worktrees/par6/scr/CC_SUIT_POS`, branch `par6/scr`, base `19e76d6`. No MFL dependency (signing level is the constant `N0`).

## Tests (0 skipped)

| File | Tests | Covers |
|---|---|---|
| `connectivity.service.spec.ts` | 4 | signals of state, update flag and last contact; equal snapshots; S3 or S5 after a stop |
| `http-adapters.spec.ts` | 8 | fetch adapter deadline of 30,000 ms by `signal`, caller abort; native adapter shape; socket adapter (URL unchanged, subprotocols as given) |
| `fleet-adapters.spec.ts` | 5 | `appliedCursor()` reads `appliedSeq` and gives null for a null state; event log appends `chained: false`; access token adapter |
| `fleet-heartbeat.providers.spec.ts` | 11 | start after the identity, once per identity, stop on revocation (S3), stop on destroy with no timer, `POLL_BUDGET_EXCEEDED` gives the config error, LAN fetch built from `DEVICE_AUTH`, slot members, socket URL |
| `connectivity-chip.component.spec.ts` | 7 | six states with distinct es-CL texts and icons, English keys, announcement on change only, badge, last contact text, no click action and no focus, config error |

`npm run terminal:test`: 65 files, 616 tests, all passed (this change owns 35). `check:i18n` consistent (10 `fleet` keys in both files, a temporary copy missing `fleet.state.S3` fails naming it). Build and bundle checks as in the report of `pos-terminal-sync-up` section 10: no Ajv in the bundle.

## Differences and open scenarios

In `design.md` ("Build differences of the screen lane", before D8). Open by dependency: 4.7 and 8.1, 8.3 (no Playwright dependency or configuration, see the report of `pos-terminal-sync-up`) and the axe and contrast scenarios of 4.4 (no axe package installed). 9.3 stays open until the orchestrator confirms the design edit touches no frozen contract: it does not.
