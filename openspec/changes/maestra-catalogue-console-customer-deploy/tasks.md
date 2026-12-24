## 0. Branches

- [x] 0.1 Create `feature/maestra-catalogue-console-customer-deploy` in `CC_SUIT_ADMIN` and in `CC_SUIT_MAESTRA` from their `qa` branches, before any code change
- [x] 0.2 Confirm with `openspec status --change maestra-catalogue-console-customer-deploy` that all artifacts are done

## 1. Release unit and manifest (CC_SUIT_ADMIN)

- [x] 1.1 Tests first in `release-layout.test.ts`: optional unit, keys `catalogue-web/<v>/...`, required keys, id unchanged for three units, id changes when the unit is named
- [x] 1.2 Implement the optional unit in `release-layout.ts` and `release-catalogue.ts` (D3), including the newest-release path and `assertComplete`
- [x] 1.3 `stack-names.ts` accepts `catalogue-web`; `endpoint-names.ts` returns `catalogue` (D5); tests first

## 2. Provisioning step (CC_SUIT_ADMIN)

- [x] 2.1 Tests first for `createCatalogueWebStep`: success, `catalogue_web_not_released`, `identity_origin_missing`, missing zone or certificate, stack rollback, publish failure
- [x] 2.2 Implement the step in `steps/stack-steps.ts` reusing the web step helpers (no copy of the shared parts; report the repeated pattern), write `config.json` as in the spec
- [x] 2.3 Add the key to `PROVISIONING_STEP_KEYS` after `maestra-services`, wire it in the composition of the worker, and update the tests that pin the list and the order
- [x] 2.4 Extend the executor policy and its test for the new stack name (D8)
- [x] 2.5 Extend `smoke-checks-step` for the console and its `config.json`; tests first

- [x] 2.6 Add the i18n label `provisioning.step.catalogue-web` (es-CL, en) and the step to the fixtures of the ADMIN console, and move the specs that count steps

## 3. Release pipeline of the master (CC_SUIT_MAESTRA)

- [x] 3.1 Tests first for the publication of the console: keys, `latest.json` moves only when the site and the template are in, no `localhost` and no source maps in the published site
- [x] 3.2 Own pipeline of the console (D2, mirrors the tenant admin one): `frontend/` `build:release`, `cloudformation/template.qa.yml` (copy with `NombreSistema` up to 50), `publish-catalogue-web-release`, `buildspec.release-catalogue-web.yaml` and `template-release-catalogue-web.yml`; contract test on the parameter set
- [x] 3.3 Customer template: `CorsAllowedOrigin` becomes a `CommaDelimitedList` and `AllowOrigins` takes it (both origins); update the template tests; pass the parameter from the step `maestra-services` of ADMIN (tests first)

## 4. CORS of the identity API

- [x] 4.1 Update the artifacts of `admin-dynamic-cors-for-customer-consoles` (proposal, design, spec, tasks) so the policy allows the console hosts of an active tenant (`admin.` and `catalogue.`) from `endpointNames` (D6)
- [ ] 4.2 Implement it through the tasks of `admin-dynamic-cors-for-customer-consoles` (groups 0 to 6 there; tasks 1.1 and 6.2 already name the catalogue origin); it is a separate change with its own verification and is not built here
- [x] 4.3 Until 4.2 is deployed, `https://catalogue.dealer.nexia.cl` is listed in `corsAllowedOrigins` of `params.qa.yml` (interim, same as `admin.dealer`; the line goes with the others when 4.2 lands) and the test that pins the list follows it

## 5. Release and verification in qa

- [x] 5.0 Create the release pipeline stack of the console in qa once (`template-release-catalogue-web.yml`, like the other unit pipelines), with the explicit authorization of the user
- [x] 5.1 Run the pipeline of the console and check that `catalogue-web/<version>/` and `latest.json` exist in the release bucket
- [x] 5.2 Deploy ADMIN with the step and the CORS change through its pipeline
- [x] 5.3 Procedure D7 for `dealer`, each write authorized by the user: snapshot, manifest, repin, step row, send the message, restore the run
- [x] 5.4 Verify with a real token: the console loads, the sign-in works from `https://catalogue.dealer.nexia.cl` (CORS), and the list of units answers 200 (OQ-CC1, OQ-CC2)
- [ ] 5.5 Provision a throwaway customer end to end (or the next real one) and check that the step runs with no manual line

## 6. Mandatory steps

- [x] 6.1 Review and update the existing unit tests of both repos (MANDATORY)
- [x] 6.2 Run the unit tests and verify the database state, and write the report in `reports/` (MANDATORY, the agent executes it)
- [x] 6.3 Manual endpoint testing with curl against `maestra.dealer.nexia.cl` and `catalogue.dealer.nexia.cl` (MANDATORY, the agent executes it)
- [x] 6.4 E2E in the browser against `https://catalogue.dealer.nexia.cl` (MANDATORY; done by the user on 2026-12-15 with a real `dealer` user: sign-in and the list of units load; the agent had no credentials)
- [x] 6.5 Update the technical documentation: `docs/pos-platform`, `deploy/README.md` of both repos and the state of the release procedure
