# Terminal desktop shell and real peripherals (P22), GATED

**Status: GATED. Do not build until both gates are open: Q7 answered (hardware list) and PoC-4 passed (peripherals in the chosen shell).** The spec is written now so the work can start the day the evidence exists. While a gate is closed, this change is not started and no file outside `openspec/changes/pos-terminal-shell-peripherals/` is created or edited.

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P22 of `architecture.md` (roadmap increments 2.3 and 2.6, Phase 2 criterion 8 on the reference terminal).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Wave**: gated, lane L18 of `parallel-plan.md` section 4 ("no. Only when Q7 and PoC-4 are answered, otherwise not started"). It adds no Docker need. **Depends on**: P07 (checkout UI) and P10 (tender and receipts), plus E3 (shell and `apps/terminal/shells/README.md`) and E4 (the eight device ports, fakes and contract suites). **Depended on by**: nothing in Phase 2 builds. The pilot (Phase 3) and criterion 8 on the reference terminal need it.
- **Gates** (both must be satisfied, evidence named in `design.md` D1):
  - **Q7**: the hardware list is answered by the user (printer, scanner, scale, drawer, payment terminal models and connection types) in `factory/jobs/003-pos-platform-discovery/answers.md` or a later round.
  - **PoC-4** (`04-roadmap.md` section 4, Phase 0b): each peripheral that Q7 names completes a scripted cycle (print, scan, weigh, open drawer, payment handshake) in 200 consecutive repetitions without a manual restart on the reference terminal, with a written report that also names the chosen shell (OQ-14).
- **Frozen inputs** (read only): S-1 `pos-terminal-store-contract` spec `device-ports` (the eight ports, fakes, contract suites `runPrinterContract` to `runClockContract`, the `adapters/README.md` rule, error codes) and spec `store-encryption-port`; S-1 `pos-terminal-scaffold` spec `terminal-app-shell` (shell-agnostic app, Capacitor Android project, `apps/terminal/shells/` holds only a README); S-1 `pos-device-credential-k2-extension` D3 (ES256 on P-256 key shape, P1363 signatures) for `KeyStorePort`; `docs/pos-platform/02-technical-architecture.md` section 10.2 (shell options H1 to H4); `docs/pos-platform/04-roadmap.md` PoC-4 and Phase 2 criterion 8.
- **Owned paths** (`parallel-plan.md` section 6, lane L18): `apps/terminal/shells/**` and `packages/device-ports/adapters/**` (adapters only, no port edits). Nothing else. See "Plan gaps" for the two paths this change would need and does not own.

## Why

Phase 2 builds everything against fakes (`architecture.md` "Gates and defaults": Q7 minimum labelled assumption, PoC-4 in the shell). The pilot cannot run on fakes: the cashier needs a printed receipt, a scanned code, a drawer that opens, a weight and a card tender recorded. RK12 of the roadmap ("shell cannot drive peripherals, terminal layer rework") is the risk this change retires, and it can only be retired with the real list and the real shell. Writing the spec now fixes the acceptance (what "works" means, with numbers) before a vendor or a model is known, and fixes the boundary: new adapters behind existing ports, no spec rewrite (`architecture.md`: "New adapter behind an existing port. No spec rewrite").

## What Changes (once the gates are open)

1. **Gate check and shell record**: a first task verifies both pieces of evidence and records which shell the PoC-4 report chose. If the report chose H1 (desktop shell, default recommendation of section 10.2, UNCONFIRMED until the spike), the shell is built in `apps/terminal/shells/<name>/`. If it chose H2 (browser kiosk plus a local device agent), the agent is built there. H4 (Android) needs no shell here (Capacitor project exists). The runtime name is not decided by this spec: it comes from the PoC-4 report.
2. **Adapters** in `packages/device-ports/adapters/<port>-<technology>/`, one per Q7 device, each passing the contract suite of its port from `@cc-suit/device-ports/conformance` with no change to the suite: printer (the ready ESC/POS byte stream goes to the device), drawer, scanner (keyboard-wedge default), scale (decimal-string kilograms), payment terminal (reference text only, `containsCardData` guard kept), and the key store with a protected-storage backing for the device key (ES256 P-256, P1363).
3. **Shell packaging**: the shell wraps the existing `dist/terminal/browser` output with no edit to `apps/terminal/src/**` (shell-agnostic rule) and exposes the adapters to the app through the existing provider merge point as a provider file inside `apps/terminal/shells/<name>/`.
4. **Peripheral acceptance**: 200 consecutive repetitions per peripheral cycle on the reference terminal, fault cases per port, and the scan-to-line timing of criterion 8 re-measured on the reference terminal. Reports go to this change's `reports/` folder.

## Plan gaps (this change names them, it does not fill them)

| Gap | Why | Default |
|---|---|---|
| Desktop encrypted local store (PoC-8, desktop half) | The encrypted adapter of `StoreEncryptionPort` for the chosen desktop shell would live in `packages/store-sqlite/**`, owned by lane L2, not by L18 | Not in P22. Listed in OQ-P22-3. If PoC-8 on the desktop shell passes with a different store, the orchestrator adds an ownership row or a follow-up change `pos-terminal-store-encryption-desktop` |
| Provider wiring of an adapter into `apps/terminal` | `apps/terminal/src/app/core/providers.ts` is owned by lane 0A | The shell provides its own provider file inside `apps/terminal/shells/<name>/` and the app already merges providers by feature file. If the merge point cannot take it, that is a spec update against E3, not an edit here |

## Capabilities

### New Capabilities

- `shell-gate-and-selection`: the two gates, the evidence, the shell record, the path boundary.
- `device-adapters`: adapter rules and per-port requirements.
- `peripheral-acceptance`: 200-repetition cycles, fault cases, timing on the reference terminal, report content.

### Modified Capabilities

None. The ports, fakes and suites of E4 are not edited.

## Impact

- POS repo: `apps/terminal/shells/**` and `packages/device-ports/adapters/**` only. New native or vendor dependencies live only under those folders (E4 forbids them in `packages/device-ports/package.json`; adapters get their own workspace `package.json` inside `adapters/<name>/` so the port package stays dependency free).
- `vendor/**`, `contracts/**`, other lanes, MFL: untouched. The terminal still holds no signing key (R-5): the key store adapter holds the device key for K2 proofs only, never a fiscal key; `check:no-key-deps` must stay green.
- Risks: see `design.md`. Largest: PoC-4 passes with a shell that cannot be signed or updated in the field (packaging, OQ-P22-2), and a card terminal whose vendor interface returns more than reference text.
