# Tasks: POS terminal discounts, suspend and recall (P08)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L7, wave 2, after P07 is merged into the lane branch. Reports go to `openspec/changes/pos-terminal-discounts-suspend-recall/reports/` of the specs workspace.
No Docker. Vitest through `ng test` for components, with the E5 in-memory sync server (role `BRANCH`) behind an in-process fetch. Tests that run `git` drop every `GIT_*` variable. No real network. Amounts are decimal strings and expected values are recomputed with `Decimal`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L7 that the factory worktree provides (P07 is already merged there); outside the factory create `feature/pos-terminal-discounts-suspend-recall` from the P07 branch. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [ ] 0.3 Confirm the inputs: P07 (`CHECKOUT_COMMANDS`, `CheckoutService`), P01 (`applyManualDiscount`, `buildSuspendSummary` with `label`, `markSuspendPublished`, `resolvePresentation`), P04 (`createLanFetch`), E5 (`routes.json`, `createInMemorySyncServer`). If P01 lacks `suspend.label`, stop: update P01 first (documents first) and report

## 1. Discounts (specs/checkout-discounts)

- [ ] 1.1 Write failing Vitest tests for the dialog and the flow: 5 percent on two packs (1890.5000, 3781, 3177, 604), keyboard path, markers, change and remove, `ALLOW`, `REQUIRES_APPROVAL` with a fake requester (10 percent on three packs gives 5373, 4515, 858, approval recorded), no requester, `DENY`, requester cancelled keeps the values, P01 errors shown, double Enter applies once, disabled in `TENDERING` with a tender
- [ ] 1.2 Implement `discount-dialog.component.ts`, `discount.command.ts` (registered on `F4` through `CHECKOUT_COMMANDS`) and the line markers; add the `checkout.discount.*` strings in both catalogues; make pass
- [ ] 1.3 Write the failing test that a discount with reason `PRICE_MATCH` reaches the upload body of a completed sale (uses the test completion helper of P07); make pass

## 2. Client of routes 5 to 9 (specs/checkout-store-wide-recall, "The client uses the contract")

- [ ] 2.1 Build `testing/in-memory-fetch.ts` (dispatch by `routes.json` to `createInMemorySyncServer({role: 'BRANCH'})`; if the server exposes an HTTP-like handler use it instead and note it in the report)
- [ ] 2.2 Write failing tests for `createSuspendedSalesClient` (publish, list, claim `GRANTED`, `ALREADY_HELD_BY_YOU`, `DENIED` with holder data, release, complete, 404, 426, 403 for another owner, transport failure and 3,000 ms timeout, NOT_SUPPORTED, route table equal to `routes.json`, no body or token in logs, a non-branch base URL refused)
- [ ] 2.3 Implement the client over `HttpPort['fetch']` as returned by `createLanFetch` of P04 (no proof code here); make pass

## 3. Suspend and own recall (specs/checkout-suspend-and-local-recall)

- [ ] 3.1 Write failing tests for suspend (label, one transaction, cart cleared, focus, publish after commit, publish failure keeps the suspension, no server configured, empty cart disabled, tender captured disabled, from `TENDERING` with zero tenders, `retryPublish` cadence 60 s and at most 5)
- [ ] 3.2 Implement `suspend.command.ts` (`F6`) and `retryPublish`; make pass
- [ ] 3.3 Write failing tests for the blocked-sale case (`UNAVAILABLE_FISCAL_GATEWAY`: suspend works, recall gives the same id, sequence and lines, completion with a ready test signer uses the original key); make pass
- [ ] 3.4 Write failing tests for the local group of the recall dialog (order, content, recall unpublished with no network, cancel with confirmation and the sequence staying used, prices recalculated notice, disabled while the cart has lines, loading and error states, keyboard only); implement `recall-dialog.component.ts` and `recall.command.ts` (`F7`); make pass
- [ ] 3.5 Write failing tests for own published recall (normal claim, resume, complete, entry gone; denied by another holder; server silent resumes locally and the residual risk noted; re-suspend publishes version 2); implement; make pass

## 4. Store-wide recall (specs/checkout-store-wide-recall)

- [ ] 4.1 Write failing tests for the offline rule (server stopped gives local only and no claim, `NOT_SUPPORTED` gives local only, slow server does not block the local group); implement the second group and the timeout; make pass
- [ ] 4.2 Write failing tests for recalling another terminal's sale (new sale with new sequence and UUID, same presentations and quantities, entry gone, claim completed, prices recalculated, no permission releases the claim, null items not transferable, unknown presentation cancels and releases, complete fails 3 times keeps the draft and warns); implement `recall-rebuild.ts`; make pass
- [ ] 4.3 Write failing tests for first claim wins (B granted, C denied with the holder, lease expiry lets C claim) using two terminals on one in-memory server and a fake clock; make pass
- [ ] 4.4 Write failing tests for the original terminal retiring its copy (absent entry offers cancel with lines shown, confirmation cancels with the event `sale.suspended.retired`, Escape keeps, claimed by another shows "being recalled", never-published sale is never offered); implement `reconcile-own-suspended.ts`; make pass
- [ ] 4.5 Add the `checkout.suspend.*` and `checkout.recall.*` strings in both catalogues (only the key `checkout`); run `npm run check:i18n`; run the focus-trap and live-region tests of the dialogs; make pass

## 5. Gate input

- [ ] 5.1 Run `npm run terminal:build` and `check:terminal-build`; confirm no test-only module in the bundle
- [ ] 5.2 Mutation spot checks by hand: publish before the commit, let a second claim succeed, complete the claim before saving the rebuilt draft, resume an own sale held by another terminal, skip the permission check on recall; the suite fails each time; restore

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 6.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 6.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [ ] 6.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 7. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 7.1 Prepare: no database is used by this change; record that fact. The Docker slot script is not needed
- [ ] 7.2 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 7.3 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [ ] 7.4 Verify the post-test state equals the baseline (no change under `vendor/**`, no leftover process); restore if not
- [ ] 7.5 Create `openspec/changes/pos-terminal-discounts-suspend-recall/reports/YYYY-MM-DD-step-7-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 6.2
- [ ] 7.6 Mark this step complete only after the tests pass and the report exists

## 8. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 8.1 Record N/A in the report: this change adds no endpoint or server. It is a client of routes 5 to 9 of the branch server (sync-v1), tested with the in-memory server. If the branch server dev container of P15 is running, run one `curl -i` of `GET /sync/v1/suspended-sales` with a development token and record the status; otherwise record that none was available

## 9. E2E Testing with Playwright MCP (written here, run in P23)

- [ ] 9.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [ ] 9.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 10. Update Technical Documentation (MANDATORY)

- [ ] 10.1 Add the discount, suspend and recall sections to `apps/terminal/src/app/features/checkout/README.md` (shared with P07, same lane)
- [ ] 10.2 List in the report the Playwright scenarios of design D9 for P23 and the residual double-completion risk of E5 D12
- [ ] 10.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 11. Lane gate

- [ ] 11.1 `node scripts/check-lane-ownership.mjs L7 --base <wave base>` exits 0; paste its output in the report
- [ ] 11.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Needed but not in an S-1 contract" list of `design.md`, updated with what the build found)
