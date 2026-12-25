# Handoff mfl1-l4 (MFL run 1, 2026-12-25)

- Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/mfl1/l4/CC_SUIT_MFL`, branch `mfl1/l4`, base `a0a1653`. Nothing pushed.
- Commits: `3e1b893` cloud-kit core and verifiers; `52a601d` tenant tables, K1 consumer, RLS registration, credential verifier; `0cde7b0` credentials, wiring, dev server, READMEs; `168c757` test-support link; `2ed515d` numbering; `5d5d0dd` envelope; `305f9d5` btree_gist.
- M03 `pos-mfl-tenancy-and-auth`: 50 of 54 ticked. Open: 6.2 and 6.3 (serverless `api` function, see requests), 8.3 (`npm run verify` stopped at fast steps plus db tests, no web-build or image-check), 8.7.
- M04 `pos-mfl-numbering-and-leases`: sections 0, 1, 2 and 3.1 done (14 of 62). Sections 3.2 onward not started; stopped at a section boundary. Section 5 needs `node-forge` and `fast-xml-parser` (not dependencies).
- Tests (real): cloud-kit 116 passed; fiscal-config 90 unit; numbering 94 (1,000 scenarios, 111,168 operations); service db project 22 passed; root `test:db` 53 passed; `verify:fast` steps 1 to 13 green, step 14 red only on `shared-files.test.ts` (fails on the base) and `compose-config.test.ts` (only with my port env).
- RLS isolation harness green for `tenant_state` and `k1_event_seen` (audit, probes, unregistered-table and leaky-runner self-tests).
- Assumptions: ports 55440, 56440 and project `mfl1-l4` from the run rules (tasks.md says 55436); ledger events `assign skip orphan submit accept reject annul`.
- Spec bugs (design.md "Build differences" of M03): sibling layout moved, no golden user token, device-only claims refused by the user verifier, no entitlement counters, service db project, `api` function not wired.
- Ownership: `check-ownership` ok (10 lanes); `check-lane-ownership L4 --base a0a1653`: `73 paths checked, 0 outside`.
- Requests: (1) relax `tests/services/serverless.test.ts` (only `health`) and add bundling so the `api` function can be wired; (2) a `@cc-suit/test-support` alias or a root db glob for `services/*/src/**/*.db.test.ts` (the service uses a symlink `services/fiscal-config/test-support/shared` and `jest.db.config.cjs`); (3) add `node-forge` and `fast-xml-parser` before M04 section 5; (4) `shared-files.test.ts` fails on the base.
- Docker: Docker Desktop was started; containers, volume and network of `mfl1-l4` destroyed (`db:destroy`), none left. Reports in each change `reports/`; glossary `build.py` run (52 changes, 3 in progress).
