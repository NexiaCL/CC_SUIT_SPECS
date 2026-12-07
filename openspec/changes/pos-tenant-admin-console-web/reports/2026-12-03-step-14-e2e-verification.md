# Step 14: E2E verification (pos-tenant-admin-console-web)

Date 2026-12-03. Stack: Chromium (Playwright 1.65), the production build served on 4200 with a `config.json` refreshing every 10 s, the real backend harness on 3200 over the Dockerized PostgreSQL (`job021-tadmin`), a local fake issuer on 3100 (signs K2-shaped tokens with this unit's dev key). The fleet spec runs the K9 HTTP driver (`test-support/k9-http`) against the real ingestion. `CC_SUIT_ADMIN` was not started (see adaptation in design D8).

## Result of the final run (`npm run e2e`, which resets and seeds the database first)
`21 passed (2.2m)`, 0 failed, 0 skipped, 1 worker, Chromium only. HTML report: `web/playwright-report/` (git-ignored). Specs and scenarios:

| Spec | Scenarios executed |
|---|---|
| `main-flow` | sign in through the form; create store E2E1 (list shows it Active); duplicate code shows the visible conflict beside the field; rename; create terminal and read the PIN (shape `^\d{4} \d{3} \d{3}$`, clipboard holds `^\d{10}$` equal to it, never logged); Escape keeps the PIN dialog open; the labelled button closes it and the page no longer holds the PIN; reissue gives a different PIN; retire; close store (confirmation says 0 active terminals, Add terminal then disabled with the reason); the list shows Closed; the API (sign-in as the same user, list) agrees: status `closed`, renamed name, terminal `retired` |
| `errors` | wrong password (one message, alias and email kept, password cleared, alias focused); suspended tenant message; tenant with limits 1/1: empty state, store limit message with "Límite: 1", terminal limit message with "Límite: 1"; stale version (another change through the API) shows "changed by someone else", keeps the unsent text, Reload shows the other change; read-only user sees data and no write control; unreachable server (route abort) shows the network message and Retry recovers |
| `session` | expired access token: exactly one `/auth/refresh` and the list loads; refresh refused: sign-in with "Tu sesión expiró" and `returnUrl`; sign-out clears the refresh token, Back shows sign-in and no table; deep link `/fleet/settings` returns after sign-in |
| `a11y` | axe (wcag2a, wcag2aa, wcag21a, wcag21aa) with no serious or critical violation on sign-in, stores, store detail, the create dialog, the PIN dialog and the empty fleet page; distinct page titles; the skip link is first in tab order and moves focus to `main` |
| `fleet` | 4 stores, 8 terminals, 1 branch server, driven by the simulator: F01 green, F02 amber (terminal at N1, two feed versions behind, one silent terminal), F03 red (all silent, `STORE_DARK`), F04 grey with the "no terminal enrolled" hint and a link. Opening F02 with Enter shows the silent terminal "Sin conexión", the `N1` badge with its tooltip on focus and "2 atrás". Axe clean with the panel open. At 768 px the page has no horizontal overflow. After the simulator resumes, F03 turns Operativa and T-02 En línea within 45 s (refresh 10 s, offline threshold 20 s, M=1). Hidden tab: no list request in 25 s, one request at once on return. Failed refresh keeps the data labelled "Datos antiguos" and Retry recovers. Settings: 15 s is refused with the API validation beside the field (typed value kept), 20 s saves |
| `zz-resilience` | the backend process is really stopped (`SIGTERM`): the dashboard keeps the data labelled old with the network message; a new process is started and Retry recovers |

Findings fixed during the run: accessible names of buttons did not contain their visible text (axe `label-content-name-mismatch`) on the terminal Reissue button and on the fleet row buttons; a fleet request that hangs (stopped server keeping sockets) froze the refresh, so list and panel requests now time out after 15 s (`toApiError` maps the timeout to the network message). Two unmocked calls in terminal specs raised unhandled errors; fixed.

## Not done as written
- 14.1: `CC_SUIT_ADMIN` was not started; the fake issuer replaced it (brief of this job, recorded in design D8).
- 14.3 (Playwright MCP walk-through): blocked, the Playwright MCP tools (`browser_navigate`, `browser_snapshot`, ...) are not available to this agent. The same flows are covered by the scripted specs above, including empty, loading, error (duplicate code) and disabled-button states.
- 14.4: wrong password, limit reached, stale version, session expiry and offline with recovery were executed as Playwright specs (not by hand through MCP). Session expiry used the issuer's control endpoint (an already expired token) and a 401 route, not a 15-minute wait.
- 14.5: 1280 px is the default viewport and 768 px is asserted; the hidden-tab pause, the failed refresh and the real backend stop and restart are specs. Observation by MCP was not possible.
- A screenshot or trace is off in the specs that show a PIN (`main-flow`, `a11y`, `errors`).

## Persistence (14.6)
`main-flow` reads the store and its terminal back through the API after the UI flow and compares status, name and terminal status. The curl run (step 13) compared every live shape with the models.

## Restore (14.7)
`npm run e2e:teardown` ran after the last run: database reset, `e2e/.auth` and the site copy removed, no server or driver process left; row counts equal the baseline of step 12.
