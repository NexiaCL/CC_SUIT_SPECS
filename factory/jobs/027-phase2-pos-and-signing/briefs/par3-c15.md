# Lane par3-c15: ceremony of P15 and P17 (branch server), the lane with a database

Worktree `.../par/c15/CC_SUIT_POS`, branch `par/c15`, base `origin/qa` at `adac914` (it already holds the code of P15 and P17, merged and pushed 2026-12-23). Ownership lane `L10` (`services/branch-server/**`). Rules: `briefs/par2-rules.md`, with these differences: your Docker project is `COMPOSE_PROJECT_NAME=par-c15`; the handoff goes to `handoffs/par3-c15.md`; the node_modules clone also covers `services/branch-server/node_modules`.

Changes and the lines of this session (the code is done; this is the real run and the closing):

| Change | Lines |
|---|---|
| `pos-branch-server-sync-relay` (P15) | 8.3 and 8.7 (the broader suite and its report), 9 (start the built server on 3303 with a generated test certificate and a test identity file, `curl` every GET and every POST/PUT/PATCH route: 200, 401 without a token, 403 with a token of another tenant, 422 or 400, 409 where the design says so), 10 (E2E: N/A with reason), 11 (technical documentation, including the answer to finding F-10 only as a documented decision request: do not change the code for it), 12 (lane gate) |
| `pos-branch-server-hint-heartbeat` (P17) | 7.3 and 7.7, 8 (curl against the running server with a fake gateway), 9 (E2E: N/A with reason), 10 (documentation), 11 (lane gate) |

Both share one running server: start it once, record both sets of calls, stop it, and leave no process behind. Every command, status code and body goes into the reports of each change (`reports/`), with tokens and PINs shown as `<token>`. The first real run is where the fakes stop: if a route does not behave as its spec says, fix the spec artifacts first (`CLAUDE.md` section 7), then the code, with a test, and name it in the report.

Known red at the base, not yours to fix and not a reason to leave 0.2 or `verify:fast` lines unexplained: `tests/scaffold/workspaces.test.ts` (it looks for `../../CC_SUIT_MAESTRA/.nvmrc` outside the repo) and `tests/shared/shared-files.test.ts` (REAL drift of `eslint.config.mjs` and `scripts/check-secrets.sh` against the three Phase 1 siblings: an open decision of the user, shared-files design D1). Run `npm run verify` step by step and record each step; `terminal:build`, `check:terminal-build`, `check:image`, root `test:db` and the branch-server database project (`cd services/branch-server && npx jest --selectProjects db --runInBand`) are green at the base.

Out of range: P12, P13, P16 (the next DB lane), any terminal UI, `package-lock.json` (if a dependency is needed: stop and report), the F-10 code change, the image build's `esbuild` download (a user decision).

Done when: the lines above are ticked or each unticked line is named with its reason, the reports exist, the server is stopped, containers destroyed (`db:destroy`), `git status` clean, ownership check `L10`.
