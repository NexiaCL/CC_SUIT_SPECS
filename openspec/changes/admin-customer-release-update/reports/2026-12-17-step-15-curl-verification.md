# Step 15: curl verification of the release update API (local stage)

Run: 2026-12-17 17:16. Backend `ADAPTERS=local`, database `cc_admin` of the local compose, release folder and pins written by `frontend/e2e/support/seed.mjs`.

## 15.1 Environment

```
seed: created ana (sales) <ana@vendor.example>
seed: created ben (support) <ben@vendor.example>
seed: created carla (support) <carla@vendor.example>
seed: created audrey (vendor_auditor) <audrey@vendor.example>
seed: releases written and release-demo pinned to m-d716e0522ad84037
```

Tenants: `release-demo` active, `pending-demo` pending. Tenant administrator token obtained: no.

Database baseline after the setup: `release_update=0 steps=0 audit_release=0 provisioning_run=1 provisioning_step=0 audit_total=14`

## 15.2 Current release

```
curl -s -X GET http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release -H 'authorization: Bearer <token>'
-> 200 {"release": "m-d716e0522ad84037", "versions": {"tenant-admin-api": "a1", "maestra": "b1", "web": "c1", "catalogue-web": "d1"}, "latest": {"tenant-admin-api": "a1", "maestra": "b1", "web": "c2", "catalogue-web": "d1"}, "open_update_id": null}
```
- **PASS** sales reads the release: expected 200, got 200
- **PASS** web is c1 and its latest is c2, no open update

```
curl -s -X GET http://127.0.0.1:3100/platform/tenants/not-a-uuid/release -H 'authorization: Bearer <token>'
-> 404 {"error": {"code": "TENANT_NOT_FOUND", "message": "The tenant does not exist"}}
```
- **PASS** malformed id: expected 404, got 404

```
curl -s -X GET http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release
-> 401 {"error": {"code": "UNAUTHENTICATED", "message": "A valid bearer token is required"}}
```
- **PASS** no token: expected 401, got 401

## 15.3 Preview

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/preview -H 'authorization: Bearer <token>' -d '{}'
-> 200 {"current": {"release": "m-d716e0522ad84037", "versions": {"tenant-admin-api": "a1", "maestra": "b1", "web": "c1", "catalogue-web": "d1"}}, "target": {"release": "m-014466f1c3109a3e", "versions": {"tenant-admin-api": "a1", "maestra": "b1", "web": "c2", "catalogue-web": "d1"}}, "units": [{"unit": "tenant-admin-api", "current": "a1", "target": "a1", "choice": "latest", "changed": false}, {"unit": "maestra", "current": "b1", "target": "b1", "choice": "latest", "changed": false}, {"unit": "web", "current": "c1", "target": "c2", "choice": "latest", "changed": true}, {"unit": "catalogue-web", "current": "d1", "target": "d1", "choice": "latest", "changed": false}], "steps": ["pin-release", "tenant-
```
- **PASS** default preview: expected 200, got 200
- **PASS** only web changes, steps pin-release, tenant-admin-web, smoke-checks

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/preview -H 'authorization: Bearer <token>' -d '{"units": {"web": "c0"}}'
-> 200 {"current": {"release": "m-d716e0522ad84037", "versions": {"tenant-admin-api": "a1", "maestra": "b1", "web": "c1", "catalogue-web": "d1"}}, "target": {"release": "m-de541d96874b8b70", "versions": {"tenant-admin-api": "a1", "maestra": "b1", "web": "c0", "catalogue-web": "d1"}}, "units": [{"unit": "tenant-admin-api", "current": "a1", "target": "a1", "choice": "keep", "changed": false}, {"unit": "maestra", "current": "b1", "target": "b1", "choice": "keep", "changed": false}, {"unit": "web", "current": "c1", "target": "c0", "choice": "explicit", "changed": true}, {"unit": "catalogue-web", "current": "d1", "target": "d1", "choice": "keep", "changed": false}], "steps": ["pin-release", "tenant-admi
```
- **PASS** explicit older web version: expected 200, got 200
- **PASS** web target c0 with choice explicit

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/preview -H 'authorization: Bearer <token>' -d '{"units": {"maestra": "b0"}}'
-> 200 {"current": {"release": "m-d716e0522ad84037", "versions": {"tenant-admin-api": "a1", "maestra": "b1", "web": "c1", "catalogue-web": "d1"}}, "target": {"release": "m-e60b10decad74d28", "versions": {"tenant-admin-api": "a1", "maestra": "b0", "web": "c1", "catalogue-web": "d1"}}, "units": [{"unit": "tenant-admin-api", "current": "a1", "target": "a1", "choice": "keep", "changed": false}, {"unit": "maestra", "current": "b1", "target": "b0", "choice": "explicit", "changed": true}, {"unit": "web", "current": "c1", "target": "c1", "choice": "keep", "changed": false}, {"unit": "catalogue-web", "current": "d1", "target": "d1", "choice": "keep", "changed": false}], "steps": ["pin-release", "migrations"
```
- **PASS** a service unit to an explicit version: expected 200, got 200
- **PASS** warning rollback_keeps_schema for maestra

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/preview -H 'authorization: Bearer <token>' -d '{"units": {"web": "../x"}}'
-> 422 {"error": {"code": "RELEASE_INVALID", "message": "The release version is not valid"}}
```
- **PASS** malformed version: expected 422 RELEASE_INVALID, got 422

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/preview -H 'authorization: Bearer <token>' -d '{"units": {"web": "c9"}}'
-> 422 {"error": {"code": "RELEASE_NOT_FOUND", "message": "The release web c9 is not published"}}
```
- **PASS** unpublished version: expected 422 RELEASE_NOT_FOUND, got 422

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/preview -H 'authorization: Bearer <token>' -d '{"units": {"database": "latest"}}'
-> 422 {"error": {"code": "UNKNOWN_UNIT", "message": "The unit is not a release unit"}}
```
- **PASS** unknown unit: expected 422 UNKNOWN_UNIT, got 422

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/preview -H 'authorization: Bearer <token>' -d '{}'
-> 403 {"error": {"code": "FORBIDDEN", "message": "The caller is not allowed to do this"}}
```
- **PASS** sales is refused: expected 403, got 403

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/bc69d95a-7d27-4b63-bffb-7349ca735a81/release-updates/preview -H 'authorization: Bearer <token>' -d '{}'
-> 409 {"error": {"code": "TENANT_NOT_ACTIVE", "message": "Only an active customer can be updated"}}
```
- **PASS** tenant not active: expected 409 TENANT_NOT_ACTIVE, got 409
- **PASS** the previews changed no row or audit entry: `release_update=0 steps=0 audit_release=0 provisioning_run=1 provisioning_step=0 audit_total=14` equals `release_update=0 steps=0 audit_release=0 provisioning_run=1 provisioning_step=0 audit_total=14`

## 15.4 Request an update

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates -H 'authorization: Bearer <token>' -d '{"expected_target_release": "m-014466f1c3109a3e"}'
-> 403 {"error": {"code": "FORBIDDEN", "message": "The caller is not allowed to do this"}}
```
- **PASS** sales is refused: expected 403, got 403

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/bc69d95a-7d27-4b63-bffb-7349ca735a81/release-updates -H 'authorization: Bearer <token>' -d '{"expected_target_release": "m-014466f1c3109a3e"}'
-> 409 {"error": {"code": "TENANT_NOT_ACTIVE", "message": "Only an active customer can be updated"}}
```
- **PASS** tenant not active: expected 409 TENANT_NOT_ACTIVE, got 409

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates -H 'authorization: Bearer <token>' -d '{"expected_target_release": "m-0123456789abcdef"}'
-> 409 {"error": {"code": "PREVIEW_STALE", "message": "The release changed after the preview: preview it again"}}
```
- **PASS** stale expected release: expected 409 PREVIEW_STALE, got 409

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates -H 'authorization: Bearer <token>' -d '{}'
-> 422 {"error": {"code": "VALIDATION_ERROR", "message": "expected_target_release is required"}}
```
- **PASS** missing expected release: expected 422, got 422

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates -H 'authorization: Bearer <token>' -d '{"units": {"web": "c1"}, "expected_target_release": "m-d716e0522ad84037"}'
-> 422 {"error": {"code": "NOTHING_TO_UPDATE", "message": "Every unit is already at its target version"}}
```
- **PASS** nothing to update: expected 422 NOTHING_TO_UPDATE, got 422

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates -H 'authorization: Bearer <token>' -d '{"expected_target_release": "m-014466f1c3109a3e"}'
-> 202 {"update": {"id": "f43f9797-c8d5-4d2d-805c-98c2669cbc7c", "status": "pending", "from_release": "m-d716e0522ad84037", "to_release": "m-014466f1c3109a3e", "units": ["web"], "steps": ["pin-release", "tenant-admin-web", "smoke-checks"]}, "provisioning_queue": "queued"}
```
- **PASS** update accepted: expected 202, got 202
- **PASS** pending with units [web]: provisioning_queue = queued (the local queue only logs)

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates -H 'authorization: Bearer <token>' -d '{"expected_target_release": "m-014466f1c3109a3e"}'
-> 409 {"error": {"code": "UPDATE_IN_PROGRESS", "message": "An update of the customer is already open: f43f9797-c8d5-4d2d-805c-98c2669cbc7c"}}
```
- **PASS** the same request again: expected 409 UPDATE_IN_PROGRESS, got 409
- audit: `release_update.requested by staff`
- steps: `1 pin-release pending, 2 tenant-admin-web pending, 3 smoke-checks pending`

## 15.5 Reads and retry

```
curl -s -X GET http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates -H 'authorization: Bearer <token>'
-> 200 {"updates": [{"id": "f43f9797-c8d5-4d2d-805c-98c2669cbc7c", "status": "pending", "from_release": "m-d716e0522ad84037", "from_versions": {"web": "c1", "maestra": "b1", "catalogue-web": "d1", "tenant-admin-api": "a1"}, "to_release": "m-014466f1c3109a3e", "to_versions": {"web": "c2", "maestra": "b1", "catalogue-web": "d1", "tenant-admin-api": "a1"}, "units": ["web"], "requested_by": {"id": "93375300-67a4-4a2c-ad4d-0d7bca44c21f", "email": "ben@vendor.example"}, "requested_at": "2026-12-17T20:17:10.987Z", "started_at": null, "finished_at": null}]}
```
- **PASS** list: expected 200, got 200
- **PASS** one update, requested by ben

```
curl -s -X GET http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates?limit=0 -H 'authorization: Bearer <token>'
-> 422 {"error": {"code": "VALIDATION_FAILED", "message": "Invalid value for: limit"}}
```
- **PASS** limit 0: expected 422, got 422

```
curl -s -X GET http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/f43f9797-c8d5-4d2d-805c-98c2669cbc7c -H 'authorization: Bearer <token>'
-> 200 {"update": {"id": "f43f9797-c8d5-4d2d-805c-98c2669cbc7c", "status": "pending", "from_release": "m-d716e0522ad84037", "from_versions": {"web": "c1", "maestra": "b1", "catalogue-web": "d1", "tenant-admin-api": "a1"}, "to_release": "m-014466f1c3109a3e", "to_versions": {"web": "c2", "maestra": "b1", "catalogue-web": "d1", "tenant-admin-api": "a1"}, "units": ["web"], "requested_by": {"id": "93375300-67a4-4a2c-ad4d-0d7bca44c21f", "email": "ben@vendor.example"}, "requested_at": "2026-12-17T20:17:10.987Z", "started_at": null, "finished_at": null}, "steps": [{"key": "pin-release", "label_key": "provisioning.step.pin-release", "status": "pending", "attempt": 0, "started_at": null, "finished_at": null,
```
- **PASS** one update with its steps: expected 200, got 200
- **PASS** three steps with their labels

```
curl -s -X GET http://127.0.0.1:3100/platform/tenants/bc69d95a-7d27-4b63-bffb-7349ca735a81/release-updates/f43f9797-c8d5-4d2d-805c-98c2669cbc7c -H 'authorization: Bearer <token>'
-> 404 {"error": {"code": "UPDATE_NOT_FOUND", "message": "The customer has no such release update"}}
```
- **PASS** an update of another tenant: expected 404 UPDATE_NOT_FOUND, got 404

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/f43f9797-c8d5-4d2d-805c-98c2669cbc7c/retry -H 'authorization: Bearer <token>'
-> 409 {"error": {"code": "UPDATE_NOT_FAILED", "message": "Only a failed release update can be retried"}}
```
- **PASS** retry a pending update: expected 409 UPDATE_NOT_FAILED, got 409

(the update above was set to `failed` at the web stack with SQL, as the plan says: the local stage has no worker)

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/f43f9797-c8d5-4d2d-805c-98c2669cbc7c/retry -H 'authorization: Bearer <token>'
-> 403 {"error": {"code": "FORBIDDEN", "message": "The caller is not allowed to do this"}}
```
- **PASS** sales cannot retry: expected 403, got 403

```
curl -s -X POST http://127.0.0.1:3100/platform/tenants/7e66511e-b6b1-443f-9c69-157189f95608/release-updates/f43f9797-c8d5-4d2d-805c-98c2669cbc7c/retry -H 'authorization: Bearer <token>'
-> 202 {"status": "pending", "provisioning_queue": "queued"}
```
- **PASS** retry a failed update: expected 202, got 202
- after the retry: status `pending`, steps `pin-release succeeded attempt 1, tenant-admin-web failed attempt 1, smoke-checks pending attempt 0`
- audit: `release_update.requested, release_update.retried`
- **PASS** the provisioning run is untouched: succeeded, finished_at set: true

## Result

All checks passed.

## 15.6 Restore

After the run the database was reset with `npm run db:reset`, `backend/.local` was removed and the servers were stopped. Baseline
afterwards: `release_update=0 release_update_step=0 provisioning_run=0 provisioning_step=0 platform_audit=0 tenant=0`.

## Notes

- The token of the administrator of a customer could not be obtained by the script (the invitation was in the mailbox, but the
  sign-in body of the tenant API differs from the one the script sent). That refusal is covered by the database test
  `retry-and-reads.db.test.ts` (case "refuses the token of the administrator of the customer on every route of the updates"),
  which signs in as the administrator with the real helpers and gets a 4xx, never a 404, on the six routes, with nothing queued.
- The local queue only logs, so `provisioning_queue` is `queued` here whether or not a worker exists.
