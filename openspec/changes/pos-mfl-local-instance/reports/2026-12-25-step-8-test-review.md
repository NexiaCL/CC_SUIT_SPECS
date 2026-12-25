# Step 8: review of the tests of M06 (lane l6c, run 6)

Date 2026-12-25. Repo `CC_SUIT_MFL`, branch `mfl6/l6c`. File names are relative to `services/local-instance/` unless a package is named.

## 8.1 Scenario to test

| Spec | Scenario | Test file |
|---|---|---|
| server | Unknown operation, Method, Body limits, Envelopes never mixed | `src/server.test.ts` (fiscal group, instance group), `src/http/express-adapter.test.ts` |
| server | Degraded | `tests/wiring/instance.db.test.ts` (restore flag: health `degraded`, status blocker) |
| server | Database down, Health is rate limited | `src/server.test.ts` (health) |
| server | Pin, Refuse insecure start | `src/tls.test.ts`, `src/config.test.ts`; start with a certificate in the step 10 report |
| server | Image scan | step 10 report (hand run of the scan on the final image: 0 findings); `npm run check:image` is red, see the step 9 report |
| server | Suite (57 conformance cases over HTTP) | not built (7.1) |
| lan | No credential, Golden request, Each binding fails alone, Registration pinning, Token grace, Wrong store, Replay memory, No log of secrets | `src/auth/lan-authenticator.test.ts`, `src/auth/jti-store.test.ts`, `src/devices/devices.db.test.ts` |
| lan | Happy path, Uniform refusal, Lock, Key checks, A-1 member, Key mismatch 422, No registered key, Re-registration, Renewal, Administrator routes, Entropy, Tables | `src/devices/devices.db.test.ts`, `src/db/isolation.isolation.test.ts` |
| custody | Install and sign | `src/custody/install.db.test.ts` (real keystore and CAF, open through `useSigningMaterial`); `src/leases/restore.db.test.ts` (150 real signs through the engine, verified by the plug-in) |
| custody | At rest | `src/custody/sealed-key-custody.db.test.ts`, `src/custody/install.db.test.ts`, `src/backends/item-store.db.test.ts` (identity), `src/custody/no-export.test.ts` (sidecar) |
| custody | Wrong sealing key, Moved row, Revoked and expired, CAF by number | `src/custody/sealed-key-custody.db.test.ts`, `src/custody/sealing.test.ts`, `src/custody/install.db.test.ts` |
| custody | Wrong delivery id or key, Fingerprint mismatch, Rotation, Lease member required, Unknown plaintext field, Both algorithms | `src/custody/install.db.test.ts`, `src/custody/delivery-plaintext.test.ts` |
| custody | Binding, Public key shape, No private bytes | `src/identity/instance-identity.test.ts`, `src/custody/no-export.test.ts` |
| custody | Exchange and renewal, Failure backoff | `src/identity/k2-token-client.test.ts` ("the relay SHALL pause" is in `src/relay/relay.db.test.ts`) |
| lease | Install, Backward lease, Needs, Exhausted | `src/leases/leases.test.ts` (Exhausted: the need is published by `evaluate`; the sign answer `LEASE_EXHAUSTED` is covered by the engine tests of M05) |
| lease | Database restore, Renewal ends it, Tampered sidecar, Sidecar unwritable | `src/leases/restore.db.test.ts` (plus the missing-sidecar case) |
| lease | Cost recorded | `src/leases/latency.db.test.ts` (100 signs in the gate; the 1,000 run is in the step 9 report) |
| relay | Normal, Maximum size, Duplicate ack, Definitive rejection, Outage and recovery | `src/relay/relay.db.test.ts` |
| relay | Status results | `src/relay/relay.db.test.ts` (written to the row and read through the instance reads); the `submissionStatus` port call over it is the engine's |
| relay | Settings: before the first answer, first answer replaces, failure keeps the cache, no call to the settings operation | `src/relay/http-submitter.test.ts` |
| extension | Backend seams, Narrowing | `src/host.test.ts` (hash test of `src/extensions/**` against the E6 commit) |

Gaps: the conformance suite over HTTP and the FP-X sweep (7.1, 7.2); the `LeaseNeeds` and relay loops are driven by calling `evaluate` and `tick` (the timers are `unref`'d and started in `lifecycle.onStart`, run by the wiring test only for the restore check); custody is not built on `ItemStore` (design note).

## 8.2 Order, ports, branch, `GIT_*`

- No test file shares state with another through a fixed name: each database file clears its own tables in `beforeEach` or builds a fresh runtime with its own temporary directory (the restore file gives every case its own sidecar directory; the tamper case that depended on the earlier case was made self-contained).
- The only fixed port is none: the wiring harness listens on port 0; the K2 stand-in too. Database ports come from `MFL_DB_PORT`.
- No test reads the branch name or runs `git`. The hash test of `src/extensions/**` compares against literal SHA-256 values recorded from the E6 commit.
- One order effect found and fixed: the restore test restored the dump with `--no-owner`, which left the tables owned by `postgres` and made the next file fail on `TRUNCATE` (permission denied). The restore keeps the owners now, and the slot database was reset once.

## 8.3 Mutation spot check

| Mutation (one line) | Spec scenario | Result |
|---|---|---|
| `LeaseInstaller` skips `store.installLease` | lease, Install | 3 tests failed in `leases.test.ts` |
| `verifyLanProof` skips the `htm` check | lan, Each binding fails alone | 1 failed in `lan-authenticator.test.ts` |
| fiscal group answers 200 for an unknown path | server, Unknown operation | 3 failed in `server.test.ts` |
| sidecar accepts any HMAC | lease, Tampered sidecar | 1 failed in `leases.test.ts` |
| `install` ignores the bound `cc-delivery` | custody, Wrong delivery id | 1 failed (`installs nothing for another deliveryId`), 13 passed |

Each mutation was restored with `git checkout` (clean tree afterwards). The first attempt of the last mutation removed the clause and broke the compile, so all tests failed; it was repeated with a behaviour change.
