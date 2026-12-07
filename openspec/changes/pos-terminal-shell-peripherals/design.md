# Design: terminal desktop shell and real peripherals (P22), GATED

Sources: `architecture.md` ("Gates and defaults": rows Q7, PoC-4, PoC-8, OQ-14), `parallel-plan.md` sections 4 (lane L18) and 6, `docs/pos-platform/04-roadmap.md` (Phase 0b PoC-4 and PoC-8; Phase 2 criterion 8; risk RK12), `docs/pos-platform/02-technical-architecture.md` section 10.2, S-1 changes `pos-terminal-store-contract` (specs `device-ports`, `store-encryption-port`, design interfaces) and `pos-terminal-scaffold` (spec `terminal-app-shell`, `apps/terminal/shells/`). No tax or SII statement is made. Any hardware model, vendor SDK or protocol named by the user later is UNCONFIRMED until the PoC-4 report cites it.

## Context

E4 defines eight ports and their fakes, and its spec "Real adapters are gated on Q7" says `packages/device-ports/adapters/` holds only a README until P22. E3 says `apps/terminal/shells/` holds only a README, and that no desktop shell is added (OQ-14). Both folders are P22's. The default Q7 list (labelled assumption, not an answer): ESC/POS thermal receipt printer, keyboard-wedge barcode scanner, cash drawer opened through the printer, scale as a `ScalePort`, external card terminal recorded as a tender with reference text.

## Goals / Non-goals

Goals: state the gates so they cannot be skipped, bound the change to its two folders, make "the adapter works" a set of numbers and tests, keep the terminal key-free and card-data-free.
Non-goals: choosing a vendor, model or shell runtime; any ESC/POS content (receipts are bytes made by P10); card integration beyond reference text; the encrypted desktop store; changing a port, a fake or a contract suite; any cloud or MFL change.

## D1. The gates and their evidence

| Gate | Open when | Evidence file |
|---|---|---|
| Q7 | The user has answered the hardware list with at least: printer connection (USB, serial, network, Bluetooth) and command set, scanner mode, drawer trigger (printer pulse or separate port), scale model and protocol or "no scale", payment terminal interface (confirmation by cashier or a device interface) | A new round in `factory/jobs/003-pos-platform-discovery/answers.md`, or a user statement recorded there. The default list is NOT an answer |
| PoC-4 | A written report states, for each device of the answered list, 200 consecutive scripted repetitions without a manual restart on the reference terminal, and names the shell (H1, H2 or H4 of section 10.2) and its runtime | `openspec/changes/pos-terminal-shell-peripherals/reports/poc-4-report.md` (default path, OQ-P22-1), written by whoever ran the PoC with the date, hardware ids and counts |

Task 1 of `tasks.md` checks both and stops the change when either is missing. A partial answer opens only the adapters whose devices are answered and PoC-passed; the others stay on fakes (`design` D3 "per device").

## D2. Boundary

Allowed paths: `apps/terminal/shells/**` and `packages/device-ports/adapters/**`. The lane check `scripts/check-lane-ownership.mjs L18` fails any other path. Each adapter has its own workspace `package.json` under `packages/device-ports/adapters/<name>/` with its native or vendor dependencies, so `packages/device-ports/package.json` keeps an empty `dependencies` (E4 scenario "No native dependency") and the browser tsconfig profile of the port package still compiles. Adapters import types and `DevicePortError` from `@cc-suit/device-ports` and never the reverse. The app imports an adapter only through the shell's provider file.

## D3. Per-port adapter rules

| Port | Real adapter rule | Fault mapping to `DevicePortError` | Check beyond the contract suite |
|---|---|---|---|
| `PrinterPort` | Sends the byte stream as given (no re-encoding, no receipt knowledge); resolves when the device accepted the bytes | Offline `DEVICE_OFFLINE`, paper `PAPER_OUT`, cover `COVER_OPEN`, no answer `TIMEOUT` | Byte-for-byte capture test with a loopback (a recording transport) before any real device |
| `DrawerPort` | Opens through the printer pulse if Q7 says so, else the separate trigger | `DEVICE_OFFLINE`, `TIMEOUT` | Open counted once per call, never twice on retry |
| `ScannerPort` | Delivers scans to listeners in order. Keyboard-wedge mode: separates a scan burst from typing by timing and a terminator, configurable | None thrown to listeners (listener errors are isolated, E4) | A scan never reaches a focused text field of the app as typed text; typed text is never delivered as a scan; burst timing thresholds are configuration, with the measured values written in the report (no number is assumed here) |
| `ScalePort` | Returns kilograms as a decimal string, `stable` flag from the device | `SCALE_TIMEOUT`, `DEVICE_OFFLINE` | Never a JS number; unstable reading never reported stable |
| `PaymentTerminalPort` | Returns `{approved, referenceText}` or `{approved:false, reason}`; the reference text is cut to 64 characters and passes `containsCardData` | `CARD_DATA_REJECTED` when the device returns a card-like run | Replay of a device answer that contains a 16-digit Luhn-valid run is rejected and never logged or stored |
| `KeyStorePort` | Device key generated in protected storage where it exists (`isHardwareBacked()` says which), ES256 on P-256, `sign` returns 64 bytes P1363, `jwkThumbprint` per RFC 7638 | `KEY_STORE_UNAVAILABLE`, `KEY_NOT_FOUND` | Private key is not exportable: no API returns it, and a scan of the app data folder and heap for the key bytes after a signing finds nothing |

`SecureRandomPort` and `ClockPort` keep their E4 implementations unless the shell offers better entropy or time (not required; if added they pass their suites).

## D4. Acceptance numbers

- 200 consecutive repetitions of each scripted cycle (print one short test slip of about 5 lines, scan a barcode set of 10 codes, weigh a reference weight, open the drawer, payment handshake with an approved and a declined scripted outcome) with no manual restart. This is the roadmap's PoC-4 rule, reused. A pass supports only a modest claim: by the rule of three, 200 clean repetitions bound the per-cycle failure rate below about 1.5% (3 divided by 200) at 95% confidence. The report states that and does not call it reliability.
- Fault cases per port (paper out, cover open, scale unstable, unplugged cable, device returns garbage), each repeated 20 times, each ending in the documented `DevicePortError` code and a recovery on the next call with no restart.
- Criterion 8: scan to line shown, measured over 1,000 scans on the reference terminal with the real scanner path, reported as p50, p95 and maximum. The target is a labelled placeholder (150 ms, `architecture.md` OQ-16 row, kept in one configuration file) and the verdict says MET or NOT MET against that placeholder, never against an invented requirement.
- The same cycle numbers are produced by the hardware profile of the test runner, with fakes substituted, as a control run (proves the harness, not the hardware).

## D5. Hardware tests are separate

Tests that need a device run only under `npm run test:hardware` with `HARDWARE_PROFILE=<file>` naming the devices; they are tagged `@hardware`, excluded from `verify`, and refuse to run when the profile is absent (a clear error, exit 2). `verify` runs the loopback and fake-transport tests. Hardware results are written by the runner to `reports/`, with the device ids from the profile.

## D6. Shell packaging rules

- The shell loads the built Angular output unchanged and sets a Content-Security-Policy no weaker than the app's build-time policy (E3).
- No remote code loading, no auto-update channel in this change (updates are Phase 3; OQ-P22-2). Packaging and signing of the installer are recorded as an open item, not built.
- The shell exposes devices only through the adapters' provider file; no raw device handle is reachable from the web content.
- The terminal holds no fiscal key and no CAF: `check:no-key-deps` and the terminal bundle scan stay green (R-5).

## Shell record

NOT DECIDED. The change is gated. When the gates open, task 1.4 writes here: the chosen shell (H1, H2 or H4 of section 10.2), its runtime and version, and the path of the PoC-4 report that chose it. Until then the label OQ-14 stays open and no runtime name is assumed.

## Risks and trade-offs

| Risk | Mitigation |
|---|---|
| PoC-4 passes but the shell cannot be packaged, signed or updated in the field | OQ-P22-2; packaging is a gate item of Phase 3, recorded here |
| Vendor SDK is native and bloats or breaks the build | Adapter workspace isolation (D2); the app never imports it directly |
| Card terminal returns more than reference text | `CARD_DATA_REJECTED` path and a log scan test; if the device cannot be made to return text only, the adapter is refused (not built) |
| Wedge scanner collides with typing | Timing and terminator config, measured values in the report; fallback to a serial scanner by changing the adapter only |
| The 200-repetition pass hides a rare failure | Stated bound (1.5% at 95%); the pilot (Phase 3) carries the long run |
| Ownership gap for the encrypted store | OQ-P22-3 |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-P22-1 | Where the PoC-4 report lives | `reports/poc-4-report.md` in this change folder |
| OQ-P22-2 | Packaging, signing and update of the desktop shell | Not built here; recorded for Phase 3 |
| OQ-P22-3 | Encrypted local store adapter for the desktop shell (PoC-8 desktop) | Not in P22 (ownership gap); follow-up change or an ownership row |
| OQ-P22-4 | Scanner wedge timing values | Measured in the PoC-4 run and written to configuration; no default invented |
| OQ-P22-5 | Whether a scale is part of the pilot | Q7 answer; with no scale, price-embedded barcodes work with `ScalePort` unused |
