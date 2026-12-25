# Step 5 Report - Unit Tests and State Verification

- Date: 2026-12-24
- Change: pos-terminal-real-clock-binding
- Agent: cc-pos-agent (lane clk, worktree par8/clk)

## Results
- device-ports jest: 117 passed (4 new in `src/real/clock.test.ts`, surface list updated in `ports.type.test.ts`).
- `npm run terminal:test`: 96 files, 830 tests passed (new: `checkout.service.real-clock.spec.ts` 2, `core/ports.spec.ts` now 5). No existing test relied on the fake default clock: none had to be changed.
- typecheck, lint (0 errors, 1 old warning), `terminal:build`, `check:i18n`: pass. `verify:fast`: only the known reds `workspaces` and `shared-files` (CC_SUIT_MAESTRA sibling not found from the worktree).
- Database: none involved; state = working tree, clean after commit.
- curl (N/A): no endpoint. Playwright (N/A): needs the user's enrolment code and operator PIN; the end-to-end service test covers the regression.

## Other `FakeClock` / fixed dates in non-test code
Only `features/operator-login/operator-login.testing.ts` (test helper, `START` 2026-12-18). No hard-coded 2026-01-01 in production code.

## Other ports that are fakes in the real assembly, and what the user sees
- Printer: `FakePrinter` records jobs in memory; no receipt is printed, the receipt screen works but nothing comes out.
- Drawer: `FakeDrawer`; the drawer never opens (no error).
- Scanner: `FakeScanner`; no hardware scan. The typed code field of the till works, which is how a barcode is entered.
- Scale: `FakeScale`; with no scripted reading `readWeight` waits until `SCALE_TIMEOUT`, so a weighed item without a label weight shows a scale timeout. Scale-label barcodes work (the weight is in the code).
- Payment terminal: `FakePaymentTerminal`; with no scripted result it throws `INJECTED_FAULT`, so an external card payment fails with an error. Cash works.
- Key store and store encryption: in memory (`FakeKeyStore`, `createFakeStoreEncryption`); keys vanish on reload.
- Local store: `createInMemoryStore`; everything (replica, journal, till, sales) is lost on reload, so each reload goes back to enrolment.
- Secure random: `FakeSecureRandom` without a seed, so it uses WebCrypto: ids are random, not deterministic.
