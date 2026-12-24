# Report: first complete run of a customer (`dealer`, QA), 2026-12-15

Change `tenantadmin-aws-runtime-adapters`, task 7.2. Account 077081954375, region us-east-1, stage `qa`.

## Result

The run of `dealer` completed: the eleven steps are `succeeded` and the customer is `active`.

| Check | Result |
| --- | --- |
| `https://api.dealer.nexia.cl/health` | 200, body `{"data":{"status":"ok"},"message":"OK"}` |
| `https://maestra.dealer.nexia.cl/health` | 200 |
| `GET https://api.dealer.nexia.cl/v1/stores` without a token | 401 (authentication answers before any database read) |
| Log of `dealer-qa-api` after activation | no error; one cold start of 0.8 s and a first request of 0.7 s, which includes the SSM reads |
| Run, steps 7 to 11 | `tenant-admin-api` attempt 6, `tenant-admin-web` 2, `maestra-services` 4, `smoke-checks` 3, `activate` 1 |

## What was released

- Tenant admin API release `20261215T145416-350c453` (`package.zip` 5.1 MiB; the previous one was 1.9 MiB, the difference is `@aws-sdk/client-ssm` and its dependencies).
- Manifest `m-b52712d6b7009413`: only `tenant-admin-api` changed against `m-dd73c1393cccfa61`; Maestra stayed at `20261215T021922-78f28e2` and the web at `20261214T235000-1f8f34d`.
- The release of `dealer` was repinned in `/ccsuite/qa/tenants/dealer/release/version` (version 6 of the parameter) with the explicit authorization of the user.

## The run was stuck, and how it was recovered

After the repin the user could not press retry: the run was `running` on `smoke-checks` for 12 hours.

1. The attempt 2 of `smoke-checks` had failed at 02:40Z with `/health` 500 (the old package), but the ADMIN database was down at that moment, so the worker could not record the failure (`SequelizeConnectionAcquireTimeoutError`, then `SequelizeConnectionError` at 02:51Z and 03:07Z).
2. The message used its three receives and moved to `ccsuite-qa-provisioning-dlq`. The step stayed `running`, which disables retry.
3. Redriving the message alone would only have repeated `smoke-checks` against the old package, because a step picks up the pinned release when it runs and `tenant-admin-api` was already `succeeded`.
4. With the authorization of the user: one row of `provisioning_step` (`tenant-admin-api` of the run of `dealer`) was set back to `pending` inside a transaction (`UPDATE 1`), and the message was moved back with `start-message-move-task`. The engine ran step 7 again with the new manifest, reclaimed the stale `smoke-checks` through its lease, and finished.

## Follow-ups

- **A run can be stranded** when the ADMIN database is down at the moment a step ends: the message ends in the DLQ and the step stays `running`. Nothing alerts on the DLQ. Worth a task in `tenant-provisioning-automation` (an alarm on the DLQ, or a requeue of the stale running step by the same mechanism as `requeue-pending`).
- **A fix in a later step needs the earlier step to run again.** A retry repeats only the failed step, so a new release of a unit does not reach a customer whose step for that unit already succeeded. Today this takes a manual reset of the step. A "redeploy with the pinned release" action in ADMIN would remove it.
- **OQ-2** was answered the same day: yes. The first request with a token (`GET /v1/stores`) answered `TENANT_NOT_PROVISIONED`, see the second recovery below and design D8.
- **Not exercised:** the device credential answers 501 by design and was not called; the K3 relay is deployed with its rule `DISABLED`; the verification of `docs/aws-deployment-and-liquibase.md` and the cost record of the customer (task 15.1 of the parent change) are not done.

## Second recovery: the tenant row (OQ-2), same day

1. **Finding.** `GET https://api.dealer.nexia.cl/v1/stores` answered `TENANT_NOT_PROVISIONED`. The K1 event `tenant-activated` was in SSM (`tenantadmin/tenant/bootstrap`), `bootstrapTenant` existed, and nothing invoked it: the run invoked a bootstrap only for Maestra, and `dealer-qa-tenantBootstrap` already took the physical name a second bootstrap would have taken.
2. **Fix.** Function `tenantAdminBootstrap` in the tenant admin (`09744b7`) and an invocation after the stack of `tenant-admin-api` in ADMIN (`07a81ca`), with the executor allowed to invoke exactly the two bootstrap names. Release `20261215T160324-09744b7`, manifest `m-44fbb06ec14b7735`.
3. **Reaching an already active customer.** The run was `succeeded`: the engine ignores such a run, and the step `activate` cannot be repeated (it requires the tenant in `provisioning` and would issue a second invitation). With the authorization of the user, one transaction set the run and the steps `tenant-admin-api` and `smoke-checks` back to `pending`, a message woke the worker, and the run was then put back to `succeeded` with its original `finished_at`. The audit keeps the steps that ran again (`tenant-admin-api` attempt 7, `smoke-checks` attempt 4).
4. **Result.** The function exists in the stack and ran; both `/health` answer 200; `/v1/stores` without a token answers 401. The check with a valid token belongs to the user's console.

Follow-up: an action to run a step again for an active customer (rather than editing the run by hand) would have made both recoveries of this day a button.

## Verification of `docs/aws-deployment-and-liquibase.md` and cost of the customer (task 15.1 of the parent change)

Run on 2026-12-15 against `dealer`, read-only.

| Check of section 4 | Result |
| --- | --- |
| `https://admin.dealer.nexia.cl/` headers | 200; `x-frame-options: DENY`; `strict-transport-security: max-age=31536000; includeSubDomains`; CSP with `connect-src 'self' https://api.dealer.nexia.cl https://admin-api-qa.nexia.cl` |
| `config.json` | 200, `cache-control: no-cache`, `{"apiBaseUrl":"https://api.dealer.nexia.cl","issuerBaseUrl":"https://admin-api-qa.nexia.cl","defaultLocale":"es-CL"}` |
| Deep link `/stores/any-id` | 200 |
| CORS preflight from the console to the identity API and to its own API | 204 with `access-control-allow-origin: https://admin.dealer.nexia.cl` |

The browser part of the section (network tab and CSP violations in the console) was done by the user, not by this session.

**Resources created for `dealer`** (three stacks plus three objects outside them):

- `dealer-qa-tenant-admin-api`: 1 HTTP API with 25 routes, 4 Lambda functions (`api`, `k3Relay`, `enrolmentCleanup`, `tenantAdminBootstrap`) with 4 versions and 4 log groups, 2 EventBridge rules, 1 custom domain and mapping, 2 DNS records, 1 IAM role.
- `dealer-qa-maestra`: 1 HTTP API with 87 routes, 4 Lambda functions (`maestraApi`, `profileLoad`, `feedRetention`, `tenantBootstrap`) with 4 versions and 4 log groups, 1 EventBridge rule, 1 custom domain and mapping, 2 DNS records, 1 IAM role.
- `dealer-qa-tenant-admin-web`: 1 S3 bucket and policy, 1 CloudFront distribution with its origin access control and response headers policy, 2 DNS records.
- Outside the stacks: the KMS key `alias/ccsuite/dealer`, the hosted zone `dealer.nexia.cl`, and two ACM certificates (regional and CloudFront). The database `t_dealer` lives on the shared QA instance, so it adds no instance of its own.

**Cost.** Not measured: Cost Explorer filtered by the tag of the customer returns 0 (the customer is one day old, or the tag is not activated as a cost allocation tag). Estimate from AWS list prices, to be checked on the first invoice: fixed cost about US$1.50 per month (hosted zone US$0.50, KMS key US$1.00); ACM certificates are free; Lambda, HTTP API, CloudFront, S3 and CloudWatch Logs are priced by use and are cents at this traffic. There is no NAT gateway and no instance per customer. To measure it, activate the tag `ccsuite:tenant` as a cost allocation tag and read it after a full month.

