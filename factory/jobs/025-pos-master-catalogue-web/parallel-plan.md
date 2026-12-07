# Job 025 – parallel build plan

Change: `openspec/changes/pos-master-catalogue-web` (97 tasks, 19 groups, one repo: `CC_SUIT_MAESTRA/web`).
Goal: cut build wall-clock time by running independent feature groups in separate worktrees. Expected saving: about 1 to 1.5 h of an estimated 6 to 8 h. Review and QA time does not change.

## Phase A – foundation (serial, current builder, do NOT split)

Groups 1.3 to 4.7 (Angular scaffold, core, session and shell, domain library spike) plus **4.7 `ListController`**.

- 4.7 was 11.1 and moved here from its current place. Reason: it says "refactor the lists of groups 5 to 8 onto it". If it stays after the fan-out, three lanes build three list patterns and then rework them.
- Phase A also creates the extension points so lanes never edit the same file:
  - one lazy route file per feature: `features/<name>/<name>.routes.ts` (stub), wired once into `app.routes.ts`;
  - one top-level key namespace per feature in `es-CL.json` and `en.json` (`units.*`, `categories.*`, `attributes.*`, `products.*`, `tax.*`), empty, sorted;
  - a `shared/ui` set (button, dialog, toast, form field) already complete.
- Gate to start Phase B: `npm --prefix web run verify` green and the 4.4 conformance vectors passing.

## Phase B – fan-out (3 lanes, after the Phase A gate)

| Lane | Branch / worktree | Groups | Notes |
|------|-------------------|--------|-------|
| A | `factory/025-lane-a` | 5 Units, 6 Categories, 10 Tax | 10 builds standalone components (assign form, list, effective tax). They are mounted in product detail in Phase C. |
| B | `factory/025-lane-b` | 7 Attributes (incl. `AttributeValuesEditor`), then 8 Products list and stepper | 8 needs the 7.3 editor, so they stay in order in one lane. This is the longest lane. |
| C | `factory/025-lane-c` | 12.1 seed, fake issuer, teardown; 12.4 a11y spec skeleton; 13 build check, README | Writes against the real backend and design D10, not against components. |

Lane rules:
1. Worktree per lane: `.factory-worktrees/025-lane-<x>/CC_SUIT_MAESTRA`, created from the Phase A commit; `node_modules` symlinked (`worktreeDeps: symlink`).
2. A lane edits only its own `features/<name>/`, its own i18n namespace, its own `*.routes.ts` and `shared/` additions that carry the lane prefix. Any other change goes through the orchestrator.
3. No lane runs Playwright. Port 4202 and the local API/DB are shared. Only Lane C runs `seed`, and only against its own database name.
4. Each lane runs `npm --prefix web run verify` before its final commit. TDD order inside the lane does not change.
5. Lane commits are small and rebased on the Phase A branch, never on another lane.

Merge order into `factory/025-pos-master-catalogue-web`: A, then C, then B (B is the largest, resolve its conflicts last). After each merge run `web` verify. Expected conflicts: `package.json` (C only adds scripts) and the i18n files (separate namespaces, so none if the Phase A skeleton exists).

## Phase C – integration (serial)

1. Group 9 product detail, variants, presentations (needs 8 and the 10 components).
2. 8.5 body test over all recorded request bodies (needs every service test).
3. 12.2, 12.3, 12.5 Playwright specs (need the full UI).
4. Groups 14 to 18: unit tests review, DB check, curl, Playwright run, docs.

## Spec impact (AGENTS.md section 7)

Done: `ListController` is now task 4.7 in `tasks.md` (Phase A). Task 11.1 became a source-scan check that every list uses it. The lanes are an execution detail and need no spec change.

## Risks

- Lane B is on the critical path, so the real saving is about one third of groups 5 to 10, not two thirds.
- A bad Phase A skeleton creates the conflicts this plan avoids. Review it before fan-out.
- Three simultaneous builders raise token and CPU use roughly threefold during Phase B.
