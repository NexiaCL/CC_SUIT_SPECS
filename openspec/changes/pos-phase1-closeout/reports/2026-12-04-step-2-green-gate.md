# E0 green gate (sections 0 to 2 of tasks.md), run 2026-12-09

Worktrees `.factory-worktrees/027c-wave0-platform-identity/<repo>`, branch `factory/027c-wave0-platform-identity`, created from `main`. Node 22.22.3, Docker 27. Siblings side by side (the three worktrees share one folder). One repo at a time, project `027c-<repo>`, repo default ports (free before the run: 55432 to 55434, 56432 to 56434, 3100, 3200, 3209, 4201, 4202). Raw logs: `.factory-worktrees/027c-wave0-platform-identity/logs/`.

Commits under test (HEAD of each worktree, no edit made): ADMIN `8b1f406`, TENANT_ADMIN `bd043a8`, MAESTRA `481fd68e`.

## Results

| Step | ADMIN | TENANT_ADMIN | MAESTRA |
|---|---|---|---|
| npm ci root | exit 0 | exit 0 | exit 0 |
| web install | `npx npm@11 install` exit 0 | `npm ci` exit 0 | `npm ci` exit 0 |
| root `npm run verify` | exit 0 | exit 0 | exit 0 |
| unit | 609 passed, 4 skipped (53 of 54 suites) | 1381 passed, 18 skipped (107 of 108) | 1445 passed, 23 skipped (108 of 109) |
| db | 457 passed (40 suites) | 822 passed (73) | 767 passed (65) |
| `check-shared-drift` | `identical to ../CC_SUIT_MAESTRA`, `identical to ../CC_SUIT_TENANT_ADMIN` | `identical to ../CC_SUIT_ADMIN`, `identical to ../CC_SUIT_MAESTRA` | `identical to ../CC_SUIT_ADMIN`, `identical to ../CC_SUIT_TENANT_ADMIN` |
| `npm --prefix web run verify` | exit 0, web unit 272 passed | exit 0, 233 passed | exit 0, 564 passed |
| core drift (web verify) | `this console is excluded from the canonical set, own manifest only` | exit 0, prints nothing on success (see finding 2) | exit 0, prints nothing on success |
| `serverless package --stage local`, empty HOME, `env -i` | exit 0, `Service packaged`, Framework Core 3.40.0, schema warning on `provider.runtime` | exit 0, packaged | exit 0, packaged |
| `web run e2e` | 18 passed | 23 passed | 21 passed |
| teardown, `docker compose down -v` | exit 0 | exit 0 | exit 0 |
| after the run | no container, no `027c` volume | same | same |

`git status --porcelain` is empty in the three worktrees after the run (the `.env` copied from `.env.example` is git-ignored).

## Floor comparison (task 2.4)

Floor 609/457, 1381/822, 1445/767 unit/db; e2e 18, 23, 21. Every number equals the floor. No lower number.

## Notes

1. First attempts that failed because of the runner, not the repos: ADMIN root verify stopped at `test:db` (database not started: `npm run db:up` was missing from my script), then ADMIN e2e had no backend; both re-run correctly. `serverless package` under `env -i` failed once on an unquoted `PATH` containing a space. TENANT_ADMIN e2e first failed in `k1:consume` because there was no `.env`; with `cp .env.example .env` it passed (23). Both first results are recorded here, not hidden.
2. Finding (spec text): design D1 step 3 says the core-drift line of TENANT_ADMIN and MAESTRA "names the sibling it compared". The script (job 026, byte-identical in the three consoles) prints nothing on success and only warns when the sibling is not found. No warning was printed, so the sibling manifest was found and equal (the two manifests are byte-identical, `cmp` in `2026-12-04-step-2-drift-scenarios.txt`). Not patched: the script is in the hashed core set, so a change needs the three consoles and their manifests together; a follow-up for E8 or the orchestrator.
3. Finding (spec text): scenario "A drift in a canonical console is caught" says one changed byte in the MAESTRA copy makes the TENANT_ADMIN script exit 1 "as sibling". It does not: the sibling check compares manifests only. The drift is caught (a) when the changed console runs its own check (`own drift: <file> differs`, exit 1), and (b) as `sibling drift` once its manifest is regenerated. Both measured, see the scenarios file. The throwaway copy was deleted.
4. Tooling cost: with other lanes running, root `verify` took 6 to 9 minutes per repo (load average above 40).
