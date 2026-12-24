## Context

A provisioning run has eleven fixed steps (`steps.ts`). `tenant-admin-web` deploys the web stack of the `web` release unit (the template of `CC_SUIT_TENANT_ADMIN/frontend/cloudformation/template.qa.yml`, parameterised by host) and publishes the site with a `config.json` written by the run. The release is pinned per customer as a manifest (`release-manifests/m-<16 hex>.json`) whose id is a hash of the versions of `tenant-admin-api`, `maestra` and `web`. The wildcard certificate `*.<alias>.<base domain>` already exists per customer. The master API takes its CORS origin from the template parameter `CorsAllowedOrigin` (one origin, the tenant admin console), and the identity API of ADMIN is moving to a computed origin list in `admin-dynamic-cors-for-customer-consoles`.

The catalogue console (`CC_SUIT_MAESTRA/frontend`) holds no URL in its build; it reads `/config.json` (`issuerBaseUrl`, `apiBaseUrl`, `defaultLocale`) at start, which is what the run already writes for the other console.

## Goals / Non-Goals

**Goals:**
- A customer, new or active, has the catalogue console at `catalogue.<alias>.<base domain>` in `qa` with no manual AWS step per customer after the first pin.
- Existing manifests and pins stay valid.
- The origins that the APIs allow and the host the run creates cannot drift apart.

**Non-Goals:**
- Any change to the console screens or to the roles inside the catalogue.
- Merging the two consoles into one host (a shell with both); rejected for now, see D1.
- Production (`prod`) rollout; the template and the step are stage-agnostic, but only `qa` is verified.

## Decisions

**D1. A separate host and a separate step, not a path of the admin console.** `catalogue.<alias>.<base domain>` with its own stack, instead of `admin.<alias>/catalogue`. The two consoles are separate Angular apps with separate builds and release pipelines, so a path would force one build to include the other, couple their release cadence and share one CSP and one `config.json`. A separate host costs one distribution and one alias per customer. Alternative rejected: a single-spa shell (the target architecture of the platform, but a larger change than the user asked for).

**D2. Reuse the existing web template.** The template is generic (`SubDominioFrontend`, `ConfigJson`, `OrigenesConnectCsp`, `CrearPipeline=false`). `CC_SUIT_MAESTRA` carries a copy of it (`frontend/cloudformation/template.qa.yml`, `NombreSistema` up to 50 characters because of the suffix) and publishes it as `catalogue-web/<version>/template.yml` through its own pipeline (`template-release-catalogue-web.yml`, a mirror of the tenant admin web pipeline), so each unit stays releasable on its own. A contract test in the master pins the parameters and outputs the step relies on. Alternative rejected: reading the template from the `web` unit (it makes the master's release depend on another repo's version).

The template names its bucket, access control and header policy `<NombreSistema>-<Ambiente>-site...`, so two stacks of one customer would collide on the same names. The step passes `NombreSistema` = `<alias>-catalogue` (bucket `<alias>-catalogue-<env>-site`, still inside the `*-<env>-site` scope of the executor policy); the tenant admin console keeps `<alias>`.

**D3. `catalogue-web` is optional in a manifest.** Making it mandatory changes `manifestIdOf` and invalidates every pin written (`m-44fbb06ec14b7735` of `dealer`). `manifestIdOf` hashes the three original units and appends `catalogue-web=<v>` only when present, `readManifest` accepts both shapes, and `assertComplete` checks the unit only when named. A run that asks for the newest release includes the unit when `catalogue-web/latest.json` exists. The step fails closed with `catalogue_web_not_released` when it is not named.

**D4. Step order: after `maestra-services`.** The console needs the master API to exist (its origin goes into the CSP and `config.json`) but `smoke-checks` must see it. The step key list grows by one entry; `provisioning_step` rows of runs created before are not touched (D7).

**D5. One host function.** `endpointNames` gains `catalogue: catalogue.<zone>` and its `reserved` list gains nothing new (the zone is already reserved). The step, the smoke check, the master template parameters and the ADMIN CORS policy all read it.

**D6. CORS.** The master customer template turns `CorsAllowedOrigin` into a `CommaDelimitedList` and `AllowOrigins` is that list, so one parameter carries both origins (exact, `https` only) and a pin that passes one origin still works; the step passes both for the master and one for the tenant admin API. The ADMIN policy of `admin-dynamic-cors-for-customer-consoles` changes from "the admin host of an active tenant" to "the console hosts of an active tenant" (`admin.` and `catalogue.`), still exact match. That change is not applied yet (0/20 tasks), so its artifacts are updated in place by task group 6 and no code is written twice.

**D7. Active customers.** The run engine ignores `succeeded` runs and has no row for a step that did not exist. For `dealer` the procedure is: (1) publish a manifest that names the unit and write it to `/ccsuite/qa/tenants/dealer/release/version` (repin procedure, user authorizes each write), (2) insert the `catalogue-web` step row as `pending` and set the run to `pending`, (3) send `{"tenant_id":...}` to `ccsuite-qa-provisioning`, (4) restore the run to `succeeded` with its original `finished_at`; never reset `activate`. Snapshot the rows first. If `admin-rerun-provisioning-step` is built by then, use its action instead and drop steps 2 to 4.

**D8. Executor policy.** The deployment role of the run (`deploy/provisioning-executor.yml`) is scoped per stack name; it needs the same permissions for `<alias>-<env>-catalogue-web` as for `tenant-admin-web`. The policy test pins it.

## Risks / Trade-offs

- [The two template copies drift] → contract test on the parameter set in both repos (D2).
- [A pin without the unit makes a new customer fail at the new step] → deliberate: the error names the release, and the repin procedure exists; the run does not skip silently.
- [A third console host per customer] → accepted for `qa`; D1 records the alternative.
- [`dealer` already has an `active` run] → D7, with snapshots and an explicit authorization per write.
- [CORS change in two places] → both read `endpointNames`; the spec scenarios pin the origins.

## Migration Plan

1. Build the release unit (pipeline of the master) and publish one version to `qa`.
2. Deploy ADMIN with the step, the policy and the CORS change (its pipeline).
3. Repin `dealer` and run the step (D7), then open `https://catalogue.dealer.nexia.cl`.
4. Rollback: delete the stack `dealer-qa-catalogue-web`; nothing else of the customer depends on it. Revert the pin to the previous manifest id.

## Open Questions

- **OQ-CC1 (closed 2026-12-15)**: a `dealer` user opened the console and the list of units loaded, so the default user has what it needs. Original question: which role or permission a customer user needs to use the catalogue (the console calls the master with the same K2 token). If the default user cannot, the first review shows a 403 and a separate change grants it.
- **OQ-CC2 (closed 2026-12-15)**: the master accepted the K2 token from the console origin. Original question: whether the master API needs the console origin in its own K2 audience check or only in CORS. Verified at task 3.3 with a real token.
