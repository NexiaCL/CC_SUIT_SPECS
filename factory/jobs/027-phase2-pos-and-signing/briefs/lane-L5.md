# Lane L5 brief: cloud sync ingest, operator directory, K5 events, gateway (job 027g-wave2-L5-cloud-sync)

Repo: CC_SUIT_POS (agent cc-pos-agent). Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-L5/CC_SUIT_POS`, branch `factory/027-L5`, from the tag `027-wave-2-base` of the integration branch `factory/027-phase2-pos-and-signing`. Node 22 (`/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin`). This is a DB lane: databases `pos_sync` and `pos_gateway` in the POS container (see `compose.yaml`, `docker/`, the docker-slots doc); another Docker VM is already running on the machine, so check `docker ps` first and reuse the POS container if it is up. First thing: `npm ci` (keep node_modules out of git). Siblings read-only through `VENDOR_SIBLINGS_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/027-siblings`.

Changes, in this order (specs in `openspec/changes/<change>/` of the specs workspace):
| Session | Change | tasks.md sections |
|---|---|---|
| S1 | pos-sync-ingest-service (P12) | 0 to 3 |
| S2 | P12 | 4 to 6 |
| S3 | pos-cloud-operator-directory (P05) | 0 to 4 |
| S4 | pos-sync-sale-events-k5 (P13) | 0 to 4 (task 1.4 replaces the provisional `contracts/k5/sale-body-expectation.json` of the integration branch; keep its path format compatible with `packages/pos-core/src/sale/upload-body.test.ts`) |
| S5 | pos-sync-hint-gateway (P16) | 0 to 6 |

Owned paths: `services/sync/**` (including `src/{core,operators,events}/`, `db/changelog/{core,operators,events}/`), `packages/sync-store-pg/**`, `packages/cloud-kit/**`, `contracts/k5/**`, `services/gateway/**`. Frozen inputs: E5 `contracts/sync-v1/**` and `@cc-suit/sync-core` contract, `vendor/**`. Check with `node scripts/check-lane-ownership.mjs L5 --base 027-wave-2-base`; if the lane id is missing in `ownership.json`, report it, do not edit it. P12 and P16 are security sensitive: tenancy, auth and quarantine rules must be test-first and the mutation spot checks the tasks ask for are in scope for the build sections.

Orchestrator rules for this job (user decision): the lane gate sections (review of existing tests, full run, curl, E2E, docs, gate) are NOT part of this brief; skip them and leave them unticked. TDD per section, run only the tests you need, tick boxes with build notes in the specs repo, commit code in the worktree with English conventional messages ending with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. The machine is loaded by unrelated processes: timing tests can fail under load, rerun in isolation and record both, never relax a spec limit. If a task needs a file outside the owned paths, record it and stop that task. Do as many sessions in order as your budget allows and report where you stopped.
