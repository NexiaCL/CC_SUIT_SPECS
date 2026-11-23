# Build — 001-dte-sii-bridge-typescript

Feature: Stateless TypeScript serverless bridge that signs, stamps (TED/CAF) and dispatches Chilean
electronic tax documents (DTE) to the SII, holding no business state and no database connection.

Spec: `factory/jobs/001-dte-sii-bridge-typescript/spec.md` — 72 acceptance criteria (AC-1..AC-72)
plus the **Addendum (R-8 resolved)** at the end of that file, which supersedes AC-52's "recovery not
defined" wording.

Round: 1

## Repo

- Repo: `dte-sii-bridge`
- Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`
  — **work here, NOT in `/Users/adrianlogane/Desarrollo/06-ComercialCastro/DTE-SII-BRIDGE`**
- Branch: `factory/001-dte-sii-bridge-typescript` — already created and checked out
- Base: `main` (worktree HEAD is `254854c`, holding only `README.md` and `.gitignore`)

## Dependencies

`defaults.worktreeDeps` is `symlink`, but this repo has no `node_modules` and no `package.json` to
symlink from: it is greenfield. Create `package.json` as task 1.2 requires and run the install inside
the worktree. This deviation from the manifest is deliberate and recorded here.

## Authoritative sources (platform repo `/Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_SPECS`)

- `factory/jobs/001-dte-sii-bridge-typescript/spec.md` — acceptance criteria, UNVERIFIED contract,
  builder non-negotiables, and the R-8 addendum
- `factory/jobs/001-dte-sii-bridge-typescript/architecture.md` — scope, out-of-scope verdicts, 9 risks
- `openspec/changes/dte-sii-bridge-typescript/specs/*/spec.md` — 7 capability specs, the normative
  requirements and scenarios your tests must mirror
- `openspec/changes/dte-sii-bridge-typescript/design.md` — decisions D1..D12 with their rationale
- `openspec/changes/dte-sii-bridge-typescript/tasks.md` — ordered task groups; group 4 is 4.1..4.13
  and group 6 is 6.1..6.13 after renumbering
- `docs/backend-standards.md` — handler shape, envelope, logging, testing, security

## Scope for this round

Task groups 1, 3, 4, 6, 7, 8, 9 and the parts of 10 and 11 that do not need SII access, plus the
service `CLAUDE.md` (task 15.1). TDD throughout: failing test first.

Explicitly **not** in this round:
- Group 2 (golden fixtures) and every criterion that needs the SII certification environment — see
  the UNVERIFIED contract in spec.md section 2.9 and items U-1..U-9. Report them as `UNVERIFIED`
  with the reason that names the missing input. Never report them as passed. Never skip them
  silently. A vacuously passing test counts as a failure.
- Groups 12 and 14 (endpoint testing against the SII, certification acceptance).
- Platform-repo edits: reports, `docs/data-model.md`, the graphify note and `factory/config.yaml`
  belong to the orchestrator, not to you. Do not edit anything outside your worktree.
- Do not modify, redeploy or commit to the legacy Java repos. `DTE-SERVERLESS-JAVA` and
  `DTE-FTN-SERVERLESS-JAVA` are read-only references for protocol detail only, and they contain
  committed credentials and real personal data that must never be copied into source or fixtures.

## Non-negotiables

1. ISO-8859-1 as a `Buffer` pipeline end to end. No UTF-8 round trip anywhere between assembly and
   transmission (D6).
2. SHA-1 digest and RSA-SHA1 signature, hardcoded, not caller-configurable, isolated in one module
   with a test asserting the exact algorithm URIs (D5).
3. `certificate` and `caf` redacted from every log entry, error message, queue message and result
   notification. Nothing secret written to `/tmp` (D3).
4. No defaults for `environment` or `folio` — absent means `VALIDATION_ERROR` (spec section 8).
5. Do not copy the response helper from `docs/backend-standards.md` verbatim: its CORS fallback is
   `*`, which violates the production CORS requirement (AC-7).
6. No database client, no database credentials, no `vpc:` in `serverless.yml` (AC asserting D1).
7. Dispatch requires `certificate.secretArn`; synchronous operations accept any one of the three
   password forms, and more than one form present is a `VALIDATION_ERROR`.

## Deliverable

Implement in the worktree, run the test suite, commit on the job branch. End your commit messages
with `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`.

Report: what you implemented per task group, the test command and its real output (counts, failures),
every criterion you left `UNVERIFIED` with its reason, and any open question. Do not claim a criterion
passed unless you ran something that proves it.
