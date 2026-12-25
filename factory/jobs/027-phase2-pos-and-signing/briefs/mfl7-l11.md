# MFL run 7, lane l11: cloud instance (M07)

Rules: `briefs/mfl1-rules.md`, with these changes: worktree `.factory-worktrees/mfl7/l11/CC_SUIT_MFL`, branch `mfl7/l11` = `mfl6/l6c` (30800bc: M01 to M06 and M13). Docker only through the slot, `COMPOSE_PROJECT_NAME=mfl7-l11`, Postgres 55447, PgBouncer 56447; tear down at the end. Handoff `handoffs/mfl7-l11.md`. Read `handoffs/mfl6-l6c.md` and `mfl4-l6.md` first.

Owned paths (lane L11): `services/cloud-instance/**` (except `src/extensions/**`). Root-file needs are requests in the handoff, except the ones the earlier handoffs already authorised patterns for (a small test or doc row that your own change forces): name each.

Change `openspec/changes/pos-mfl-cloud-instance` (M07): Lambda handlers, scoped credentials, envelope-encryption custody, contention test. Build every section code can complete with TDD and the ceremony sections, reusing the engine of M05 and the custody pieces of M04 and M06. Build against the fiscal port as it is today (amendment pending the user). KMS, AWS, the real certificate, CAF and the SII stay blocked: use a KMS fake behind the port and list the adapter as open for a deploy step that needs the user's AWS authorisation. Stop at a clean boundary if the budget ends and say which sections remain.
Gate: `verify:fast`, the verify steps run singly (the plain chain stops at the known `shared-files` red), `test:db` through the slot, ownership check L11. `export BRIDGE_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/DTE-SII-BRIDGE`.
