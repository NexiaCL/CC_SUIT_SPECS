# Step A12 Report - Port of group A to the deployed line of ADMIN

Date: 2026-12-17. Worktree `.factory-worktrees/e1-k2-device/CC_SUIT_ADMIN`, branch `feature/admin-device-credential-k2`, one
commit (`79b92b9`) on `origin/qa` (`4fcda43`). Node 22.22.3. Local PostgreSQL 55432, database `cc_admin`, reset with the changelog
of the deployed line plus the two new changesets (changelog 25 rows).

## What differed and what was done

| Difference of the deployed line | What the port did |
|---|---|
| Backend in `backend/`, `docs/` and `CLAUDE.md` at the root | The diff of the 11 commits was split in two and applied with `--directory=backend` and at the root, with a three-way merge |
| Data access through `layers/database` (`withTenant(deps.tenantDb, ...)`, `TransactionUnit`) | `issueDeviceCredential`, `revokeDeviceCredential` and `exchangeDeviceCredential` use `withTenant(deps.tenantDb, ...)` and `tx.query` for the advisory lock, the supersede and the replay insert; the answers, the order of the checks and the audit are unchanged |
| Changesets `0019` and `0020` already taken | Renamed `0024` and `0025`; the migration test and the spec follow |
| `payloadTooLarge` in the `utils` layer | imported from `utils` |
| Secrets of a stage are created by the bootstrap build | `k2-issue-key-tenant-admin` is the fifth bootstrap secret; `params.qa.yml` reads it; the AWS configuration tests name the variable |
| Routes of the table: 31 | 34 with the three device routes; the `httpApi` events are in `serverless.yml` |
| Pool fakes (`tenantPool`) in three tests | `untouchableDb()` (a handle that counts any use and throws) |

## Results

| Check | Result |
|---|---|
| typecheck, lint, changelog check, shared drift check | ok |
| Unit tests | 1,729 passed, 4 skipped |
| Database tests (`--runInBand`) | **70 suites, 885 tests passed**, including issue, revoke, exchange, the tables and their isolation, the token confusion and the route table |
| `npm run check:secrets` | fails on `frontend/e2e/release-update.spec.ts:44` (`PGPASSWORD=...`): the file is on `origin/qa` and the same check fails on the unmodified checkout of `qa`. Not part of this change; the commit hooks are disabled in this repository |
| `npx serverless package --stage local` | fails with "The security token included in the request is invalid" also on the unmodified `qa`: the container-image function `provisioningWorker` needs AWS credentials. The packaging check of A6.3 therefore cannot run offline on this line; the zip of the `api` function builds |

## Manual check (A12.6)

The curl script of A9 ran against this build: issue 201 `no-store`, a second issue (generation 2) supersedes the first, the old credential
is `DEVICE_CREDENTIAL_REVOKED`, the exchange gives a verifiable RS256 token, the replayed proof is `DEVICE_CREDENTIAL_INVALID`, a stale
proof is `DEVICE_PROOF_STALE`, revoke answers 204 twice, a branch server for `tenant-admin` is 403, a private key member is 422, no secret
in the log. The T8 script then ran TENANT_ADMIN against this ADMIN: enrolment with the real issuer, the exchange, the K9 heartbeat with the
token (202), 503 `ISSUER_UNAVAILABLE` with ADMIN stopped and the same PIN enrolling afterwards. One heartbeat answered 429
`TOO_FREQUENT` because the script ran faster than the minimum interval between heartbeats of one node; nothing to fix.

Both local databases were cleared afterwards (every transactional table at 0 rows).
