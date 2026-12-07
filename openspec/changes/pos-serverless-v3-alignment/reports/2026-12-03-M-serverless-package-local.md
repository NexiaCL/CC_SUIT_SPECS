# Package Report - `npx serverless package --stage local`, CC_SUIT_MAESTRA

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (group M, tasks M8.1 to M8.6)
- Agent: cc-maestra-agent (factory job 022-serverless-v3-maestra), branch `factory/022-serverless-v3-maestra`

## Commands

```
export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH SLS_TELEMETRY_DISABLED=1
rm -rf .serverless dist
npm run check:package          # npm run build && node scripts/check-handlers-built.mjs
env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN -u AWS_PROFILE npx serverless package --stage local
npx serverless print --stage local
```

## Output (whole)

```
check-handlers-built: ok, 4 handler(s) built

Warning: Invalid configuration encountered
  at 'provider.runtime': must be equal to one of the allowed values [dotnet6, go1.x, java21, java17, java11, java8, java8.al2, nodejs14.x, nodejs16.x, nodejs18.x, nodejs20.x, provided, provided.al2, provided.al2023, python3.7, python3.8, python3.9, python3.10, python3.11, ruby2.7, ruby3.2]

Learn more about configuration validation here: http://slss.io/configuration-validation

Packaging cc-suit-maestra for stage local (us-east-1)

✔ Service packaged (15s)

1 deprecation found: run 'serverless doctor' for more details
```

- Exit code: 0 (both commands). Framework line: `Framework Core: 3.40.0 (local)`, `Plugin: 7.2.3`, `SDK: 4.5.1`.
- The `nodejs22.x` schema warning is the one known for 3.40.0; the template renders (lesson of group A and T).
- Zip: `.serverless/cc-suit-maestra.zip`, 2,814,864 bytes, 1684 files. Largest groups: `node_modules/zod` (about 800 files), `node_modules/ajv` (about 460), `dist/packages/domain` 33, `dist/src/http` 23.
- Present: `dist/src/handlers/{api,store-events,profile-load,feed-retention}.js`, `node_modules/pg`, `node_modules/zod`, `node_modules/ajv`.
- Absent (checked with `unzip -Z1 | grep -E 'test-issuer|dev-server|dist/scripts|dist/test-support'`: 0 matches): the fake issuer, the dev server, `scripts/`, `test-support/`, `web/`, `.local/`, `db/`, `docs/`, `reports/`, `tests/`, `.env*`, `*.test.js`.
- `src/handlers/package-content.test.ts` and `serverless-config.test.ts` against this zip: 2 suites, 72 tests passed, none skipped.
- Functions (`serverless print --stage local`): `api` (`dist/src/handlers/api.handler`), `eventConsumer` (`store-events.handler`), `profileLoad` (`profile-load.handler`), `feedRetention` (`feed-retention.handler`).
- `httpApi` events rendered: **86**, equal to the router table (`api.routes.length`, parity test green, including the feed, audit, costs, barcode and price routes). Methods: 41 GET, 33 POST, 9 PATCH, 3 PUT; no DELETE.

## OQ-SA8

Framework 3.40.0 resolves `${ssm:}` in every loaded param even for the stage `local`, so the fallback of design D1 was needed and is in place: one params file per stage (`${file(./serverless/params.${sls:stage}.yml)}`), with `${ssm:}` only in `params.dev.yml`. With no AWS credential in the environment the package for `local` succeeded with no network call to AWS.
