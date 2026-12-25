# M03 build report (MFL run 1, lane l4)

Commits on `mfl1/l4` (CC_SUIT_MFL): `3e1b893` cloud-kit core and verifiers; `52a601d` tables, K1 consumer, harness registration, credential verifier; `0cde7b0` credentials, wiring, dev server, READMEs; `168c757` shared test-support link; `305f9d5` btree_gist test (M04).

Done: 50 of 54 tasks. Open: 6.2 (the `serverless.yml` and `params/local.yml` part), 6.3, 8.3, 8.7.

## Spec bugs and differences (design.md "Build differences")

Sibling layout moved (copy list obsolete, files adapted not copied); no golden user token in `vendor/k2` (user tests sign run-time tokens); golden `missing-node-type` forces the user verifier to refuse any device-only claim; K1 consumer keeps no entitlement counters; service db project and a symlink to the shared test-support; the routed `api` function is not in `serverless.yml`.

## Requests for the orchestrator

1. `tests/services/serverless.test.ts` (0B) asserts that `health` is the only function of fiscal-config; the routed `api` function (`dist/src/handlers/api.handler`, `ANY /v1/{proxy+}`, stage params `k2JwksUrl`, `k2Issuer`, `dbHost`, `dbPort`, `dbPassword`) needs that test relaxed first. Also a bundling step for `@cc-suit/*` and `pg` (tsc output does not include them).
2. Add a `@cc-suit/test-support` alias (or a root jest db glob for `services/*/src/**/*.db.test.ts`) so the service stops using a symlink and its own jest db config; `npm run test:db` does not collect the service db tests today.
3. `tests/scaffold/shared-files.test.ts` fails on the base (siblings on `main` differ from the manifest): not a lane issue.
4. The deployed key resolver for `MFL_SERVICE_SIGNING_KEY_REF` and the HTTP adapter of `K1CatchUpSource` need AWS and ADMIN and stay open.

## Notes

Task 0.4 recorded the sibling at `qa` (`56db30e`); its `main` is `bd043a8`. No real AWS, SII or key material was used; no certificate, CAF or `.env` is committed.
