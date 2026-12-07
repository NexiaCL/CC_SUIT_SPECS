# MFL contingency levels (M11): N0 and N1 only, signing level reporting, no N2

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M11 of `architecture.md`. Roadmap increment 2S.9 (size S) and acceptance criterion 7 of Phase 2S, rewritten by round 7: with no instance reachable (local, standby and cloud all unavailable) no document is issued and the sale is blocked; the MFL never emits level N2; K9 keeps the value `N2` in its schema and nothing emits it.

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.9.
- **Wave**: 5, lane L16, first change of the lane (order M11, M12). No database.
- **Depends on**: M06 and M07 (the health and status answers it interprets), E7b (`HealthResponse`, `InstanceStatus`), E7 (`NO_INSTANCE`, `instance.kind`).
- **Depended on by**: P24 and P25 (the terminal clients implement the same rules from the vectors), P18 and the K9 heartbeat, P23 (acceptance criterion 7).
- **Frozen inputs** (read only):
  - `docs/pos-platform/02-technical-architecture.md` section 7.8 (levels N0 and N1, the state diagram with `Blocked`, "Warn the supervisor", "healthy for the stability time"), 7.6.3 layer 7 (sticky failover and anti-flapping), 6.9 and 9.4 (indicators: level N1 minutes, count of blocked sales); roadmap 2S.9 and criterion 7.
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `HealthResponse` (`status` `ok`, `degraded`, `unavailable`; `instance.kind`), `InstanceStatus.signing { ready, blockers }`.
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): D7.2 (`NO_INSTANCE`, no N2 text), D8 (`OfflinePolicy` has no deferral mode).
  - `../CC_SUIT_TENANT_ADMIN/contracts/k9/heartbeat.v1.schema.json` (K9, read only): `signingLevel` is required and an enum of `N0`, `N1`, `N2`; K9 is not changed.
  - `architecture.md` "Gates and defaults": the N2 row.
- **Owned paths** (lane L16, restricted to this change): `packages/mfl-core/src/levels/**`.

## Why

The terminal must show and report one of two levels and must stop selling when nothing can sign. The rule is small but it is the place where the removed N2 could creep back (a default value, an enum member, a "temporary voucher" branch). This change writes the rule once, as a pure function with vectors, and a guard that fails if `N2` is ever emitted. The terminal clients (P24, P25) are in another repository that holds no MFL code, so they implement the same rule and check themselves against the vectors published here (P24 against its own derivation vectors, P23 against this file read from the sibling repository at acceptance time).

## What Changes

- **`packages/mfl-core/src/levels/`**: `SigningLevel` (`N0`, `N1`), `LevelState`, `nextLevelState(state, observation, config)`, `observationFromHealth`, `reportedSigningLevel` (K9 value), `warnSupervisor`, `LevelMeter` (minutes at N1, blocked time), `levels.vectors.v1.json` and its generator test.
- **Rules of doc 3 section 7.8** with a stability time (placeholder 120 s) and the anti-flapping property of layer 7.
- **No-N2 guard**: a repository scan test and an exhaustive output test.
- **Documentation**: `packages/mfl-core/src/levels/README.md` stating the rules, the three UNCONFIRMED labels and what the terminal must do.

Not built: terminal clients and screens (P24, P25, P18), the K9 heartbeat sender (POS), any instance route (E7b has none for levels), any change to K9.

## Capabilities

### New Capabilities

- `signing-levels`: the state machine, observations, reporting, supervisor warning, meters, vectors.
- `no-n2-guard`: exhaustive and repository checks that no path emits N2.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written.
- Decision F-2 (S-3 pass): the POS repository does not vendor the MFL levels vectors and `CC_SUIT_POS` is not given a copy. Acceptance P23 (`pos-phase2-acceptance`, criterion 7) reads `packages/mfl-core/src/levels/vectors/levels.v1.json` from the sibling `../CC_SUIT_MFL` at acceptance time, when the sibling repositories are present side by side, and replays the terminal derivation of P24 against it. Fallback if the sibling is absent: P24 keeps its own level-derivation vectors (written from this design's rule table) and P23 records the comparison with the MFL file as not run; no file is copied by hand. The vector file path and its name are therefore part of this change's contract (a rename needs an update of P23).
- Accepted as analyst readings, UNCONFIRMED (not validated with the tax authority or an accountant), with fallbacks: F-1 K9 `signingLevel` has no value for "blocked"; the rule reports `N1` while blocked (the lowest non-normal value that is not N2) and carries the blocked fact in the connectivity state and the count of blocked sales (P18, P25), no K9 change; fallback: if K9 later adds a blocked value, `reportedSigningLevel` maps BLOCKED to it by one table row and the vectors change visibly. F-3 a store with no branch server is treated as N0 on the cloud instance (doc 3 section 7.8 draws `Blocked` from N0 for such a store); fallback: if the reading is rejected (a cloud-only store reported as N1 while the cloud is ready), the change is the `hasLocalInstance` false rows of the transition table (`design.md` D2) and the two matching vector scenarios, and nothing else.
- Tax and SII statements: none. N0 and N1 are an analyst proposal not validated with the tax authority or an accountant (doc 3 section 7.8); the stability time and the supervisor warning are configuration.

## Open questions (defaults taken, see `design.md`)

OQ-M11-1 stability time; OQ-M11-2 level reported while blocked; OQ-M11-3 level of a store with no branch server; OQ-M11-4 how a standby counts; OQ-M11-5 in-doubt observation.
