## Why

The release of the tenant admin is still published by hand and in the old layout. `release:publish` and `release:publish:web` of `CC_SUIT_TENANT_ADMIN` upload under one shared pointer `latest.json` that moves only when `tenant-admin-api`, `maestra` and `web` are all at the same version, which one pipeline per repository can no longer produce. ADMIN already reads a pointer per unit (`<unit>/latest.json`) and composes a release manifest (`maestra-aws-runtime-adapters`, D9); that change left "the tenant admin publication moves to the same per-unit layout in its own change". The release also carries no layers, so a customer stack built from it cannot load `sequelize` or `pg` (known gap OQ-T2 of `tenantadmin-backend-sequelize-layers`). MAESTRA already has the pipeline; the tenant admin does not.

## What Changes

- **Per-unit publication** for `tenant-admin-api` and `web`: each unit publishes under its own version `<UTC yyyymmddThhmmss>-<sha7>` and moves only its own pointer, last, after its own objects are complete. The shared `latest.json` is gone.
- **Layers in the API release**: the `database` and `utils` layer packages are zipped, uploaded and published as layer versions named `ccsuite-<env>-tenantadmin-*`; their ARNs go to `tenant-admin-api/<version>/layers.json`. The customer template declares two layer parameters and references them in every function, runs outside the VPC and gets the TLS variables, as the Maestra template does.
- **Two release pipelines**, created once by hand, each CodePipeline + CodeBuild on a push to the QA branch of `CC_SUIT_TENANT_ADMIN`: `template-release-api.yml` (installs, runs the unit suite, publishes `tenant-admin-api`) and `template-release-web.yml` (builds the console with `build:release`, publishes `web`). A red suite publishes nothing and moves no pointer. Nobody runs a `release:publish` by hand.
- **Cross-repo (ADMIN)**: `layers.json` becomes required for `tenant-admin-api` as well; the tenant admin stack gets the two layer ARNs; the executor and deployment role policies already cover `ccsuite-<env>-*` layers and are checked, not widened.
- **Not changed**: `frontend/cloudformation/template.qa.yml`. It is the QA site of the console and also the unchanged template the web release publishes; the web release pipeline is a new, separate stack.
- **Not changed**: the AWS adapters of the tenant admin runtime (`ADAPTERS=local` check, SSM reader, bootstrap of its tenant). That is the tenant admin half of OQ-14 of `tenant-provisioning-automation`, its own change.

## Capabilities

### New Capabilities
- `tenantadmin-customer-release-package`: what the release of the tenant admin API unit contains (package, template, changelog, layers and `layers.json`), its version, its own pointer, and what the customer template needs to run (layers, no VPC, TLS, parameters).
- `tenantadmin-web-release-package`: what the release of the web unit contains and how it is versioned and pointed to, independent of the API unit.
- `tenantadmin-release-pipelines`: the two pipelines that produce those releases on every change of the QA branch, their roles (least privilege per unit) and their failure behavior.

### Modified Capabilities
<!-- None in openspec/specs: the per-unit layout is defined by maestra-customer-release-package of the change maestra-aws-runtime-adapters, which this change follows. ADMIN's side is covered by a requirement in tenantadmin-customer-release-package. -->

## Impact

- Code (`CC_SUIT_TENANT_ADMIN/backend`): `deploy/release/` (per-unit publication for both units, `aws-cli-layers.ts`, `publish-release.ts`, `publish-web-release.ts`, `customer-template*.ts` for the layers), new `deploy/release-pipeline/` (`buildspec.release-api.yaml`, `buildspec.release-web.yaml`, `template-release-api.yml`, `template-release-web.yml`), `package.json`, `deploy/README.md`.
- Code (`CC_SUIT_ADMIN/backend`): `src/provisioning/release-layout.ts` (`layers.json` for the tenant admin unit), the stack steps (layer parameters of the tenant admin stack), their tests.
- AWS: two CodeBuild projects with roles and a source trigger, created once by hand; one layer version pair per API release.
- Not in this change: the tenant admin AWS runtime adapters, removal of old layer versions, creating a real customer (task 15.1 of `tenant-provisioning-automation`).
