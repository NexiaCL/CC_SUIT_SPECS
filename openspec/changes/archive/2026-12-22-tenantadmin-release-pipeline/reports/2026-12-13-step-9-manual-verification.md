# Step 9 Report - Manual Verification

- Date: 2026-12-13
- Change: tenantadmin-release-pipeline
- Agent: Claude (main session)
- No AWS call was made. The AWS CLI was replaced by a stand-in script on `PATH` (writes the bucket into a local folder, answers `publish-layer-version` with a synthetic ARN, logs every call in order).

## 9.1 API release, `--dry-run` against the real `serverless package`
- `npm run release:publish -- --bucket releases-bucket --environment qa --commit ab12cd3ef456 --dry-run`: exit 0, 31 keys under `tenant-admin-api/<UTC>-ab12cd3/` (package, template, 24 changelog files with `db.changelog-root.yaml` last), then the layer zips, `layers.json` and `tenant-admin-api/latest.json`.
- Template generated from the real package: parameters `CertificateArn, CodeBucket, CodeKey, CorsAllowedOrigin, DatabaseLayerArn, DomainName, Environment, HostedZoneId, PermissionsBoundaryArn, Stage, UtilsLayerArn`; functions `Api`, `K3Relay`, `EnrolmentCleanup`; no `VpcConfig`; both layers by `Ref`; `PGSSLMODE=require`.
- Layer zips: `nodejs/node_modules/<name>/` at the root, no `src`, no sourcemaps (`database` 4.3 MB, 3448 files; `utils` 8 KB).

## 9.2 Web release, `--dry-run` against the real console build
- `npm run release:publish:web -- --bucket releases-bucket --commit ab12cd3ef456 --dry-run`: exit 0 after `ng build` and `apply-csp --strip`; 73 lines, `site/index.html` the last object before `web/latest.json`, no `config.json`.

## 9.3 Real scripts against the stand-in CLI
| Scenario | Exit | Result |
|---|---|---|
| API, normal | 0 | 34 objects; 2 layer versions published (`ccsuite-qa-tenantadmin-database`, `-utils`); `layers.json` holds both ARNs; the last write is `tenant-admin-api/latest.json` = `{"version":"<UTC>-ab12cd3"}` |
| API, publication of layer `utils` fails | 1 | no `layers.json`, no pointer |
| API, upload of `package.zip` fails | 1 | no pointer |
| Web, normal | 0 | 34 objects, no `config.json`, `web/<v>/template.yml` identical to `frontend/cloudformation/template.qa.yml` (`cmp`), last write `web/latest.json` |
| Web, upload of `index.html` fails | 1 | `index.html` not uploaded, no pointer |

Finding (pre-existing, not changed): when `aws s3 cp` exits before reading its input, `aws-cli-store.ts` (identical in Maestra) raises an unhandled `error` event on the stdin pipe, so the build ends with a Node stack trace instead of the message of the AWS CLI. It still exits non-zero and no pointer moves, so it fails closed; only the message is worse. The file is shared with Maestra (drift check); left for housekeeping together with OQ-TR3.

## 9.4 Validation of the pipeline templates
- Validated with the 20 tests on the parsed templates (`template-release-api.test.ts`, `template-release-web.test.ts`) and a diff against Maestra's template, which showed only the intended changes (names, `tenant-admin-api/*` and `web/*`, layer names, `RutaFrontend`).
- `aws cloudformation validate-template` was not run: credentials exist in `~/.aws/credentials`, but the account they belong to is unknown and nobody approved using them. It can be run once the account is confirmed.

## 9.5 Site template unchanged
- SHA-256 of `frontend/cloudformation/template.qa.yml`: `27ca1cd804f5c7585e0b903d29a559cfe8ae24643a1cec824310d2bb279a22c4`, equal to the baseline of step 0.

## Not applicable
- E2E with Playwright (group 10): no UI change.
