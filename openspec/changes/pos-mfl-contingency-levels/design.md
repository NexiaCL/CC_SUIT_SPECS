# Design: MFL contingency levels (M11)

## Context

Doc 3 section 7.8 after round 7: N0 normal (sign with the local instance), N1 fallback (standby or cloud, warn the supervisor, in-doubt handling of section 7.6 applies), and a third condition with no level: no instance reachable, no document, sale blocked, cart may be suspended. The diagram edges: N0 to N1 when the local instance is in doubt or down and a fallback is reachable; N1 to N0 when the local instance has been healthy for the stability time; N1 to Blocked when the fallback is also unreachable; N0 to Blocked for a store without a server when the cloud is unreachable; Blocked to N1 when a fallback is reachable; Blocked to N0 when the local instance is reachable.

## Goals / Non-Goals

**Goals**: the diagram as a pure, tested function; the K9 value computed without N2; anti-flapping; meters for the indicators; a guard against N2.
**Non-Goals**: probing the network, the terminal UI, the heartbeat, the journal, failover order of attempts (P25).

## Decisions

### D1. Types

```ts
export type SigningLevel = 'N0' | 'N1';
export type Availability = 'ready' | 'degraded' | 'down' | 'in_doubt' | 'absent';   // per instance kind
export interface Observation { readonly at: string; readonly local: Availability; readonly standby: Availability; readonly cloud: Availability }
export type LevelPhase = SigningLevel | 'BLOCKED';
export interface LevelState { readonly phase: LevelPhase; readonly since: string; readonly localHealthySince: string | null }
export interface LevelConfig { readonly stabilitySeconds: number; readonly hasLocalInstance: boolean }
export function initialLevelState(at: string, config: LevelConfig): LevelState;
export function nextLevelState(state: LevelState, obs: Observation, config: LevelConfig): LevelState;
export function reportedSigningLevel(state: LevelState): 'N0' | 'N1';        // K9 value, never N2
export function warnSupervisor(state: LevelState): boolean;                  // true at N1 and while BLOCKED
export function canSign(state: LevelState): boolean;                          // false only while BLOCKED
export function observationFromHealth(kind: 'local' | 'standby' | 'cloud', answer: HealthAnswer): Availability;
```

`Availability` meanings: `ready` the health answer is `ok` (signing possible); `degraded` the answer is `degraded` (reads work, signing cannot: no lease, expired, custody locked, revoked); `down` no answer or `unavailable` or HTTP 5xx or timeout; `in_doubt` a sign request got no answer within the bounded wait (terminal knowledge, doc 3 section 7.6.3 layer 2); `absent` the store has no such instance. A fallback is **usable** only when `ready`. `observationFromHealth` maps `status ok` to `ready`, `degraded` to `degraded`, `unavailable` and transport errors to `down`.

### D2. The transition rules (the table is the spec)

With `localReady = obs.local === 'ready'` and `fallbackReady = obs.standby === 'ready' || obs.cloud === 'ready'`. When the store has no local instance (`hasLocalInstance` false, OQ-M11-3) the cloud (and a standby if any) is the normal path: phase `N0` while a normal-path instance is `ready`, and `BLOCKED` otherwise (no N1 for such a store).

| From | Condition | To |
|---|---|---|
| N0 | local not ready and fallbackReady | N1 |
| N0 | local not ready and not fallbackReady | BLOCKED |
| N0 | local ready | N0 |
| N1 | local ready continuously for at least `stabilitySeconds` (default 120, OQ-M11-1) | N0 |
| N1 | local ready for less than that | N1 |
| N1 | not fallbackReady (and local not stable-ready) | BLOCKED |
| BLOCKED | local ready | N0 |
| BLOCKED | not local ready and fallbackReady | N1 |
| BLOCKED | otherwise | BLOCKED |

Exact rule for `BLOCKED` with `localReady`: the diagram says "Local instance reachable" gives N0, so the stability time is not applied from BLOCKED (nothing else can sign); anti-flapping applies to N1 to N0 only (layer 7). `localHealthySince` is set when `local` first becomes `ready` after not being ready and cleared when it is not ready; a single observation that is not `ready` resets it. A `degraded` local counts as not ready (it cannot sign).

Anti-flapping property: if `local` alternates `ready` and `down` every 30 seconds for 10 minutes while a fallback is ready, the phase goes N0 to N1 once and never returns to N0 (it is never ready for 120 s). Recomputed: 10 minutes is 20 observations pairs; the longest ready run is 30 s, below 120 s.

### D3. Reporting and meters

`reportedSigningLevel`: N0 gives `N0`; N1 gives `N1`; BLOCKED gives `N1` (F-1, OQ-M11-2, UNCONFIRMED analyst reading): the K9 enum has no blocked value and N2 must not be emitted; blocked is visible through `canSign` false, `warnSupervisor` true, the connectivity state and the blocked-sales count of the terminal. `warnSupervisor`: true for N1 and BLOCKED (doc 3: "Warn the supervisor"). `LevelMeter` accumulates seconds per phase from the sequence of states (`n0Seconds`, `n1Seconds`, `blockedSeconds`) and `transitions` counts, for the indicators of doc 3 section 9.4 ("level N1 minutes", "count of blocked sales" is the terminal's).

### D4. Vectors

`src/levels/vectors/levels.v1.json` holds 14 scenarios, each with `config`, a list of observations with timestamps and the expected `phase`, `reported`, `canSign` and `warn` after each. They include: normal day; local down with cloud ready; local down with standby ready; both fallbacks down; flapping every 30 s (the property above); local recovery at 119 s and at 120 s; BLOCKED to N0; BLOCKED to N1; store without a branch server with the cloud up and down; `in_doubt` local; `degraded` local; an unpromoted standby (`degraded`) while the local instance is down and the cloud is ready. Counted: 14. A generator test rebuilds the file from the module and fails when they differ, so a rule change is a visible vector change. The file is the artefact the terminal clients check themselves against (F-2, decided): the POS repository does not vendor it; acceptance P23 reads `packages/mfl-core/src/levels/vectors/levels.v1.json` from `../CC_SUIT_MFL` when the siblings are present, and P24 keeps its own level derivation vectors as the fallback. The format (scenario list with `config`, observations and expected values) is stable for the 1.x file name `levels.v1.json`; a change of the rule changes the file visibly and P23 reports the difference.

### D5. The N2 guard

Two checks: (1) exhaustive: the function `reportedSigningLevel` and the whole state space (3 phases x 5 x 5 x 5 = 125 observation combinations x 2 values of `localHealthySince`, null or 120 seconds old, which is 750 cases) and 10,000 random sequences of 100 observations never return `N2` and never produce a phase other than `N0`, `N1`, `BLOCKED`; (2) repository scan: a test reads every tracked text file of the repository (excluding `node_modules`, `dist`, `docs`, `openspec`) and fails on an **emitted value**: the quoted literal `'N2'`, `"N2"` or a backtick form, or `N2` followed by `:` or `=` (an enum member or a property), unless the file is on `no-n2-allowlist.json` with a reason (the K9 excerpt fixture, which copies the enum of the sibling schema, and this module's own tests, which build the literal from two parts). Unquoted words in comments and prose, such as "no N2" in the fiscal port sources, are not emissions and are not flagged. The scan prints the file and line, never more.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Terminal rules drift from these | wrong level shown | P24 own vectors, and P23 reads this vector file from the sibling repository at acceptance time (F-2) |
| Reporting N1 while blocked | the dashboard shows N1 | the blocked count and connectivity state carry the fact; documented |
| Stability time too short or long | flapping or late return | configuration, placeholder |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M11-1 | Stability time | 120 s |
| OQ-M11-2 | Level reported while blocked | N1 |
| OQ-M11-3 | Store with no branch server | N0 on the cloud |
| OQ-M11-4 | Standby counts as fallback only when ready | yes |
| OQ-M11-5 | `in_doubt` local | not ready |
