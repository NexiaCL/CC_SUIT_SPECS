# Build protocol for job 027 (token-efficient; overrides build-common.md where they differ)

Decided by the user on 2026-12-07: ceremony once per lane, advance by section, tiers A and B first. Applies to every builder of job 027.

## 1. What to read (and what not)
- Read: your lane brief, `factory/jobs/build-common.md`, and the `tasks.md` lines of YOUR session range only.
- For a task that cites a requirement or a decision (`D4`, `OQ-E3-6`, `A-14`), find it with `rg -n` and read that section only (`sed -n 'a,bp'`). Do not read a whole `design.md` or `spec.md` unless the task needs most of it.
- Do NOT read `architecture.md`, `parallel-plan.md`, `s1-review.md`, `spec-brief.md` or `docs/pos-platform/*` as a whole. If a task contradicts an S-3 amendment, `rg -n 'A-<n>' s1-review.md` and read only that table row: the amendment wins; say so in the report.
- No subagents, no graphify, no scans of sibling repos beyond the paths in the brief.

## 2. Advance by section, not by task
Inside one `## N.` section of `tasks.md`: write all the failing tests of the section, run them (they fail for the right reason), implement, make them pass, refactor, tick every box of the section, one conventional commit per section. (The project rule "one small step at a time" is relaxed to "one section at a time" by the user's decision above.)

## 3. Test output stays out of the context
Redirect to a file and read the tail: `mkdir -p ../logs; npx jest <path> > ../logs/t.log 2>&1; tail -25 ../logs/t.log`. During TDD run only the tests of the files you touch. Run `npm run verify:fast` at the end of a session and the full `npm run verify` only at the lane gate. Read a failure's own lines, not the whole log.

## 4. Ceremony once per lane (the lane gate session)
The sections named "Review and Update Existing Unit Tests", "Run Unit Tests and Verify Database State", "Manual Endpoint Testing with curl", "E2E Testing with Playwright MCP" and "Update Technical Documentation" of every change in the lane are NOT done per change. They run once, in the last session of the lane ("gate session"): one before/after database check, one full test run, curl only for the HTTP endpoints the lane really built (list them all), docs updated once for all the lane's changes, Playwright stays N/A with its stated reason. Write ONE report: `factory/jobs/027-phase2-pos-and-signing/reports/<lane>-gate.md` (commands and real summary output). Then tick those sections in each change's `tasks.md`, appending ` (lane gate: reports/<lane>-gate.md)`. Tasks marked "orchestrator" or "reviewer" (Phase A gate, release, tags, copy commits) are never done by the builder.

## 5. State and sessions
`tasks.md` checkboxes are the only state. Start: list your unchecked lines with `grep -n '^- \[ \]' tasks.md | sed -n '<range>p'`. Stop at the end of your range even if you have budget left; commit; report. A new session picks up from the next unchecked line.

## 6. Report (at most 20 lines)
Worktree and branch; commits (hashes); sections ticked; tests run with the real one-line summary; blocked tasks and why; assumptions taken; spec bugs found (artifact edited first, AGENTS.md section 7).

## 7. Models
Builders: Sonnet. Opus only for the orchestrator's review of the E3 skeleton and for the security-sensitive changes (E1, E5, P12, M03, M05, M07). Mechanical copy commits: Haiku.

## 8. Traps found in the first sessions (2026-12-08), apply from S2 on
1. **Logs:** parallel builders share `$TMPDIR`. Write logs to `../logs/` (that is `.factory-worktrees/<job-id>/logs/`, outside the checkout).
2. **`../` in JSON:** the frozen `check-secrets.sh` flags `../` in any JSON file. Use `./../../tsconfig.base.json` style paths and call `bash scripts/check-shared-drift.sh` with no arguments in `package.json`. Do not edit the shared scan (it changes in all repos together).
3. **Lockfile:** the user's global gitignore ignores `package-lock.json`. Commit it with `git add -f package-lock.json`.
4. **Drift check in a worktree:** the siblings `../CC_SUIT_*` do not exist from a worktree. At the lane gate run it with absolute paths: `bash scripts/check-shared-drift.sh /Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_MAESTRA /Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_ADMIN /Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_TENANT_ADMIN`. A "not found, skipped" line is not a pass.
5. **Placeholders:** a root script that is not built yet prints `PENDING` or fails. Each session replaces the placeholders that belong to its sections. At the lane gate `rg -n 'pending-step|implemented in E' package.json` must print nothing; a green `verify` with a placeholder left is not a pass.
6. **Spec vs code text:** when code needs a form the spec text does not have (for example `./../../`), record it in the change's `tasks.md` next to the task in the same session.
