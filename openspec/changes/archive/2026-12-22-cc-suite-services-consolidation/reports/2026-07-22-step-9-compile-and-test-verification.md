# Step 9 Report — Compile and Layer Integrity Verification

- Date: 2026-07-22
- Change: cc-suite-services-consolidation
- Agent: Claude (Sonnet 5)

## Commands Executed

```bash
cd 16-CC_SUITE_SERVICES/layers && npm install
cd 16-CC_SUITE_SERVICES/layers/database/nodejs/node_modules/database && npm install
cd 16-CC_SUITE_SERVICES/layers/utils/nodejs/node_modules/utils && npm install
cd 16-CC_SUITE_SERVICES/layers && npm run compile   # tsc
```

## What This Verified

There is no live database for this new repo yet (see `docs/backend-standards_v2.md` "Deployment
Configuration — Not Yet Reconciled"), so "database state" verification (as the mandatory-steps
template frames it) does not apply here. What was actually verified: **does the merged
`layers/database` + `layers/utils` TypeScript source compile as one coherent package**, using the
project's real `tsc` compiler (not just `--noEmit --skipLibCheck` spot checks on individual files,
which is what earlier syntax checks during the merge used and which cannot catch cross-file name
resolution errors).

## Results

**First full compile attempt: ~150+ real errors found**, all genuine bugs in the merge scripts,
not npm/environment noise:

1. **Missing imports for ventas, recepcion, and mermas' entire model sets** (16+13+4 = 33 models'
   worth of `init*` calls with no matching import). Root cause: the import-parsing regex only
   matched `'./models/x'` (single-quote) — it silently skipped `"./models/x"` (double-quoted,
   used by recepcion/mermas) and `'../model/models/x'` (a differently-spelled but equivalent
   relative path, used by ventas). Fixed the regex to handle both quote styles and both path
   forms; re-ran the merge.
2. **2 real cross-file function-name collisions** not caught by the earlier `tableName`-based
   conflict check: `initCoImagenes` (inventario's `inimagenes.model.ts` vs operaciones'
   `coimagenes.model.ts`) and `initProductos` (recepcion's `productos.ts` vs maestra's
   `produtos.model.ts`). Resolved by aliasing the non-canonical side on import
   (`initCoImagenesInventarioLocal`, `initProductosRecepcion`), consistent with the property-level
   alias convention already used for `sucursalesModel`/`productosModel`.
3. **3 missing property declarations** (`facturaFotoModel`, `parametroModel`, `inUbicacionModel`)
   — the property-extraction regex required a trailing semicolon; these 3 source lines lacked one
   (a real formatting inconsistency in the original source repos, not something this merge
   introduced). Fixed the regex to make the semicolon optional.
4. **Stale internal self-references** in the 3 models merged in from the two "secondary database
   connection" satellites (`artiSap.model.ts`, `listaPreciosSap.model.ts`,
   `usuario--inventario-local.model.ts`) — they still imported their old satellite
   `ServiceModelABDCM`/`ServiceModelOperaciones` type names for a constructor parameter type
   annotation. Repointed to the single consolidated `ServiceModel`.
5. **4 broken relative import paths** caused by files this merge renamed or relocated:
   `factura.ts` (`../../types` → `../types`, since `types/` was merged one level shallower),
   `produtos.model.ts` and `registros.ts` (pointing at `interfaces/filtros.type` /
   `filtros.interfaces`, which were renamed to `--maestra`/`--mermas` suffixes due to a real
   filename collision — see `reports/model-conflicts.md`), and two unused-but-kept legacy
   interface files (`dbInterfaces--pos.ts`, `index--maestra.ts`) with the same class of stale path.
6. **1 typo in the hand-written `index.ts`**: exported `EstadoPropuestaNc` (wrong casing) instead
   of the file's actual export, `EstadoPropuestaNC`.
7. **2 missing runtime dependencies in the merged `utils` package.json** (`xml2js` for
   `faceleUtils.ts`, `@aws-sdk/client-ses` for `mail.ts`) — both files are unique (non-divergent)
   canonical files kept as-is, but their dependencies weren't in the baseline `package.json` this
   merge copied from `cc-inventario-service` (which doesn't use either file). Added both.
8. **Pre-existing, unrelated fragility**: `layers/package.json`'s `"typescript": "^3.9.2"` cannot
   parse the `.d.ts` files of the `sequelize@^6.6.2` version that resolves today (6.37.8) — a
   version-drift issue in the *original* source repos (no lockfile pins an older, compatible
   sequelize), not something this consolidation introduced. Bumped the consolidated repo's
   `typescript` devDependency to `^5.0.0` to match what actually compiles against current
   `sequelize@6.x` types.

## Final State

After all fixes: **`npm run compile` completes with 0 errors** across the entire merged
`layers/database` and `layers/utils` TypeScript source (109+ models, the consolidated
`ServiceModel`, both package `index.ts` barrels, and every `lib/*.ts` util file).

## Outcome

- Step 9 status: **PASS** (after fixing all findings above during this verification pass)
- Blocking issues: none remaining in `layers/`. Not verified by this step (out of scope, see
  `docs/backend-standards_v2.md`): the 20 individual `*-api` handler folders' own TypeScript
  (they depend on the unreconciled `config/config.{stage}.json` and the not-yet-created
  `layers/serverless.yml` to even attempt `serverless offline`, per section 6's findings).
