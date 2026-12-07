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
Redirect to a file and read the tail: `npx jest <path> > $TMPDIR/t.log 2>&1; tail -25 $TMPDIR/t.log`. During TDD run only the tests of the files you touch. Run `npm run verify:fast` at the end of a session and the full `npm run verify` only at the lane gate. Read a failure's own lines, not the whole log.

## 4. Ceremony once per lane (the lane gate session)
The sections named "Review and Update Existing Unit Tests", "Run Unit Tests and Verify Database State", "Manual Endpoint Testing with curl", "E2E Testing with Playwright MCP" and "Update Technical Documentation" of every change in the lane are NOT done per change. They run once, in the last session of the lane ("gate session"): one before/after database check, one full test run, curl only for the HTTP endpoints the lane really built (list them all), docs updated once for all the lane's changes, Playwright stays N/A with its stated reason. Write ONE report: `factory/jobs/027-phase2-pos-and-signing/reports/<lane>-gate.md` (commands and real summary output). Then tick those sections in each change's `tasks.md`, appending ` (lane gate: reports/<lane>-gate.md)`. Tasks marked "orchestrator" or "reviewer" (Phase A gate, release, tags, copy commits) are never done by the builder.

## 5. State and sessions
`tasks.md` checkboxes are the only state. Start: list your unchecked lines with `grep -n '^- \[ \]' tasks.md | sed -n '<range>p'`. Stop at the end of your range even if you have budget left; commit; report. A new session picks up from the next unchecked line.

## 6. Report (at most 20 lines)
Worktree and branch; commits (hashes); sections ticked; tests run with the real one-line summary; blocked tasks and why; assumptions taken; spec bugs found (artifact edited first, AGENTS.md section 7).

## 7. Models
Builders: Sonnet. Opus only for the orchestrator's review of the E3 skeleton and for the security-sensitive changes (E1, E5, P12, M03, M05, M07). Mechanical copy commits: Haiku.
