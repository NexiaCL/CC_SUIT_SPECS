# Deliverable 5: Implementation roadmap

Status: draft (Deliverable 5 of job 003-pos-platform-discovery). Not accepted. Most of its inputs are proposals: the ADRs of Deliverable 3 are all "proposed", Part A of the data model (Deliverable 4) is in review and Part B is pending, and the tax-authority validations (OQ-2, OQ-3, OQ-4) are unanswered. The roadmap therefore sequences work and gates. It does not promise dates, prices or a team plan.
Analysis date: 2026-12-01 (UTC). Source ids (`S-XXX-nn`) point to `sources.md`. Evidence tags are defined in `README.md` and written here as `[V ...]`, `[C ...]`, `[U ...]`.
Language: English only. No code, no SQL, no DDL. Diagrams are Mermaid fenced blocks only.

## Assumptions relied on (by question id)

| Id | Assumption used in this document | Source | Label |
|---|---|---|---|
| Q1 | The POS is an independent SaaS product with its own product master. SAP B1 is an optional adapter. | `answers.md` | Decided |
| Q2 | Product master and POS are separate deployable units in separate new repositories. Neither exists. All five documents stay in this repository. | `answers.md` | Decided |
| Q3 | A reference customer shape of 4 stores x 6 terminals (24 terminals), medium connectivity, stores that may or may not have a server, replacing its current POS. It is one sizing example only (X9). No named company is the design basis or the pilot. | `answers.md` | Decided, example only |
| Q4 | Team skills: Angular, Ionic, Node.js serverless TypeScript, MySQL or PostgreSQL. | `answers.md` | Decided |
| Q5 | Chile only for the MVP, designed per country. Mexico is the likely second market and is a later phase. | `answers.md` | Decided |
| Q9 | Documents at checkout for now: sales receipt, invoice, credit note (Chile profile: boleta, factura, nota de credito). No contingency policy exists in the business. | `answers.md` | Decided for documents. Contingency is a proposal [U] |
| Q13 | Job 002 option C (own price model, SAP as adapter) is accepted. | `answers.md` | Decided |
| D1 to D12 | Signing-module (MFL) decisions of 2026-12-01. D10 (minimum branch-server hardware) was accepted as proposed and is to be adjusted later. | `answers.md`, Deliverable 3 | Decided |
| OQ-1 | Tenants are created by vendor staff in a platform admin unit (third unit). Stores are created by the customer in self-service. | `answers.md` | Decided |
| OQ-5 | A doubtful signing request is resent by the terminal. Mitigation by central sale-level idempotency and an annulment path. | `answers.md` | Decided, mitigation designed |
| Round 5 | Answered 2026-12-03: price propagation target of 20 seconds, change hint in the MVP (outbound connection opened by the branch server), fleet status contract K9, a fleet dashboard in `CC_SUIT_TENANT_ADMIN` (full dashboard in Phase 2, contract and read model in Phase 1 against simulated nodes), terminals created per store in `CC_SUIT_TENANT_ADMIN` and identified at start by a unique 10-digit PIN. | `answers.md` | Decided. Analyst reading of the target and the PIN risk are open (OQ-20, OQ-23) |
| Q6, Q7, Q8, Q10, Q11, Q12 | Open. Q7 (hardware) blocks the terminal shell. Q8 (scale) blocks capacity targets. Q10 (commercial model) blocks metering design depth. Q11 (languages, currencies) is not assumed. Q12 (residency, card scope) blocks region and PCI scoping. | `README.md` | ASSUMED, open |
| TEAM | Team size and composition are unknown. Nothing here assumes parallel work. This is an open question (D-R2). | This document | Open |

## Open questions (summary, full table in section 12)

- Every phase has blocking questions. Section 12 lists them per phase. The most schedule-critical ones are external: OQ-2 to OQ-4 (tax authority and accountant), OQ-6 (certificate issuer contract) and the unknown certification schedule of the Chile profile.
- Ten decisions are collected in section 14. D-R1 and D-R9 are answered and D-R8 is partly answered (2026-12-03).

## Evidence note

The roadmap restates facts from Deliverables 1 to 4. It adds no market or regulator fact of its own. Where a step depends on a regulator process that no opened source describes, the step is flagged **UNCONFIRMED** and the step is a validation task, not a planned activity with a known shape. The only regulator sources used here are those already in `sources.md`. The Chile profile requires certification of the software by the tax authority before issuing boletas [V S-SII-16]. The schedule, the test steps and the artefacts of that certification are not described in any opened source and are UNCONFIRMED.

---

## 1. How to read this roadmap

### 1.1 Sizing scale (relative, no calendar, no price)

Sizes compare phases with each other. They are not durations, they do not convert to days, and they do not include waiting time for third parties.

| Size | Meaning | Typical content |
|---|---|---|
| S | One component, no new external dependency, one contract or none | One catalogue entity with its rules and tests |
| M | Several components in one unit, or one new external dependency | A feature slice with a UI, an API, a replica rule and tests |
| L | A cross-unit contract plus new infrastructure, or a new class of risk | Sync, the price engine across cloud and terminal, a branch-server package |
| XL | A new risk class together with an external validation or a hardware fleet | The Signing Module with fiscal certification, a store rollout |

Assumptions behind the sizes (all labelled, all open to challenge):

1. Sizes are relative to each other and assume one coherent team working in sequence. Team size is unknown (D-R2). Parallel work shortens elapsed time but not effort, and it needs the contracts of Deliverable 3 section 3 to be stable first.
2. TDD is used for every increment (AGENTS.md section 1). The tests are part of the size, not an extra.
3. Effort covers design-to-test for the stated scope. It excludes waiting for the tax authority, an accountant, a certificate issuer, hardware delivery and customer decisions. Those are elapsed-time risks, listed in section 11.
4. The domain library (pricing, unit conversion, fiscal-number accounting, with no IO) is built once, in Phase 1 and Phase 2, and reused in cloud, branch server and terminal (Deliverable 3 section 5.3). Its cost is counted where it is first needed.
5. A reference sizing of 4 stores x 6 terminals (24 terminals) is used only as an example for hardware and rollout shape (X9). Q8 is open.

### 1.2 Structure of each phase

Every phase has the same seven fields: **Objective, Functional scope, Components involved, Dependencies, Risks, Acceptance criteria, Expected result**. Acceptance criteria are testable statements. Where the work is code, they are written as a test to write first (TDD), in prose and without code.

### 1.3 Gates

| Gate | Name | Opens when | Allows |
|---|---|---|---|
| G0-A | Build gate for Phase 1 | Decisions D-1 to D-5 of section 4 are made and the Phase 1 PoCs have passed | Phase 1 construction |
| G0-B | Build gate for the Signing Module | OQ-2, OQ-3, OQ-4, OQ-6 have written answers or an accepted fallback, PoC-3, PoC-6 passed, OQ-18 resolved | Phase 2S construction |
| G0-C | Go-live gate | Phase 2G (fiscal certification) is passed for the active legal entity | First production issuance of fiscal documents |

Phase 2 (POS) can start before G0-B. It uses a fiscal port with a test signer, so the checkout does not wait for the external validations. Only the Signing Module and the go-live wait.

---

## 2. MVP and future evolution

### 2.1 Separation

| Part | Phases | Content | Source |
|---|---|---|---|
| MVP | 0, 0b, 1, 2, 2S, 2G, 3, 3O | Gate and proof of concept, product master, supermarket POS, Signing Module, fiscal certification gate, first rollout with hardware, observability and operations | R1, `01-functional-architecture.md` section 1.3 |
| Post-MVP country expansion | 4 | Mexico country profile (configuration plus a new plug-in) | Q5, R3 |
| Future evolution | F1 to F6 | The 19 future modules of the brief, grouped. Only extension points exist in the MVP | `01-functional-architecture.md` section 5.4 |

### 2.2 What is deliberately NOT in the MVP

| Not in the MVP | Why | Where it goes |
|---|---|---|
| Stock balances, movement ledger, reservations, counts, warehouses, transfers | The four quantities of the brief (available, reserved, in transit, physical) are derived values. Stored as columns they drift. The MVP records base-unit sale events only | F1 |
| Suppliers, purchase orders, goods receipt, dispatch guides | No inventory ledger yet. Supplier reference on cost records is the only hook | F2 |
| Pickers, order preparation, picking and packing, online sales, ecommerce | Needs stock per location and a channel scope | F3 |
| Promotions management UI, bundles, mix and match, coupons, loyalty, customer records and customer price lists | Price overrides and segment scope exist. Management and customer entities do not | F4 |
| Profitability reports, cost control | Needs inventory events and cost history over time | F5 |
| Accounting and ERP integration, including the SAP adapter as a delivered feature | The SAP adapter is optional and behind a port. Increment 1.8 is not in the MVP (D-R8 answered 2026-12-03) | After the MVP, F6 |
| Mexico profile | Chile only for the MVP (Q5) | Phase 4 |
| Contingency level N2 | Removed in round 7. No instance reachable means no document and the sale is blocked. K9 keeps the value `N2` in its schema and nothing emits it | Phase 2S |
| Card data handling | Payments are minimal and external terminals are assumed. Card scope is open (Q12) | Open |
| Customer-specific prices, price-change approval workflow, FIFO cost, lot and expiry, catch-weight | Defaults of Deliverable 4 say no (OQ-D4-10, OQ-D4-14, OQ-D4-12, OQ-D4-7) | F4, F1, F5 |
| Several languages for product names | One language per tenant (OQ-D4-8) | Later |
| Streaming platform, multi-cloud | Not needed at the example scale (ADR-006, IaC-1) | Revisit with measured volume |

---

## 3. Dependency diagram and critical path

### 3.1 Dependency diagram

```mermaid
flowchart TD
    P0["Phase 0 Pre-construction gate"]
    P0B["Phase 0b Proof-of-concept track"]
    EXT["External validations OQ-2 OQ-3 OQ-4 OQ-6 OQ-7"]
    LIB["Signing library extraction OQ-18"]
    P1["Phase 1 Product master"]
    P2["Phase 2 Supermarket POS"]
    P2S["Phase 2S Signing Module MFL"]
    P2G["Phase 2G Fiscal certification gate"]
    P3["Phase 3 First rollout and hardware"]
    P3O["Phase 3O Observability and operations"]
    P4["Phase 4 Mexico profile"]
    F1["F1 Inventory core"]
    F2["F2 Purchasing and receiving"]
    F3["F3 Warehouse operations and online"]
    F4["F4 Promotions loyalty customers"]
    F5["F5 Reporting and profitability"]
    F6["F6 ERP and accounting"]

    P0 --> P0B
    P0 --> P1
    P0B --> P1
    P0 --> EXT
    P1 --> P2
    P0B --> P2
    EXT --> P2S
    LIB --> P2S
    P0B --> P2S
    P2 --> P2S
    P2S --> P2G
    EXT --> P2G
    P2 --> P3
    P2G --> P3
    P3 --> P3O
    P2 --> P3O
    P3 --> P4
    P2S --> P4
    P3 --> F1
    P1 --> F1
    F1 --> F2
    F1 --> F3
    P1 --> F4
    P3 --> F4
    F1 --> F5
    P3 --> F5
    F1 --> F6
    P3 --> F6
```

### 3.2 Critical path

Two chains matter. They are different because one is effort and the other is waiting.

```mermaid
flowchart LR
    A["G0-A decisions and PoC-2 PoC-7"] --> B["Phase 1 increments 1.0 to 1.7"]
    B --> C["Phase 2 checkout, local store, sync, till"]
    C --> D["Phase 2S local MFL and outbox"]
    D --> E["Phase 2G certification"]
    E --> F["G0-C go-live"]
    F --> G["Phase 3 rollout"]

    X["OQ-2 OQ-3 OQ-4 OQ-6 written answers"] --> D
    Y["OQ-18 signing library"] --> D
    Z["Certification schedule UNCONFIRMED"] --> E
```

| Chain | Path | Why critical |
|---|---|---|
| Effort chain | G0-A, Phase 1 (1.0 to 1.7), Phase 2, Phase 2S, Phase 2G, Phase 3 | Each step needs the contract of the one before. Phase 2 needs the replica and the sync contract of Phase 1. |
| Waiting chain | OQ-2, OQ-3, OQ-4, OQ-6 answers, then certification | Their duration is unknown and outside the team. If the answers contradict ADR-004 (RK1), the Signing Module design changes (cloud signing only). The earlier they are asked, the less rework. |

Recommendation: send the external questions in the first week of Phase 0, not when Phase 2S starts. They cost almost nothing to ask and they are the largest unknown in the roadmap (RK1, RK11, OQ-4).

Parallelism that is safe once the contracts K1, K2 and K4 are fixed: the platform-admin minimum (1.0) and the catalogue core (1.2) can proceed in parallel. The POS checkout UI can start against a replica fixture while the price engine finishes. The signing library extraction (OQ-18) can proceed in parallel to Phase 1. Whether any of this happens depends on team size (D-R2).

---

## 4. Phase 0 and the proof-of-concept track

### Phase 0: Pre-construction gate

**Objective.** Decide or validate everything whose wrong answer would force a rebuild, before any production code is written. Phase 0 produces decisions, written answers and repositories. It produces no product code.

**Functional scope.**

| # | Item | Output | Gate | Source |
|---|---|---|---|---|
| 0.1 | Accept or amend the ADRs: ADR-001 (multi-tenancy), ADR-002 (stack), ADR-003 (offline and sync), ADR-005 (identity), ADR-006 (contracts), ADR-009 (topology) | One file per accepted ADR in `decisions/` | G0-A | Deliverable 3 section 12 |
| 0.2 | ADR-001 stack and tenancy proof of concept: pooled PostgreSQL with forced row-level policies, connection pooling, tenant move to a silo (PoC-2, PoC-7) | PoC report with pass or fail | G0-A | Deliverable 3 section 15.3 |
| 0.3 | Close Part A of the data model (OQ-D4-1 to OQ-D4-14), then review Part B | Accepted conceptual model, logical model ready for tasks | G0-A | Deliverable 4 |
| 0.4 | Identity ownership (OQ-13): confirm I-2 (issuer owned by the platform admin unit) or choose another option | Accepted ADR-005 | G0-A | Deliverable 3 section 3.6 |
| 0.5 | Cloud choice (OQ-15, A-C1): confirm AWS or name another provider | Accepted decision | G0-A | Deliverable 3 section 15.1 |
| 0.6 | Recovery point and recovery time objectives (OQ-16) per tier | Targets per tier | G0-A for the cloud, G0-B for the store | Deliverable 3 section 9.5 |
| 0.7 | SII and accountant validations OQ-2 (local signing and numbering offline), OQ-3 (one numbering authorization split across instances), OQ-4 (contingency N1) (Chile profile) | Written answer from the tax authority, a provider opinion, or an accepted fallback per question | G0-B | Deliverable 2 section 13.2. UNCONFIRMED, no opened source answers them |
| 0.8 | Certificate issuer contract (OQ-6): do copies on several servers and in the cloud comply | Written answer or a different custody design | G0-B | Deliverable 2 section 13.2 |
| 0.9 | Managed key service and signature profile (OQ-7) | Result of PoC-3 | G0-B | Deliverable 3 section 15.3 |
| 0.10 | Legal correction path for a duplicate document after failover (OQ-17) and the hold window | Accepted ADR-007 or a recorded fallback | G0-B | Deliverable 3 section 7.6 |
| 0.11 | Hardware baseline D10: define the TPM substitute, capacity, the reference unit (PoC-1) | Accepted ADR-008 baseline | G0-B for the branch server, G0-C for the rollout | Deliverable 3 section 9.7 |
| 0.12 | Extraction of the shared signing library from the bridge repository (OQ-18) as its own job with signature test vectors | Decided in round 7: copy into `CC_SUIT_MFL` with test vectors and a parity script, the bridge untouched | G0-B | RK11 |
| 0.13 | Repositories (R5): five repositories, `CC_SUIT_MAESTRA` (product master), `CC_SUIT_POS`, `CC_SUIT_ADMIN` (platform administration) and `CC_SUIT_TENANT_ADMIN` (customer console, owner of the store registry, D-R1 answered), plus `CC_SUIT_MFL` (Signing Module, round 7, created by the user with an initial commit on main). Created empty by the user | Repositories with owners | G0-A for the master, admin and tenant admin, G0-B for the POS | `answers.md` Q2, OQ-1, round 4 |
| 0.14 | Factory manifest entries: add each new repository to `factory/config.yaml`, and add `CC_SUIT_MFL` (not the POS repository) to `dte-bridge-invocation.consumers`, because the central outbox and the bridge client live in the Signing Module (K8 consumer, round 7) | Manifest committed, a domain agent assigned per repository | G0-A | `architecture.md` "Propagation required" |
| 0.15 | OpenSpec specs and tasks for Phase 1 per AGENTS.md section 3 and the mandatory steps file for `tasks.md` | An OpenSpec change per Phase 1 increment, converted from Deliverable 4 once accepted | G0-A | `architecture.md` placement decisions |
| 0.16 | Confirm the stores-without-a-server standard (OQ-9) and open questions Q6, Q7, Q8, Q10, Q12 where they block a later phase | Answers or labelled assumptions | See section 12 | README |

**Components involved.** None built. Documents, ADR files, manifest, the three future repositories (empty), a throwaway proof-of-concept environment, the existing fiscal bridge as a read-only dependency.

**Dependencies.** The user for decisions D-1 to D-8. The tax authority, an accountant, a certificate issuer and a provider for 0.7, 0.8, 0.9 and 0.10, none of whom the team controls. Deliverables 1 to 4 accepted.

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| External answers take long or never come | The Signing Module cannot start (RK1) | Ask first. Keep the fiscal port so signing location is configuration. Prefer an accepted fallback to an open question. |
| ADRs accepted before Part B closes | Rework of ADR-001 and ADR-003 (Deliverable 3 section 14) | Accept ADR-001 and ADR-003 only after Part B review |
| Repository creation delayed | Phase 1 cannot start | The four repositories exist (empty); D-R1 is answered |
| Phase 0 never closes (analysis without end) | Schedule slip | Gates are binary. A question without an answer gets an accepted fallback |

**Acceptance criteria (testable).**

1. Every ADR in 0.1 has a status of accepted, rejected or amended, with a date, in its own file under `decisions/`. None is left "proposed" for a gate it feeds.
2. For each of OQ-2, OQ-3, OQ-4, OQ-6, OQ-7 and OQ-17 there is a written answer, a provider opinion, or a recorded fallback signed off by the user. A check reads the table in section 12 and finds no blank.
3. PoC-2 and PoC-7 reports exist with their exit criteria evaluated (section 4.1).
4. The four repositories exist, each has a manifest entry and an assigned domain agent. `dte-bridge-invocation.consumers` lists the POS repository.
5. Each Phase 1 increment has an OpenSpec change with specs and a `tasks.md` that includes the mandatory steps of the AGENTS.md rule. No increment starts without it.
6. Section 14 decisions D-R1 to D-R8 each have an answer recorded in `README.md` under "Decisions and assumptions".

**Expected result.** A closed gate list. The team knows the stack, the tenancy model, the identity owner, the cloud, the repositories and the answers (or accepted fallbacks) of the tax-side questions. Construction starts with no open question that can force a rebuild of the core.

Size: M for the work the team performs (decisions, reports, repository and OpenSpec set-up). The external answers are not sized.

### Phase 0b: Proof-of-concept track

**Objective.** Replace every unverified technology statement that decides an ADR with a measured result, before the ADR is accepted. Technology statements in Deliverable 3 are analyst knowledge and tagged `[U analyst]`.

**Functional scope.** The eight proof-of-concept items of Deliverable 3 section 15.3, each with an exit criterion. A PoC passes when its exit criterion is met on the stated reference setup. It fails when a stated failure condition occurs, and then the named fallback applies. A PoC report is a short document with the setup, the measurements and the verdict.

| PoC | Question | Pass (exit) criterion | Fail condition and fallback | Feeds | Needed by |
|---|---|---|---|---|---|
| PoC-1 Reference branch-server hardware | Does the TPM or the substitute work unattended after a power cut? How many terminals does one unit serve? | After 20 simulated power cuts with a running signing load, the unit boots unattended, the counter and the outbox are intact, and no number was reused. A load run states the number of terminals served at the target latency of PoC-5. | The TPM does not unseal unattended: choose among the substitute options of 9.7 (cloud-unlocked key, store token, software-sealed key with stricter lease). Capacity too low: a bigger unit or fewer terminals per unit. | ADR-008, D10 | G0-B, G0-C |
| PoC-2 Connection pooling with row-level policies | Does the tenant value stay safe with the chosen proxy and serverless concurrency? | In a test of concurrent requests from two tenants through the real pool and the chosen proxy, zero cross-tenant rows are returned in the full run, and a missed reset makes the test fail on purpose (the test can fail). A forced-policy test shows the application role cannot bypass the policy. | A leak occurs: pick another pooling mode, a database proxy per tenant class, or Option B for the affected tier. | ADR-001 | G0-A |
| PoC-3 Managed key service and signature profile | Can a managed key service sign with the algorithm the tax authority requires? | A document signature made with the managed key verifies against the known test vectors of the bridge signing code, or the service is shown unable to produce it. | Unable: envelope encryption with keys held in function memory under least privilege (RK10), recorded as an accepted risk. | ADR-004, OQ-7 | G0-B |
| PoC-4 Desktop shell with real peripherals | Do printer, scanner, scale, drawer and payment terminal work in the chosen shell? | Each peripheral that Q7 names completes a scripted cycle (print, scan, weigh, open drawer, payment handshake) in 200 consecutive repetitions without a manual restart, on the reference terminal. | A peripheral fails: change the shell (H2 to H4 of Deliverable 3 section 10.2) or add a local agent. | ADR-002, OQ-14 | Phase 2 start. Blocked by Q7 |
| PoC-5 Cloud MFL latency | Cold starts and counter contention at checkout rates | A load run at the checkout rate of the example sizing (24 terminals) plus a stated margin gives a signing latency whose 95th percentile is below the target set in 0.6 (target not yet defined, OQ-16), and zero duplicate numbers under concurrent requests. | Above target: provisioned capacity, a proxy, or containers (RK13). | ADR-002, ADR-009 | G0-B |
| PoC-6 Branch standby replication | Replication delay and promotion procedure | In a promotion test with the primary killed mid-signing, the standby takes over, no number is issued twice, the standby never uses the primary's range, and the measured in-doubt window is reported. | Duplicate or overlap: stronger leases, a longer wait, or fail-closed for the store (ADR-007 M-4). | ADR-007, OQ-19 | G0-B |
| PoC-7 Tenant move from pool to silo | Time and tooling to move one tenant | One synthetic tenant with the example volume moves from the pooled database to a dedicated one and a consistency check shows identical row counts and hashes per entity. The move time is reported. | The move cannot be done reliably: ADR-001 reverts to A or B per tier. | ADR-001 | G0-A |
| PoC-8 Terminal SQLite with encryption in the shells | Native binding and encryption in the desktop shell and on Android | The encrypted store opens, survives a forced kill during a write, recovers with no loss of a committed sale, and the key is not readable in a file scan, in the desktop shell and on Android. | Not possible in one shell: change the encryption approach or the shell. | ADR-003 | Phase 2 start |

**Components involved.** A throwaway repository or a branch with no production code, the reference branch-server unit (PoC-1, PoC-6), reference terminals and peripherals (PoC-4, PoC-8), a staging cloud environment (PoC-2, PoC-5, PoC-7), the bridge signing code as a read-only reference (PoC-3).

**Dependencies.** Q7 for PoC-4 and PoC-8. The OQ-15 cloud decision for PoC-2, PoC-5 and PoC-7. The hardware itself for PoC-1 and PoC-6. A target latency that does not exist yet (OQ-16, Q8).

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| A PoC is treated as a prototype and shipped | Unreviewed code in production | The PoC code is deleted or marked as disposable. Production code starts in the repositories under TDD |
| Q7 stays open | PoC-4 cannot run and the shell stays undecided (RK12) | Run PoC-4 with a stated minimum peripheral list as a labelled assumption |
| Latency target undefined | PoC-5 has no pass line | Fix a number in 0.6 before the run |
| PoC hardware does not represent the field | A false pass | Test on the reference unit and one unit that is deliberately low-end |

**Acceptance criteria (testable).**

1. Each of the eight PoC reports states its setup, the measurement, the exit criterion above and a pass or fail verdict.
2. No ADR that cites a PoC is moved to accepted before that report exists (checked by reading the ADR file and the report).
3. A fail verdict names the fallback taken and the ADR it changes.
4. Every PoC test is able to fail: its report shows the deliberate failure case (for example the missed tenant reset in PoC-2).

**Expected result.** The statements tagged `[U analyst]` that decide an ADR are replaced by measurements, or the ADR is changed. The unattended-power-cut behaviour of the branch server and the safety of the tenant setting on pooled connections are known before construction.

Size: L overall (S to M each). Hardware lead time is not sized.

---

## 5. MVP: Phase 1, the product master

### Phase 1: Product master unit

**Objective.** Deliver the first module: a tenant-scoped, versioned catalogue with presentations, units of measure, barcodes, price lists with a price engine, and costs, published as a feed that a terminal replica can consume. It must handle the butter case (bought per kg, stored in kg, sold in 250 g units), boxes of 12 and packs of 6 without changing the base-unit rule.

**Functional scope.** Built in Phase 1 (from Deliverable 4 section A1): product, variant, presentation, unit of measure and base unit, category, attributes; barcodes of all types in the brief and scale label patterns; price lists, price entries with quantity tiers, scopes, and a time-boxed override; tax categories and rates driven by the country profile; cost records and cost events; per-store assortment and stock policy; audit log; change feed; external references. Extension points only, not built: stock, suppliers, purchase documents, promotion management, ERP posting. A minimal platform-admin capability and a minimal store registry are included only as far as the master needs tenant and store identifiers and users (increments 1.0 and 1.1). Round 5 adds, in `CC_SUIT_TENANT_ADMIN`, the terminal registry (increment 1.10), the fleet status contract K9 with a node simulator (1.11) and a fleet read model with its API, built against simulated nodes (1.12). The cheap latest-seq query and the commit-time query of the master (increment 1.7) are the master's part of the 20 second price propagation target.

**Components involved.** Product master unit (catalogue, price engine, costs, change feed, admin UI in Angular), platform admin unit minimum (tenant record, activation, issuer, first administrator), the tenant administration unit minimum (the store registry and the K3 store events, D-R1 answered: stores live in `CC_SUIT_TENANT_ADMIN`), the pure domain library (unit conversion, price resolution, barcode resolution), the master database (ADR-001), contract schemas K1, K2, K3 (store and terminal events), K4, K7 and K9.

**Dependencies.** G0-A. ADR-001, 002, 003, 005, 006 accepted. Part B of Deliverable 4 reviewed. PoC-2 and PoC-7 passed. The repositories and OpenSpec changes exist. OQ-D4-11 and OQ-D4-18 concern increment 1.8, which is not in the MVP.

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| Unit-of-measure drift (R3) | Wrong stock and cost later | Base-unit rule enforced by invariants V1 to V5, conversion tests with the three brief cases |
| Tenant isolation weakness (RK7) | Cross-tenant exposure | Isolation tests in the pipeline from increment 1.0 |
| Price precedence misunderstood | Wrong price at the till (R4) | The ten-step algorithm of B9.1 is the specification. Worked examples become tests |
| Barcode duplicates and scale pattern collisions | Wrong item sold | Uniqueness rules BC-1 and resolution order of B8.4, with overlap warnings |
| Scope creep into inventory or promotions (RK15) | Delay and drift | The "must not do" column of B16.2 is a review checklist |
| Part B changes after tasks are written | Rework | Convert to OpenSpec only after Part B review, then update OpenSpec first (AGENTS.md section 7) |
| Unverified GS1 rules (OQ-D4-16) | Wrong check digits or normalisation | Verify against the GS1 General Specifications and add the source to `sources.md` before increment 1.3 |

**Acceptance criteria (testable).** See the increment table in section 5.1. Phase level:

1. All increments 1.A, 1.0 to 1.7 and 1.10 to 1.12 pass their tests, and the contract tests of K4 and K9 pass in both directions.
2. A terminal fixture with an empty local store gets a full snapshot, then a delta, and applies both with the final row versions equal to the master (replay of any batch changes nothing).
3. The three brief cases and the box and pack cases, as listed in section 5.1, are tests that pass.
4. The cross-tenant isolation tests pass on the real pool configuration chosen in PoC-2.
5. No cost, supplier or audit table appears in a terminal snapshot (contract C6, B13.1).
6. Fleet status (round 5): with the node simulator standing in for 4 stores of 6 terminals each, the fleet read model shows each store with its indicator and its terminals, derives a silent node as offline after N seconds with hysteresis, and shows the price version behind and the signing level of each node. A heartbeat of tenant A never appears for tenant B.
7. Propagation measurement (round 5): in a test where a simulated node applies a price version after a known delay, the read model computes the lag between the commit time answered by the master and the time the node applied the version, excludes offline nodes and reports the excluded count by reason. This tests the measurement, not the 20 second target, which needs real nodes and is accepted in Phase 2.
8. Terminal registry (round 5): a terminal created in a store gets a unique 10-digit PIN shown once, the PIN is single-use and expires, a wrong PIN is rate limited and locks the source, and a retired terminal cannot enrol.

**Expected result.** A deployable product master that a POS replica can sync from, with a documented contract. The catalogue is usable on its own for tenants that want to enter products before the POS exists, and it is the base for F1 to F6.

Size: XL overall (the sum of the increments below).

### 5.0 Stack alignment before further increments (round 6, 2026-12-03)

Decisions round 6 make Serverless Framework `^3.40.0` (Lambda `nodejs22.x`) mandatory for every backend and Angular for every front end. The audit of 2026-12-03 found the master on `frameworkVersion` '4' and the admin and tenant units without any Lambda handler. The OpenSpec change **`pos-serverless-v3-alignment`** (three repository groups that can run in parallel) comes **before any further increment** is applied: no new route is added to a unit without its `httpApi` event, and the change makes a test fail when a route and an event differ. It supersedes `frameworkVersion: '4'` of `CC_SUIT_MAESTRA/serverless.yml`. Increments 1.0, 1.1, 1.2 and 1.10 are already merged; the change touches their repositories only for packaging, adapter and tests, and changes no behaviour.

Front ends per unit (all Angular 21, Tailwind v4, Vitest, a `web/` folder in the unit repository, static build for S3 and CloudFront later, runtime `config.json`, Spanish `es-CL` copy in an i18n catalogue with English keys):

| Unit | Front end | OpenSpec change | Notes |
|---|---|---|---|
| `CC_SUIT_ADMIN` (platform administration) | Staff console: tenants, two-person activation, entitlements, country profile selection, invitation, audit | `pos-admin-console-web` | UI of increment 1.0 |
| `CC_SUIT_TENANT_ADMIN` (customer console) | Sign-in, stores, terminals with the show-once PIN, fleet dashboard | `pos-tenant-admin-console-web` | UI of 1.1 and 1.10; the dashboard (UI of 1.12, capability `fleet-dashboard-ui` moved from `pos-tenant-admin-fleet-dashboard`) is gated on the fleet API being on `main` |
| `CC_SUIT_MAESTRA` (product master) | Catalogue console: units, categories, products, variants, presentations with base-quantity preview, tax, attributes | `pos-master-catalogue-web` | UI of 1.2; barcodes (1.3) and prices (1.4) sections follow their increments |
| `CC_SUIT_POS` (POS) | Lane app, Angular with Ionic and Capacitor | Phase 2 changes (not written) | Repository is empty |

### 5.1 Phase 1 increments, with TDD-oriented acceptance criteria

Each criterion is a test to write first. The test names the input and the expected result. Illustrative values come from Deliverable 4 section B11 and are labelled as examples, not requirements.

| Inc | Name | Scope | Tests to write first (acceptance) | Depends on | Size |
|---|---|---|---|---|---|
| 1.0 | Platform-admin minimum | Tenant record with states (pending, active, suspended), two-person activation, country profile selection, entitlements as data, issuer with a first administrator invitation, platform audit, events K1. No billing, no support grants UI beyond the K6 stub | A tenant created by one staff member stays pending until a second approver activates it. Activation emits one tenant-activated event with the country profile version. Replaying the event creates no second partition (idempotent on event id). A suspended tenant's token is rejected at the issuer. Two tenants cannot read each other's records in the admin API (isolation test). A user without the sales role cannot create a tenant | Phase 0 ADR-005, OQ-13 | M |
| 1.1 | Tenant and store registry | Tenant partition creation in the master. `store_ref` replica fed by store events (K3). Store registry owner is `CC_SUIT_TENANT_ADMIN` (D-R1 answered 2026-12-03): the master consumes the K3 events that unit publishes, and contract tests run against its schemas (changes `pos-tenant-admin-store-registry` and `pos-master-tenant-store-registry`). The limit check and store creation are in the tenant administration unit, not in the master | A store-created event produces one `store_ref` row with an immutable store id. A duplicate event changes nothing. A store event for an unknown tenant is rejected and recorded. The store id in a price assignment must exist in the replica. An entitlement limit blocks store creation at the registry but never blocks selling (rule 3 of Deliverable 3 section 3.3) | 1.0, store registry of `CC_SUIT_TENANT_ADMIN` (contract tests) | S to M |
| 1.2 | Product, variant, presentation, unit of measure | Unit of measure with dimension and factors, platform template and tenant units (OQ-D4-13). Product, default variant, presentation with `base_quantity`, categories, tax assignment through the country profile. Immutability rules V1 to V5. Configurable attributes. Admin UI for the catalogue | Butter case: a product with base unit kilogram, a purchase presentation "block 10 kg" with base quantity 10 and a sale presentation "250 g" with base quantity 0.25 is accepted. Selling 3 units of the 250 g presentation yields base quantity 0.75 kg. An edit of the base unit after creation is rejected (V5). A presentation with base quantity 0.2505 for a base unit of scale 3 is rejected with the hint to choose a finer base unit (V2). A product without a default variant, or a variant without an active presentation of base quantity 1, is rejected (V1). Box of 12: a presentation with base quantity 12 on a unit base converts 2 boxes to 24 units. Pack of 6: 3 packs to 18 units. A retired presentation stays resolvable for returns (C4). Cross-tenant read of a product fails | 1.1, accepted Part B | L |
| 1.3 | Barcodes and resolution | All code types of the brief (EAN-8, EAN-13, UPC-A, UPC-E, ITF-14, GS1-128, GS1 DataBar), internal codes, scale patterns, prefix rules, the resolution algorithm B8.4 as a pure function in the domain library. Retire and cooling-off rules | A second active barcode with the same namespace and normalised code in one tenant is rejected (V8, BC-1). The same code in two tenants is accepted (OQ-D4-4 default). A UPC-E string expands to its UPC-A and resolves to the same presentation as the UPC-A. An EAN-13 with a wrong check digit gives `BAD_CHECK_DIGIT` under `STRICT` and a flag under `WARN`. Scanning the scale string 2000123012506 with the example pattern gives item 00123 and 1.250 kg (illustrative data, B8.5). The price-pattern example gives 0.499 kg and the embedded total. An exact registered code that starts with the scale prefix is found before the pattern (order of B8.4). A retired code returns `RETIRED_CODE`. An unknown code returns `UNKNOWN_CODE` and emits one unknown-code event. Resolution runs with no network access (the test has no network). Prerequisite: OQ-D4-16 verified against GS1 | 1.2 | L |
| 1.4 | Price lists and price engine | Price lists, assignments by terminal, segment, store and tenant, entries with versions and quantity tiers, overrides, tax-inclusive and exclusive, rounding from the country profile. The ten-step algorithm B9.1 in the domain library. Future-dated prices | The worked example of B9.2 becomes a table-driven test and each step passes. A terminal-scoped list outranks a store list outranks the tenant list. A segment list outranks the store list (OQ-D4-17 default). A locked tenant assignment makes only that list a candidate. A missing price in the first list falls through to the next. A quantity tier of 6 units applies at 6 and not at 5. An override replaces the base price and two overrides never stack. An inclusive price rounds the gross first and derives net and tax, so the paid amount is unchanged. Line and document rounding give the results of the profile. The same input gives the same output in the cloud build, the branch-server build and the terminal build (conformance vectors). A price list with a currency different from the country profile is rejected (V6). A tenant default list that misses a sellable presentation fails publish (V7). A future-dated version is not used before its `valid_from` | 1.3, 1.2 | L |
| 1.5 | Costs | Cost records and cost events, cost rules CR-1 to CR-11, costing scope (OQ-D4-5), preferred supplier reference, supplier reference with no supplier module | A box bought at 7,000 for 12 units gives a cost per base unit of 583.333333 (B10 valuation note, illustrative). A receipt cost for butter bought per kg gives the cost of a 250 g presentation as the unit cost times 0.25 (CR-9). The weighted average at a receipt follows CR-3 with exact intermediates and one rounding. If on hand before is zero or negative, the new average equals the receipt cost (CR-4). A sale or an inventory difference does not change the average (CR-5, CR-6). A manual cost without a permission and a reason is rejected and every manual change writes an audit entry (CR-7). A negative cost is rejected (V12). No cost row is present in a terminal snapshot (C6) | 1.2 | M |
| 1.6 | Audit | Append-only audit log for catalogue, price, cost, barcode and configuration changes, with actor, tenant, before and after, correlation id | A price change writes one audit entry with actor, old and new value. An attempt to edit or remove an audit entry fails (the store is append-only). A cost change by `IMPORT` writes an entry with the source. An audit query by a user of tenant A returns no row of tenant B. Audit entries are not in the terminal snapshot | 1.2 | S |
| 1.7 | Sync contract for terminals | Change feed with a per-tenant monotonic `seq`, snapshot per store, delta since a cursor, tombstones, content hash, schema version and compatibility window, scope by store, heartbeat of the version in use, the cheap latest-seq query for hints and the commit-time query (round 5). Contract schema K4 and consumer-driven tests. Mock terminal client in the test suite | An empty client receives a snapshot labelled with the greatest `seq`, then a delta of changes after it. A batch applied twice leaves the same state (apply rule: only if the incoming `row_version` is greater). A batch delivered out of order ends in the same state. A page whose hash does not match is rejected and retried. A client whose cursor is older than the oldest retained entry receives a full snapshot instead of a delta. A retired row appears as a tombstone and stays resolvable. A presentation and its barcode appear in one local transaction. Decimals travel as strings or integers of the minor scale and never as binary floating point. A store receives only the price lists that apply to it. A schema version beyond the client's highest supported version is not served to it. A breaking change is served in a new version while the previous one is still served for the window (C10). The latest-seq query returns only a number and the time, no entity data, so a hint built from it carries only the new `seq`. The commit time of a given `seq` is queryable | 1.2, 1.3, 1.4 | L |
| 1.8 | Import and SAP adapter (not in the MVP, D-R8 answered 2026-12-03) | Bulk import from files for the first tenant. SAP B1 adapter behind a port using the Service Layer (OQ-D4-18 default), `external_ref`, mapping of B15.2. Not in the MVP and not required for the MVP exit | An import of a file with 1,000 rows produces the same result when run twice (idempotent on the external key). A row with an invalid unit conversion is reported with its line number and the rest is processed. Imported records get `IMPORT` events with a source. The adapter never reads the SAP mirror tables that have no tenant column (job 002 finding). An import cannot write to a tenant other than the caller's | 1.2, 1.5 | M (after the MVP) |
| 1.A | Serverless v3 alignment (round 6, change `pos-serverless-v3-alignment`, runs before further increments) | `serverless.yml` per backend with `frameworkVersion` '3' and `serverless@^3.40.0`, one `api` Lambda with an `httpApi` event per route, Lambda handlers for queue consumers and relays, a thin API Gateway v2 adapter over the existing router, the `node:http` server as a local harness only, stage `local` that packages with no AWS credentials, CORS for the consoles | A config test fails when the framework version is not '3', when `package.json` does not hold `^3.40.0`, when a router route has no `httpApi` event or an event has no route, or when a handler path is missing from the build. An adapter test maps an API Gateway event to the router and back (headers, query, JSON and base64 body, status). `npx serverless package --stage local` exits 0 with no AWS credentials | 1.0, 1.1, 1.2, 1.10 | S |
| 1.9 | Phase 1 exit check | End-to-end check, performance and size sanity, documentation | A full store snapshot of the illustrative size of B13.3 (50,000 variants) applies on a reference terminal fixture within a measured time that is reported. The OpenSpec change for each increment is archived with its acceptance criteria met. All contract tests are green in both pipelines | 1.0 to 1.7, 1.10 to 1.12 | S |
| 1.10 | Terminal registry and PIN enrolment verification (round 5, `CC_SUIT_TENANT_ADMIN`, change `pos-tenant-admin-terminal-registry`) | Terminals created per store with an immutable id, states, the limit from the entitlements, a unique 10-digit PIN generated by a secure random source and stored only as a keyed hash, shown once, reissue with audit, the verification API with rate limiting, lockout, expiry, store binding and a single-use exchange for a device credential (through a port), terminal events in K3 with an outbox, audit | A terminal is created in store S01 and its PIN is shown once and never again. The PIN is stored as a hash only. The same PIN cannot be used twice, and two parallel exchanges give one success. An expired PIN, a reissued old PIN and a wrong PIN all fail with the same answer. Repeated wrong PINs from one source lock that source. A terminal beyond `max_terminals` is refused and a retired terminal frees a place. The PIN never appears in a log, an event or an audit record. A terminal event is written in the same transaction as the change. Cross-tenant read fails | 1.1 (store registry of `CC_SUIT_TENANT_ADMIN`) | M |
| 1.11 | Fleet status contract K9 and node simulator (round 5, change `pos-fleet-status-contract`) | Heartbeat schema (node, tenant, store, node type, state S0 to S5, cursor and schema version, queue depth and age, signing level, package version, clock offset, sent-at), the hint message that carries only a sequence number, the transport rules (outbound socket with HTTP fallback), size limits, the online or offline derivation rule with hysteresis, golden examples, a node simulator and consumer-driven contract tests | A valid heartbeat passes and each missing or extra field fails. A heartbeat of more than the size limit is refused. A hint with any entity field fails the schema. The simulator produces 4 stores of 6 terminals with chosen states. A node silent for N seconds is derived offline and one late heartbeat does not flap it. No heartbeat carries personal data | none (contract). Used by 1.12 | S to M |
| 1.12 | Fleet read model and API (round 5, `CC_SUIT_TENANT_ADMIN`, change `pos-tenant-admin-fleet-dashboard`) | Heartbeat ingestion, latest state per node, derived online or offline with a time limit, history window for flaps, API with the green, amber and red rule per store and the terminals under it, price version behind, signing level, last seen, queue depth, propagation measurement, retention, per-tenant authorization. Angular dashboard specified but built in Phase 2 | With simulated nodes: a store with all nodes online and current is green. A store with one terminal offline is amber. A store with no node online, or a node reporting level N2 (a value K9 keeps in its schema and nothing emits), is red. A terminal that is 3 sequence numbers behind shows it. A silent branch server makes its terminals show state S2 when they still report. A user of tenant A cannot read tenant B. Raw heartbeats are not kept beyond the retention window | 1.10, 1.11 | M |

Notes on the table.

1. The order of the user's list is respected, with one addition: increment 1.0 comes first because every later increment needs a tenant and an administrator, and 1.1 follows because prices are assigned to stores. Audit (1.6) is built in parallel to 1.2 to 1.5 as a cross-cutting concern and listed separately for acceptance.
2. The domain library is created in 1.2 and extended in 1.3 and 1.4. Its conformance vectors are a deliverable, because the same library will run on terminals and branch servers in Phase 2.
3. Challenge to the brief: the brief says "no definitive SQL before the conceptual model is validated". The roadmap keeps that rule by making the Part B logical model reviewed before any increment starts (Phase 0 item 0.3). The first physical schema is a product of increment 1.2, written under TDD, not before.

---

## 6. MVP: Phase 2, the supermarket POS

### Phase 2: Supermarket POS unit

**Objective.** Deliver a keyboard-first checkout that works with no connection, sells from a local replica of the catalogue and prices, records every sale exactly once, runs the till, and meets the minimum of payments, receipts, returns and credit notes. Fiscal documents are produced through a fiscal port owned by the Signing Module unit (`CC_SUIT_MFL`, round 7). Until Phase 2S exists the port is served by a test signer, so Phase 2 does not wait for the tax validations.

**Functional scope.** From `01-functional-architecture.md` section 11:

| Area | Scope |
|---|---|
| Checkout | Scan or search, presentation identification, unit and weighted items, quantity edit, authorised discounts, promotions from price rules, void line, suspend and recall |
| Local store | Encrypted local database per terminal, replica of the catalogue and prices, journal and event log |
| Sync | Master download through K4, sale and journal upload with the idempotency key, batch acknowledgement, retries, status visible to the cashier and the supervisor. Hint channel (round 5): the branch server opens an outbound connection to the cloud, terminals receive the hint over the local network, hints carry only a sequence number, and the heartbeat of K9 travels on the same connection with an HTTP fallback |
| Offline | Full selling with no connection, version-age indicator, stale-price warning, optional block after a maximum replica age, connection-state handling |
| Till | Open and close, cash in and out, blind close by role, variance limits with supervisor approval, provisional close until reconciled |
| Payments (minimal) | Cash and an external card terminal as a recorded tender. No card data stored (Q12 assumed) |
| Receipts | Thermal receipt, copy, and the fiscal document representation once the port returns one |
| Returns and credit notes | Return by sale reference, credit note through the fiscal port, return of a retired product |
| Registry and identity | Terminal enrolment by PIN against the terminal registry of `CC_SUIT_TENANT_ADMIN` (the registry itself is increment 1.10), device identity on the device, offline credential lease and revocation, roles and scopes, and the POS-owned cashier operator directory synced to the terminal for offline PIN verification (no UI in Phase 2, round 7) |
| Fleet status | Heartbeats from branch servers and terminals through K9, and the full fleet dashboard in `CC_SUIT_TENANT_ADMIN` against real nodes (stores with a green, amber or red indicator and their terminals, price version behind, signing level N0 or N1, last seen, queue depth) |
| Minimal reporting and audit | Till report, daily sales by store and tender, fiscal-number and submission status, sync and offline report, variance report |

**Components involved.** POS unit (device identity and enrolment handshake, checkout, sync with the hint and heartbeat gateway, reporting, audit), the terminal registry and the fleet dashboard of `CC_SUIT_TENANT_ADMIN`, terminal shell (Angular and Ionic with Capacitor, desktop shell for the lane after PoC-4), the domain library from Phase 1, local SQLite store (PoC-8), branch-server sync endpoint (a minimal version), the master feed K4, the fiscal port with a test signer.

**Dependencies.** Phase 1 increments 1.0 to 1.7, and 1.10 to 1.12 for enrolment and the dashboard. PoC-4, PoC-8 and PoC-9 passed and Q7 answered (or a labelled assumption). ADR-003 accepted. A fiscal port interface agreed with the Signing Module design. G0-A.

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| Duplicate sale on sync (R1, RK5) | Revenue and stock counted twice | Layers L1 to L8 of Deliverable 3 section 6.10, tests that replay uploads |
| Terminal database loss (RK6) | Unsynced sales lost | Early upload to the branch server, queue age alerts, till reconciliation |
| Stale or wrong price (R4) | Disputes, margin loss | Version stamped on every sale line, stale-price warning |
| Rounding inconsistency (R6) | Displayed total differs from the document total | One shared rounding function, totals test before signing |
| Till variance (R5) | Unexplained cash difference | Blind close, variance limits, provisional close |
| Stale or revoked credentials used offline (R7) | Unauthorised sales | Lease expiry, amount limits, audit on reconnection |
| Shell cannot drive peripherals (RK12) | Terminal layer rework | PoC-4 before this phase |
| Keyboard-first speed not reached | Cashiers reject the product | Timed scan-to-line tests, usability session with real cashiers |
| Scope creep into promotions or loyalty (RK15) | Delay | Only price rules from the master. No campaign UI |
| The interim in-app POS used as a base (architecture.md Risk 6) | Imports defects (price not persisted, constant tax rate, line loses product reference) | UX and flow prior art only. No code reuse |

**Acceptance criteria (testable).**

1. Sale offline: with the network cut at the start, 200 scripted sales (scan, quantity edit, weighted item, discount, void line, tender, receipt) complete and are stored. After the network returns, the server holds exactly 200 sales.
2. Idempotency: re-sending any upload batch, killing the terminal mid-upload, and replaying the journal all leave exactly one record per sale idempotency key. A key reused with a different payload (UUID mismatch) is rejected and alerted.
3. Price and unit correctness: the sale line stores presentation id, quantity in the sold unit and in the base unit, price list, price version, tax category and master version (contract C5). The butter case sold as 3 units of 250 g records 0.75 kg base quantity.
4. Totals: for every sale in a generated set of 1,000 mixed baskets, the displayed total equals the document total derived by the fiscal port (R6). A mismatch blocks the document.
5. Till: a blind close with a counted amount outside the variance limit requires a supervisor and a reason. A close with unsynced sales is provisional. Closing does not change a closed till's totals afterwards.
6. Returns: a return of a sold presentation produces a credit note request linked to the original sale. A return of a retired product is accepted within the retention period.
7. Offline credentials: a revoked user's offline approval after the lease expiry is refused. A supervisor override within limits is recorded and shown in the offline-approvals report on reconnection.
8. Speed: the time from a scan to the line shown, measured on the reference terminal, is below a target set in Phase 0 (target not defined, depends on Q8 and OQ-16).
9. No tenant data from another tenant is visible on a terminal enrolled in tenant A (isolation test).
10. A stale replica older than the configured maximum age shows the warning and, when the tenant policy is set, blocks selling.
11. Price propagation (round 5): in a reference store with a branch server and 6 terminals, and in a store with no server, a price saved in the master is applied by every online terminal within 20 seconds, measured from the commit time of the price version in the master to the time the terminal applied it (`02-technical-architecture.md` section 6.12). Offline terminals are excluded and reported. With the hint channel stopped, the derived poll interval still meets 20 seconds or the shortfall is reported (OQ-23). The report gives the share within 20 seconds, p50, p95 and the maximum.
12. Enrolment by PIN (round 5): a terminal started with a valid PIN receives a device credential and the PIN is spent. A second use, an expired PIN and a reissued old PIN are refused with the same answer. Repeated wrong PINs lock the source. After enrolment the terminal starts without the PIN.
13. Fleet dashboard (round 5): with real nodes, each store shows green, amber or red by the rule of change `pos-tenant-admin-fleet-dashboard`, its terminals appear under it with price version behind and signing level, a node that goes silent turns offline after N seconds, and the dashboard shows a loading state, a visible error and disabled buttons during requests.

**Expected result.** A POS that can sell a full shift with no connection, sync with exactly-once sales, run the till and print receipts, with a test signer standing in for the fiscal port. It is usable in a controlled environment and ready to receive the Signing Module.

Size: XL.

### 6.1 Phase 2 increments

| Inc | Name | Size | First acceptance test |
|---|---|---|---|
| 2.1 | Enrolment by PIN, device identity, roles and offline credentials (the registry is increment 1.10) | L | A terminal enrols with its PIN and cannot enrol twice with the same PIN. The device credential, not the PIN, identifies it at the next start |
| 2.2 | Local store, replica apply, version-age indicator | L | A killed write leaves the store consistent and the replica at a valid cursor |
| 2.3 | Checkout core (scan, search, quantity, weighted items, discounts, void, suspend and recall) | L | Scan-to-line timing and the 200-sale offline test |
| 2.4 | Sync up (sale, journal, till), idempotency, acknowledgement, status display | L | Replay and kill tests of criterion 2 |
| 2.5 | Till operations and reconciliation | M | Blind close and variance limit tests |
| 2.6 | Payments (minimal) and receipts | M | Tender recording with no card data stored. Receipt content test |
| 2.7 | Returns and credit notes through the fiscal port | M | Linked credit note request test |
| 2.8 | Minimal reporting and audit views | S to M | Daily sales equals the sum of stored sales for the same scope |
| 2.9 | Fiscal port with test signer (the port, the country plug-in interfaces and the conformance suite live in `CC_SUIT_MFL` and are copied into the POS repository) | S | The port conformance suite that Phase 2S must also pass |
| 2.10 | Hint channel and heartbeat over the outbound connection (K9) | M | A hint carrying only a sequence number makes a terminal pull and apply a price within the budget of `02-technical-architecture.md` section 6.12. With the connection down the heartbeat arrives over HTTP and the poll interval derived from the target applies |
| 2.11 | Full fleet dashboard (Angular, `CC_SUIT_TENANT_ADMIN`) against real nodes | M | A store with one terminal silent for N seconds turns amber and the terminal shows as offline. The page shows a loading state, a visible error with retry, and disabled buttons during a request |

Phase 2 change list and waves (round 7, job 027): the full Phase 2 (POS 2.1 to 2.11 and MFL 2S.1 to 2S.10) is built as 48 OpenSpec changes in seven build waves (0 to 6) over the repositories `CC_SUIT_POS`, `CC_SUIT_MFL`, `CC_SUIT_ADMIN`, `CC_SUIT_TENANT_ADMIN` and `CC_SUIT_MAESTRA`. The change list with sizes, dependencies and waves is in `factory/jobs/027-phase2-pos-and-signing/architecture.md` (section "OpenSpec changes to write"). The waves, lanes, merge order and file ownership are in `factory/jobs/027-phase2-pos-and-signing/parallel-plan.md`. Defaults for open blockers are in the section "Gates and defaults for open blockers" of the same architecture file. The branch-server sync relay runs as a Docker container with Node.js and Express. Every cloud service uses Serverless `^3.40.0`.

---

## 7. MVP: Phase 2S, the Signing Module (MFL)

### Phase 2S: Signing Module

**Objective.** Deliver fiscal numbering and document signing with the topology of decisions D1 to D12: a local instance on the branch server (a Docker container with Node.js and Express, not a Lambda), a terminal journal with no keys on the terminal, a cloud serverless instance (Serverless `^3.40.0`) with the same API, a hot standby, an outbox to the bridge, and numbering-authorization administration. The module must never issue the same fiscal number twice and must survive the loss of a server.

**Functional scope.** Four separate processes (Deliverable 3 section 7.1): administration of the numbering authorization (Chile profile: CAF administration), fiscal-number assignment in exclusive leased sub-ranges, issuance and signing, and submission to the tax authority.

| Inc | Sub-increment | Scope | Size |
|---|---|---|---|
| 2S.1 | Fiscal port, document builder and the country plug-in interface | Document builder, numbering policy, signer, submitter, offline policy and correction policy ports (Deliverable 3 section 7.11). The Chile profile is the first implementation | M |
| 2S.2 | Numbering authorization and folio administration (Chile profile: CAF and folio administration) | Import of the authorization file, encrypted storage, available, used and voided numbers, expiry and alerts, split into exclusive sub-ranges per instance and document type, lease and reservation, recovery after connectivity loss, duplicate prevention, audit. UNCONFIRMED: whether one authorization may be split across instances (OQ-3) and the validity rule (see the CAF validity FAQ [V S-SII-14] and its conflict with the old-CAF warning [V S-SII-12], README open item) | L |
| 2S.3 | Local branch-server instance | Signing service on the branch server (Docker container, Node.js and Express, same core code as the cloud instance), the counter committed before the response, the outbox written in the same transaction as the number and the signed document, key custody on the D10 baseline | XL |
| 2S.4 | Terminal journal | The terminal keeps a journal of signing requests and responses, no key, sale-derived request key, bounded wait and query, resend per OQ-5 | M |
| 2S.5 | Cloud MFL instance | Serverless instance with the same API for online POS and fallback. Counter contention test. Managed key service or envelope encryption per PoC-3 | L |
| 2S.6 | Hot standby | Standby branch server with replication, controlled promotion, never using the primary's range, update-the-standby-first procedure | L |
| 2S.7 | Failover and in-doubt handling | The layered mitigation of ADR-007: central sale registry check, hold and pair detection, annulment paths AN-1 and AN-2, optional fail-closed | L |
| 2S.8 | Outbox to the bridge, envelope signed in the cloud | Queue to the cloud, the envelope signed in the cloud (D9), dispatch through the fiscal bridge contract unchanged (K8), status and result handling, retries with the bridge's duplicate-number answer | M to L |
| 2S.9 | Contingency levels N0 and N1 | N0 and N1 as configuration. No N2 (round 7): with no instance reachable no document is issued and the sale is blocked. K9 keeps the value `N2` in its schema and nothing emits it | S |
| 2S.10 | Certificate delivery and rotation | Provisioning a branch server, delivering the certificate, rotation, revocation, no export operation | M |

**Components involved.** The unit `CC_SUIT_MFL` (round 7: fiscal port, signing library copied from the bridge with test vectors, numbering, local and cloud instances, outbox, in-doubt registry, fiscal console in Angular; the POS repository does not depend on the signing library), signing library (extracted from the bridge, OQ-18), branch server (package per ADR-008), cloud instance, terminal journal, outbox and queue, the fiscal bridge as an unchanged dependency, key service, audit.

**Dependencies.** G0-B: OQ-2, OQ-3, OQ-4, OQ-6, OQ-7, OQ-17, PoC-1, PoC-3, PoC-5, PoC-6 and the extracted signing library. Phase 2 increments 2.1, 2.4 and 2.9. The bridge contract is not changed. If the design needs a bridge change, it becomes a separate job (`architecture.md`, shared contracts).

**Risks.** The risks are those of Deliverable 3 section 13 and are repeated here with their phase-specific tests.

| Risk | Consequence | Mitigation and test |
|---|---|---|
| RK1 Local signing not accepted (OQ-2, OQ-3) | The design changes to cloud signing only | Fiscal port keeps location as configuration. Do not start 2S.3 before G0-B |
| RK2 One sale, two legal documents after failover | Revenue and tax declared twice | ADR-007 layers. Test: kill the primary after signing and before the response, the terminal resends to another instance, exactly one document remains active and one is annulled or held |
| RK3 Duplicate fiscal number | Rejected or invalid document | Exclusive leases, counter committed before the response. Test: 1,000 concurrent requests across two instances never repeat a number |
| RK4 Branch-server compromise | Fraudulent documents with a valid key | D10 baseline, lease expiry, revocation, anomaly alerts |
| RK10 Managed key service lacks the algorithm | Keys in function memory | Envelope encryption under least privilege |
| RK11 Shared library drift | Hidden dependency | Signature test vectors in both pipelines, version pinning |
| RK16 N2 used in production unvalidated | Removed in round 7: N2 does not exist | No instance reachable means no document and the sale is blocked. A test asserts that no code path emits N2 |
| Restore of a server repeats numbers | Duplicate numbers | The counter never goes back after a restore. A restore test must fail closed until the range is re-leased |
| SHA-1 or algorithm question (Deliverable 3 section 7.9) | Signature profile wrong | Test vectors from the bridge code. The regulator rule remains UNCONFIRMED |

**Acceptance criteria (testable).**

1. Uniqueness: across 50,000 signing requests spread over a local instance, a standby and the cloud instance with concurrent terminals, no fiscal number appears twice and every number is inside the leased range of its instance. The test fails when a deliberately overlapping range is configured.
2. Counter durability: killing the process at 100 random points during signing leaves the counter, the signed document and the outbox row either all present or all absent (one transaction).
3. Terminals hold no key: a scan of a terminal's storage and memory image after a signing finds no key material. Terminals reach the signer only through the instance API.
4. Failover: with the local instance stopped, the cloud instance signs within the target latency. With the standby promoted, the standby uses only its own range. The in-doubt case yields one active document per sale (RK2 test).
5. Annulment: a duplicate document detected after failover is annulled by the path accepted in 0.10. The sale keeps one active document. The legal form of the correction is UNCONFIRMED until OQ-17 is answered.
6. Outbox: a signed document reaches the bridge once. A bridge duplicate-number answer is recorded and alerted. The oldest unsent document age is reported.
7. Contingency: there is no N2 (round 7). With no instance reachable (local, standby and cloud) no document is issued and the sale is blocked. The cart can be suspended and completed when an instance is reachable. No code path emits level N2.
8. Port conformance: the test signer and the real instance pass the same port contract test suite from 2.9.
9. Numbering administration: an authorization nearing expiry raises an alert. A used or voided number can be listed by range. A lease lost to a connectivity gap is recovered without reusing a number.
10. Signature profile: the signed documents verify against the test vectors extracted from the bridge signing code.

**Expected result.** A Signing Module that issues documents in test certification mode on the reference branch server and the cloud instance, with failover tested and no duplicate numbers. It is not yet allowed to issue in production. That needs Phase 2G.

Size: XL (the largest and the highest-risk phase).

---

## 8. MVP gate: Phase 2G, fiscal certification and homologation

### Phase 2G: Fiscal certification gate (Chile profile)

**Objective.** Obtain the tax authority's authorization for the platform and for each legal entity to issue the Chile profile documents, before the first production issuance.

**Functional scope.** Everything in this phase is UNCONFIRMED in form. The only opened regulator source is the SII FAQ saying that a market solution must be registered and certified before issuing boletas [V S-SII-16]. The list of authorized boleta providers [V S-SII-19] shows that vendors go through it. No opened source describes the steps, the test set, the artefacts, the time or the cost. The scope below is therefore a list of items to confirm, not a plan.

| # | Item | Status |
|---|---|---|
| 2G.1 | Learn the certification process of the tax authority for a boleta provider: steps, test documents, evidence, review time, whether it applies to the platform or to each customer | UNCONFIRMED. No opened source. First action: ask the tax authority or read the provider registration page, then record the result in `sources.md` |
| 2G.2 | Run the certification test set against the certification environment of the bridge using the Signing Module | UNCONFIRMED. The bridge requires a fiscal environment value per call, so a legal entity starts in certification (Deliverable 3 section 9.1) |
| 2G.3 | Register the platform as a boleta issuer solution if the process requires it [V S-SII-16 for the existence of the registration] | UNCONFIRMED in form |
| 2G.4 | Per legal entity: certificate, authorization of the signatory, numbering authorization, change of the entity from certification to production by a dated, audited action | Partly designed (Deliverable 3 section 9.1). The regulator side is UNCONFIRMED |
| 2G.5 | Check the submission deadline and the daily summary rule for boletas, and the offline rule | UNCONFIRMED. Sources conflict (the daily summary FAQ [V S-SII-09] against a search snippet [U-16 in `sources.md`]). Confirm before go-live |
| 2G.6 | Accountant review of the credit-note correction path and the contingency documents | UNCONFIRMED |

**Components involved.** Signing Module, the fiscal bridge (certification environment), legal entity and certificate administration, the tax authority, an accountant, the certificate issuer.

**Dependencies.** Phase 2S complete in certification mode. G0-B answers. A legal entity with a certificate for the test. An accountant.

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| The certification process is longer or different than assumed | The go-live date is unknown | Start 2G.1 in Phase 0 (ask early). Keep the process as a gate, not an activity with a date |
| The tax authority rejects the offline numbering model | RK1 | Fallback of the fiscal port: cloud signing only |
| Certification is per customer | Repeated effort per tenant | Learn this in 2G.1 and size it in the rollout |
| Findings arrive late | Rework of 2S | Run the test set on the cloud instance first, then on the local instance |

**Acceptance criteria (testable).**

1. A written record of the certification process exists, with its source, in `sources.md`, before any 2G step except 2G.1 is scheduled.
2. The certification test set (whatever the tax authority defines) passes on the cloud instance and on a local instance, and the evidence is stored.
3. The legal entity of the first customer is in the state "production" only after a dated, audited action and a recorded approval by a named person.
4. The offline rule, the boleta submission deadline and the daily summary rule each have a recorded answer and a test in the checkout that matches the answer.
5. A document issued in certification mode can never be marked as a production document (a test that tries it fails).

**Expected result.** G0-C opens. The platform is allowed to issue production documents for the first legal entity.

Size: not sizeable on effort. The elapsed time is unknown and external. Treat it as XL for risk.

---

## 9. MVP: Phase 3, first rollout and hardware, and Phase 3O, observability and operations

### Phase 3: First rollout and hardware

**Objective.** Run the platform in production at one or two real stores of a first customer, then extend to all the stores of that customer, with the branch-server fleet, the terminals and the update process proven in the field. The first customer is whichever customer is chosen (D-R3). A reference sizing of 4 stores x 6 terminals (24 terminals) is used here only as an example of the shape the rollout must handle (X9). It is not a requirement and it is not a named company.

**Functional scope.**

| Area | Scope |
|---|---|
| Customer set-up | Tenant creation by vendor staff, legal entity, certificate, numbering authorization, stores created by the customer in the tenant administration unit, price list assignments, catalogue entry (manual in the MVP, since import is increment 1.8, not in the MVP) |
| Hardware | Reference branch server per store (or the standard for stores without a server, OQ-9), terminals, printers, scanners, scales, drawers, payment terminals per Q7. D10 baseline (disk encryption, UPS, TPM or substitute) applied and adjusted after PoC-1 |
| Packaging and update | Branch-server image or signed containers with staged rings and automatic rollback (ADR-008). Terminal packaging and update channels |
| Migration from the current POS | Parallel run for a defined period, cut-over plan, rollback plan to the previous POS, opening balances. UNCONFIRMED: the customer's constraints are not known |
| Staged rollout | Internal tenant, one store, then the others (rings of Deliverable 3 section 9.3). Each stage has a go and a stop criterion |
| Training and support | Cashier and supervisor guide, support procedure with outbound-only audited sessions |

**Components involved.** All MVP units, branch servers and standby, terminals and peripherals, the update channel, the support access grants (K6), the bridge in production mode, the platform admin unit.

**Dependencies.** G0-C. PoC-1 and PoC-4 results. Hardware delivery. A first customer and a store with a known connectivity profile. Q7, Q8, Q10 answers or labelled assumptions. D-R3 and D-R4.

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| Hardware lead time and variety | Delay, field failures | Order the reference units during Phase 2. Fix a supported hardware list |
| Branch-server update failure (RK9) | A store loses local signing | Rings, standby updated first, automatic rollback |
| Version skew (RK8) | Terminals cannot sync or sign | N-1 policy, update-required indicator |
| Customer without a server (OQ-9) | Store depends on cloud signing, and sales are blocked when it is unreachable | Decide the standard (supplied server) before the rollout |
| No contingency policy in the business (Q9) | The cashier has no procedure when signing is impossible | Policy decision D-R7 before store one |
| Cut-over errors (opening balances, catalogue quality) | Wrong prices or stock at start | Parallel run, catalogue validation report, V7 check |
| Medium connectivity (Q3) | Frequent offline periods | Offline-first is the design. Measure the real connectivity of each store (ADR-009 revisit) |
| Support load on day one | Slow recovery | A staffed launch window and a stop criterion |

**Acceptance criteria (testable).**

1. Stage gates: store one runs for a defined number of trading days with zero duplicate fiscal numbers, zero duplicate sales, and till variances within limits. A failed stage stops the next one.
2. Fleet inventory: every branch server and terminal reports its version, last heartbeat and the replica cursor, and the supervisor view shows "update required" for any unit outside the version window.
3. Update: a staged update of the branch servers of one store completes with the standby first, and a forced failed health check rolls back automatically.
4. Power cut: a real power cut at a store with the baseline hardware leaves the counter and the outbox consistent and the store signs again unattended.
5. Reconciliation: for each trading day of the first stages, the daily store close comparison shows sales, documents and submissions equal (orphan and gap reports are empty or explained).
6. Rollback: the customer can return a store to its previous POS in the time stated in the cut-over plan, rehearsed once.
7. Documents submitted to the tax authority match the sales of the day (fiscal-number and submission status report).

**Expected result.** The MVP in production for a first customer, with a repeatable rollout procedure and a known hardware list. Evidence for the next customer.

Size: XL (dominated by hardware, migration and field problems, not by code).

### Phase 3O: Observability and operations

**Objective.** Make the platform operable: signals, alerts, recovery targets, backups and runbooks, so that a store problem is seen by the vendor before the customer calls. It starts in Phase 2 (logs, correlation) and is complete before the second customer.

**Functional scope.** The signals of Deliverable 3 section 9.4: structured logs with tenant and correlation ids, sync queue depth and age, signing metrics (in-doubt, pair detections, N1 minutes, blocked sales), fiscal number balance and lease time left, outbox age and bridge codes, branch-server health (heartbeat, disk, TPM state, UPS state, clock offset, package version), the fleet status of K9 and the fleet dashboard of Phase 2 as the operating view, the price propagation lag against the 20 second target in production, security events (including failed PIN exchanges), cost per tenant. Telemetry from the store is buffered locally. Heartbeats are not buffered. Backups and restore tests per tier with the objectives of 0.6. Runbooks for failover, restore, key rotation, tenant suspension, and a duplicate document. Alert thresholds are set here because Q8 and OQ-16 are answered by then.

**Components involved.** All units, a logging and metrics service, alert routing, the supervisor view, the platform admin unit (tenant health, metering by tenant, store and terminal count, K3).

**Dependencies.** Phase 2 and 2S for the signals. OQ-16 and Q8 for the thresholds. Q10 for metering depth.

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| Alerts without an owner | Ignored | Each alert has an owner and a runbook |
| Telemetry leaks personal data or secrets | Breach | Logs carry no secrets or personal data (rule of 9.4). A scan test |
| Backup never restored | False safety | A scheduled restore test, including the counter-never-goes-back rule |
| Cost growth unseen | Surprise | Cost per tenant by tag |
| Platform admin unit as a single point of failure for sign-in (RK14) | Admin users locked out | Cached key sets, not in the sale path |

**Acceptance criteria (testable).**

1. Each signal in the 9.4 table has a metric and at least one alert with an owner and a runbook.
2. Fault injection: a stopped branch server, a stuck outbox, a lease near expiry and a tenant-isolation test failure each raise their alert within the stated time.
3. A restore of the master and POS databases from backup completes in the recovery time objective of 0.6 and the restored fiscal counter never goes back (the test fails if it does).
4. A scan of the logs of a test run finds no secret and no personal data.
5. A support session to a tenant needs a grant with scope and expiry, and the session is audited (K6).
6. The share of price versions applied within 20 seconds is reported per tenant from production heartbeats, and an alert fires when it falls below the objective set in OQ-23. A failed-PIN-exchange spike raises an alert (RK18).

**Expected result.** An operated service with alerts, restore evidence and runbooks.

Size: L.

---

## 10. Post-MVP: country expansion, then future evolution

### Phase 4: Mexico country profile (not MVP)

**Objective.** Add Mexico as the second market, as a country profile and a new fiscal plug-in, without changing the terminal, the sync, the journal or the outbox. All Mexican rules are UNCONFIRMED unless tagged and need an accountant and a PAC (certified stamping provider).

**Functional scope.** What is configuration and what is new code (R3):

| Item | Configuration or new code | Notes |
|---|---|---|
| Currency, minor digits, rounding point and method, cash rounding | Configuration (country profile) | The Mexican rounding rule is UNCONFIRMED (OQ-D4-15, Phase 0 section 14.3) |
| Tax categories and rates (the Mexican VAT, 16% in the law text [V S-MEX-05], 0%, exempt, border rates [U]) | Configuration | Border and exempt rules not found in opened pages |
| Tax-inclusive or exclusive display, price lists | Configuration | The price engine already supports both |
| Document catalogue (CFDI of income, credit and global CFDI [V S-MEX-02, S-MEX-04]) | Configuration of types plus a document builder | The builder is new code |
| Numbering policy (no pre-authorised range, local series) | New code in the plug-in | The PAC stamps. Local series assignment is not confirmed [U] |
| Signer or stamper, submitter (through a PAC [V S-MEX-01]) | New code | The instance becomes a queue plus a provider client |
| Offline policy (queue and stamp on reconnect, a named-customer document cannot complete offline [U]) | New code and configuration | A 72-hour freshness rule comes from a provider page [C S-MEX-07] |
| Correction policy (cancellation with reason codes [V S-MEX-02]) | New code | |
| Global CFDI for public sales, within 24 hours after the period closes [V S-MEX-04] | New code (a scheduled summary) | UNCONFIRMED how it applies to this platform |
| Legal entity, certificate and PAC account | Configuration plus a new connector | |
| Language and currency in the UI (Q11) | Configuration | Open |
| Hardware and peripherals | Same as Chile | Local suppliers unknown |
| Port conformance | The six ports of Deliverable 3 section 7.11 | Same test suite as Phase 2.9 |

**Components involved.** Country profile catalogue (platform admin unit), the fiscal module plug-in, a PAC connector, document builder, summary scheduler, the Chile profile unchanged.

**Dependencies.** MVP in production (Phase 3). OQ-8 (what the offline flow must do in Mexico) answered. A PAC contract. An accountant in Mexico. Q11. A target customer.

**Risks.**

| Risk | Consequence | Mitigation |
|---|---|---|
| Wrong country assumption (R11) | Misbehaviour in the second market | All rules in the profile, versioned, dated. Sourced before use |
| Hidden Chile coupling in the core | Rework | A test that runs the MVP checkout with a profile fixture for another country |
| PAC dependency and cost | Availability and margin | Evaluate more than one PAC. Keep the submitter port |
| Real-time stamping is required (OQ-8) | Offline selling of named-customer documents is limited | Design to the deferral pattern, confirm the rule |

**Acceptance criteria (testable).**

1. The MVP test suite for checkout, sync and till runs unchanged against a Mexico profile fixture. Any failure shows a Chile constant in the core and is a defect.
2. The Mexico plug-in passes the same port conformance suite as the Chile plug-in.
3. A Mexico sandbox tenant sells with prices in the Mexico profile currency and the tax computation matches a table of accountant-supplied examples.
4. A sale that cannot be stamped at once shows "pending stamping", is queued, and is stamped on reconnect once. A named-customer document is not marked complete while pending.
5. No Mexico fact is used in the code without a source id in `sources.md` or an UNCONFIRMED tag in the profile record.

**Expected result.** A second market sold with a profile and one plug-in, proving that country behaviour is configuration plus a bounded amount of new code.

Size: L to XL (a plug-in, a PAC connector, a validation effort). Not sized further until OQ-8 is answered.

### Future evolution phases F1 to F6

The 19 future modules of the brief are grouped below. Each group lists its modules by the numbers of `01-functional-architecture.md` section 5.4. None is designed. Each states the prerequisite from the model's extension points. The order is a proposal and depends on the first customers' needs (D-R8, order still open). Sizes are placeholders.

### Phase F1: Inventory core (modules 4, 5, 7, 8: shrinkage, adjustments, inter-store transfers, warehouses)

**Objective.** Hold stock per stock location in the base unit as an append-only movement ledger, with adjustments, shrinkage, counts, transfers with an in-transit state, and warehouses.

**Functional scope.** Stock location (default location per store, warehouse), stock movement ledger, rebuildable balance, reservations (for example suspended sales), count sessions, transfer documents, reason-code catalogue per tenant, negative-stock rule from `variant_store_setting`.

**Components involved.** A new inventory unit or module, the POS sale events (K5), the master catalogue and costs, audit.

**Dependencies.** Phase 3 (real sale events in production). Prerequisites from the model: the base-unit rule, presentation `can_count`, `variant_store_setting`, the store default location rule, movement event types reserved, sale events carrying base quantities (C5, C7), cost event types (B16.1).

**Risks.** Stock drift if balances are stored as free columns (R3). Replay of sale events. Negative stock policy disputes. Cost average interaction (CR-3 needs the caller's on-hand).

**Acceptance criteria (testable).** Balance equals the sum of movements for any location and date (rebuild test). A sale event replay does not create a second movement. A transfer shows in transit between out and in and never both counted. A count difference is valued at the average and does not change it (CR-6).

**Expected result.** Reliable stock per store and warehouse with full traceability. Size: XL.

### Phase F2: Purchasing, suppliers and receiving (modules 1, 2, 3, 6: purchase orders, suppliers, goods receipt, dispatch guides)

**Objective.** Manage suppliers, purchase orders and goods receipt, feeding costs and stock, and issue dispatch guides as a fiscal document type.

**Functional scope.** Supplier master (the `supplier_ref` becomes real), purchase documents in purchase presentations, goods receipt in the base unit, receipt cost events (CR-1, CR-3), dispatch guide as a new document type of the country profile.

**Components involved.** A purchasing module, inventory (F1), master costs, the fiscal module for dispatch guides, audit.

**Dependencies.** F1 (receipt creates stock). Prerequisites from the model: `variant_supplier`, `supplier_ref`, `presentation.can_buy`, cost event `RECEIPT`, the fiscal document catalogue open to new types, documents numbered by the same numbering service concept.

**Risks.** Wrong purchase conversion (butter per kg). Dispatch guide fiscal rules UNCONFIRMED. Supplier identity duplicates.

**Acceptance criteria (testable).** A receipt of 10 kg of butter creates a 10 kg movement and a receipt cost per base unit. A purchase in boxes of 12 converts to units. A dispatch guide passes the port conformance suite of the Chile profile once its rules are validated.

**Expected result.** Costs and stock fed by purchases instead of imports. Size: XL.

### Phase F3: Warehouse operations and online (modules 9, 10, 11, 12, 13: pickers, order preparation, picking and packing, online sales, ecommerce)

**Objective.** Sell through other channels and prepare orders from stock.

**Functional scope.** A channel attribute on sales, a channel scope in price assignments (the only enum extension of B16.2), catalogue feed consumed by a storefront, order states, picking and packing tasks, picker roles, reservations of stock for orders.

**Components involved.** A commerce channel, an order module, inventory (F1), the master feed, identity (new roles), the fiscal module.

**Dependencies.** F1. Prerequisites from the model: sale and order states extensible, role scope that supports new roles, `change_feed`, the channel attribute on every sale, the scope type `CHANNEL`.

**Risks.** Overselling when stock is shared between channels. Price differences per channel. Payment scope and card data (Q12).

**Acceptance criteria (testable).** An online order reserves stock and a POS sale of the last unit is blocked or flagged by the rule. Channel prices resolve through the same engine. A picker role cannot change prices.

**Expected result.** More than one sales channel on one catalogue and one stock. Size: XL.

### Phase F4: Promotions, loyalty and customers (modules 14, 15, 18: promotions management, loyalty, customers and price lists)

**Objective.** Manage campaigns, a loyalty programme and customer-specific lists on top of the price engine.

**Functional scope.** Campaign management that writes price overrides (reason code and source reference), bundles and mix-and-match through a new bundle entity, customer records bound to segments and lists, loyalty discount and payment types, customer reference on documents.

**Components involved.** A promotion module, a customer module, the price engine (extended by scope, not rebuilt), the POS checkout, the fiscal module for customer data on documents.

**Dependencies.** Phase 1 and Phase 3. Prerequisites from the model: `price_override` with `reason_code` and `source_ref`, `customer_segment` scope, payment and discount types reserved, customer reference on a sale. A decision on override stacking (OQ-D4-21) and on customer prices (OQ-D4-10).

**Risks.** Price precedence becomes unclear when overrides stack. Personal data and consent (Q12). Offline evaluation of complex campaigns on the terminal.

**Acceptance criteria (testable).** Campaign prices resolve identically in cloud, branch server and terminal (conformance vectors). A stacking rule has tests for every pair. A customer's data is absent from terminals of other tenants.

**Expected result.** Marketing can run campaigns and loyalty without changing the price engine's core. Size: L to XL.

### Phase F5: Reporting, profitability and cost control (modules 16, 17)

**Objective.** Report margin, profitability and cost control from dated sales, cost and price histories.

**Functional scope.** Margin per product, presentation, store and period using sale lines with their price version and cost events, cost variance, a reporting store separate from the transaction stores.

**Components involved.** A reporting store fed by events, the master cost history, inventory movements (F1), a reporting UI.

**Dependencies.** F1 (valued movements). Prerequisites from the model: cost and price histories retained with dates, `cost_event`, versioned `price_entry`, sale lines that store price version and base quantities.

**Risks.** Reports that read transaction databases and slow the checkout. Cost scope (tenant or store) changed late (OQ-D4-5, CR-11). Rounding of valuation (B10 note).

**Acceptance criteria (testable).** A margin report for a closed day equals sales minus cost computed from movements and events, within the stated rounding. Heavy reports do not change checkout latency in a load test.

**Expected result.** Profitability visibility per store and product. Size: L.

### Phase F6: Accounting and ERP integration (module 19)

**Objective.** Post sales, documents and costs to accounting or an ERP through an integration port. The SAP B1 adapter is the first instance and is the planned increment 1.8, which is not in the MVP (D-R8).

**Functional scope.** Integration port fed by sale and document events, stable external keys, mapping tables, retry and reconciliation, posting reports.

**Components involved.** An integration unit, `external_ref`, the change feed, sale and document events, the SAP adapter, audit.

**Dependencies.** Phase 3 (and F1 for stock postings). Prerequisites from the model: `external_ref`, `change_feed`, UUID identifiers, events with idempotency keys. OQ-D4-11 and OQ-D4-18 for SAP.

**Risks.** Double posting. Tax rounding differences with the ERP (OQ-D4-15). Mapping drift.

**Acceptance criteria (testable).** Posting the same event twice posts once. A posted day reconciles to the sum of documents. No ERP-specific column exists in the master tables.

**Expected result.** Accounting integration with no change to the core. Size: L.

---

## 11. Risk register

Ratings: likelihood and impact are H, M or L, as an analyst judgement `[U]`. They are not measured. The register covers the risks of `architecture.md` (R4), the financial and inventory risks of Deliverable 2 section 12 and the technical risks of Deliverable 3 section 13, and adds schedule risks.

### 11.1 Financial and inventory inconsistency

| # | Risk | Likelihood / Impact | Phase | Mitigation | Detection | Owner (to assign) |
|---|---|---|---|---|---|---|
| K-1 | Offline stamping needs key material that must not sit on a terminal (architecture.md risk 1, RK4) | M / H | 0, 2S | Terminals hold no key. Local instance on a hardened branch server (D10). Validate OQ-2 first | Key access alarms, scan test of terminals (2S criterion 3) | TBD |
| K-2 | Folio (fiscal number) duplication across terminals or instances (R2, RK3) | M / H | 2S | Exclusive leased sub-ranges, counter committed before the response, never go back after restore | Orphan and gap reports, duplicate-number answers from the bridge | TBD |
| K-3 | Duplicate sale on sync retry (R1, RK5) | M / H | 2 | Idempotency key, layers L1 to L8 | Duplicate-key and UUID mismatch alerts | TBD |
| K-4 | Two legal documents for one sale after failover (RK2, OQ-5) | M / H | 2S | ADR-007 layers, annulment path (UNCONFIRMED legal form, OQ-17) | Pair detection, in-doubt metrics | TBD |
| K-5 | Unit-of-measure drift (R3) | M / H | 1 | Base unit rule, immutable conversions, tests of the brief cases | Base-unit sales versus presented-unit sales difference report | TBD |
| K-6 | Price mismatch or stale price (R4) | M / M | 1, 2 | Versioned snapshot, version on every sale line, stale warning | Behind-version report | TBD |
| K-7 | Rounding inconsistency between display and document (R6) | M / M | 1, 2 | One shared rounding function, totals test before signing. Rounding rules UNCONFIRMED for both profiles (OQ-D4-15) | Mismatch blocks signing | TBD |
| K-8 | Tenant isolation failure (RK7, R10) | L to M / H | 0, 1 | Option C of ADR-001, per-transaction tenant setting, isolation tests in the pipeline | Cross-tenant test in CI, audit | TBD |
| K-9 | Till variance (R5) | M / M | 2 | Blind close, limits, provisional close | Variance report | TBD |
| K-10 | Terminal database loss with unsynced sales (RK6) | L / H | 2 | Early upload, signed document content in the instance | Queue age alerts | TBD |
| K-11 | Orphan or missing documents (R9) | M / M | 2S, 3 | Journal reconciliation, orphan queue with recover or annul actions | Daily store close comparison | TBD |
| K-12 | Interim POS defects imported (architecture.md risk 6) | M / M | 2 | No code reuse. Prior art for flows only | Review at each increment | TBD |
| K-13 | Removed in round 7: N2 does not exist. Sales are blocked when no instance is reachable (RK16) | L / H | 2S | Blocked-sale metric and an alert | Test that no code path emits N2 | TBD |
| K-14 | Credentials of a revoked user or device used offline (R7) | M / M | 2 | Lease expiry, amount limits, audit on reconnection | Offline-approvals report | TBD |
| K-15 | Unverified market data (architecture.md risk 7) | M / L | all | Tags and access dates, refresh before use | Review | TBD |
| K-16 | Wrong country assumption for Mexico (R11) | M / M | 4 | Profile versioned and sourced | Review at expansion | TBD |
| K-17 | Brute force of the 10-digit terminal PIN (RK18, about 33 bits) | M / H | 1, 2 | Single-use exchange for a device credential, expiry, rate limiting, lockout, store binding, keyed hash, uniform failure, audit, optional approval. Threat review (OQ-20) | Failed-exchange alerts, enrolment audit | TBD |
| K-18 | The hint channel is not needed for correctness but is needed for the 20 second target (RK19) | M / M | 2 | Measure the lag per price version, alert when the share within 20 seconds falls, poll fallback | Propagation report, socket health | TBD |
| K-19 | Poll fallback interval not derived from the target (RK20) | M / M | 2 | The interval is computed from the target by the rule of Deliverable 3 section 6.12 and a configuration that breaks it is rejected | Configuration validation, request-rate metrics | TBD |

### 11.2 Schedule and delivery risks

| # | Risk | Likelihood / Impact | Phase | Mitigation | Detection |
|---|---|---|---|---|---|
| S-1 | The external validations (OQ-2, OQ-3, OQ-4, OQ-6) take long or contradict ADR-004 (RK1) | H / H | 0, 2S | Ask in week one. Fiscal port keeps signing location as configuration. Accepted fallbacks | Open items in section 12 |
| S-2 | Fiscal certification schedule unknown (UNCONFIRMED) | H / H | 2G | Learn the process early (2G.1). Treat as a gate | The 2G.1 record |
| S-3 | Team size unknown, no parallel plan | H / M | all | Decide D-R2. Sizes are relative | Staffing review |
| S-4 | Shared signing library extraction is bigger than expected (RK11, OQ-18) | M / M | 2S | A separate job with its own acceptance, start in Phase 1 in parallel | Job status |
| S-5 | Hardware lead time and a bad reference unit (PoC-1) | M / H | 3 | Order references during Phase 2. Test one low-end unit | Delivery tracking |
| S-6 | Q7 (hardware) stays unanswered, shell undecided (RK12) | M / H | 2 | Labelled minimum list, PoC-4 early | PoC-4 report |
| S-7 | Part B of the data model changes after OpenSpec tasks exist | M / M | 1 | Update OpenSpec artifacts first (AGENTS.md section 7), convert after review | Change log |
| S-8 | Scope creep into future modules (RK15) | H / M | 1, 2 | Section 2.2 as a review checklist | Review |
| S-9 | Repositories and manifest not created in time (R5) | M / H | 0 | Four repositories exist empty; D-R1 answered | Phase 0 acceptance 4 |
| S-10 | A single customer drives requirements, so the product fits one customer only (Q3, X9) | M / M | 1 to 3 | Requirements from the platform model, sizing labelled as example, reference sizing is not a requirement | Review |
| S-11 | Version skew across the fleet (RK8) and branch-server updates (RK9) | M / M | 3 | N-1 policy, rings, rollback | Version report |
| S-12 | Serverless cold starts or connection limits at checkout (RK13) | M / M | 2S | PoC-5, provisioned capacity | Latency metrics |
| S-13 | Managed key service lacks the algorithm (OQ-7, RK10) | M / M | 2S | PoC-3, envelope encryption | PoC-3 report |
| S-14 | Unverified technology statements decide ADRs (RK17) | M / M | 0b | PoC track | PoC reports |

---

## 12. Open questions that block each phase

A question blocks the phase named in the "Blocks" column. "Fallback" is the proposal used if the question is not answered, and it needs the user's agreement.

| Id | Question | Blocks | Fallback if unanswered |
|---|---|---|---|
| D-R1 (answered 2026-12-03) | Where does the store registry live in Phase 1? | Answered: stores are an attribute of each customer and live in `CC_SUIT_TENANT_ADMIN`, the owner of the store registry and publisher of the K3 store events. Four repositories exist | Not applicable |
| D-R2 | Team size and composition | All phases (sequencing and parallelism) | Sequential plan, relative sizes only |
| OQ-13 | Where does human identity live? | Phase 1 (1.0) | I-2 |
| OQ-15 | Confirm AWS as the cloud | Phase 0 PoCs, Phase 1 | AWS |
| OQ-16 | Recovery point and recovery time objectives, and latency targets other than price propagation. The price propagation target is decided: 20 seconds (round 5, 2026-12-03). Scan to line, signing latency and fleet freshness stay open | Phase 0b (PoC-5), Phase 3O | Define per tier before the MVP |
| OQ-20 | Terminal PIN design: PIN alone (decided) or with a store code, and whether an administrator approval step is wanted | Phase 1 (1.10), Phase 2 (2.1) | PIN alone with the mitigations of Deliverable 3 section 8.8 |
| OQ-21 | Who issues the device credential after a valid PIN | Phase 1 (1.10), Phase 2 (2.1) | The platform issuer behind a port, fake in tests |
| OQ-22 | Where the cloud end of the outbound socket runs | Phase 2 (2.10) | POS sync service |
| OQ-23 | Reading of the 20 second target (with or without the hint), the production percentile, N and the heartbeat interval | Phase 2 (acceptance 11), Phase 3O | Test: all terminals in the population. Production: set after PoC-9 |
| OQ-24 | Thresholds of the green, amber and red store indicator | Phase 1 (1.12) | The rule proposed in the fleet dashboard change, tagged [U] |
| OQ-25 | May a store with active terminals be closed | Phase 1 (1.10) | Allowed, new enrolments refused |
| Part A questions OQ-D4-1 to OQ-D4-14 | Data model decisions (variant default, immutability, barcode uniqueness, cost scope, tax stacking, catch-weight, languages, scale vendors, customer prices, SAP price flag, FIFO, own units, price approval) | Phase 1 (1.2 to 1.5) | The defaults stated in Deliverable 4 section A13 |
| OQ-D4-16 | Verify the GS1 rules against the GS1 General Specifications | Phase 1 (1.3) | The rules of B8, tagged [U] |
| OQ-D4-15 | Net and tax rounding rule per country | Phase 1 (1.4), Phase 2 | Net rounded, tax by difference |
| OQ-D4-9, OQ-D4-19, Q7 | Scale vendors, label formats, peripherals | Phase 1 (1.3), Phase 0b (PoC-4), Phase 2 | Weight pattern template, minimum peripheral list as an assumption |
| OQ-D4-17, OQ-D4-22, OQ-D4-23 | Segment versus store precedence, one price list per country, who changes prices | Phase 1 (1.4) | Deliverable 4 defaults |
| Q8 | Scale (tenants, stores, terminals, transactions per day) | Phase 0b (PoC-5), Phase 2 (speed target), Phase 3O (thresholds) | The reference sizing as an example only |
| Q10 | Commercial model (per terminal, store, transaction) | Phase 1 (1.0 entitlements), Phase 3O (metering) | Count tenants, stores and terminals |
| Q11 | Languages and currencies | Phase 4, Phase 1 (OQ-D4-8) | Spanish, one currency per profile |
| Q12 | Data residency, personal data, card scope | Phase 0 (ADR-001 region and silo), Phase 2 (payments), F3, F4 | Card data absent, residency open |
| OQ-14 | Terminal shell for the lane | Phase 2 | H1 after PoC-4 |
| OQ-2 | May a local module sign and number offline with local numbers, and by when must it be sent? (Chile profile) | Phase 2S (G0-B) | Cloud signing only, UNCONFIRMED legally |
| OQ-3 | May one numbering authorization be split across instances? (Chile profile) | Phase 2S (2S.2) | One authorization per instance |
| OQ-4 | Is contingency level N1 acceptable to the authority and the accountant? (N2 was removed in round 7) | Phase 2S (2S.9), Phase 3 | N1 off, sale blocked when the local instance is down |
| OQ-6 | Does the certificate issuer's contract allow copies on several servers and the cloud? | Phase 2S (2S.10) | Custody in a single location, cloud signing |
| OQ-7 | Does a managed key service support the required algorithm? | Phase 2S (2S.5) | Envelope encryption (PoC-3) |
| OQ-17 | Legal correction of a duplicate document, and the hold window | Phase 2S (2S.7) | Layered mitigation, UNCONFIRMED |
| OQ-18 | Extract the shared signing library | Phase 2S | A separate job |
| OQ-19 | Branch-server database engine | Phase 2S (2S.3, 2S.6) | Decided by PoC-6 |
| OQ-9 | Standard for stores without a server | Phase 3, cost | Supplied server |
| Q9 policy | What does the cashier do when signing is impossible? No policy exists | Phase 2S (acceptance 7), Phase 3 | Fail closed, to confirm (D-R7) |
| Certification process (2G.1) | Steps, schedule and artefacts of the tax authority certification | Phase 2G, Phase 3 | None. UNCONFIRMED |
| Submission deadline, daily summary, offline rule | Boleta rules (sources conflict) | Phase 2G | None. UNCONFIRMED |
| OQ-8 | Mexico profile: what must the offline flow do | Phase 4 | Deferral pattern, UNCONFIRMED |
| D-R3 | Who is the first customer, and when is a customer chosen | Phase 3 | Phase 3 is described without a named customer |
| Q6 | Competitors beyond the 11 | None of the phases. It affects the market document | Keep the analyst additions |

---

## 13. Sizing summary

Relative sizes, with the assumptions of section 1.1. No calendar, no price.

| Phase | Name | Size | What dominates | Notes |
|---|---|---|---|---|
| 0 | Pre-construction gate | M | Decisions and external waiting | External answers not sized |
| 0b | Proof-of-concept track | L | Hardware and load runs | Eight items, S to M each |
| 1 | Product master | XL | Price engine, barcodes, sync contract | 1.0 M, 1.1 S to M, 1.2 L, 1.3 L, 1.4 L, 1.5 M, 1.6 S, 1.7 L, 1.8 M (not in the MVP), 1.9 S, 1.10 M, 1.11 S to M, 1.12 M (round 5, in `CC_SUIT_TENANT_ADMIN`) |
| 2 | Supermarket POS | XL | Offline store, sync, checkout speed | Test signer stands in for signing |
| 2S | Signing Module | XL | Failover, key custody, branch server | Highest risk |
| 2G | Fiscal certification | not sizeable | External process | UNCONFIRMED |
| 3 | First rollout and hardware | XL | Hardware, migration, field issues | Reference sizing 4 x 6 as an example only |
| 3O | Observability and operations | L | Alerts, restore tests, runbooks | Starts in Phase 2 |
| 4 | Mexico profile | L to XL | Plug-in, PAC connector, validation | Not MVP |
| F1 to F6 | Future evolution | XL, XL, XL, L to XL, L, L | Placeholders | Not designed |

Team size is unknown (D-R2). With one team in sequence the effort adds. With several teams, the Phase 1 contracts (K1, K2, K4) must be frozen first, and the gain is limited by the critical path of section 3.2.

---

## 14. Decisions needed from the user

| Id | Decision | Options | Recommendation | Blocks |
|---|---|---|---|---|
| D-R1 (answered 2026-12-03) | Create the repositories (R5, Q2, OQ-1), and decide where the store registry lives in Phase 1 | Answered (`answers.md`, decisions round 4): four repositories, `CC_SUIT_MAESTRA`, `CC_SUIT_POS`, `CC_SUIT_ADMIN` (platform administration, vendor support and sales) and `CC_SUIT_TENANT_ADMIN` (customer console: stores, users, configuration). Stores live in `CC_SUIT_TENANT_ADMIN`, which owns the store registry and publishes K3. Consequence: increment 1.1 consumes K3 from that unit; the terminal and device registry owner and the terminal enrolment are not decided and are later changes | Decided | Closed |
| D-R2 | Team size and composition, and whether parallel streams are allowed | Number of people and skills | Answer before the plan is turned into tasks | Sequencing |
| D-R3 | Who is the first customer, and when is it chosen. A named company is not the sizing basis (X9) | A customer chosen now, or after Phase 2 | Choose before Phase 2G so the legal entity and certificate are real | Phase 3 |
| D-R4 | Hardware: supplied branch server as the standard for stores without a server (OQ-9), and the supported terminal and peripheral list (Q7) | Supplied server, host terminal, cloud only | Supplied server | Phase 0b, Phase 3 |
| D-R5 | Accept the order and the gates of this roadmap, in particular that Phase 2 starts with a test signer while the validations proceed | Accept, or require the validations first | Accept, and send the external questions in the first week | Phase 0 |
| D-R6 | Send the tax-side questions now (OQ-2, OQ-3, OQ-4, OQ-6, OQ-7, the certification process), and name who asks: the user, an accountant, or a provider | Who and through which channel | Start immediately | Phase 2S |
| D-R7 | Contingency policy when signing is impossible (Q9): answered in round 7, the sale is blocked and there is no N2 | Fail closed (decided) | Fail closed | Phase 2S, Phase 3 |
| D-R8 (partly answered 2026-12-03) | Order of the future evolution phases F1 to F6, and whether the optional SAP adapter (1.8) belongs to the MVP | Answered for 1.8: increment 1.8 (import and SAP adapter) is NOT in the MVP for now. The order of F1 to F6 remains open | F1 first, then by customer demand | Post-MVP |
| D-R9 (answered 2026-12-03) | Price propagation, fleet status and terminal registry (round 5) | Answered (`answers.md`, decisions round 5): 20 second target, hint channel in the MVP, contract K9, fleet dashboard in `CC_SUIT_TENANT_ADMIN`, terminals created per store there and identified by a unique 10-digit PIN. Consequence: increments 1.10 to 1.12 and 2.10 to 2.11, new risks K-17 to K-19 | Decided | Closed |
| D-R10 | Confirm the PIN design after the threat review (OQ-20), the reading of the 20 second target (OQ-23) and who issues the device credential (OQ-21) | See OQ-20, OQ-21, OQ-23 | Keep the decision with the mitigations. Issuer behind a port | Phase 1 (1.10), Phase 2 (2.1, 2.10) |

Also open and owned by earlier deliverables: OQ-13 (identity), OQ-14 (terminal shell), OQ-15 (cloud), OQ-16 (objectives), OQ-18 (shared library), OQ-19 (branch-server database), Part A of Deliverable 4, Q7, Q8, Q10, Q11, Q12.

---

## 15. Compliance with the acceptance criteria

### 15.1 Deliverable 5 criteria (spec section 2.5)

| # | Criterion | Where met |
|---|---|---|
| R1 | MVP separated from future evolution | Section 2, phases 0 to 3O (MVP), phase 4 and F1 to F6 (not MVP) |
| R2 | Each phase has objective, scope, components, dependencies, risks, acceptance criteria and expected result | Every phase block, checked in the final check |
| R3 | Country-expansion phase (Mexico first), configuration versus new code | Phase 4 table |
| R4 | Risks cover offline stamping, folio duplication, duplicate sales, UoM drift, tenant isolation, interim POS defects, unverified market data, scope creep | Section 11.1 K-1, K-2, K-3, K-5, K-8, K-12, K-15, S-8 |
| R5 | The new repositories are prerequisites. All four now exist (created empty by the user) and D-R1 is answered | Phase 0 item 0.13, D-R1 answered 2026-12-03 |

### 15.2 Cross-cutting criteria (spec section 2.0)

| # | Status |
|---|---|
| X1 | English, under `docs/pos-platform/` |
| X2 | No code, no SQL. The checks in section 16 record the scan |
| X3 | Diagrams are Mermaid fenced blocks (two) |
| X4 | Chile-specific terms appear only with a Chile profile label. The country profile is configuration (Phase 4 table) |
| X5 | SII and SAT statements carry a source id or an UNCONFIRMED tag |
| X6 | Status line, assumptions and open questions are at the top |
| X7 | Options and recommendations appear in section 14 and the PoC fallbacks. Challenge lines are in sections 5.1 and 6 |
| X8 | The canonical terms product, variant, presentation, unit of measure and base unit are used as defined in `README.md` |
| X9 | No named company is the sizing or rollout basis. "Pilot" does not appear as a company role. The 4 x 6 shape is labelled an example |
| X10 | The three units and their contracts are named in sections 3, 5 and 6 |

Challenge to the brief: the brief asks for an implementation roadmap with phases. A roadmap that sequences only by feature would hide that the longest waits are outside the team: the tax-side validations and the certification. This roadmap therefore adds a gate structure (G0-A, G0-B, G0-C) and runs the checkout (Phase 2) with a test signer while those answers are collected. What would change this: an answer to OQ-2 and OQ-3 that rules out local signing, in which case Phase 2S shrinks to the cloud instance and the hot standby and the branch-server work moves to later.

---

## 16. Checks run on this document

Run on 2026-12-01 (UTC) after the last edit of this document.

| Check | Method | Result |
|---|---|---|
| SQL scan | Search for the upper-case statement keywords and the lower-case statement forms (insert into, delete from, create table, alter table, drop table) | No match |
| Code fences | Count of fence lines | Two Mermaid fences (opening and closing lines counted separately: 2 mermaid openers, 2 closers). No other fence |
| Mermaid parse | Each Mermaid block parsed with the Mermaid 10.9 parser in a Node environment | Diagram 1 parses OK. Diagram 2 parses OK. 2 diagrams, 0 errors |
| Seven fields | Script over every "Phase" heading block, checking Objective, Functional scope, Components involved, Dependencies, Risks, Acceptance criteria, Expected result | 15 of 15 phase blocks have all seven (0, 0b, 1, 2, 2S, 2G, 3, 3O, 4, F1 to F6) |
| Source ids | Every `S-XXX-nn` id in this file looked up in `sources.md` | 10 distinct ids, all present: S-MEX-01, S-MEX-02, S-MEX-04, S-MEX-05, S-MEX-07, S-SII-09, S-SII-12, S-SII-14, S-SII-16, S-SII-19 |
| Chile terms | Search for the Chile tax-rate, currency and tax-id terms and the authorization-file acronym | The tax-rate, currency and tax-id terms do not appear. The acronym appears only in lines labelled "Chile profile" |
| Company name | Search for the reference customer's company name | Not present. The word "pilot" appears only in the Q3 assumption row and in the X9 compliance row |
| Not checked | The Mermaid check proves syntax, not that the diagram is the right one. Sizes and likelihood ratings are analyst judgement. No regulator source on the certification process was opened | Open |

Re-run on 2026-12-03 after the round 5 edits to Deliverables 2, 3, 4, 5 and the README: the SQL scan found no statement keyword in the five documents (the only hit is the description of the check in the first row above). The fence scan counts 4 fence lines in this document (2 Mermaid blocks), unchanged. The Mermaid 10.9.8 parser accepted every block: 11 in `01-functional-architecture.md`, 13 in `02-technical-architecture.md`, 3 in `03-phase1-product-master-data-model.md`, 2 in this document, 0 errors. Every phase block still has the seven fields (15 of 15). No source id was added or removed.
