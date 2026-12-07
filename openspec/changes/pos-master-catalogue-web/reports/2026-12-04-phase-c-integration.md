# Phase C integration report (groups 8.5, 9, 11.1, 12.2 to 12.5, 14 to 18)

Job 025, worktree `.factory-worktrees/025-pos-master-catalogue-web/CC_SUIT_MAESTRA`, branch `factory/025-pos-master-catalogue-web`.
Starting point: merge `f7e35cff` of lanes A, C and B. Details are in the step 15, 16, 17 and 18 reports of this folder.

## What was built

- Group 9: `ProductDetailPage` (`/products/:id`), `ProductTaxPage` (`/products/:id/tax`, mounts the three tax components of lane A: a new assignment reloads the list, `PRODUCT_RETIRED` reads the product again, `[productActive]` follows the status), `ProductEditDialog`, `VariantAddDialog`, `VariantEditDialog`, `PresentationAddDialog`, `PresentationDialog` and `product-edits.ts` (patch builders, new-variant draft with V1). `PresentationFormComponent` of lane B was extended with `readOnly`, not rewritten.
- `LaneBLookups` became `CatalogueLookups`, built on `UnitsApi`, `CategoriesApi`, `AttributesApi` and `StoresApi`.
- 8.5: `provideApiTesting` records every request body of every service spec and fails the test when a quantity, factor or increment (or any value inside `attributes`) is a JSON number; `request-bodies.spec.ts` sweeps all body-carrying service calls.
- 11.1: `scripts/check-sources.mjs` scans the four list pages for `ListController` and for debounce, timers and cursors of their own.
- 12.2, 12.3, 12.5 and 12.4 enabled, plus extra specs; Playwright config: harness `node e2e/support/api-harness.mjs`, base URL 4202, shorter timeouts.

## Spec updates before code (AGENTS.md section 7)

- `specs/catalogue-session/spec.md` and `design.md` W4: tokens in memory only; "Reload keeps the session" is now "Reload asks for sign-in".
- `specs/products-variants-presentations-ui/spec.md`, "Detail": one `GET /v1/products/{id}` (it already carries variants and presentations).

## Results

- `npm --prefix web run verify`: green (lint, 79 Node tests, 61 files and 564 Vitest tests, i18n and sources checks, core drift, build, build check; initial bundle 104.1 kB gzip).
- Playwright: 21 of 21 passed (chromium).
- Root `npm run verify`: red at `check-shared-drift` exactly as on `main` (`eslint.config.mjs` against the manifest and the sibling repositories). The rest of the chain was run to the end and passed (1431 unit tests, 767 database tests).
- curl: 75 checks, 0 failures. Database back to the 15.1 baseline after steps 15, 16 and 17.

## Not done

- 17.3 and 17.4 (Playwright MCP walk-through): the tools are not available to the agent. Scripted specs cover the same scenarios.
- The identity unit was not available: E2E ran in mode `fake`.
- `check-shared-drift`: needs a decision across the three repositories.
