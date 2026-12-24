# Step 9: unit and database verification

Change `maestra-aws-runtime-adapters`, tasks 9.1 to 9.4. Run on 2026-12-13 on Node 22.22.3, branch
`feature/maestra-aws-runtime-adapters` of `CC_SUIT_MAESTRA` and `CC_SUIT_ADMIN` (nothing committed). No AWS call was made.

## Results

| Repo | Suite | Suites | Tests | Baseline | Time |
| --- | --- | --- | --- | --- | --- |
| MAESTRA | unit | 126 | 1684 (1674 passed, 10 skipped) | 118 / 1593 | n/a |
| MAESTRA | database | 69 | 827 passed | 824 | 785 s |
| ADMIN | unit | 105 | 1224 passed | n/a | n/a |
| ADMIN | database | 60 | 632 passed | n/a | 423 s |

- `typecheck`, `lint`, `check:changelog`, `check:vectors` and `check-shared-drift.sh` pass in MAESTRA; `typecheck` and
  `lint` pass in ADMIN.
- The database indicators of the Compose database were 0 before and after the runs.

## Findings

- `@aws-sdk/client-ssm` had to move to `dependencies`: the `package-content` test loads every handler from the zip and
  failed without it. The zip grew from 2.7 to 5.9 MB.
- `check:secrets` reports a false positive at `backend/deploy/database/provision-database.sh:49` (a `printf` with
  `password=%s`, phase 1 code, no secret in it). Not touched by this change.

## What was not checked

The real SSM client, the layers, the VPC-less functions and the invocation of `tenantBootstrap` by the run need AWS;
they are first exercised by the QA customer of task 15.1 of `tenant-provisioning-automation`.
