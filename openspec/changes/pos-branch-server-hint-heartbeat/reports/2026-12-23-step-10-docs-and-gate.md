# Step 10 and 11 Report - documentation and lane gate (P17)

- Date: 2026-12-23
- Change: pos-branch-server-hint-heartbeat (P17), parallel run 3, lane `c15`
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/c15/CC_SUIT_POS`, branch `par/c15`

## Documentation (10.1 to 10.5)
- 10.1 Commits `438c951` and `e2c410d`: the hint and heartbeat section (socket, rotation, LAN long poll, heartbeat relay, budget rule and defaults, new variables) is in `services/branch-server/README.md`; the two LAN routes of design D1 are in `services/branch-server/docs/lan-api.md` (the task text says `docs/lan-api.md`; the ownership of lane `L10` is `services/branch-server/**`).
- 10.2 The in-process measurements (hint path p50 53 ms, p95 54 ms, max 76 ms; poll fallback p50 3,592 ms, p95 5,044 ms; gateway restart 1.55 s) are in `2026-12-23-step-7-unit-test-and-db-verification.md`. The real run added the branch contribution over real HTTPS and a real WebSocket, one sample per hint: `hintToPullMs` 5 or 6, `pullToApplyMs` 14 to 36, `applyToLanMs` 0 (four hints, fake master answering at once). The 20 second end-to-end measurement is made by P21 and P23 with real nodes.
- 10.3 The cross-lane literals of design D1 (path, query names, headers, limits) are the last table of `services/branch-server/docs/lan-api.md`, verbatim, for the P23 parity test against P18. The real run confirmed them: `GET /k9/v1/hint?afterSeq=<n>&waitSeconds=<n>` (200 hint, 204, 429 + `Retry-After: 1`), `POST /k9/v1/heartbeats` (202 `heartbeat-ack`, `heartbeat-rejected` 4xx), `X-Branch-Cloud-Link` on both, `X-K9-Clock-Basis` on the heartbeat answer, 100 waiters, one heartbeat per second per node.
- 10.4 No difference between the build and `design.md` was found in this session; no artifact was edited. The run 2 edit (scenario "Handles" of `branch-cloud-socket`) is the one that still waits for the orchestrator's confirmation, so the line stays open.
- 10.5 Inputs this change needed that no frozen contract provides: the terminal LAN base URL and the pin (P15 F-4); the real path of `GATEWAY_WS_URL` (the real run used the path of the test double, `/k9/v1/socket`, which is not a contract); the real answer shape of the K9 batch for a per-entry result (taken from the K9 README: `results[i].status`; the fake ingest answered `{"results":[{"status":202}]}` and the relay accepted it). Nothing else.

## Lane gate (11.1, 11.2)
- 11.1 `node scripts/check-lane-ownership.mjs L10 --base adac914` -> exit 0, `2 paths checked, 0 outside`; no `vendor/**`, no lockfile in the diff.
- 11.2 `npm run verify:fast`: not green, see `2026-12-23-step-7-broader-suite.md` (the same two known root suites). `git status` is clean with no secret, certificate, key or token file. The line stays open for that reason.
