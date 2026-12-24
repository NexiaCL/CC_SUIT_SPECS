# Step 11 and 12 Report - documentation and lane gate (P15)

- Date: 2026-12-23
- Change: pos-branch-server-sync-relay (P15), parallel run 3, lane `c15`
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/c15/CC_SUIT_POS`, branch `par/c15`

## Documentation (11.1 to 11.3, 11.5)

Commits `438c951` and `e2c410d` on `par/c15` (both changes share the files):
- `services/branch-server/README.md`: TLS modes and the pin (with the curl conversion), identity file, authentication chain, device key registration, relay (sync, K4 page relay, config relay), database, the P17 section (socket, hint, long poll, heartbeats, cloud link, budget rule), the table of variables and the decisions waiting for the orchestrator.
- `services/branch-server/docs/lan-api.md`: the route table of design D5 plus the two LAN routes of P17, the answer codes seen in the real run, the client rules for the terminal lanes (the key route is called only through P04 `registerLanKey`, `recoverLanAuth` and `createLanFetch`; the LAN base URL and the pin are terminal settings that P04 must keep) and the cross-lane literals of P17 D1.
- The task text of P17 10.1 names `docs/lan-api.md`; lane `L10` owns `services/branch-server/**`, so the file is `services/branch-server/docs/lan-api.md` and a root `docs/` file would fail the ownership check.

### 11.3 Needs for the orchestrator
- `check:image` stays plain HTTP: in `auto` mode without certificate files the process is the health-only shell, so the image check cannot exercise the TLS routes. A TLS-aware image check would need a test certificate mounted at run time (not done).
- `vendor/k2/` is populated (`vendor/k2/contracts/k2`, with `VENDOR_MANIFEST.sha256` and `VENDOR_SOURCE.json`): A-20 is satisfied, the golden tests do not read `PENDING`.
- The terminal LAN base URL and the pin are not stored by any frozen input (finding F-4); P04 must keep both as terminal settings entered at enrolment.
- The image still fetches `esbuild@0.28.1` with `npx --yes` at build time (no lockfile integrity check). A user decision, not run here.
- Findings of the real run: none in the service (see the curl report); the brief and task text on a 403 for another tenant or store differ from design D3 (uniform 401), recorded there.

### F-10 (answer as a decision request only, no code change)
P12 has no hook inside the transaction of a gap confirmation (route 4), so the relay row for the confirmation is written right after P12 commits, in its own transaction (design D8, finding F-10). In the real run the confirmations G1, G2, G3 behaved correctly and the relay row reached the cloud (`POST .../gap-confirmations -> 200` in the fake cloud log). The two-transaction window remains: a crash between the commit of the confirmation and the insert of the relay row leaves a confirmed gap with no relay row until the terminal resends (`ALREADY_RESOLVED` inserts it). **Decision asked of the architect/orchestrator:** (a) add an `onConfirmed(tx, ...)` hook to the P12 receiver (change in `packages/sync-store-pg`, another lane) so the two writes become one transaction, or (b) accept the weaker rule and edit design D8 and the cloud-relay spec to say "own transaction, resend-safe". Documented in the README of the service.

### 11.4 and spec edits
No difference between the build and `design.md` was found in this session; no artifact was edited. The F-10 wording of run 2 is the open item, so line 11.4 stays open until the orchestrator confirms it touches no frozen contract.

## Lane gate (12.1, 12.2)
- 12.1 `node scripts/check-lane-ownership.mjs L10 --base adac914` -> exit 0, `2 paths checked, 0 outside` (the two documentation files of this session). With the run 2 base `6c923bb` the check would also list the files merged from other lanes; the base of this lane is `adac914`.
- 12.2 `npm run verify:fast`: not green, see `2026-12-23-step-8-broader-suite.md`. Every step passes except the root `test:unit` (2 known suites: `workspaces`, `shared-files`). `git status` is clean and shows no secret, certificate, key or token file (the test certificate, keys and identity file were made in the scratch folder, outside the repository; the bundle `dist/` is git-ignored). The line stays open for that reason.
