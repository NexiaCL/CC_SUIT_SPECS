# Step 5 Report - Manual Endpoint Testing with curl (BLOCKED)

- Date: 2026-07-29
- Change: pos-punto-de-venta
- Agent: claude (opsx:apply)

## Attempted

```
cd services-api-ventas && npx serverless offline --stage local
```

## Result

```
Error:
Cannot resolve serverless.yml: Variables resolution errored with:
  - Cannot resolve variable at "custom.settings.BucketServices": The security token included in the request is invalid.,
  - Cannot resolve variable at "custom.settings.BDHost": The security token included in the request is invalid.,
  - Cannot resolve variable at "custom.settings.BDUser": The security token included in the request is invalid.,
  - Cannot resolve variable at "custom.settings.BDPassword": The security token included in the request is invalid.
```

## Root Cause

`serverless.yml`'s `custom.settings` resolves `BDHost`/`BDUser`/`BDPassword`/`BucketServices` from AWS SSM Parameter Store (`${ssm:BDHost-...}`). This development environment has no configured AWS credentials, so `serverless-offline` cannot even resolve its own config, let alone boot an HTTP server or reach the (VPC-private) RDS instance. There is also no local/QA MySQL instance reachable from this machine.

## Decision (user, 2026-07-29)

Asked the user how to proceed given this hard infrastructure blocker (cannot fabricate curl output). User chose: skip section 5 for now, continue implementing sections 6+ (frontend), and revisit section 5 once real AWS/QA credentials are available in a proper dev or QA environment. Tasks 5.1–5.7 remain unchecked in `tasks.md` — they must not be marked complete until curl tests are actually executed against a running backend, per the mandatory-testing rule (agent must execute, never fabricate).

## Outcome
- Step 5 status: BLOCKED (environmental, not a code defect)
- Blocking issue: no AWS credentials / no reachable database in this environment
- Follow-up: re-run section 5 once credentials are available; both new endpoints (`POST ventas/folios/reservar`, `GET`/`PUT config/pos`) are otherwise implemented and unit-tested (see step 4 report).
