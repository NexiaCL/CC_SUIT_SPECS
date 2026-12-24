## Context

`CC_SUIT_MAESTRA` already publishes its release from a pipeline (change `maestra-aws-runtime-adapters`, D8 and D9): a push to the QA branch builds, runs the unit suite and publishes `maestra/<version>/...` with its own pointer `maestra/latest.json`. ADMIN reads a pointer per unit and composes the newest complete version of each into a release manifest when a run starts.

`CC_SUIT_TENANT_ADMIN` is still in the layout that came before. In `backend/deploy/release/`:

- `release-publication.ts` writes `tenant-admin-api/<v>/...` and `web/<v>/...` and one shared `latest.json`, moved only when `tenant-admin-api`, `maestra` and `web` are all at `<v>`. Nobody can satisfy that from three repositories, so ADMIN no longer reads it.
- `publish-release.ts` and `publish-web-release.ts` run by hand; there is no version rule and no layers.
- `customer-template.ts` and `customer-template-options.ts` give the customer template neither layers nor TLS variables, and keep any `VpcConfig` (known gap OQ-T2).
- The web unit publishes `frontend/cloudformation/template.qa.yml` unchanged plus the built console. That file is also the template of the QA site of the console (S3, CloudFront, optional CodePipeline); it must not be touched by this change.

The repository holds `backend/` and `frontend/` side by side, so one GitHub source feeds two build projects. The release bucket name is published by ADMIN at `/ccsuite/<env>/admin/provisioning-release-bucket`. QA has no NAT and a public database, so builds and customer functions run outside the VPC (ADMIN D13).

## Goals / Non-Goals

**Goals:**
- Every change of the QA branch produces a complete `tenant-admin-api` release and a complete `web` release with no manual step.
- Each unit has its own version and pointer; one unit failing never moves or blocks the other.
- The API release carries the two layers and a customer template that references them, as the Maestra one does.
- The roles of the builds are limited to their own unit.
- ADMIN reads the new API release without a code path that special-cases it.

**Non-Goals:**
- The AWS adapters of the tenant admin runtime (SSM reader, `ADAPTERS` check, bootstrap of its tenant): the tenant admin half of OQ-14 of `tenant-provisioning-automation`, its own change. Until then a stack built from this release deploys but does not serve traffic.
- Changing `frontend/cloudformation/template.qa.yml` or the pipeline it can create.
- Removing old layer versions; a VPC and private database for production; creating a real customer (task 15.1).
- Changing the Maestra pipeline or its layout.

## Decisions

### D1. Same per-unit layout as Maestra, in wrappers beside the generic file
`release-publication.ts` is a file the Maestra repository also holds (`scripts/check-shared-drift.sh` compares them). As Maestra did, this change does not edit it: new `tenantadmin-release-publication.ts` and `tenantadmin-web-release-publication.ts` build the objects and move `tenant-admin-api/latest.json` and `web/latest.json`, each last and only when its own objects are all present. `publish-release.ts` and `publish-web-release.ts` call them. The generic functions stay, unused, until both repositories drop them together (open question OQ-TR3).

Rejected: editing the generic file in place (drift between repositories) and one orchestrator that builds both repositories under one version (already rejected in Maestra D9).

### D2. Version: `<UTC yyyymmddThhmmss>-<sha7>`
`releaseVersionOf(now, commit)` as in Maestra: sorts by time, names the commit, never repeats, rejects a commit id that is not hexadecimal. The commit is `CODEBUILD_RESOLVED_SOURCE_VERSION`. The two units of one push get different timestamps; that is fine because each is its own unit.

### D3. Layers: published by the API build, named per unit
The build runs `package:layers` (already in `package.json`), zips `layers/database` and `layers/utils` with `nodejs/node_modules/<name>` at the root, uploads them to `tenant-admin-api/<v>/layers/<name>.zip`, calls `aws lambda publish-layer-version` for each (layer names `ccsuite-<env>-tenantadmin-database` and `-utils`) and writes the two ARNs to `tenant-admin-api/<v>/layers.json` as `{ databaseLayerArn, utilsLayerArn }`. Same shape as Maestra, so ADMIN's reader is one function. A new adapter `aws-cli-layers.ts` mirrors Maestra's; arguments are validated, nothing is interpolated into a shell. `layers.json` is part of the complete API release, so a failure while publishing a layer leaves the pointer where it was.

### D4. Customer template: layers, no VPC, TLS
A tenant-admin wrapper over `toCustomerTemplate` declares `DatabaseLayerArn` and `UtilsLayerArn`, sets both on every function by `Ref`, removes any `VpcConfig`, and adds `PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem`. It declares no network parameter and writes no literal ARN, subnet or group. The generic `customer-template.ts` is the file both repositories share and stays unchanged. `customer-template-options.ts` is each unit's own file (it differs between the repositories), so the TLS variables are added to the tenant admin's options, as Maestra has them in its own.

### D5. Two pipelines, one source, no path filter
`template-release-api.yml` and `template-release-web.yml` live in `backend/deploy/release-pipeline/`, are created once by hand, and have the structure of Maestra's `template-release.yml` (artifact bucket with 30 day expiry, CodeBuild project outside the VPC, CodePipeline with a CodeStar source on the QA branch). Parameters keep the Spanish names of the existing stacks (`NombreSistema`, `Ambiente`, `RepositorioBackend`, `ConexionGithubArn`, `RamaBackend`, `BucketReleases`); the repository is `CC_SUIT_TENANT_ADMIN` for both, and the web template adds `RutaFrontend` (default `frontend`). Both pipelines start on every push to the branch: a console-only push republishes the API too. Accepted for QA because each release is cheap and complete; a path filter is OQ-TR2.

### D6. Least privilege per unit
- API role: `s3:PutObject/GetObject` on `<bucket>/tenant-admin-api/*` only, `lambda:PublishLayerVersion` on `layer:ccsuite-<env>-tenantadmin-*` only, `ssm:GetParameter` on the one bucket-name parameter.
- Web role: `s3:PutObject/GetObject` on `<bucket>/web/*` only, the SSM read, nothing on Lambda.
Neither can write a stack, a role, a database or the other unit's keys. Tests assert the parsed template.

### D7. Web build and publication
`buildspec.release-web.yaml` installs `frontend` and `backend` from their lockfiles, runs the console unit suite and `npm run release:publish:web` (`build:release` strips the page's own CSP; `config.json` is never published because the run writes one per customer). `template.qa.yml` is uploaded unchanged as `web/<v>/template.yml`. The pointer `web/latest.json` moves last. `web/<v>/site/index.html` is the last site object, as today.

### D8. ADMIN side
`requiredUnitKeys('tenant-admin-api', v)` adds `layers.json`; `layersKey` takes the unit; the step that deploys the tenant admin stack reads it and passes `DatabaseLayerArn` and `UtilsLayerArn`, failing with `release_layers_invalid` as the Maestra step does. The parameters sent equal the declared parameters of the generated template (the existing contract test). The deployment and executor policies already allow `ccsuite-<env>-*` layers (Maestra task 7.3); this change adds a test that the tenant admin layer names are covered and does not widen the policy.

## Risks / Trade-offs

- [A customer stack from this release does not serve traffic yet] → stated as a non-goal; the AWS adapters change follows; no customer is created from this release before it lands.
- [Both pipelines run on every push] → cheap in QA; OQ-TR2 for a filter.
- [A web release can be newer than the API release it was tested with] → same trade-off as Maestra D9; ADMIN pins the combination in a manifest, and a bad manifest is replaced by the next push.
- [Layer versions accumulate] → housekeeping task outside this change, as in Maestra.
- [Drift between the generic `release-publication.ts` of both repositories] → untouched here; the wrappers are tenant-admin only.
- [Pipelines are created by hand] → creating AWS resources needs the user's explicit approval; the change lands the templates and verifies them with tests, never deploys them.

## Migration Plan

1. Land the publication wrappers, the layer adapter and the template changes with their tests (no AWS call).
2. Land the buildspecs and the two templates with their tests.
3. Land the ADMIN reader and step changes.
4. With the user's approval, create the two stacks once in QA, push to the QA branch and check that both releases appear complete in the bucket and that a run of ADMIN composes a manifest from the three units.

Rollback: nothing is deployed by this change; reverting the commits restores the manual publication. A created stack is deleted like any stack. The old shared `latest.json` object, if any, is left in the bucket and ignored.

## Open Questions

- **OQ-TR1** QA branch that triggers both pipelines in `CC_SUIT_TENANT_ADMIN`. Default `qa` (as ADMIN and Maestra). **Decided 2026-12-13 by the user: `qa`.** It exists in `NexiaCL/CC_SUIT_TENANT_ADMIN` and points to `700988f`, the same commit as `develop`, so it holds none of this change until it is committed and pushed (task 12.2).
- **OQ-TR2** Filter each pipeline by path (`backend/**` and `frontend/**`) so a push to one folder does not rebuild the other unit. Default: no filter.
- **OQ-TR3** Remove the generic `release-publication.ts` and its tests from both repositories once nothing imports it. Default: later, as housekeeping.
- **OQ-TR4** (widened 2026-12-13 after the first real builds and a simulation of a clean checkout) `npm run test:unit` of `CC_SUIT_TENANT_ADMIN/backend` is not ready for a build that receives a zip with no `.git` and no `.serverless/`. Three suites fail there: (a) `tests/shared/hooks.test.ts`, described below; (b) `tests/scaffold/repository-layout.test.ts`, which walks up looking for a `.git` directory and throws when there is none (CodePipeline hands CodeBuild a zip); (c) `deploy/release/customer-template.contract.test.ts`, whose skipped `describe` still read `.serverless/` — fixed in this change by reading it in `beforeAll`. For (b) either skip when there is no `.git` or ask CodePipeline for `OutputArtifactFormat: CODEBUILD_CLONE_REF` (a full clone, which also adds permissions on the connection to the build role). Original text of (a): two tests of the suite fail and predate this change: the two tests of `tests/shared/hooks.test.ts` that expect the pre-commit and pre-push hooks to block, which `.githooks/DISABLED` (decision of 2026-12-12) switches off. The API pipeline runs that suite and publishes nothing when it is red, so it would be red on every push. The owner decides before the stack is created: adapt those two tests to the disabled hooks, remove `.githooks/DISABLED`, or run a narrower command in the buildspec. This change does not decide it. **Resolved 2026-12-15:** commit `2cefa87` on `qa` ("run the unit suite without .git and without the hooks switch-off marker") adapted both suites; build 8ee1c4af of the API pipeline ran `test:unit` green (123 suites passed, 2 skipped; `hooks.test.ts` and `repository-layout.test.ts` PASS) and published. **Resolved 2026-12-14:** (a) the fixture of the hooks test leaves `.githooks/DISABLED` out when it copies the hooks, so the test no longer depends on that decision; (b) the root is computed from the path of the test (`backend/tests/scaffold` three levels up), not found through `.git`. Simulation of a source archive without `.git`: `package:layers` and `test:unit` pass apart from `http-master-feed.test.ts`, which failed once in a full run under load and passed 6 of 6 alone (to watch in CodeBuild, small compute). Found the same day: 60 files of the unit (`layers/`, `tsconfig.release.json`, `deploy/database/`, …) were only marked intent-to-add (`git add -N`), so the commit on `qa` did not carry them and `package:layers` failed with TS5058; they have to be added and committed.
