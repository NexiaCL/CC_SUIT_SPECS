# M05 step 10: manual endpoint testing (2026-12-25, lane l6)

## 10.1 N/A

The engine has no HTTP server in this change (M06 builds it). The curl step is run by M06 against the same engine.

## 10.2 The kill test by hand with a fixed seed

Command (project `mfl4-l6`, database port 55444, instead of `027-cc-suit-mfl` and 55436 as the brief of run 4 says; `npm run test:kill` does not exist because `packages/mfl-core/package.json` is not an owned path, so the jest command is run directly):

```
SEED=7 bash scripts/with-docker-slot.sh npx jest -c services/local-instance/jest.db.config.cjs --runInBand packages/mfl-core/src/pg/kill-tests
```

Invariant line printed:

```
seed 7 delay 36 ms: documents 0, records 0, outbox 0, audit 0, assigned 0, max number 0, acknowledged 0
```

Seed 7 kills the child 36 ms after its `ready` line, before the first commit, so the run proves "killed before commit leaves nothing": all counts are equal at 0 and the chain verifies. The full run (seeds 1 to 100) made 141 documents with the same equality after every kill (see the build report).

Database state after `db:destroy`: the container, its volume and the network of project `mfl4-l6` are removed (recorded in the step 9 report).
