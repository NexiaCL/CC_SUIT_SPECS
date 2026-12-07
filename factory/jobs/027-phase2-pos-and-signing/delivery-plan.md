# Job 027 delivery plan (decided 2026-12-07)

Goal: a POS that sells, then a POS that issues real tax documents, spending tokens only where it moves delivery. Method: tiers, two lanes at a time, ceremony once per lane (build-protocol.md).

| Tier | Changes | Tasks | Gate to call it done |
|---|---|---|---|
| A: internal POS, test signer | E0, E1, E3, E4, E5, E6, E7, E7b, P01, P02, P03, P04, P05, P06, P07, P09, P10, P12, P14 | ~1,434 | Terminal sells offline 200 sales, syncs to cloud ingest, reprints from journal, signs with the test signer |
| B: real document, cloud-only signing | M01, M02, M03, M04, M05, M07, M09, P24, M13 | 461 | One store gets a certification-mode document through the cloud instance |
| C: daily operation | P11, P08, P19, P20, P13, E2, M12 | ~362 | Before any real data: E2 security fixes done |
| D: multi-store and resilience | P15, P16, P17, P18, P21, M06, M08, M10, M11, P25, E8, P23, P22 | ~654 | Several stores, bad connectivity, acceptance criteria 1 to 13 |

Specs of C and D are written and stay as they are until reached. E7b stays whole (not trimmed).

## Order inside tier A (two lanes at a time)
1. Wave 0 first pair: lane 0A (POS: E3, E4, E5) and lane 0B (MFL: E6, E7, E7b). Neither needs a heavy database.
2. Orchestrator: review of the E3 skeleton (Opus), tag `fiscal-port-v1.0.0`, copy commit of `vendor/fiscal-port` into POS.
3. Lane 0C (E0, then E1 in ADMIN, TENANT_ADMIN, MAESTRA) alongside the first wave 1 lane. E1 blocks wave 6 only; wave 1 lanes use the K2 fixtures and fakes.
4. Wave 1: L1 (P01, P04) and L2 (P02, P03). Wave 2: L5 (P12, P05) and L7 (P07). Wave 3: L8 (P09, P10) and L9 (P14, P06). Each pair is one "two lanes" slot; E4 and E5 contracts are frozen, so no lane waits on another lane's code.
5. Tier A gate: acceptance subset run by the orchestrator.

Rules in force: Docker has 6 GB; at most 2 lanes with a database at once; ports bind to 127.0.0.1; `jest --maxWorkers=2`; Playwright only at the gate of the tier.
