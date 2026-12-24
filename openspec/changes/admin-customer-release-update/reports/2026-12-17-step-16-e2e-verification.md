# Step 16: end to end verification

## What ran (16.1, 16.2)

`frontend/e2e/release-update.spec.ts`, Playwright with chromium, against the real console (`ng serve`, port 4201), the real sign-in and
the real local backend (`ADAPTERS=local`), with the seed of `npm run e2e:seed` (release folder, manifest, pin of `release-demo`).
The local stage has no worker: the test sets the state of the update in the database, as the curl check does, and the panel shows it.

| Test | Result |
| --- | --- |
| a sales user sees the versions (web c1, latest c2, maestra up to date) and no action | passed |
| support reviews and confirms a web update; preview lists web and the 3 steps; **axe: no violations** in the panel; the request carries `expected_target_release`; the update shows `pending`; history has one row; the database holds one `pending` update | passed |
| a second update is refused while one is open (`UPDATE_IN_PROGRESS` message on screen, one row in the database) | passed |
| a failed update shows the failed step with its code, the mixed-versions note, retry and the way back; retry puts it to `pending`; the way back previews `{ units: { web: 'c1' } }` and sets web to a specific version | passed |
| the history lists the update with `ben@vendor.example` and the unit, to a read only user with no action | passed |

5 tests passed (16 s). The first attempt failed in one test because the test reloaded the page, which drops the in-memory session; the
test now waits for the panel's own polling (every 5 s) to see the update fail.

## Not done

- 16.3 and 16.4 as written ask for a walk with Playwright MCP and a snapshot of each state. That was not done. The same states are
  asserted by the spec above and by the component specs (`release.panel.spec.ts`, 29 tests: stale preview shows the new preview,
  double click sends one request, nothing to update, polling stops on terminal state and on destroy, retry, way back, a user who may
  only read has no actions; `tenant-detail.page.spec.ts`: no panel for a tenant that is not active). No screenshots were taken.

## Restore (16.5)

Servers stopped, database reset, `backend/.local` and the Playwright output removed; all counts are zero again.
