# Step 18 Report - Backend gaps and open questions

- Date: 2026-12-04
- Change: pos-master-catalogue-web
- Agent: cc-frontend-agent (job 025, phase C)

## Documentation updated (18.1 to 18.4)

- 18.1 `CC_SUIT_MAESTRA/docs/dev-environment.md`: new section "The catalogue console (`web/`)" (run, port 4202, `config.json`, session in memory, issuer modes, seed, API harness, the E2E commands, tenant-wide variant and presentation codes). `web/README.md` got the list of the four Playwright specs.
- 18.2 `CC_SUIT_MAESTRA/CLAUDE.md`: section "Web console (`web/`)" (the folder exists, alias `@cc-suit/pos-domain`, the library is never edited for the UI, decimals only as strings, `check:web-isolation` is part of the root `verify`, `core/` and `shared/ui/` drift check, tokens in memory) and two lines in "Must not do".
- 18.3 `docs/catalogue-rules.md`: section "Where the console shows each rule" for V1 to V5 and V11.
- 18.4 `openapi/master.v1.yaml` and `docs`: **no change**. The curl run (step 16, task 16.7) found no difference between the document and the live behaviour. The only difference found was in the console's own `Store` model, which was fixed there.

## Backend gaps found

| # | Gap | Effect on the console | Proposed owner |
| --- | --- | --- | --- |
| 1 | OQ-CW1, `tenant_admin` had no catalogue permission | Resolved by task 3.0 (`src/auth/permissions.ts` maps `tenant_admin` to `catalogue:read` and `catalogue:write` only). Checked live: the `admin` token lists products (200) and creates a category (201); `cashier` gets 403 `FORBIDDEN`; the E2E session spec covers both. | done in this change |
| 2 | OQ-CW2, no endpoint lists tax categories or countries | The tax form takes the country from the distinct `countryCode` of `GET /v1/stores`, falls back to a typed code when there are no stores, and takes the category as typed text (the server answers `TAX_CATEGORY_NOT_FOUND` and `COUNTRY_NOT_FOUND`). | `pos-master-tax` follow-up: `GET /v1/tax-categories?country=` |
| 3 | A presentation created without `canSell` is not sellable, so `isDefaultSale: true` alone answers 422 `DEFAULT_SALE_NOT_SELLABLE` | The console always sends the four flags. A direct API client must too. Worth a line in `openapi/master.v1.yaml` (default of `canSell`). | `CC_SUIT_MAESTRA` docs |
| 4 | Variant and presentation codes are unique across the tenant, not per product (`CODE_CONFLICT` for `DEF` on a second product) | The console shows the generic conflict text on the code field. The rule is in `docs/catalogue-rules.md` ("tenant code uniqueness"); the spec text of the console should say it for variants and presentations. | specs of `pos-master-catalog-core` |
| 5 | `POST /v1/products/{id}/variants` needs variation axes (`NO_VARIATION_AXES`) and a value for each | The add-variant dialog shows the server message; the attribute editor lists the axes of the variant level. | none |
| 6 | The CORS preflight allows `PUT` and no route uses it | None. | `pos-serverless-v3-alignment` |
| 7 | `GET /v1/products/{id}` omits `taxAssignments`, `POST /v1/products` returns them when sent | The console reads `GET .../tax-assignments`. | none |
| 8 | `scripts/check-shared-drift.sh` is red on `main`: `eslint.config.mjs` (sha256 `e7321929…`) differs from the manifest and from `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN` (`0edbae7a…`) | The root `verify` stops there. This change did not touch the file or the manifest. | whoever changed `eslint.config.mjs` on `main`; then `--write` in all three repositories |
| 9 | The real identity unit was not available | E2E ran in mode `fake`; mode `real` was not run. | `pos-admin-tenant-lifecycle` environment |

## Open questions and the defaults used

| Question | Default used | Where it shows |
| --- | --- | --- |
| OQ-CW1 role of the first administrator | Resolved: `tenant_admin` maps to read and write of the catalogue only | `src/auth/permissions.ts`, `web/src/app/auth/catalogue-access.ts`, `e2e/session.spec.ts` |
| OQ-CW2 list of tax categories and countries | Countries from the stores, category typed | `features/tax/*`, step 3 of the product create |
| OQ-CW3 how the build consumes `packages/domain` | Path alias to the source (`@cc-suit/pos-domain`); the conformance vectors run inside the Vitest run | `web/tsconfig.json`, `shared/domain/domain-library.spec.ts` |
| OQ-CW4 read-only users | Write controls only for `catalogue-manager`, `tenant-owner`, `tenant_admin`; `catalogue-reader` sees `shell.readOnlyNote` | `CatalogueAccess`, `shell.page.html` |
| OQ-CW5 depth of the category tree | No limit in the UI, the server decides (`CATEGORY_CYCLE` shown on the parent field) | `features/categories` |
| OQ-CW6 bulk edit and import | Not in this change | none |
| OQ-W1 shared `core/` as a package | Copy plus drift check (`check-core-drift`), `core/` and `shared/ui/` byte-identical with the tenant console | `web/core-manifest.sha256` |
| OQ-W2 one shell or three apps | Three apps | none |
| OQ-W3 design tokens shared with `03-frontEnd` | Tailwind defaults plus a small token file | `web/src/styles.css` |
| OQ-W4 update `docs/frontend-standards.md` | Not done here | none |
| OQ-W5 bundle budget | 500 kB transferred initial; built size 104.1 kB gzip | `scripts/check-build.mjs` |
| OQ-W6 refresh token storage | Memory only; reload asks for sign-in (spec and design text corrected in this phase) | `core/auth/token-store.ts` |

## Outcome
- Step 18 documentation tasks 18.1 to 18.5 done; 18.6 in the final answer of the job.
