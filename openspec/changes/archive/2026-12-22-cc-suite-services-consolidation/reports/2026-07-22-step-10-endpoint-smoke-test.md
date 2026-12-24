# Step 10 Report — Manual Endpoint Smoke Test Attempt

- Date: 2026-07-22
- Change: cc-suite-services-consolidation
- Agent: Claude (Sonnet 5)

## Commands Executed

```bash
cd 16-CC_SUITE_SERVICES/inventario-api && npm install
cd 16-CC_SUITE_SERVICES/inventario-api && npx serverless offline --stage local
```

## Result

`serverless offline` fails immediately during config resolution, before any handler loads or any
port opens — confirming the gap flagged in `MIGRATION_NAMING.md` and
`docs/backend-standards_v2.md` ("Deployment Configuration — Not Yet Reconciled") is real and
blocking, not a theoretical concern:

```
Error:
Cannot resolve serverless.yml: Variables resolution errored with:
  - Cannot resolve variable at "provider.region": Value not found at "file" source,
  - Cannot resolve variable at "provider.role": Value not found at "file" source,
  - Cannot resolve variable at "custom.vpc.qa.securityGroupIds.Fn::Split.1": Value not found at "file" source,
  ... (40+ similar lines, all resolving to ../config/config.local.json, which does not exist —
       only the suffixed config.local--inventario.json etc. exist in this repo's config/)
  - Cannot resolve variable at "functions.0.getProducto.layers.0": Value not found at "file" source,
  ... (every function's `layers:` array also fails, since it reads the same missing config file
       for REGION/ACCOUNTID to build the layer ARN string)
```

`npm install` itself succeeded cleanly (857 packages, using the merged `layers/utils` and
`layers/database` via their `file:../layers/...` relative dependency links) — confirming the
layer merge itself (section 3-5, verified in step 9) is sound. The failure is entirely at the
deployment-configuration layer, exactly as predicted.

## Why This Wasn't Fixed As Part Of This Task

Fixing this requires either:
1. Picking one source repo's AWS account/region/VPC/role/SSM-parameter-prefix as canonical for
   all 20 API folders and renaming `config.{stage}--<repo>.json` → `config.{stage}.json`, or
2. Restructuring each API folder's `serverless.yml` to read its own suffixed config file instead
   of the shared unsuffixed path.

Both are infrastructure decisions about which AWS resources this consolidated repo actually
deploys against — not something a code-consolidation pass should decide unilaterally. See
`MIGRATION_NAMING.md` "Deployment configuration — not reconciled" for the full explanation.

## Outcome

- Step 10 status: **BLOCKED** (by design — the blocker is the unreconciled deployment config, not
  a defect in the code merge itself, which step 9 already verified compiles cleanly)
- Blocking issue: `config/config.{stage}.json` must be reconciled (or every `serverless.yml`
  repointed at its own suffixed config) before any of the 20 API folders can run locally or
  deploy. This is manual, repo-owner-level infrastructure work, tracked as a follow-up.
- No curl testing was possible as a result — no handler could load without a resolved
  `serverless.yml`.
