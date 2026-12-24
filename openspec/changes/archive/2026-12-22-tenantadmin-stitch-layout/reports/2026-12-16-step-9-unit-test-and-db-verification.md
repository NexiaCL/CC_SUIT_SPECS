# Step 9 - unit tests and database verification

Change `tenantadmin-stitch-layout`, branch `feature/tenantadmin-stitch-layout`, 2026-12-16.

## Database statement

The change touches no database, API or migration. It edits Angular templates, shared UI components, design tokens,
i18n catalogues and scripts. The local database (`npm run db:up` and `npm run db:migrate` in
`CC_SUIT_TENANT_ADMIN/backend`, container `tadmin-feature-tenantadmin-stitch-layout-db-1`, database
`cc_tenant_admin`) was created for this branch; the stack of the previous branch was stopped (not removed) because it
held the same host port 55434.

| Table | Rows before | Rows after |
|---|---|---|
| `store` | 0 | 0 |
| `terminal` | 0 | 0 |

Counts taken with `psql -U postgres -d cc_tenant_admin` before and after the runs below; nothing to restore.

## Commands and results

| Command (Node 22) | Result |
|---|---|
| `npx ng test --no-watch --include=<shared/ui, shell, stores, terminals, fleet, auth, core/config>` | all pass |
| `npm run verify` in `frontend/` (run twice) | exit 0 both times: lint (eslint + tsc e2e), 36 test files, 316 tests, build, `check:build` |
| `npm run check:i18n` | catalogues and templates consistent; source guards clean |
| `node --test scripts/*.test.mjs` in `frontend/` | 47 pass, 0 fail |
| `node --test docs/design/design-tokens.test.mjs` in `CC_SUIT_SPECS` | 8 pass, 0 fail |
| `node scripts/check-design-tokens.mjs` | ok |
| `node scripts/check-core-drift.mjs --write` | manifest regenerated (shared/ui and core changed) |

Runtime of the unit suite in `verify`: 10.4 s (tests 14.6 s summed over files).

## Bundle

| | gzip (initial) |
|---|---|
| Baseline (task 0.2) | 99.5 kB |
| After tokens and Inter (group 1) | 100.1 kB |
| After groups 2 to 7 | 108.7 kB |
| Budget | 500 kB |

The growth over the baseline (9.2 kB) is the icon registry (31 inline paths), the new components and the extra
utility classes. Inter is a separate font file, not part of the initial bundle.

## Unit tests

Before the change 250 unit tests passed; now 316 (36 files). New or rewritten specs: icon, badge, button,
filter-group, alert, text-field, dialog, toast, theme service, sidebar, shell, stores (list, detail, create),
terminals section, fleet dashboard and settings, sign-in, accept-invitation, config error page; scripts: design
tokens registration and the `ICON_FONT` / `EXTERNAL_FONT` source rules.

## Honest notes

- `ThemeService.cycle()` and `next` were written together with their tests, without a separate red run.
- Visual comparison with Stitch and the e2e run are later steps (11.x); nothing here was looked at in a browser.
