# Rollout to qa for `dealer` and curl verification (tasks 5.0 to 5.3 and 6.3)

Account 077081954375, profile `nexiaProd`, us-east-1, stage `qa`. All writes were authorized by the user ("si continua").

## What was done

1. Both repos merged (fast-forward) to `qa` and pushed: ADMIN `b7fd53c`, Maestra `3780f8c3`, then Maestra `b8505f46` (fix below).
2. Created the stack `ccsuite-maestra-catalogue-web-qa` (the release pipeline of the console, template `template-release-catalogue-web.yml`, `CAPABILITY_NAMED_IAM`, parameters like the one of Maestra).
3. First run of the pipeline failed in the unit tests: `frontend/src/domain-lib` is a symbolic link to `backend/packages/domain` and the source artifact of CodePipeline drops it (`TS2307 Cannot find module '@cc-suit/pos-domain'`). Fixed in the buildspec (`ln -sfn ../../backend/packages/domain src/domain-lib` in the install phase, pinned by a test). Second run published `catalogue-web/20261215T172405-b8505f4` and moved `catalogue-web/latest.json`.
4. The pipelines of ADMIN and Maestra succeeded with the new code (Maestra `20261215T172415-b8505f4`).
5. Repin of `dealer`: manifest `m-609ff86dc84bab39` = tenant-admin-api `20261215T160324-09744b7`, maestra `20261215T172415-b8505f4`, web `20261214T235000-1f8f34d`, catalogue-web `20261215T172405-b8505f4`, written to `s3://nexia-deploys/release-manifests/` and to `/ccsuite/qa/tenants/dealer/release/version` (it was `m-44fbb06ec14b7735`).
6. In `cc_admin` (snapshots of the run and its 11 steps kept in the scratchpad): `activate` 11 to 12 and `smoke-checks` 10 to 11, inserted `catalogue-web` at position 10, `maestra-services`, `smoke-checks` and the run set to `pending`; message `{"tenant_id": ...}` to `ccsuite-qa-provisioning`. Result: `maestra-services` attempt 5, `catalogue-web` attempt 1 and `smoke-checks` attempt 5 `succeeded`; `activate` untouched; the run was left `running` by the engine and restored to `succeeded` with its original `finished_at`. The tenant stayed `active` and no second invitation was issued.

## curl checks (task 6.3)

| Request | Result |
|---|---|
| `GET https://catalogue.dealer.nexia.cl/` | 200 |
| `GET https://catalogue.dealer.nexia.cl/config.json` | 200, `{"apiBaseUrl":"https://maestra.dealer.nexia.cl","issuerBaseUrl":"https://admin-api-qa.nexia.cl","defaultLocale":"es-CL"}` |
| `GET https://maestra.dealer.nexia.cl/health` | 200 |
| Preflight to `maestra.dealer.nexia.cl/v1/units` from the console origin | 204 with `access-control-allow-origin: https://catalogue.dealer.nexia.cl` |
| Preflight to `admin-api-qa.nexia.cl/auth/token` from the console origin | 204 with the same origin (interim line of `params.qa.yml`) |

## Verified by the user

On 2026-12-15 a `dealer` user signed in at `https://catalogue.dealer.nexia.cl` and the list of units loaded (tasks 5.4 and 6.4; the agent had no credentials, so this is the user's report, not a recorded run). OQ-CC1 and OQ-CC2 are closed.

## Not done

Task 5.5 (a second customer end to end).
