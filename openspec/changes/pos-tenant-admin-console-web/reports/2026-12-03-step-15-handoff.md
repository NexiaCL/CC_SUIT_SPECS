# Step 15: handoff (pos-tenant-admin-console-web)

## Documentation
Updated in `CC_SUIT_TENANT_ADMIN`: `CLAUDE.md` (the console in `web/`, its rules, the PIN rule, canonical `core/`), `docs/dev-environment.md` (how to run the console and the E2E), `docs/api.md` (fleet detail lists no retired terminal, history shape), `web/README.md`, `tests/scaffold/no-angular.test.ts` and `tests/scaffold/claude-md.test.ts` (Angular allowed only under `web/`). Task 15.4: `pos-tenant-admin-store-registry` and `pos-tenant-admin-terminal-registry` are not edited; their UI step is delivered here. `openspec validate pos-tenant-admin-console-web --strict`: valid.

## Backend gaps found
None blocking. Documentation only: see step 13. The API has no "who am I" call, no plan-limit read and no idempotency key (OQ-TC3, TC4, TC5), as the design expected.

## Open questions and the defaults used
OQ-TC1 fleet routes were on `main`, group 8 applied. OQ-TC2 typed alias, remembered in `localStorage`. OQ-TC3 claims read from the token for display. OQ-TC4 limit learnt from the 409 message. OQ-TC5 no auto-retry of a POST, "unknown result" message. OQ-TC6 `es-CL` copy is a working draft, needs a native review. OQ-TC7 label "Versiones de precio", "N atrás". OQ-TC8 three apps. OQ-W1 copy plus `core-manifest.sha256`; the sibling consoles do not exist yet, so the cross-repo drift check only warns. OQ-W2 three apps. OQ-W3 Tailwind defaults plus a token block in `styles.css`. OQ-W4 `docs/frontend-standards.md` not touched. OQ-W5 budget 500 kB transferred, actual 100 kB. OQ-W6 refresh token in `sessionStorage`.

## Deviations and decisions
- Angular CLI 21.2.31 (`--zoneless`, Vitest runner), Angular 21.2.27, Tailwind 4.3.5. Vitest is pinned `~4.0.18`: 4.1.x makes npm 10.9.8 fail with `Cannot read properties of null (reading 'edgesOut')` on this machine.
- Script test of task 1.1 lives in `tests/scaffold/check-web-isolation.test.ts` (the Jest roots are `src`, `tests`, `test-support`).
- The design asks for a design-token contrast test; axe checks contrast instead.
- Fleet panel uses cards (no table) so a 768 px page never scrolls sideways.
- `web/package-lock.json` is added with `git add -f` because a global ignore rule hides lockfiles on this machine.
- The K9 driver is compiled on demand by `tsc` into `.local/k9-driver` (git-ignored); it is not part of the build.
- Pattern detection: the rename dialog of stores and terminals is one shared component (`shared/ui/rename-dialog.component.ts`); the list, load-more and error blocks of the stores, terminals and settings pages still repeat a similar pattern and are candidates for a shared list component.
- Edits outside `reports/` and tasks ticks in this change: design D8 (build adaptation paragraph).
