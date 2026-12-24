# Parallel run 2026-12-22: rules for every lane

Applies to the four lanes `p14`, `p24`, `p20`, `ver` (briefs `par-*.md`). Read this file, your brief, `factory/jobs/build-common.md` and sections 1 to 6 of `../build-protocol.md`. Nothing else is read as a whole.

- **Repo and agent**: `CC_SUIT_POS`, agent `cc-pos-agent`. Base `par/base` = `origin/qa` at `077741f` (2026-12-22), with the `.githooks/DISABLED` of qa (the checks do not run on commit or push; the `commit-msg` rule stays: `type(scope): subject`, at most 100 characters, English).
- **Worktree**: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/<lane>/CC_SUIT_POS`, branch `par/<lane>`. `node_modules` is already there (cloned from the base). Node 22: `export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH`.
- **Never touch**: the main checkout `/Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_POS` (the user's branch of the design rework), any other worktree, `package-lock.json` (if you need a dependency: stop and report it), `tsconfig.base.json`, `vendor/**`, `scripts/**` of the skeleton, the i18n keys outside the `jsonKeys` of your lane in `ownership.json`.
- **UI**: a design rework of `apps/terminal` is in progress by the user. Write only the terminal paths your lane owns, and only the sections of your brief that say UI is in range; otherwise leave the screen sections open and say so in the report.
- **Never push, never merge.** Commit on your branch; the orchestrator merges and the user decides what goes to `qa`.
- **Specs workspace** `/Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_SPECS`: tick the boxes and write the reports only inside `openspec/changes/<your change>/`. Do not commit there (it is shared and holds uncommitted work of others). A spec bug is fixed in the artifacts first (`CLAUDE.md` section 7), and named in the report.
- **Docker**: only lane `p20` uses a database, through `scripts/with-docker-slot.sh`, project `COMPOSE_PROJECT_NAME=par-p20`. No other lane starts a container. `jest --maxWorkers=2`; database tests `--runInBand`. Tear down with `db:destroy` at the end.
- **Test output** goes to a file; read the tail (`../logs/t.log`).
- **Stop** at the end of your range even with budget left. Report in at most 20 lines: worktree and branch, commits (hashes), sections ticked, the real one-line test summaries, blocked tasks and why, assumptions taken, spec bugs found, ownership check output.
