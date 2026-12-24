# Deliverable 3: Technical architecture

Status: draft with ADR proposals (Deliverable 3 of job 003-pos-platform-discovery). Not accepted. It is a draft and not a final stack, because Deliverable 4 (`03-phase1-product-master-data-model.md`, written in parallel) is not closed. The base-unit rule, the multi-tenant key strategy and the change-feed fields depend on it. Every dependency on Deliverable 4 is listed in section 14 and is referenced by topic name, not by section number.
Analysis date: 2026-12-01 (UTC). Source ids (`S-XXX-nn`) point to `sources.md`. Evidence tags are defined in `README.md` and written here as `[V ...]`, `[C ...]`, `[U ...]`.

Language: English only. No code, no SQL, no DDL. Diagrams are Mermaid fenced blocks only.

## Evidence note for this document

Deliverable 1 tags facts about competitors and regulators with sources opened in this job. This document also makes statements about technologies (database engines, cloud services, device runtimes). No page about them was opened in this job and `sources.md` has no entry for them. They are analyst knowledge. Each one that decides something is tagged `[U analyst]` and is listed in section 15 as a proof-of-concept item. Statements about the existing fiscal bridge cite `DTE-SII-BRIDGE/docs/api-spec.yml` by line, or the bridge source files, and are labelled `[bridge spec]` or `[bridge code]`. A code comment in the bridge is evidence of what the bridge does, not of what the tax authority requires, so every regulator claim taken from a code comment stays `[U]`. Statements about the Chile profile use the label "Chile profile".

## Assumptions relied on (by question id)

| Id | Assumption used in this document | Source | Label |
|---|---|---|---|
| Q1 | The POS is an independent SaaS product with its own product master. SAP B1 is an optional adapter. | `answers.md` | Decided |
| Q2 | Product master and POS are separate deployable units in separate future repositories. Neither exists. All five documents stay in this repository. | `answers.md` | Decided |
| Q3 | A reference customer with 4 stores and 6 terminals per store (24 terminals), medium connectivity, stores that may or may not have a server, replacing its current POS. It is one sizing example only (X9). A potential customer is never the sole basis of a decision. | `answers.md` | Decided, example only |
| Q4 | Team skills: Angular, Ionic, Node.js serverless TypeScript, MySQL or PostgreSQL. The stack comparison starts from them. | `answers.md` | Decided |
| Q5 | Chile only for the MVP, designed per country, Mexico is the likely second market. | `answers.md` | Decided |
| Q9 | At checkout, for now: sales receipt, invoice and credit note only (Chile profile: boleta, factura, nota de credito). The business has no contingency policy for the case where signing is impossible. | `answers.md` | Decided for documents. Contingency is a proposal [U] |
| Q13 | Job 002 option C (own price model, SAP as adapter) is accepted. | `answers.md` | Decided |
| D1 to D12 | Signing-module (MFL) decisions of 2026-12-01 in `POS-comparativa-y-modulo-de-firma-offline.docx` section 5.1. D10 (minimum branch-server hardware: disk encryption, UPS, TPM or documented substitute) was accepted as proposed and is to be adjusted later. | docx section 5, `answers.md` | Decided |
| OQ-1 | Tenant (customer) creation is done by vendor support and sales staff in a separate platform-admin unit. Stores are created by the customer in self-service. | `answers.md` | Decided (2026-12-01) |
| D-R1 | Stores are an attribute of each customer and live in `CC_SUIT_TENANT_ADMIN`, which owns the store registry and publishes the store events (K3). Consequence: K3 is published by that unit, which also enforces the entitlement limit at store creation. | `answers.md` round 4 | Decided (2026-12-03) |
| R5-1 | Price propagation target (round 5, 2026-12-03): a price saved in the master must be visible at the terminal within 20 seconds. Analyst reading: under normal connectivity, offline terminals excluded, measured from the commit of the price version in the master to the terminal applying it. | `answers.md` round 5 | Decided, reading to confirm (OQ-23) |
| R5-2 | Change hint in the MVP. The branch server opens an outbound connection to the cloud (no inbound ports), terminals receive the hint from the branch server over the LAN, stores without a branch server reach the cloud directly. | `answers.md` round 5 | Decided |
| R5-3 | Fleet status contract K9. The outbound socket carries hints and heartbeats, plain HTTP heartbeat is the fallback. Online and offline are derived from a missing heartbeat for N seconds. The fleet dashboard lives in `CC_SUIT_TENANT_ADMIN` (full dashboard in Phase 2, contract and read model in Phase 1 against simulated nodes). | `answers.md` round 5 | Decided (transport reading to confirm) |
| R5-4 | Terminals are created per store in `CC_SUIT_TENANT_ADMIN`. The POS identifies its terminal at start by a unique 10-digit PIN per terminal. The analyst note on its weakness (about 33 bits) is carried as risk RK18 and open question OQ-20. | `answers.md` round 5 | Decided, risk flagged |
| OQ-5 | When a signing request is in doubt at failover, the terminal resends it. Mitigation by sale-level idempotency checked centrally and an annulment path is required. | `answers.md` | Decided, mitigation designed here |
| Q6, Q7, Q8, Q10, Q11, Q12 | Still open. Q7 (hardware) blocks the terminal-shell choice. Q8 (scale) blocks capacity sizing. Q12 (residency, card scope) blocks region and PCI scoping. Q10 (commercial model) is handled by keeping tenant, store and terminal countable. | `README.md` | ASSUMED, open |
| A-C1 | The cloud provider is AWS. Reason: the existing bridge is built on SigV4 IAM authorization, an object store, a queue and a secrets store [bridge spec lines 22-33, 715-737], and the team builds serverless Node.js. The domain library and the sync contract stay provider-neutral so the choice is reversible at adapter level. | Analyst | ASSUMED, to confirm (OQ-15) |

## Open questions (summary, full list in section 15)

- OQ-13: confirm where human identity and the token issuer live (proposal ADR-005).
- OQ-14: terminal shell for the supermarket lane (desktop shell or browser plus local agent). Needs Q7.
- OQ-15: confirm AWS as the cloud (A-C1).
- OQ-16: recovery point and recovery time objectives, and latency targets other than price propagation (not defined). The price propagation target of 20 seconds is decided (round 5).
- OQ-20 to OQ-25: new in round 5, listed in section 15.1 (terminal PIN design, device credential issuer, hint and heartbeat gateway owner, interpretation and percentile of the 20 second target, store status thresholds, closing a store that has terminals).
- OQ-17: validate the hold window and the annulment path with the tax authority and an accountant (extends OQ-4, OQ-5).
- OQ-18: extraction of the shared signing library from the bridge repository (a separate job).
- OQ-19: branch-server database engine, to be decided by a proof of concept.
- OQ-2, OQ-3, OQ-4, OQ-6, OQ-7, OQ-8, OQ-9, OQ-10, OQ-11, OQ-12 of Deliverable 2 stay open. OQ-1 and OQ-5 are answered.

---

## 1. Scope, drivers and constraints

### 1.1 What this document decides and what it does not

It proposes the technical architecture of the platform: units, components, data stores, communication, multi-tenancy, offline and sync, fiscal numbering and signing, security, infrastructure and deployment, with ADR proposals. It does not give a data model (Deliverable 4), a roadmap (Deliverable 5), code, schemas or SQL. Competitor evidence from Deliverable 1 is reused, not repeated.

### 1.2 Architecture drivers

| # | Driver | Origin | Consequence for the design |
|---|---|---|---|
| AD1 | A lane keeps selling with no network, and no sale is lost or counted twice. | Brief, R1 of Deliverable 2 | Local store per terminal, journal, idempotency key, layered duplicate protection (section 6). |
| AD2 | One fiscal number is never used twice, and one sale never produces two legal documents without detection. | Brief, R2, OQ-5 | One numbering authority per signing instance, central sale registry, hold and annulment path (section 7). |
| AD3 | Business logic does not depend on the device or on where it runs (terminal, branch server, cloud). | Brief | One domain library with no IO, ports and adapters (section 5). |
| AD4 | A tenant never sees another tenant's data and a leaked credential exposes one tenant. | I1 to I9 of Deliverable 2 | Isolation in depth, not a row filter alone (section 4). |
| AD5 | The country is configuration, not code in the core. | Q5, X4 | Country profile plug-in for fiscal behaviour (section 7.11). |
| AD6 | The team can build and run it. | Q4 | TypeScript end to end, Angular and Ionic, Node.js serverless, PostgreSQL (section 9). |
| AD7 | Three units release independently. | Q2, OQ-1 | Versioned contracts, expand-then-contract changes (section 3). |
| AD8 | Fiscal key material is held in as few and as protected places as possible. | D1, D10, R8 | Keys only in signing instances, never on terminals (sections 7, 8). |
| AD9 | Start simple. | Brief | No streaming platform, no cache cluster, no microservice split beyond the three units until a measured need exists. |

### 1.3 Sizing used as an example, not as a requirement

Q8 is open. The reference shape of Q3 is one point on a range. The table shows how the main load figures are derived from three inputs so the design can be checked against any shape. All input values below are illustrative assumptions labelled A-S1 to A-S3, not measurements.

| Quantity | How it is derived | Example with the Q3 shape (illustrative) |
|---|---|---|
| Terminals | stores x terminals per store | 4 x 6 = 24 |
| Sales per day | terminals x sales per terminal per day (A-S1: 1,000) | 24,000 |
| Average sales per second over 12 trading hours | sales per day / 43,200 | about 0.56 |
| Peak sales per second | average x peak factor (A-S2: 10) | about 5.6 |
| Signing requests per second at one store | terminals of the store x peak sales per terminal per second | well below 1 per second |
| Folios needed for N hours offline per store | store documents per hour x N, plus a reserve (A-S3) | see section 7.4 |

Other shapes to test later and not evaluated here: many small tenants with one store each, a few tenants with tens of stores, and one very large store. The architecture does not depend on the example. It only needs to be shown to scale in the number of tenants (section 4) and in the number of terminals per branch server (a proof-of-concept item, section 9.7).

### 1.4 Constraints taken from the team

Q4 gives Angular, Ionic, Node.js serverless TypeScript, and MySQL or PostgreSQL. The recommendation in section 10 keeps every component inside these skills, with two explicit exceptions that need a spike and not a hire: a desktop shell for the lane (still JavaScript-based) and branch-server operations (Linux administration). Hiring availability of other stacks was not assessed [U].

---

## 2. Architecture overview

### 2.1 Three units, one store edge, one fiscal bridge

OQ-1 adds a third deployable unit to the two of Deliverable 2. Each unit has its own repository, deployment, database and release cycle, all not created yet.

| Unit | Operated by | Purpose |
|---|---|---|
| Platform admin unit | Vendor support and sales staff | Creates and manages tenants. Owns the tenant registry, entitlements and limits, the country profile catalogue, platform operators and support access. Back-office, not used by cashiers. |
| Product master unit | Tenant catalogue and price managers | Catalogue, units of measure, barcodes, price lists and rules, costs, versioned change feed. |
| Customer console unit (`CC_SUIT_TENANT_ADMIN`) | Tenant administrators | Store registry (D-R1) and terminal registry (round 5), the unique PIN of each terminal and its verification at enrolment, publisher of K3 (store and terminal events), fleet status read model and fleet dashboard (K9). Users, roles and configuration are planned for it; their scope is not decided here. |
| POS unit | Tenant administrators, store staff, cashiers | Device identity and the enrolment handshake on the device, checkout, terminal-side signing client (a journal and an HTTP client, no key), sync with the hint and heartbeat gateway (OQ-22), the branch-server sync relay, reporting, audit, and the cashier operator directory (round 7). |
| Signing Module unit (`CC_SUIT_MFL`, round 7) | Fiscal administrators, store staff (indirectly) | Fiscal port, country plug-ins, signing library, numbering and leases, legal entities and certificates, the local instance (on the branch server) and the cloud instance, standby, central outbox, in-doubt registry, and the fiscal console (Angular). Consumer of K8 (the fiscal bridge). Key-bearing code has its own repository, release channel and security review. |

Round 7 (2026-12-04): the Signing Module is a separate repository and unit, `CC_SUIT_MFL`, created by the user. It is not part of the POS repository. The POS repository must not depend on the signing library. The section titles that say "three units" keep their numbers and are read as three business units plus this separate fiscal unit. Phase 2 changes and build waves are listed in `factory/jobs/027-phase2-pos-and-signing/architecture.md` and `parallel-plan.md`.

### 2.2 Container diagram (three units)

```mermaid
flowchart TB
    subgraph PAU["Platform admin unit (vendor back-office, own repository)"]
        padm["Admin console and API: create tenant, plans, limits, suspend"]
        treg["Tenant registry and entitlements"]
        cprof["Country profile catalogue (versioned)"]
        idp["Human identity and token issuer (proposal ADR-005)"]
        sacc["Support access grants (time-boxed, audited)"]
    end

    subgraph PMU["Product master unit (own repository)"]
        mapi["Master API and admin UI"]
        peng["Price engine"]
        costs["Costs"]
        mfeed["Versioned change feed and snapshots"]
        sapad["SAP adapter (optional, import only)"]
    end

    subgraph CCU["Customer console unit (own repository, CC_SUIT_TENANT_ADMIN, D-R1)"]
        streg["Store registry (customer self-service)"]
        sreg["Terminal registry and PIN enrolment verification"]
        fleet["Fleet status read model and dashboard (K9)"]
    end

    subgraph POSC["POS unit, cloud side (own repository)"]
        dident["Device identity and enrolment handshake"]
        syncc["Sync service, hint and heartbeat gateway"]
        fcfg["Fiscal configuration: numbering authorizations, leases, certificates"]
        cmfl["Cloud Signing Module (MFL), serverless"]
        cout["Central outbox and bridge client"]
        crep["Reporting"]
        caud["Audit store"]
    end

    subgraph STORE["Store (N per tenant)"]
        bsrv["Branch server (0 or 1 primary, Docker containers, Node.js and Express): local MFL instance, sync relay, store database, outbox"]
        bstby["Hot standby (optional)"]
        subgraph LANE["Terminal (N per store)"]
            capp["Checkout app and domain library"]
            ldb["Local database and journal"]
            devs["Devices"]
        end
    end

    bridge["Fiscal bridge (existing, stateless, Chile profile: DTE-SII-BRIDGE)"]
    taxauth["Tax authority"]
    sap["SAP B1 (optional)"]

    padm --> treg
    padm --> cprof
    padm --> idp
    padm --> sacc
    treg -->|"tenant and entitlement events (terminal limit)"| sreg
    treg -->|"tenant and entitlement events (store limit)"| streg
    treg -->|"tenant events"| mapi
    cprof -->|"country profile versions"| fcfg
    cprof -->|"country profile versions"| mapi
    idp -->|"tokens and signing keys for validation"| mapi
    idp -->|"tokens and signing keys for validation"| sreg
    sreg -->|"device credential request (OQ-21)"| idp
    idp -->|"tokens and signing keys for validation"| streg

    sap -.-> sapad
    sapad --> mapi
    mapi --> peng
    mapi --> costs
    peng --> mfeed
    mapi --> mfeed
    mfeed -->|"read-only catalogue and price feed, cheap latest-seq query for hints"| syncc
    streg -->|"store events (K3)"| mapi
    streg -->|"store events (K3)"| syncc
    sreg -->|"terminal events (K3)"| syncc
    syncc -->|"heartbeats (K9)"| fleet
    sreg --> fleet
    capp -->|"PIN exchange at first start"| sreg

    dident --> syncc
    fcfg -->|"encrypted certificate and number leases"| bsrv
    fcfg -->|"encrypted certificate and number leases"| bstby
    fcfg --> cmfl
    syncc <--> bsrv
    syncc -->|"hint down, heartbeat up, outbound socket opened by the branch server (K9)"| bsrv
    syncc <-->|"store without server"| capp
    bsrv <--> bstby
    capp --> ldb
    capp --> devs
    capp <-->|"local network"| bsrv
    capp -->|"fallback or store without server"| cmfl
    bsrv -->|"signed documents"| cout
    cmfl -->|"signed documents"| cout
    cout --> bridge
    bridge --> taxauth
    syncc --> crep
    syncc --> caud
    sacc -.->|"support grants"| sreg
    sacc -.->|"support grants"| mapi
```

Reading the diagram: the platform admin unit is the only place where a tenant is created. Customer self-service (stores and terminals) happens in the customer console unit, after the tenant exists. The branch server opens the only connection between the store and the cloud for hints and heartbeats, outbound, so the store needs no inbound port. A store without a branch server connects terminals to the cloud and to the cloud signing module. The fiscal bridge is not changed by this job (spec section 7).

### 2.3 Component catalogue

| Component | Unit | Runtime | State it holds | Notes |
|---|---|---|---|---|
| Admin console and API | Platform admin | Angular web app in `frontend/` (change `pos-admin-console-web`), Node.js serverless API in `backend/`, created per stage from `backend/cloudformation/template-<stage>.yml` (PostgreSQL on RDS, ACM certificate, API Gateway custom domain, Route 53 record, SSM parameters under `/ccsuite/<stage>/admin/` and the deployment pipeline; change `admin-backend-serverless-deploy`). In AWS the issuer signing key is held in KMS and the K1 events go to an SNS FIFO topic (change `admin-api-aws-adapters`) | Operator actions | Used by vendor staff only. Separate sign-in and separate roles from tenant users. |
| Tenant registry and entitlements | Platform admin | Serverless functions in `backend/`, PostgreSQL through Sequelize models in the `database` Lambda layer (standard v2), tenant isolation by row-level security set per transaction | Tenants, plan, limits, lifecycle state, country profile selection per legal entity binding | Source of truth for tenant identity. Publishes events. |
| Country profile catalogue | Platform admin | Same | Versioned, dated profile packages | Read-only for tenants. See section 7.11. |
| Human identity and token issuer | Platform admin (ADR-005) | Managed identity service configured by the unit | Users, credentials, MFA, role assignments | One issuer for all human users of the three units. Device identity is separate. |
| Support access grants | Platform admin | Serverless functions | Time-boxed approvals | Implements requirement I4 of Deliverable 2. |
| Master API and admin UI | Product master | Angular web app in `web/` (change `pos-master-catalogue-web`), Node.js serverless API, PostgreSQL | Catalogue, price lists, costs | Owner of catalogue data. |
| Price engine | Product master | Pure library plus functions | Price rules and history | Uses the shared domain library to compute a quote. |
| Change feed and snapshots | Product master | Serverless functions, object store | Versioned snapshots and deltas | Pull-based, tenant-scoped. |
| Store registry | Customer console unit (`CC_SUIT_TENANT_ADMIN`, D-R1) | Node.js API, PostgreSQL, Angular console in `frontend/` (change `pos-tenant-admin-console-web`) | Stores (immutable id, state, country) | Customer self-service. Enforces the store limit. Publishes K3. |
| Terminal registry and PIN enrolment verification | Customer console unit (`CC_SUIT_TENANT_ADMIN`, round 5) | Node.js API, PostgreSQL, Angular console in `frontend/` (change `pos-tenant-admin-console-web`) | Terminals (immutable id, state, store), PIN as a keyed hash, enrolment attempts | Enforces the terminal limit. Publishes the terminal events (K3). Section 8.8. |
| Fleet status read model and dashboard | Customer console unit | Node.js API, PostgreSQL, Angular dashboard in the tenant console (change `pos-tenant-admin-console-web`, gated on the fleet API) | Latest state per node, derived online or offline, history window, propagation samples | Fed by K9 heartbeats. Section 3.4 and 6.12. |
| Device identity and enrolment handshake | POS | Serverless functions on the cloud side, the checkout app on the device | Device key pair on the device, device certificates, revocation list | Section 8. The PIN and its verification are not here (OQ-21 asks who issues the credential). |
| Hint and heartbeat gateway | POS (inside the sync service, OQ-22) | Serverless or container service holding the sockets [U analyst] | Open sockets only, no business data | Receives heartbeats and forwards them to the fleet read model. Sends hints that carry only a sequence number. |
| Sync service | POS | Serverless functions, PostgreSQL, queue | Sale ingestion, idempotency table, replica cursors, cashier operator directory (round 7) | Identical contract on the cloud and on the branch server. The operator directory has an API only and no UI in Phase 2. |
| Cashier operator directory | POS (inside the sync service, round 7) | Serverless functions, PostgreSQL | Cashier operator records, roles, PIN verifier sets, permission snapshots | Synced to the terminal for offline PIN verification (section 8.5). No UI in Phase 2. Identity of people (staff, tenant administrators) stays in the platform admin unit. |
| Fiscal configuration | Signing Module (`CC_SUIT_MFL`) | Serverless functions (Serverless `^3.40.0`), PostgreSQL, secret store | Legal entities (tax identity and country binding, round 7), numbering authorizations, leases, certificate references | Process 1 and 2 of section 7.1. K3 store events carry no legal entity, so the store to legal entity binding is a table of this service set by the fiscal administrator. |
| Cloud MFL | Signing Module (`CC_SUIT_MFL`) | Serverless functions (Serverless `^3.40.0`) | Atomic counters, outbox rows | Same API as the local MFL. Same core code as the local instance. |
| Central outbox and bridge client | Signing Module (`CC_SUIT_MFL`) | Queue consumers (Serverless `^3.40.0`) | Document and submission states | Builds envelopes, calls the bridge (K8 consumer is the Signing Module unit), handles results. |
| Branch server | POS (installed in the store), hosting a Signing Module container | Linux, Docker containers running Node.js with Express (not Lambda; round 7), local database | Store replica and sync relay state (POS). Local MFL instance state and outbox (Signing Module). | Optional per store. The sync relay (POS) and the local MFL instance (Signing Module) are separate containers that reuse the same handler and domain code as the cloud. |
| Checkout app | POS (installed on the terminal) | Angular, Ionic components, desktop or Android shell | Local database and journal | No fiscal keys. |
| Reporting, audit | POS and master | Serverless functions, PostgreSQL | Read models, append-only audit | Tenant-scoped. |

Deployment of the sync service (QA, change `pos-sync-service-aws-deploy`): the cloud sync service, with the operator directory, runs as one stack per customer, `<alias>-<env>-pos-sync`, at `pos.<alias>.<base domain>`. It is the optional release unit `pos-sync` of the provisioning run of `CC_SUIT_ADMIN`: the package, the CloudFormation template and the changelog are published by the POS pipeline on the `qa` branch, and the run creates the schema `possync` and its two roles in the customer database, writes the connection under `/ccsuite/<env>/tenants/<alias>/possync/db/`, deploys the stack and checks `GET /health`. The functions read their configuration from SSM once per cold start (`ADAPTERS=aws`) and reach the database over TLS. CORS allows the customer console and the terminal origins listed in `/ccsuite/<env>/platform/possync/terminal-origins`; the K5 relay schedule stays disabled until a broker exists. An active customer receives the unit through a release update, previewed before it is applied.

---

## 3. The three-unit contract (OQ-1)

### 3.1 Decision

Tenant (customer) creation is done by vendor support and sales staff in the platform admin unit. Stores are created by the customer in self-service, in the customer console unit `CC_SUIT_TENANT_ADMIN` (decision D-R1, 2026-12-03; the first draft of this section placed them in the POS unit), after the tenant exists. This is the answer recorded in `answers.md` for OQ-1. The consequences below are the design proposal that follows from it.

Challenge to the brief: the brief shows one platform with a Platform > Tenant hierarchy and no vendor back-office. A SaaS needs one anyway, because the roles that create customers (sales, support) must not hold the powers of the roles that run a customer's stores, and the reverse. Keeping the back-office separate also means a compromise of a customer-facing unit does not give tenant creation or support access (requirement I4).

### 3.2 Ownership matrix

| Concern | Platform admin unit | Product master unit | POS unit |
|---|---|---|---|
| Tenant record, lifecycle, plan, entitlements | Owner | Consumer | Consumer |
| Country profile catalogue | Owner | Consumer (tax categories, rounding) | Consumer (fiscal module) |
| Legal entity (tax identity, country binding) | Not held (holds only the tenant-level country selection and plan) | Not held | Not held. Owner is the Signing Module unit (`CC_SUIT_MFL`, fiscal configuration service), created by the tenant. |
| Store registry (D-R1) | Reads counts for metering | Consumer (store ids for price assignment) | Consumer. The owner is the customer console unit `CC_SUIT_TENANT_ADMIN` |
| Terminal registry (round 5) | Reads counts for metering | Not held | Consumer (terminal events, K3). The owner is the customer console unit `CC_SUIT_TENANT_ADMIN` |
| Terminal PIN and its verification at enrolment (round 5) | Not held | Not held | Not held. Owner is the customer console unit |
| Fleet status read model and dashboard (K9, round 5) | Not held | Not held | Producer of heartbeats. The read model and dashboard are in the customer console unit |
| Human users, roles, token issuance | Owner of the issuer (ADR-005 proposal) | Consumer of tokens | Consumer of tokens. Role administration UI for tenants. |
| Device identity (device key pair, device certificate, enrolment handshake) | Not held | Not held | Owner on the device side. Who issues the credential after a valid PIN is open (OQ-21) |
| Cashier operators and PIN verifier sets (round 7) | Not held | Not held | Owner (operator directory); administered by the tenant administrator in the section "Operadores" of the tenant console (change `tenantadmin-pos-operators-screen`), which calls the directory API of the customer's sync service with its K2 user token, or with `services/sync/scripts/pos-operators.sh` |
| Catalogue, price lists, costs | Not held | Owner | Read-only replica |
| Sales and tills | Not held | Not held | Owner |
| Fiscal documents, certificates, numbering authorizations, leases | Not held | Not held | Not held. Owner is the Signing Module unit (`CC_SUIT_MFL`) |
| Support access to tenant data | Owner of grants and approvals | Enforces grant | Enforces grant |
| Platform audit | Owns platform events | Own events | Own events |

Ownership of the Signing Module unit (`CC_SUIT_MFL`, round 7):

| Item | Owner and rule |
|---|---|
| Fiscal port (terminal to instance API v1, schemas, error codes, conformance suite, test signer) | `CC_SUIT_MFL`. The POS repository keeps a copy with a manifest and a drift check. |
| Signing library and signing profile | `CC_SUIT_MFL` holds a copy of the bridge signing code with test vectors. The profile is the bridge's and must stay byte-identical, checked by a parity script. The bridge is not changed. |
| K8 consumer (fiscal bridge) | `CC_SUIT_MFL` (central outbox and bridge client). Terminals and branch servers never call the bridge. |
| K1 and K2 consumer | `CC_SUIT_MFL` consumes tenant lifecycle events and verifies access tokens through the published key set. |
| Legal entity, certificates, CAF, leases, ledger, in-doubt registry | `CC_SUIT_MFL`. No operation exports a certificate or key. |

### 3.3 Tenant and store creation flows

```mermaid
sequenceDiagram
    autonumber
    actor Sales as Vendor sales or support staff
    actor Appr as Second vendor approver
    participant PA as Platform admin unit
    participant ID as Identity service
    participant PM as Product master unit
    participant CC as Customer console unit (CC_SUIT_TENANT_ADMIN)
    participant PO as POS unit
    actor TA as Tenant administrator
    actor St as Tenant administrator or store manager

    Sales->>PA: Create tenant with name, country and plan
    PA->>PA: Validate, write tenant in state pending, write platform audit
    Appr->>PA: Approve activation
    PA->>ID: Create tenant realm and first administrator invitation
    PA-->>PM: Event tenant-activated with entitlements and country profile version
    PA-->>PO: Event tenant-activated with entitlements and country profile version
    PM->>PM: Create empty tenant partition
    PO->>PO: Create empty tenant partition
    ID-->>TA: Invitation to set credentials
    TA->>PO: Sign in, create legal entity
    St->>CC: Create store
    CC->>CC: Check entitlement from the cached snapshot, write store
    CC-->>PM: Event store-created
    CC-->>PO: Event store-created
    CC-->>PA: Event store-created for metering
    St->>CC: Create terminal in the store, receive its unique 10-digit PIN once
    CC-->>PO: Event terminal-created
```

Rules:

1. Tenant creation is not self-service. A two-person rule applies to activation, suspension, and support access to tenant data.
2. The POS unit and the master unit keep working with the last known tenant state if the admin unit is down. The admin unit is never in the sale path. A terminal never calls it.
3. Entitlements (for example the maximum number of stores or terminals) are published by the admin unit and cached by the customer console unit and the POS unit. The customer console unit enforces them at store and terminal creation and never blocks selling at a lane because of a limit (a terminal already enrolled continues, the excess is reported).
4. Store identifiers and terminal identifiers are generated in the customer console unit and are immutable. Tenant identifiers are generated in the admin unit and are immutable.
5. Suspending a tenant revokes tokens at the issuer and publishes an event. Terminals follow the offline rules of section 8.5.

### 3.4 Contract inventory

All contracts are versioned. A breaking change is announced in a new version and the provider supports the previous version for a window (C10 of Deliverable 2). Transports are in section 3.5.

| Id | From to | Content | Style | Consistency |
|---|---|---|---|---|
| K1 | Admin to master and POS | Tenant lifecycle events, entitlements, country profile versions | Events (at-least-once) plus a pull endpoint for the full current state | Eventual. Consumers are idempotent on event id. |
| K2 | Issuer to all | Token signing keys for validation, token claims (tenant, scopes, roles) | Published key set, short-lived tokens | Consumers cache keys and tolerate rotation. |
| K3 | Customer console unit (`CC_SUIT_TENANT_ADMIN`, D-R1, round 5) to master, POS and admin | Store events (created, changed, closed), terminal events (created, changed, retired), counts for metering. Terminal events never carry the PIN or its hash | Events | Eventual. Each event family has its own per-tenant sequence |
| K4 | Master to POS | Catalogue and price snapshot per tenant, incremental change feed since a version (C2, C3 of Deliverable 2) | Pull with a version cursor | Eventual. Records carry id, version and effective-from date (C4). |
| K5 | POS to future consumers and master | Sale events (C7), unknown-code events (C8) | Events | At-least-once. Consumers are idempotent on the sale idempotency key. |
| K6 | Admin to units | Support access grants with scope and expiry | Signed grant, checked on each privileged call | Strong at check time (grant is validated, not cached beyond expiry) |
| K7 | Master to POS (via sync) | Price quote evaluation rules (as data), tax category mapping | Part of K4 | Same as K4 |
| K8 | Signing Module unit (`CC_SUIT_MFL`, central outbox) to bridge | Sign envelope, dispatch envelope, status, result notifications | The bridge contract, unchanged [bridge spec lines 35-81, 739-755] | Contract frozen in the bridge. Since round 7 the consumer is the Signing Module unit and not the POS unit. |
| K9 | Branch servers and terminals (POS unit) to the customer console unit (heartbeat). Cloud gateway to branch servers and terminals (hint) | Fleet status: the heartbeat of a node and the change hint that carries only a sequence number | One outbound socket opened by the node carries heartbeats up and hints down. Plain HTTP heartbeat is the fallback. Schema file in the repository of the receiver | Eventual. The latest heartbeat of a node wins. Online or offline is derived by the receiver from a missing heartbeat. A lost hint is harmless for correctness |

K4 detail (product master unit to POS unit, X10):

| Rule | Detail |
|---|---|
| Direction | The POS unit reads. It never writes catalogue, price or cost data (C1). Costs are never sent to terminals (C6). |
| Granularity | Full snapshot per tenant with a version, then deltas since that version. A delta contains created, changed and deactivated records. Records are never physically removed, so an offline terminal can resolve old sales and returns (C4). |
| Cursor | A monotonic version per tenant. A consumer stores the last applied version and asks for everything after it. Gaps are not possible by construction because the version is assigned inside the publishing transaction. |
| Integrity | Each snapshot and each delta page carries a content hash. A consumer rejects a page that does not match and retries. |
| Scoping | The feed is tenant-scoped, and store-scoped for price assignment: a store receives only the price lists it uses. |
| Compatibility | The feed has a schema version. The master unit serves the previous schema version for the compatibility window. The POS unit states the highest version it understands. |
| Identifiers | Tenant and store ids in the feed come from the admin unit and the POS unit registries (C9). |
| Failure | If the master unit is unavailable, terminals sell on the replica they hold. The version-age indicator and the optional maximum-age policy of Deliverable 2 section 9.7 apply. |
| Latest-seq query (round 5) | The master offers a cheap query that returns only the greatest `seq` visible to a store, with no entity data. The hint of K9 is built from it. The master also answers the commit time of a given `seq`, which is the start point of the 20 second measurement (section 6.12). |

K9 detail (fleet status, round 5):

| Rule | Detail |
|---|---|
| Owner and schema | The customer console unit (`CC_SUIT_TENANT_ADMIN`) owns the schema files, the golden examples and the node simulator, in the repository of the receiver (ADR-006). The POS unit imports them as fixtures in Phase 2. |
| Producers and consumers | Producers: branch servers and terminals. Consumers: the fleet read model of the customer console unit, and the hint gateway of the POS unit (it builds hints). The product master only answers the latest-seq query that feeds the hint. |
| Heartbeat content | Node id, tenant, store, node type (branch server or terminal), connectivity state S0 to S5, price and catalogue cursor and the schema version in use, queue depth and age of the oldest item, signing level N0 or N1 (the schema keeps the value N2 for compatibility. Since round 7 nothing emits it and no test relies on it), package version, clock offset, time sent. Two additions for the 20 second measurement and for duplicate handling: the time the cursor was applied on the node and a message id. |
| Hint content | Tenant, store, the new latest `seq` and the time sent. Never entity data, never a price. |
| Transport | The node opens an outbound socket to the cloud and keeps it. Heartbeats go up it and hints come down it. If the socket is not available the node sends the same heartbeat over HTTP. A terminal behind a branch server sends through the server over the local network. A terminal in a store with no branch server opens its own socket. |
| Online and offline | Derived by the receiver. A node is offline when no heartbeat arrived for N seconds. N is configuration, with hysteresis so that one late heartbeat does not flap the state. A node never reports itself offline. |
| Authentication | Every heartbeat is authenticated with the device credential of the node that created it, also when relayed. The tenant and node id come from the credential and a body that disagrees is rejected. |
| Limits and privacy | A heartbeat has a size limit and a closed schema. It carries no personal data, no sale data, no price and no secret. A node sends at most one heartbeat per minimum interval. |
| Versioning | The heartbeat and the hint carry a schema version. The receiver supports the previous version for the window (C10). |

Contracts added or moved by round 7 (Phase 2):

| Contract | From to | Rule |
|---|---|---|
| Fiscal port v1 (new) | Signing Module unit to POS unit | Terminal to instance API, versioned. The POS repository copies it into its vendor folder with a manifest. The conformance suite is run by the test signer and by the real instances. |
| Signing profile copy | Bridge (not changed) to Signing Module unit | SHA-1 digest, RSA-SHA1, inclusive canonicalization, as fixed in the bridge. Not a contract the bridge declares. Kept byte-identical by test vectors and a parity script. |
| K8 | Signing Module unit to bridge | Unchanged. The consumer moves from the POS unit to the Signing Module unit. |
| K1 and K2 | Admin to Signing Module unit | New consumer. K2 gains device claims in Phase 2 (change list in `factory/jobs/027-phase2-pos-and-signing/architecture.md`). |

### 3.5 Technical form of the contracts (ADR-006)

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| X1. Synchronous calls between units | Units call each other's APIs on demand. | Simple to understand. | Couples availability. Terminals would depend on the master unit. Breaks independent release. | Low | Rejected for K4, K5 (hot paths) |
| X2. Versioned pull feed plus managed queue events (proposed) | Pull with cursor for catalogue. Events through a managed topic and queue for lifecycle and sale events. Documented schemas in the repository of the provider. | Independent availability. Fits serverless. Replayable. Same pattern for all inter-unit data. | Eventual consistency. Needs contract tests and schema registry discipline. | Medium | Recommended |
| X3. Shared database between units | Units read each other's tables. | Fast to build. | Violates Q2 (separate units). Hidden coupling. Breaks tenant isolation options. | Low now, high later | Rejected |
| X4. Streaming platform | A log-based broker for all events. | Replay, ordering, scale. | Operational weight for a team with no such skill. Not needed at the example scale. | High | Not now. Revisit when event volume is measured. |

Recommendation: X2. Events carry an id, a tenant id, a version and a schema version, and are idempotent on id. The contract for each of K1 to K7 is a schema file kept in the repository of the provider unit and tested by consumer-driven contract tests in both pipelines (section 9.3).

What would change the recommendation: a measured event volume or ordering need that queues cannot meet (move to X4), or a decision to merge units (not recommended, Q2).

### 3.6 Identity placement (ADR-005 proposal)

Doc 2 recorded identity and access as a POS-unit module pending OQ-1. The OQ-1 answer decides tenant creation only. Where human identity lives is therefore still a proposal here.

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| I-1. Identity in the POS unit | The POS unit runs the user directory and token issuer. Master and admin units consume. | One fewer unit-to-unit dependency for cashiers. | The admin unit must call the POS unit to create the first administrator. The master unit would depend on the POS unit for sign-in before the POS exists (Phase 1 is accepted before Phase 2). | Medium | Rejected |
| I-2. Managed identity service owned by the platform admin unit (proposed) | One issuer, configured through infrastructure code by the admin unit. Users and roles are tenant-scoped. Role assignments hold opaque scope ids (tenant, store, terminal). The POS unit owns device identity. | Tenant creation and first administrator are one operation. Master works before the POS exists. One sign-in across units. | The admin unit is on the critical path for sign-in (not for selling: offline credentials and cached keys apply, section 8). Scope ids refer to entities owned by other units. | Medium | Recommended |
| I-3. One identity service per unit | Each unit has its own user store. | Maximum independence. | Three user directories to keep in step. Poor experience for tenant administrators. | High | Rejected |

Recommendation: I-2 as an ADR proposal that needs user confirmation (OQ-13). Device identity stays in the POS unit because it depends on the store topology. Since round 5 the terminal registry and the PIN verification are in the customer console unit, and who issues the device credential is open (OQ-21).

What would change the recommendation: a decision to run a single product with one team (then I-1), or a requirement for a customer-owned identity provider (then federation is added to I-2, not a different option).

---
## 4. Multi-tenancy (ADR-001)

### 4.1 Where multi-tenancy applies

Multi-tenancy is a problem of the cloud only. The branch server and the terminal each hold the data of one store of one tenant, so they are isolated by construction (separate machine, separate database file, separate credentials). The design below is about the cloud databases of the three units. Each unit has its own database, so a cross-unit leak by shared storage is excluded by Q2.

The requirements to test are I1 to I9 of Deliverable 2 section 3.1: data separation, credential separation, key separation, administrative boundary, noisy-neighbour control, per-tenant lifecycle, per-tenant audit, configuration isolation, master-data isolation.

### 4.2 Options

| Option | Description |
|---|---|
| A. Shared database, tenant_id on every row, row-level security | All tenants share one database and schema. Every table has a tenant key. The database engine filters rows by a tenant value set per connection or per transaction. |
| B. Database per tenant | Each tenant has its own database (or its own database server). A catalogue maps a tenant to its database. |
| C. Hybrid (pool and silo) | The default is A for every tenant. A tenant moves to its own database (B) when it asks for it, when it is large, or when its regulation requires it. A routing layer chooses the database from the tenant id. The application code is the same in both modes. |

Variant of B, named so it is not mistaken for A: one schema per tenant inside one database server. Analyst view: it has the migration cost of B and the weak credential separation of A, so it is not recommended [U analyst].

### 4.3 Comparison on the required dimensions

Ratings are relative (good, medium, weak) and are analyst judgements [U analyst]. Cost is qualitative, no price is assumed.

| Dimension | A. Shared, tenant_id, RLS | B. Database per tenant | C. Hybrid (pool default, silo on demand) |
|---|---|---|---|
| Security | Medium. A bug or a bypass in one query layer can expose all tenants. Mitigated by the defences in 4.4. | Good. A bug in one connection reaches only that tenant. | Medium for pooled tenants, good for siloed tenants. |
| Isolation | Logical only. Same engine, same buffer cache, same credentials unless split further. | Strong. Separate data files and credentials. Separate engine process if a server per tenant. | Logical for pool, strong for silo. |
| Cost | Lowest per tenant. One database to run. | High at many small tenants (many databases, idle capacity). Low per tenant only when tenants are big. | Low for the long tail, higher for silos that pay for it. |
| Scale | Scales with one database. Large tenants and small tenants compete. One database has an upper bound. | Scales by adding databases. No single upper bound. Limit is the number of databases to operate. | Scales by moving heavy tenants out of the pool. |
| Administration | One database to administer. Per-tenant tasks need filters everywhere. | Per-tenant tasks are simple. Fleet tasks (every tenant) are many. | Both kinds of task exist. Needs a tenant catalogue and tooling from the start. |
| Backup and restore | Whole-database backup is simple. Restoring one tenant to a point in time is hard (restore elsewhere, extract, merge). | Per-tenant restore is simple. | Pool: as A. Silo: as B. Per-tenant export for pool tenants is built as a tool. |
| Migrations | One migration, one moment. A failed migration affects everyone. | N migrations. Slow, partial states, version skew between tenants, but a failure affects one tenant and can be staged by tenant ring. | Both. Expand-then-contract changes keep any tenant on either mode compatible. |
| Audit | One audit store with a tenant key. Easy to query across tenants (a risk for I7). | Audit per tenant database. Cross-tenant platform audit is a separate store. | Audit store per mode, with the tenant key always present. |
| Encryption | Storage encryption is shared. Per-tenant keys are possible at field or object level only. | Per-database keys are possible. | Per-tenant keys for secrets and sensitive fields in every mode (4.4 item 7). Per-database keys for silos. |
| Operations complexity | Lowest at the start. | Highest at fleet size (monitoring, patching, connection management). | Medium. The routing layer and the move procedure are the extra parts. |
| High availability | One failover domain for all tenants. An outage is an outage for everyone. | Failure domains are per tenant or per group. | Pool shares a failure domain. Silos have their own. |

### 4.4 A row filter is not full isolation

Row-level security (RLS, a database feature that filters rows by a policy tied to a session value) protects against some application bugs. It does not make tenants isolated by itself. These are the gaps and the defence for each in the recommended design.

| # | Gap | Why it matters | Defence in the recommended design |
|---|---|---|---|
| 1 | Authorization is above the database. | RLS answers "which tenant", not "which store, which role, which permission". A user of tenant A with the wrong role still sees too much inside tenant A. | RBAC evaluated in the application layer from the token, per tenant, store and terminal scope (section 8.2). RLS is a second wall, not the only one. |
| 2 | Connection pooling. | With a pooled connection, the tenant value of the previous request can remain set on the connection. A missed reset shows tenant A's rows to tenant B. Transaction-level pooling and per-session settings interact badly [U analyst]. | The tenant value is set per transaction (never per session) by one data-access module that every query goes through. A test sets a wrong value and checks that nothing is returned. Pool design is a proof-of-concept item (section 4.6). |
| 3 | Credential separation. | One application credential with access to all rows means a stolen credential reads all tenants. | Per-service database roles with least privilege, no table owner or superuser role in application code, a separate role for migrations, and a separate role for support access that is only issued through a K6 grant. Per-tenant database credentials exist only in silo mode. |
| 4 | Privileged roles bypass RLS. | Table owners and superusers skip policies by default in engines that have RLS [U analyst]. | The application never connects as the owner. Migrations run as a different role. Policies are forced for the application role. A test connects as the application role and tries a cross-tenant read. |
| 5 | Shared caches and shared plans. | Side channels through caches or error messages. | No cross-tenant cache keys without a tenant prefix. Error messages never echo data from another row. |
| 6 | Shared encryption keys. | One key leak reads all tenants. | Per-tenant data keys wrapped by a master key in the key service, for fiscal secrets and for sensitive fields. Fiscal material is encrypted with a key per legal entity (requirement I3). |
| 7 | Noisy neighbour. | One tenant's sync storm slows others. | Per-tenant rate limits and quotas at the API layer, queue-based ingestion, and the silo option for heavy tenants (I5). |
| 8 | Reporting and exports. | Cross-tenant queries by mistake. | Reports run through the same data-access module with the tenant value required. No report accepts a missing tenant. |
| 9 | Operator access. | Vendor staff reading customer data. | Support access only through K6 grants, time-boxed, approved by a second person and written to the tenant-visible audit (I4, A9 of Deliverable 2). |
| 10 | Backups mix tenants. | Restoring one tenant overwrites another. | Pool tenants are restored into a scratch database and merged by a tool. Silo tenants restore alone. |

### 4.5 PostgreSQL versus MySQL (consequence for RLS)

| Aspect | PostgreSQL | MySQL | Consequence |
|---|---|---|---|
| Row-level security | The engine has native row-level policies [U analyst]. | No native row-level policies. Emulation is possible with views and definer procedures, with more moving parts and weaker guarantees [U analyst]. | With MySQL, option A has only application-level enforcement. That is a smaller defence in depth. The recommendation would shift towards B or C with more silos. |
| Team skill | Accepted by the team (Q4). | Accepted by the team and used by the existing estate (`architecture.md`). | Skill is not a deciding factor. |
| Serverless connections | Many short-lived functions open many connections. A connection proxy or a data API is needed in both engines [U analyst]. | Same. | A proxy is needed in both. Session-level settings reduce pooling efficiency in either engine [U analyst]. |
| JSON and extension features | Strong JSON support and indexing options [U analyst]. | Adequate JSON support [U analyst]. | Configurable extra attributes (brief, Deliverable 4) fit either. Not deciding. |
| Locking and atomic counters | Atomic counter updates and row locks are available [U analyst]. | Same. | Fiscal counters (section 7.4) work in either. |

Recommendation for the cloud databases: PostgreSQL, because it makes A and C viable with an engine-level second wall. The choice stays reversible: all tenant filtering goes through one data-access module, so the engine is a detail of the adapter, but the RLS wall would be lost on MySQL.

Challenge to the brief: the brief frames A, B, C as a security choice. The deciding factors are the number of tenants (Q8, open), the heaviest tenant, and the restore requirement. For a long tail of small retail tenants a pure B is wasteful and for a few large regulated tenants a pure A is not enough, which is the case for C.

### 4.6 Recommendation (ADR-001, proposed)

Option C, started as pooled (A) for every tenant, with these parts present from the first release and not left for later:

1. Tenant key on every row and every message, always from the token, never from the request body.
2. One data-access module with the transaction-level tenant setting, the least-privilege roles of 4.4, and the cross-tenant tests in the pipeline.
3. PostgreSQL with forced row-level policies as the second wall.
4. A tenant catalogue in the platform admin unit holding the data location of each tenant (pool or silo, region), read by the routing layer. Initially every tenant points to the pool.
5. Per-tenant keys for fiscal secrets and for sensitive fields.
6. A tested procedure to move one tenant out of the pool into its own database and a tested per-tenant export. The move is rehearsed in staging once. Silo infrastructure is not built before a tenant needs it (YAGNI).
7. Edge isolation: one database per branch server and one per terminal, with credentials scoped to one store or terminal.

Pros: lowest cost for the long tail, an exit for heavy or regulated tenants, one code path. Cons: two operating modes to test, a routing layer, and a tenant move procedure to maintain. Cost: low to medium at the start, higher only for tenants that pay for silos.

What would change the recommendation:

- Q8 shows few, large tenants: start with B for them and keep the pool for small ones.
- Q12 shows a residency or regulatory rule that forces separation: B for the affected tenants.
- A proof of concept shows that the connection pool cannot keep the tenant value safe with the chosen proxy: move more tenants to silos or change the proxy.
- MySQL is chosen for operational reasons: the RLS wall is lost, and B or C weighs more.

The master and POS units share the same approach but not the same database. The admin unit holds the tenant catalogue and holds no tenant business data.

#### Amendment (2026-12-10, change `tenant-provisioning-automation`): database per customer

The business decided that every customer has its own database, so the default of this ADR changes from pooled (A) to
silo (B), with the rest of the recommendation kept. What changes and what does not:

- **Decision.** Each customer has a database `t_<alias>` on an instance chosen by configuration (a catalogue of
  instances, so small customers can share an instance and a large one can have its own). Inside it, one schema per
  service, `<alias>_tenantadmin` and `<alias>_maestra`, each with its own roles (`migrator`, `app` and the roles its
  changelog grants to). Roles never cross: a role of one service has no privilege on the schema of the other, and a
  role of one customer cannot connect to the database of another.
- **Kept.** Tenant key on every row and every message, forced row-level policies and least-privilege roles (items 1 to 3
  and 5 of the list above): they are the second wall inside each database, so a connection bug still cannot cross
  tenants, and the code of the services does not change. The admin unit keeps the tenant catalogue (item 4), which now
  records the instance, the database and the schemas of each customer; the credentials stay out of it, in SSM.
- **Replaced.** Item 6 (a rehearsed move out of the pool) becomes the normal case: moving a customer is copying its
  database and changing the `host` parameter of its connection, with no change to code or stacks. "Silo infrastructure is
  not built before a tenant needs it" no longer holds: the platform builds a customer's database, two stacks (the tenant
  admin and Maestra), a DNS zone `<alias>.nexia.cl` and its certificates when the customer is activated (provisioning
  run, see `aws-deployment-and-liquibase.md` section 8).
- **Consequences.** Cost grows with the number of customers (database, stacks, zone, certificates, key) and the long tail
  is no longer the cheapest case; every release must reach every customer database, so a migration is a run with one
  result per customer and unit; a changelog cannot name roles or schemas literally, because role names are global to an
  instance (design D10); each service reads its connection from SSM at start. Noisy-neighbour control and per-tenant
  restore (I5, I6) get simpler; operating many databases gets harder.
- **Not decided here.** Encrypting data with the per-customer key (the key is created, its use is out of scope), a
  customer-facing site on the apex of the zone, and the units `pos` and `mfl`, whose names stay reserved.

### 4.7 Tenant routing (diagram)

```mermaid
flowchart LR
    req["Request with token (tenant, scopes)"] --> gw["API layer: authenticate, authorise, rate limit per tenant"]
    gw --> dam["Data-access module: tenant value set per transaction"]
    dam --> cat["Tenant catalogue (location of each tenant)"]
    cat -->|"pooled tenant"| pool[("Pooled database, forced row-level policies")]
    cat -->|"silo tenant"| silo[("Dedicated database")]
    dam --> kms["Key service: per-tenant data keys"]
    pool --> aud["Audit store (tenant key)"]
    silo --> aud
```

---

## 5. Topology: terminal to cloud, or terminal to branch server

### 5.1 The two scenarios

| Scenario | Description |
|---|---|
| A. Terminal to cloud | The terminal syncs and signs against the cloud. No store server. |
| B. Terminal to branch server | The terminal talks to a branch server on the local network. The server runs the local MFL, relays sync, and talks to the cloud. The cloud MFL is the fallback. |

```mermaid
flowchart LR
    subgraph SA["Scenario A, store without server"]
        ta["Terminals"] -->|"Internet"| ca["Cloud: sync service and cloud MFL"]
    end
    subgraph SB["Scenario B, store with server"]
        tb["Terminals"] -->|"local network"| bs["Branch server: local MFL and sync relay"]
        bs -->|"Internet, asynchronous"| cb["Cloud: sync service, central outbox"]
        tb -.->|"fallback when the server is down"| cm["Cloud MFL"]
    end
```

### 5.2 Comparison

| Dimension | A. Terminal to cloud | B. Terminal to branch server |
|---|---|---|
| Availability | The lane sells offline on its local replica, but cannot sign or get a fiscal number during an outage (no instance reachable, section 7.8: no document is issued and the sale is blocked). | Selling and signing continue during an internet outage. The server is a signing single point of failure inside the store, reduced by the cloud fallback and the hot standby (D7). |
| Latency | Internet round trip on every signature. Cloud cold starts count. | Local network round trip. Predictable. |
| Complexity | Lowest. One tier. | Higher. Two tiers, a server fleet, versions to keep compatible. |
| Security | No fiscal key in the store. Larger blast radius if the cloud is breached, smaller surface in the store. | Keys in each store (up to one primary and one standby per store). Mitigated by the baseline of section 9.7. |
| Operations | No field hardware. | Hardware to install, patch, monitor and replace. Field support. |
| Cost | Lowest. | Medium to high (hardware, field support, update tooling). |
| Medium connectivity (Q3 example) | Weak. Every outage stops signing. | Fits. |

Recommendation (ADR-009, proposed): both are supported by one product, selected by a per-store setting. Scenario B with the local signing module is the standard for stores that can host a server. Scenario A is for stores with reliable connectivity that accept the contingency policy of section 7.8. This restates T1 and T2 of Deliverable 2 section 3.4 in technical terms. The host-terminal alternative (T3) is not supported as a standard.

What would change the recommendation: a measurement of connectivity (A for reliable stores), a failed hardware proof of concept (D10), or a tax-authority finding that local signing is not allowed (OQ-2), which would reduce the branch server to a sync relay.

Challenge to the brief: the brief asks to compare A and B as alternatives. They are not alternatives for the code. A store switches between them without changing the terminal logic, because the terminal talks to one sync contract and one signing API and the server side is either the branch server or the cloud.

### 5.3 One domain library with no IO (T4)

The same business rules run in three places: the terminal, the branch server, and the cloud. To avoid three implementations, they live in one library written in TypeScript with no input or output. The library receives data and returns decisions. Everything that touches the outside world is behind a port that an adapter implements per runtime.

```mermaid
flowchart TB
    subgraph DOM["Domain library (pure, no IO, same package everywhere)"]
        d1["Price quote evaluation on a published rule snapshot"]
        d2["Unit of measure conversion and base-unit quantities"]
        d3["Tax and rounding by country profile"]
        d4["Sale state machine and totals"]
        d5["Idempotency key rules and sale sequence rules"]
        d6["Fiscal range arithmetic: leases, balances, gaps"]
        d7["Permission evaluation from a role snapshot"]
        d8["Conflict and dedupe rules for sync records"]
    end
    subgraph PORTS["Ports (interfaces)"]
        p1["Storage"]
        p2["Clock"]
        p3["Identifier generator"]
        p4["Transport"]
        p5["Signer"]
        p6["Devices"]
        p7["Secret and key access"]
    end
    subgraph ADAPT["Adapters (one per runtime)"]
        a1["Terminal: local database, device drivers, LAN or Internet client"]
        a2["Branch server: local database, local signer, LAN server"]
        a3["Cloud: pooled database, queue, key service, serverless handlers"]
    end
    DOM --> PORTS
    PORTS --> a1
    PORTS --> a2
    PORTS --> a3
```

Rules:

1. The library has no dependency on a database, a network, a clock, a file system or a device. Time, randomness and identifiers come in through ports, so tests are deterministic.
2. Money and quantities never use binary floating point. Amounts are held in the minor units of the country profile and quantities in decimal with the scale of the unit of measure. The exact representation is a Deliverable 4 item (section 14).
3. Country rules (rounding point, tax display, document set) are data from the country profile, not branches in the library (X4).
4. A shared conformance test suite (fixed input and expected output vectors) runs in every runtime pipeline. A change to the library that alters a vector is a breaking change and is versioned.
5. The terminal can sell with only the library, the local database and the replica. This is what makes "each terminal runs independent and offline" true.
6. The library is published as a versioned package. Terminals, branch servers and cloud functions can run different versions during a rollout, so the protocol and the vectors keep an N-1 compatibility rule (section 9.3).
7. The signing logic is not in this library. It lives in a separate signing library (section 7.2) because it carries key material and a different release policy.

Alternative considered: separate implementations per runtime (a Java service in the cloud, native code on Android). Rejected: three copies of pricing and rounding drift apart, and a price mismatch is a financial risk (R4 of Deliverable 2).

What would change the recommendation: a runtime that cannot run TypeScript, such as a native-only Android requirement for a payment or printer certification. The library would then be wrapped, not rewritten, as long as the runtime can embed a JavaScript engine [U analyst].

---
## 6. Offline-first and sync (ADR-003)

### 6.1 What must be local

| Where | Held locally | Not held |
|---|---|---|
| Terminal | Catalogue replica for the tenant data it needs (products, variants, presentations, units, barcodes with types and scale patterns), price snapshot for its store with versions and effective dates, tax and rounding configuration of the country profile, resolved configuration snapshot with version, permission snapshot and protected credential verifiers of users allowed on this terminal, device credential, local sales, tills and journal, sale sequence counter, upload queue, receipt templates, event log | Costs (C6), other stores' data, any fiscal key or numbering authorization, other tenants |
| Branch server | The store's replica (same as the terminal plus the store's sales and documents for the last retention period), terminal credentials, the local MFL state (counters, leases, outbox, journal copies, audit chain), the upload queue to the cloud | Other stores' data, other tenants, costs |
| Cloud | System of record for sales, fiscal documents, audit, registry. Master unit holds catalogue and costs. | Not applicable |

Local replica contents are a copy. The catalogue and price data are owned by the product master unit (C1).

### 6.2 Local store per terminal

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| L1. SQLite file (embedded, transactional) | One database file per terminal with write-ahead logging and encryption at rest. | Proven transactions and crash safety [U analyst]. Works in a desktop shell and on Android. Same engine on terminal and, optionally, branch server. Queries over the replica (barcode lookup, search) are fast. | Needs a native binding per shell. Encryption needs a build with that feature [U analyst]. | Low | Recommended |
| L2. Browser storage (IndexedDB) | Storage inside the web view. | No native binding. | Weaker durability and eviction rules, quota limits, harder encryption [U analyst]. Not suitable for a fiscal journal. | Low | Rejected for the journal. Acceptable only for non-critical caches. |
| L3. Embedded key-value store | A key-value file store. | Simple. | Weak queries over catalogue and price data. Transactions across records are limited [U analyst]. | Low | Rejected |
| L4. Client-server database on the terminal | A local database daemon. | Rich features. | Heavy operations on every lane. | High | Rejected |

Recommendation: L1. The Capacitor and Ionic ecosystem has SQLite plugins and a desktop shell can bind it natively [U analyst] (spike in section 10.2). The same logical stores are used on every terminal type:

| Logical store | Contents | Rule |
|---|---|---|
| Replica | Catalogue, prices, configuration, permissions | Written only by the sync adapter. Read by the checkout. |
| Sales | Draft and completed sales | A completed sale is immutable. A correction is a new record that references it. |
| Journal | Signing requests and responses, with the idempotency key | Written before sending and before printing (docx 5.3). Append-only. |
| Till | Open, float, cash in and out, close | Single writer: this terminal. |
| Event log | Append-only domain events and audit records, hash-chained for fiscal events | Uploaded and never edited. |
| Upload queue | What is waiting to go up, its state, attempts and next retry time | Entries are deleted only after a confirmed acknowledgement plus the retention period. |

What would change the recommendation: a shell that cannot bind SQLite with encryption (a spike item, PoC-8), in which case an encrypted embedded store with the same transactional guarantees is used behind the same port.

The terminal database is encrypted at rest with a key held in the operating-system key store of the device where one exists [U analyst]. The local credential verifiers follow section 8.4.

### 6.3 Idempotency key and sale identity

The key of a sale is the tuple of three parts: terminal id, a monotonic sale sequence, and a UUID. This is the key required by `architecture.md` risk 3 and by the brief.

| Part | Rule | Reason |
|---|---|---|
| Terminal id | Issued when the terminal is created in the terminal registry of the customer console unit. Never reused. A re-installed or moved terminal gets a new id (section 2.2 of Deliverable 2). | Keys of two devices never collide. |
| Monotonic sequence | A counter per terminal, incremented inside the same local transaction that creates the sale record, persisted before the sale is shown as started. It never goes back and has no reuse. A cancelled sale keeps its number. | Gaps are detectable at the server and a restored terminal is detectable. |
| UUID | Generated when the sale is created. Immutable. | Distinguishes a genuine duplicate from a collision caused by a restored or cloned terminal. |

Server-side acceptance rule (cloud sync service and branch server relay):

| Case | Server action |
|---|---|
| The key is new | Accept, store, answer accepted. |
| The same terminal id and sequence arrive with the same UUID | Answer already-known. Do nothing else. |
| The same terminal id and sequence arrive with a different UUID | Reject, raise a high-severity alert. This means a cloned, restored or tampered terminal. |
| The same UUID arrives with a different terminal id or sequence | Reject, raise an alert. This is a software defect or tampering. |
| A sequence number is missing between two accepted ones | Accept what arrived. Record a gap. Ask the terminal to confirm that the number was a cancelled draft or is still pending. |

The server keeps a high-water mark per terminal. At each connection the terminal asks for it. If its local counter is lower than the server's mark (a restore from an old backup), the terminal sets its counter above the mark, and the event is logged. This is the crash-recovery rule for the counter.

### 6.4 Downstream sync: master data and configuration

```mermaid
flowchart LR
    pm["Product master unit: change feed and snapshots"] -->|"pull with version cursor"| bs["Branch server: store replica"]
    bs -->|"pull with cursor, over LAN"| tm["Terminal: local replica"]
    pm -.->|"store without server: pull directly"| tm
    adm["Configuration (POS unit), admin unit events and store and terminal events"] --> cs["POS cloud sync service: configuration and operator directory"]
    cs -->|"configuration pull"| bs
    cs -.->|"store without server"| tm
    pm -->|"latest-seq query"| gw["POS hint gateway"]
    gw -.->|"hint with the new seq only, over the socket the branch server opened"| bs
    bs -.->|"hint over LAN"| tm
```

| Step | Rule |
|---|---|
| Initial load | A new terminal pulls a full snapshot of its store scope with a version, then switches to deltas. The terminal is not ready to sell until snapshot, configuration and credential are present (Deliverable 2 section 9.8). |
| Incremental | The terminal stores a cursor per data class (catalogue, prices, configuration, permissions, revocations). It asks for changes after the cursor. It advances the cursor only after the page is applied in one local transaction. |
| Order | Within a data class, versions are applied in order. Across classes there is no order. A price rule that references a presentation the terminal has not received yet is held until the presentation arrives. |
| Effective dates | A record applies at its effective-from time even if it arrived earlier. The terminal keeps the previous version until then. |
| Deactivation | Records are deactivated, not removed. Terminals keep old records to resolve returns and reprints (C4). |
| Pull, not push | Data always travels by pull. The terminal and the branch server pull on a short interval and also pull after a hint. The hint carries only the new sequence number, never data. This keeps the terminal behind firewalls with no inbound connection. |
| Hint channel (MVP, round 5) | The branch server opens an outbound socket to the cloud and keeps it, so the store needs no inbound port. The cloud sends the hint down that socket. The branch server forwards the hint to its terminals over the local network. A store without a branch server has its terminals open the socket themselves. The hint is not needed for correctness, because a missed hint is found by the next poll. It is needed for the 20 second price target (section 6.12). |
| Poll fallback | When the socket is down a node polls. The poll interval is derived from the 20 second target and not chosen freely (section 6.12). |
| Version report | Each terminal reports the versions it uses at every heartbeat (contract K9, section 3.4). The cloud lists stores and terminals behind the current version (Deliverable 2 section 9.7). |
| Branch server as relay | The branch server pulls the store scope once and serves its terminals. It never changes records and never re-signs a page. |
| Downstream hop (round 7) | The terminal and the branch server pull the catalogue and price feed (K4) directly from the product master with the device access token. The earlier cloud sync service hop is dropped for downstream catalogue data because it would use part of the 20 second budget and add nothing. The POS cloud sync service stays on the upstream path (sales) and for configuration and the operator directory. |
| Integrity | Every page has a hash. A bad page is dropped and retried. |

### 6.5 Upstream sync: sales, journal, till, audit

```mermaid
sequenceDiagram
    autonumber
    participant T as Terminal
    participant Q as Terminal upload queue
    participant B as Branch server
    participant C as Cloud sync service
    participant R as Cloud sale registry

    T->>Q: Completed sale written with key (terminal, sequence, UUID)
    T->>B: Upload batch in sequence order
    B->>B: Check key, store, write to upload queue to the cloud
    B-->>T: Ack per key: accepted or already-known (branch-acknowledged)
    B->>C: Relay batch with the same keys and the same bodies
    C->>R: Check key, store sale, write signing link if a document exists
    R-->>C: Result per key
    C-->>B: Ack per key (cloud-acknowledged)
    T->>B: Status query for the keys held at branch-acknowledged (route queryUploadStatus)
    B-->>T: Level per key (cloud-acknowledged when the cloud has answered)
    T->>T: Mark cloud-acknowledged. Retain per retention rule, then purge
```

Rules:

1. The upload unit is the completed sale as one immutable record, plus till events, signing journal records and audit events. Intermediate edits of a draft are local only.
2. Order: in sequence order per terminal. A transient failure of the transport stops the head of the queue and retries it. A permanent rejection of one record (for example a validation failure) moves it to a quarantine list with a reason, visible to the supervisor, and the queue continues. A record is never dropped silently.
3. The branch server relays keys and bodies unchanged. It never creates a new key. This keeps the idempotency check valid at every hop.
4. Acknowledgements are durable before they are sent. A terminal marks a record as acknowledged only after the ack arrives. Two levels are shown: branch-acknowledged (safe in the store) and cloud-acknowledged (safe in the system of record).
5. Retry: exponential backoff with random jitter, a cap on the interval, and a reset after success. Retries use the same key. A retry after an ambiguous failure is safe because of the acceptance rule of section 6.3.
6. Batches are bounded by count and by size. The server answers per record, so a partial success is not lost.
7. The terminal keeps a completed sale until it is cloud-acknowledged, and then for a configurable retention window so a support case can be investigated.

### 6.6 Conflicts

Most data in this platform has a single writer, so conflicts are avoided by ownership and not resolved by merging. Conflict-free replicated data types are not needed and are not recommended: they add cost and give no benefit for single-writer data [U analyst].

| Data class | Single writer | Conflict case | Strategy |
|---|---|---|---|
| Catalogue, prices, costs | Product master unit | None. Terminals are read-only. | Higher version wins. |
| Configuration, permissions, revocations | POS unit (registry) or admin unit | None for terminals. Two administrators editing the same setting at once. | Optimistic version check on the edit. The later saver is told to reload. |
| Sales, journal, event log | The terminal that created the record | None. Records are immutable. | Dedupe by key. |
| Till state | The terminal | None while the till is local to the terminal. | Single writer. |
| Suspended sale shared across terminals (store-wide recall) | The terminal that suspended it | Two terminals recall the same sale while disconnected from each other. | A recall takes a claim on the branch server. A terminal that cannot reach the server may recall only sales it suspended itself. A claim collision is resolved by the first claim and the second terminal is told. |
| Customer data typed at checkout (identification for an invoice) | The terminal that typed it | Same customer typed differently on two terminals. | Keep both records, link by the tax identifier, last-write wins for display fields, audit both. |
| Returns across terminals | The terminal that records the return | Two terminals return the same line offline. | The return stores a reference to the original sale. The branch server checks the cumulative returned quantity when reachable. Offline across terminals, the check happens at sync and a breach is flagged for supervisor review. Amount limits per return bound the loss. |
| Fiscal numbers | The signing instance that holds the lease | Two instances assign the same number. | Excluded by exclusive leases (section 7.4). |
| Stock (future) | Future inventory module | Not in the MVP. | Sale events carry base-unit quantities (C5) for a future consumer. |

Challenge to the brief: the brief asks for conflict resolution as a general mechanism. The better solution is to remove conflicts by design: single writers, immutable sales and exclusive number ranges. Resolution logic is then needed only in the few cases of the table above.

### 6.7 Event log and journal

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| E1. Full event sourcing | Every state is derived by replaying events. | Complete history and replay. | Heavy for a small team. Schema evolution of events is hard. Reads need projections. | High | Rejected for the MVP |
| E2. State tables plus append-only journal and event log (proposed) | Normal tables hold current state. A journal records signing requests and responses. An event log records domain events and audit. Completed sales are immutable records. | Simple reads. History for audit and recovery. The journal is a fiscal and recovery aid. | Two representations to keep consistent. Written in the same transaction to avoid drift. | Medium | Recommended |
| E3. State only | No journal or log. | Simplest. | No recovery of in-doubt signing, no audit chain. Not acceptable (D2). | Low | Rejected |

Recommendation: E2. Journal and event log entries are written in the same local transaction as the state change they describe. Fiscal events are hash-chained (each entry carries the hash of the previous one) so tampering is detectable and the chain is copied to the cloud (Deliverable 2 section 10.3).

What would change the recommendation: a need for full replay for a future module (inventory by event sourcing), in which case the sale events of C7 are already the right input.

### 6.8 Crash recovery

| Failure | Recovery |
|---|---|
| App or machine stops during a sale | The draft is written after each line. At restart the app offers to recover the drafts. |
| Stop between "request written" and "response received" | The journal shows a request without a response. At restart the app queries the signing instance by key (operation "consult document") before any new request. |
| Stop after the response and before printing | The journal has the response. The app reprints from it. Reprint never signs again. |
| Stop during an upload | The batch is repeated with the same keys. The server answers already-known for those it has. |
| Local database corruption | The terminal is re-enrolled as a new device. The replica is rebuilt from sync. Sales not yet acknowledged are at risk, which is why completed sales go to the branch server as soon as it is reachable, before the cloud. If the loss happens with no server and no connection, the signed documents held by the signing instance and the outbox still contain the sale content (lines, totals) but not tender details. Tender data is lost, and the supervisor's till reconciliation shows the gap. |
| Branch server loses its database | Restore from backup, rebuild counters by the rule in section 7.6, relearn terminal keys from the terminals' journals (Deliverable 2 section 9.4). |
| Terminal clock jumps | The event is flagged. Documents use the time from the signing instance. |
| Counter rollback after a restore | See 6.3: the terminal sets its counter above the server mark. |

### 6.9 Disconnect detection

| Topic | Design |
|---|---|
| What counts as connected | An authenticated reply from the target, not a link-up signal. A captive portal or a router with no upstream looks like a connection but gives no authenticated reply. |
| Probes | A light heartbeat to the branch server and, separately, to the cloud. The heartbeat is the K9 message of section 3.4. It travels on the outbound socket, with plain HTTP as the fallback, and carries versions in use, queue depth and age, the signing level and the connectivity state. A heartbeat is never buffered while offline, because an old status is not a status. |
| Cloud-side derivation | Online or offline of a node is derived by the receiver from a missing heartbeat for N seconds, with hysteresis. A node never reports itself offline. Who can report each state is in Deliverable 2 section 9.1. |
| Hysteresis | A state change needs several consecutive failures or successes, so flapping links do not toggle the display. The count and interval are configuration. |
| States | The six connectivity states S0 to S5 of Deliverable 2 section 9.1. Real failures of a signing request also move the state, without waiting for the next heartbeat. |
| Indicator | The cashier sees connected, synced-pending count, in-doubt count and the signing level (N0, N1). The supervisor sees the list. |
| Limits | Maximum offline duration, maximum pending documents and maximum amount per pending sale apply (Deliverable 2 section 4.3). |

### 6.10 Duplicate-sale prevention (explicit)

| # | Layer | Mechanism | What it stops |
|---|---|---|---|
| L1 | User interface | The confirm action disables itself and the app writes the sale state before any call. | Double press and double tap. |
| L2 | Local transaction | The sale sequence and the sale record are created in one transaction. A completed sale cannot be completed again (state machine of the domain library). | Local double completion after a restart. |
| L3 | Signing request | The signing request key is derived from the sale key. The same key returns the same document and number. | A resent request creating a second number on the same instance. |
| L4 | Branch ingestion | Unique key per sale at the branch. | A replayed batch between terminal and branch. |
| L5 | Cloud ingestion | Unique key per sale at the cloud, with the UUID check of section 6.3. | A replayed batch between branch and cloud, a restored terminal. |
| L6 | Sale registry across signing instances | The cloud keeps a registry of sale keys that have a signed document and which instance signed them (section 7.6). | The same sale signed by two different instances after a failover (OQ-5). |
| L7 | Document-level duplicate detection | The bridge answers a duplicate fiscal number claimed by a different correlation identifier [bridge spec lines 74, 474]. | The same fiscal number used twice. It does not detect one sale with two different numbers. |
| L8 | Reconciliation | Daily and at till close, sales compared with documents (Deliverable 2 section 9.9). | Anything that slipped through, found late. |

### 6.11 Options: sync model

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| S1. Pull deltas down, acknowledged batch upload (proposed) | As in sections 6.4 and 6.5. | Simple, resumable, works behind firewalls, one contract for cloud and branch. | Latency of the poll interval for changes, mitigated by a hint. | Medium | Recommended |
| S2. Persistent push channel (socket) both ways | A long connection. | Low latency. | Connection management at scale, harder in serverless, no benefit for sales upload. | Medium to high | Hint and heartbeat channel only, in the MVP (round 5). Data stays on pull. |
| S3. Database-level replication to the terminal | Replicate tables. | Less code. | Couples schemas, exposes data not meant for the lane, breaks tenant scoping, no idempotency semantics. | Medium | Rejected |
| S4. Third-party sync product | A packaged offline-sync service. | Faster start. | Lock-in, unclear fit with fiscal journal and exclusive ranges. Not assessed [U]. | Unknown | Not assessed |

Recommendation: S1 for data, plus the hint channel of S2, which is in the MVP since round 5. The latency requirement for price changes that a poll interval alone could not meet has arrived: it is the 20 second target (section 6.12). What would change it: a product that demonstrably fits the idempotency and range rules (S4), or a measured result of the hint channel that misses the target.

### 6.12 Price propagation latency requirement (round 5)

Requirement PP-1 (decided 2026-12-03, reading to confirm in OQ-23): a price saved in the master is visible at every terminal in the measurement population within 20 seconds.

| Aspect | Definition |
|---|---|
| Start (t0) | The commit time of the price version in the master. It is the `committed_at` of the feed entry whose `seq` equals the `row_version` of the price version. The master must answer it for a given `seq` (section 3.4, latest-seq query). |
| Stop (t1) | The time the terminal commits the local transaction that applies the page containing that `seq`, which is also when its cursor advances. The terminal reports it as the time the cursor was applied, in its heartbeat, together with its clock offset. A node sends a heartbeat at once when its cursor changes, so the dashboard learns t1 without waiting for the next interval. |
| Lag | t1 minus t0, with t1 corrected by the clock offset. A sample whose offset is unknown or above a limit is not used and is counted as unmeasurable. The limit is a proposal [U] to be set in the Phase 2 spike. |
| Population | Terminals that the fleet read model derives as online at t0 and that stay online until t1. Terminals in states S2 and S4 are included and use the poll fallback if they have no socket. |
| Excluded | Offline terminals (they catch up on reconnection with the normal cursor rules), terminals that are not enrolled, terminals of a store for which the change is not in scope, and samples with an unusable clock offset. Excluded counts are reported by reason, never dropped silently. |
| Not measured | The effective-from time. A price takes effect at its effective-from time, whatever the propagation time. |
| Report | Per price version: terminals in the population, how many met 20 seconds, p50, p95 and maximum lag, and the excluded counts by reason. |
| Acceptance | In the Phase 2 reference test (one store with a branch server and 6 terminals, and one store with no server) every terminal in the population meets 20 seconds. The percentile and the production objective are open (OQ-23). In Phase 1 only the measurement mechanics are tested, against simulated nodes (Deliverable 5 section 5.1). |

Budget split across the steps. The relative shares are a proposal [U] to be replaced by measurements of the Phase 2 spike. They add up to 100 percent and are shown in seconds for a 20 second target.

| Step | Share [U] | Seconds [U] |
|---|---|---|
| 1. Master commit until the hint source learns the new `seq` (post-commit notice or a poll of the cheap query) | 10 percent | 2 |
| 2. Cloud to branch server: the hint over the outbound socket | 10 percent | 2 |
| 3. Branch server pulls, verifies and applies the delta (cloud round trip) | 30 percent | 6 |
| 4. Branch server to terminal: the hint over the local network | 5 percent | 1 |
| 5. Terminal pulls from the branch server, verifies the hash and applies in one local transaction | 30 percent | 6 |
| 6. Margin for clock error, scheduling and one retry | 15 percent | 3 |

A store with no branch server has no steps 3 and 4. Their shares are redistributed in the Phase 2 spike, not here.

Poll fallback derived from the target. When the hint does not arrive, the worst case lag is the poll interval of each hop plus the time to pull and apply on that hop. For a terminal behind a branch server the rule is: the poll interval of the branch server, plus its pull and apply time, plus the poll interval of the terminal, plus its pull and apply time, plus the margin must not exceed 20 seconds. A configuration that breaks the rule is rejected. Example with the shares above: if both pull and apply times stay at their budget of 6 seconds, the two poll intervals together must stay within 5 seconds. If they are measured at 1 second each, the two intervals together may reach 15 seconds. A short interval has a cost in requests (illustration: 6 terminals polling the cloud every 2.5 seconds are 2.4 requests per second for one store with no server) and that cost is open in OQ-23.

---

## 7. Fiscal numbering and the Signing Module (ADR-004)

This section uses the term fiscal number generically and uses Chile profile terms (CAF, folio, SII, boleta) only where marked. The Mexico contrast is in 7.11.

### 7.1 Four separate processes (T5)

| # | Process | Owner component | State and data | Time | Failure modes |
|---|---|---|---|---|---|
| 1 | Numbering-authorization administration | Fiscal configuration service in the cloud | Authorization files (Chile profile: CAF) stored encrypted per legal entity, quantities, validity, annulments | Rare | Expiry, wrong quantity, key exposure, lost custody |
| 2 | Fiscal-number assignment | Signing instance, for its own lease. Fiscal configuration service issues the leases. | Sub-range per instance and document type, counter, balance | At each issuance and at replenishment | Duplicate numbers, gaps, exhaustion, a cloned instance |
| 3 | Document issuance and signing | Signing instance (local or cloud) | Signed document, stamp, journal, outbox row | At each sale needing a document | Signing error, clock error, expired certificate |
| 4 | Submission to the tax authority | Central outbox and the fiscal bridge | Envelope, track identifier, status | Asynchronous | Rejection, timeout, unknown outcome |

The existing bridge covers only processes 3 (document signing, stamping) and 4 (envelope signing, submission). It does not cover 1 or 2. Evidence from the bridge contract:

| Statement | Source |
|---|---|
| The bridge is stateless, holds no business state, opens no database connection. The platform keeps ownership of folio sequencing, CAF custody, document state, track identifiers and reconciliation. | [bridge spec lines 16-20] |
| The folio is "assigned by the caller". The bridge never derives, reserves or increments a folio, and refuses one outside the supplied CAF range. | [bridge spec lines 338-342] |
| The CAF XML is supplied per invocation, carries the folio-signing private key, is never logged, never stored and never echoed. | [bridge spec lines 367-373] |
| A duplicate fiscal number claimed under a different correlation identifier is answered DUPLICATE_FOLIO (409). A retry with the same correlation identifier resumes. | [bridge spec lines 72-75, 470-475] |
| The outcome of a submission can be unknown (SII_IN_DOUBT), and the bridge refuses to find out by sending again. A submission is attempted at most once per folio. | [bridge spec lines 128-133, 748-751] |
| Result notifications are delivered at least once and are idempotent on correlation identifier and track identifier. | [bridge spec lines 748-751] |
| Calls need an IAM principal and a usage-plan key. A terminal can never call the bridge directly. | [bridge spec lines 22-33] |
| The environment (certification or production) is required on every call that contacts the tax authority and has no default. | [bridge spec lines 137-143] |
| The signature profile (SHA-1 digest, RSA-SHA1, inclusive canonicalization) is fixed in the bridge and not configurable. | [bridge spec lines 745-755; bridge code `src/utils/signature-profile.ts` header] |

Consequences for the platform design:

1. The platform owns processes 1 and 2 entirely (fiscal configuration service plus signing instances).
2. The platform supplies the same stable correlation identifier on every retry of a dispatch (derived from legal entity, document type and number), otherwise the bridge answers DUPLICATE_FOLIO to the platform's own retry.
3. The central outbox handles SII_IN_DOUBT by a status query and a manual resolution queue and never by blind resend.
4. The platform chooses the environment explicitly per tenant legal entity. Platform staging is not the same thing as the fiscal certification environment (section 9.1).
5. Chile profile: the bridge's operation signDocument takes the numbering authorization file (CAF) in the payload. Branch servers cannot call the bridge. The signing code must therefore be reusable outside the bridge (section 7.2).

### 7.2 Signing Module (MFL) design

Terminology: the Signing Module is called MFL in the design document (Spanish: Módulo de Firma). Decisions D1 to D12 of the design document and `answers.md` are binding. This section turns them into technical form.

| Aspect | Design |
|---|---|
| Instances | One local instance on each branch server (primary), an optional hot standby per store, and one cloud serverless instance. All expose the same API (D6). |
| Unit and runtime (round 7) | The Signing Module is the unit `CC_SUIT_MFL`. The local instance runs as a Docker container with Node.js and Express on the branch server (not a Lambda). The cloud instance and every other cloud service use the Serverless Framework `^3.40.0`. The Express app and the Lambda handlers call the same core code, with no duplicated business logic. |
| Terminal side | The checkout app builds the document, writes the request and the key to the journal, calls the instance, writes the response, then prints. It has no key and no certificate (D1, D2). |
| API operations | Register a device or service with a one-time code. Sign a document (key required). Consult a document by key. Folio status (available, used, annulled, expiry). Reconcile journal. Submission status. No operation exports the certificate or any key. [docx 5.4] |
| Authentication | Mutual TLS with a device certificate on the local network. Scoped service credentials in the cloud. Each credential belongs to one tenant, one store and one terminal. The instance rejects requests outside that scope. |
| Library | One signing library (document build, stamp, signature profile) shared by the local and the cloud instance. Only transport and storage differ. It is separate from the domain library (section 5.3). |
| Origin of the library | The signing code exists today inside the bridge (stamp assembly, CAF parsing, signature profile) [bridge code `src/services/ted.service.ts`, `src/services/caf.service.ts`, `src/utils/signature-profile.ts`]. Decision (OQ-18, round 7): it is copied into `CC_SUIT_MFL` with test vectors and a parity script, and the bridge is not changed. The POS repository does not depend on it. A later job may make the bridge consume the extracted package. |
| Transaction | Taking the next fiscal number, writing the signed document, writing the journal copy and writing the outbox row happen in one database transaction on the instance (docx 5.11). A power cut may skip a number and never repeats one. |
| Cloud counter | The cloud instance takes numbers with one atomic database operation per number, because several function executions can sign at once. Contention is low at retail rates (section 1.3). |
| Local database | SQLite or PostgreSQL on the branch server (OQ-19). Decision criteria in 7.9. |
| Time | The instance refuses a signing time earlier than its last signature or far from the last trusted cloud time (docx 5.10). |
| Audit | A hash-chained audit entry per signature: number, type, document hash, terminal, time, result. Copied to the cloud. |
| Limits | Per credential: amount per document, rate per minute, formats accepted. A compromised lane cannot create unlimited fake documents (docx 5.10). |

What the signing instance cannot know: whether a request reflects a real sale. A compromised terminal can ask for valid documents with false content. The limits, the audit chain and the sale reconciliation are the controls (R9 of Deliverable 2).

### 7.3 Signing request flow (normal, local instance)

```mermaid
sequenceDiagram
    autonumber
    participant T as Terminal
    participant J as Terminal journal
    participant M as Local MFL
    participant D as Local MFL database
    participant C as Central outbox
    participant BR as Fiscal bridge
    participant TA as Tax authority

    T->>J: Write request with key derived from the sale key
    T->>M: Sign document request
    M->>M: Authenticate device, check scope and limits, check key not seen
    M->>D: One transaction: take next number, build and sign document, write journal copy, write outbox row
    D-->>M: Committed
    M-->>T: Signed document and number
    T->>J: Write response
    T-->>T: Print receipt
    M->>C: Outbox relay (asynchronous): signed document with sale key
    C->>C: Group documents, check sale-key duplicates, build and sign envelope
    C->>BR: Sign and dispatch envelope, stable correlation id
    BR->>TA: Submit
    TA-->>BR: Outcome later
    BR-->>C: Result notification, at least once
    C->>M: Status for the document, through the sync relay
```

### 7.4 Numbering authority and leases (alternative A or B of the brief, and decision)

The brief asks to choose between two alternatives: A, terminal requests numbers directly from a central service, and B, a local branch administrator server distributes them. Deliverable 2 section 9.3 recorded F-A to F-E and the decided option F-C. The technical elaboration:

| Alternative | Key on the terminal? | Outcome |
|---|---|---|
| Brief A: terminal requests from the central service | Yes, the terminal must sign locally with the numbering key | Rejected. 24 copies of the key in the example. A stolen lane is a key theft. Contradicts D1. |
| Brief B: branch server distributes ranges to terminals | Yes | Rejected for the same reason. |
| F-C: the instance is the authority and terminals request signatures | No | Recommended and decided (D1, D4). |

Challenge to the brief: the brief asks for per-terminal fiscal-number quantities (Chile profile term: folio). With one authority per instance, the unit of configuration is the instance (store or cloud) and the terminal holds no range. A terminal-level setting remains only as an alert threshold or a rate cap.

Lease model:

| Rule | Detail |
|---|---|
| Exclusivity | The fiscal configuration service gives each instance an exclusive sub-range per document type and legal entity. Sub-ranges of different instances never overlap. A promoted standby never continues the primary's counter: it uses its own sub-range. |
| Lease | A sub-range comes with an expiry. After expiry with no renewal, the instance stops signing (docx 5.10). The expiry is configurable. |
| Size | The lease size is configured per tenant and store (Deliverable 2 section 4.3). Rule of sizing: documents per day x days of offline allowance x a reserve factor. Example only (A-S3): a store with 6 terminals, 500 documents per terminal per day (illustrative), 3 days of allowance and a 20 percent reserve needs 10,800 numbers per document type used. |
| Replenishment | The instance asks for a new lease when its balance falls below a configurable threshold. If the cloud cannot be reached, the instance uses what it has and raises an alert at a second threshold. |
| Return | At expiry or decommission, the unused balance is reported. The fiscal configuration service decides what to annul (Chile profile: unused folios must be annulled [V S-SII-04]). |
| Source limits | The maximum quantity per authorization file and whether one authorization may be split across instances are not confirmed (OQ-3). Fallback if splitting is not allowed: one authorization per instance. |
| Validity | Chile profile: a six-month validity for authorizations from 2018-07-01 [V S-SII-14] and a warning about a 24-month "old CAF" message [V S-SII-12] are not reconciled [U]. The design treats validity as a field of the authorization with an alert at a configurable lead time. |
| Counter safety | The counter is committed before the response goes out (section 7.2). A restore never moves it back (section 7.6). |

```mermaid
stateDiagram-v2
    [*] --> Authorized: Authorization received and stored encrypted
    Authorized --> Leased: Sub-range leased to one instance
    Leased --> Leased: Numbers consumed in order
    Leased --> Replenished: Instance asks for more, new lease issued
    Replenished --> Leased
    Leased --> Expired: Lease expiry or decommission
    Leased --> Exhausted: All numbers consumed
    Expired --> Reconciled: Consumption and orphans reported
    Exhausted --> Reconciled
    Reconciled --> Annulment_pending: Unused numbers
    Annulment_pending --> Annulled: Annulment done with the authority
    Reconciled --> Closed: Nothing unused
    Annulled --> Closed
    Closed --> [*]
```

Per-number states: available, assigned (signed), submitted, accepted, rejected, skipped (gap), orphan (signed, no matching sale record), annulled.

Alerts (all thresholds configurable): low balance per instance and document type, authorization about to expire, unused balance at expiry, gap detected, orphan detected, lease close to expiry without renewal, duplicate-number rejection from the bridge, clock anomaly.

Recovery after loss of connectivity: the instance keeps signing with its remaining lease. When the link returns, it reports consumption, receives a new lease, and reconciles its journal with the terminals' journals. An instance that exhausted its lease while offline stops signing and the terminals go to the fallback, or the sale is blocked when none is reachable.

Audit: every issue, lease, renewal, expiry, annulment and key access is an audit event (A6 of Deliverable 2). Compliance with the tax authority's specification is a validation item: the design follows the facts opened (custody, annulment of unused numbers, validity) and flags the rest as unconfirmed (OQ-2, OQ-3).

### 7.5 Offline stamping risk (T6)

The risk (`architecture.md` Risk 1): stamping a document needs a private key tied to the numbering authorization, and the bridge signs with it per call. A lane offline from the cloud still needs a stamped document.

| Option | Where the key lives | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| O-1. Key on each terminal | 24 terminals (example) | Works with no server | Highest theft risk. Many places to revoke. | Medium | Rejected (D1) |
| O-2. Key on the branch server (local MFL) | One server, plus standby | Few controlled places. Sale continues offline from the cloud. | Server theft is the main risk. Needs hardware baseline. Needs the tax authority to accept local signing (OQ-2). | Medium to high | Recommended and decided (D1, D4) |
| O-3. Cloud signing only | Cloud | One place for keys. | Signing stops with the internet. | Low | Only for reliable-connectivity stores |
| O-4. Deferred document (provisional voucher, sign later) | None while offline | No key outside the cloud. | May not be acceptable at a checkout. Invoices and credit notes need an identified receiver and a signature. | Low | Rejected (round 7). No N2: with no instance reachable no document is issued and the sale is blocked. |

Recommendation: O-2 with the cloud instance and the hot standby as fallbacks (D7). There is no N2 (round 7): with no instance reachable no document is issued and the sale is blocked. This design is flagged unvalidated: whether the tax authority accepts local signing and local numbering with no connection, and by when documents must be submitted, has no source opened (OQ-2). Nothing in sections 7.3 to 7.9 should be implemented before OQ-2, OQ-3 and OQ-4 are answered by the authority or a provider, an accountant, and the customer.

What would change the recommendation: a ruling against local signing (move to O-3, cloud signing only, and the branch server becomes a sync relay), or a certificate issuer contract that forbids copies (OQ-6).

### 7.6 Failover and the in-doubt request (OQ-5)

OQ-5 answer: when a signing request is in doubt at failover, the terminal resends it. The analyst note of `answers.md` says that resending to a different instance can create a second fiscal number if the first instance had already signed, and that this must be mitigated by sale-level idempotency checked centrally and an annulment path.

#### 7.6.1 The hazard, in detail

The duplicate is not a duplicate number. Instances hold disjoint sub-ranges, so two instances can never assign the same number. The hazard is one sale with two legal documents carrying different numbers.

```mermaid
sequenceDiagram
    autonumber
    participant T as Terminal
    participant J as Terminal journal
    participant M1 as Primary instance (range A)
    participant M2 as Fallback instance (range B)
    participant C as Central outbox
    participant BR as Fiscal bridge

    T->>J: Request with key K
    T->>M1: Sign request K
    M1->>M1: Commit: number A-17, signed document, outbox row (key K)
    M1--xT: Response lost (network or crash after commit)
    T->>M1: Query by key K
    M1--xT: No answer within the bounded wait
    T->>J: Mark K in doubt
    T->>M2: Resend request K
    M2->>M2: Key K unknown here, assign number B-402, sign
    M2-->>T: Signed document B-402
    T->>J: Record response B-402, instance M2
    Note over M1,C: M1 recovers and relays the outbox row for K with number A-17
    M1->>C: Document A-17 with sale key K
    M2->>C: Document B-402 with sale key K
    C->>C: Two documents for one sale key K detected
    Note over C,BR: Without a check, both go to the bridge and both are accepted. The customer holds B-402, and A-17 is a second legal sale.
```

Cases at the moment of the lost response:

| Case | What the primary did | Result of the resend |
|---|---|---|
| a. Request never reached the primary | Nothing | Correct. One document. |
| b. Primary signed and committed, the response was lost | Number A-17 consumed and queued | Two documents for one sale. |
| c. Primary received it and crashed before commit | Nothing persisted | Correct. One document. |
| d. Primary is slow, not down | Will commit after the terminal has moved on | Two documents for one sale. |
| e. Standby is a lagging replica of the primary, promoted | Standby does not have A-17 | If the standby shared the primary's range, it could reuse A-17: a true duplicate number with different content. This is prevented by separate sub-ranges (7.4), so case e becomes two documents for one sale again. |

Where the existing controls look and do not see: the bridge detects a number claimed twice under different correlation identifiers (L7 in 6.10). A-17 and B-402 are different numbers, so the bridge accepts both. Only the platform can see that they share a sale key. If the platform did nothing, VAT-type revenue would be declared twice for one sale.

Whether a second document for one sale can be corrected, and how (a credit note against the extra document, annulment before submission, or something else), is a rule of the country profile. It is unconfirmed (OQ-5 in Deliverable 2 section 13.2, extended by OQ-17).

#### 7.6.2 Options

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| M-1. Resend, detect later, correct | The terminal resends to the fallback after a bounded wait. Reconciliation finds the pair and a person corrects. | Cashier is not blocked. Simple. | Every in-doubt case becomes a manual correction and possibly a second legal document. | Low to medium (correction effort) | Insufficient alone (this is D-1 of Deliverable 2) |
| M-2. Central sale registry checked before signing at the fallback | Each instance publishes "key K has number N" to a central registry before or just after commit. A fallback instance checks the registry before assigning a new number. If the key is known, it returns the existing document reference and the terminal retrieves the original through its signing record. | Closes most of the window when the primary reached the cloud. Cheap lookup. | The window remains when the primary is hard-down with an unpublished commit, or when the fallback cannot reach the registry (the cloud instance can, the hot standby may not). | Medium | Recommended as a layer |
| M-3. Synchronous replication of the key table to the standby | The standby sees every key the primary committed. | Closes the window for the standby. | Needs a link and has latency. Does not help the cloud fallback. Standby does not serve the primary's numbers. | Medium to high | Optional for stores with a standby |
| M-4. Fail closed on in-doubt | If the request is in doubt and the registry cannot be reached, the terminal does not resend and the sale is blocked until an instance answers or the fiscal administrator resolves it. | No second document. | The lane is blocked, the opposite of availability. | Medium (lost sales speed) | Option set per tenant, default off |
| M-5. Hold window before the envelope plus a reviewed annulment path | The central outbox holds the documents of a sale key for a short, configurable time before building the envelope, and detects pairs for the same key. | Catches the case that M-2 and M-3 miss, before the tax authority sees both. | Delays submission by the hold window. The legal acceptability of annulling a signed but never delivered and never submitted document is unconfirmed. | Medium | Recommended as a layer |
| M-6. Credit note after submission | If both documents were already submitted, issue a credit note against the extra one. | Works when nothing else did. | Two legal documents and a credit note exist for one sale. Legal and accounting effect unconfirmed. | Medium (correction effort) | Last resort |

#### 7.6.3 Recommendation (ADR-007, proposed)

Layered, with each layer cheap and none of them alone enough:

1. Sale-derived signing key: the signing request key is derived from the sale idempotency key (section 6.3). The key is carried to every instance and into every outbox row.
2. Bounded wait and query: before failing over, the terminal queries the primary by key within a configurable bounded time. The terminal then queries the standby by key (if present) before asking the cloud instance for a new number.
3. Central sale registry (M-2): every instance publishes the pair (key, number, instance) to the cloud registry in the same relay step that carries the outbox row, and as early as the link allows. The cloud instance and the standby check the registry before assigning a number. If the key is found, they answer with a reference to the existing document and the terminal fetches it from the instance that signed it, or from the central outbox, and prints it.
4. Unreachable registry: the fallback signs and marks the signature "unchecked in doubt". The default is availability (sell). A tenant can choose fail-closed (M-4).
5. Hold and pair detection (M-5): the central outbox holds documents of a sale key for the hold window, and any two documents with one sale key are stopped and sent to a fiscal-administrator queue with both documents and the proposed action.
6. Annulment path, two options for the fiscal administrator, depending on the country profile:
   - AN-1. The extra document was never delivered to the customer and never submitted: it is withdrawn before envelope signing and its number is marked as annulled in the numbering ledger, with an audit event that links both documents.
   - AN-2. The extra document was already submitted or delivered: issue a credit note referencing it (Chile profile term: nota de credito), linked to the sale.
7. Sticky failover and anti-flapping: once a terminal has failed over for a sale, later requests of the same terminal stay on the fallback until the primary has been healthy for a configurable time. This reduces back-and-forth splits.
8. Detection and metrics: count of in-doubt requests, of unchecked in-doubt signatures, of detected pairs and of annulments per store and tenant.

What would change the recommendation: a ruling that AN-1 and AN-2 are both unacceptable (then M-4 becomes the default), or measured replication and publication delays near zero (then M-3 may be unnecessary), or a rule that every document must be delivered at the moment of sale (then fallback density must increase).

Nothing here is validated with the tax authority or an accountant (OQ-4, OQ-17). The design keeps the legal action as a configurable step of the country profile, so a wrong assumption affects configuration, not code.

### 7.7 Outbox, submission and results

| Element | Design |
|---|---|
| Local outbox | A row in the instance's database, written in the same transaction as the number and the signed document (docx 5.11). States: signed, queued, sent, accepted, rejected, retryable error. |
| Central outbox | Receives documents from local and cloud instances. At-least-once. Idempotent on legal entity, document type and number. |
| Envelope | Built and signed in the cloud (D9). The bridge signs the envelope with the certificate held in its secret store [bridge spec lines 430-439]. The branch server signs individual documents only. |
| Dispatch | The cloud calls the bridge's dispatch operation with a stable correlation identifier [bridge spec lines 470-475]. The bridge answers before contacting the tax authority [bridge spec lines 492-502]. The outcome arrives later as a notification. |
| Retry | Growing delay, cap, and a manual queue for definitive rejections visible to the fiscal administrator. A rejection is never retried [bridge spec lines 78-80]. |
| Unknown outcome | SII_IN_DOUBT leads to a status query by track identifier and a manual decision. No blind resend. |
| Submission deadline | Unconfirmed for documents signed offline (Chile profile: every boleta must be sent [V S-SII-07], the timing rule is [U]). The outbox exposes the age of the oldest unsent document as a metric and an alert. |

### 7.8 Contingency levels N0 and N1 (N2 removed in round 7, flagged unvalidated)

The levels come from the design document and from Deliverable 2 section 9.6. N0 and N1 are an analyst proposal and have not been validated with the tax authority or an accountant. N2 (provisional voucher with no instance) was removed by the user in round 7 (2026-12-04): when no instance is reachable (local, standby and cloud all unavailable) no document is issued and the sale is blocked. The cashier can suspend the cart and complete it when an instance is reachable. The Signing Module never emits level N2.

```mermaid
stateDiagram-v2
    [*] --> N0
    N0: N0 normal, local instance
    N1: N1 fallback instance
    Blocked: No instance reachable, sale blocked
    N0 --> N1: Local instance in doubt or down, fallback reachable
    N1 --> N0: Local instance healthy for the stability time
    N1 --> Blocked: Fallback also unreachable
    N0 --> Blocked: Store without server and cloud unreachable
    Blocked --> N1: A fallback instance reachable
    Blocked --> N0: Local instance reachable
```

| Level | Behaviour | Restriction |
|---|---|---|
| N0 | Sign with the local instance. | None. |
| N1 | Sign with the standby or the cloud instance. Warn the supervisor. | In-doubt handling of section 7.6 applies. |
| No instance reachable | No document is issued. The sale cannot be completed and can be suspended. | The in-doubt fail-closed option (M-4) stays a tenant option. |

K9 `signingLevel` keeps the value `N2` in its schema (no K9 change) and no test may rely on it.

If the tax authority requires the document at the time of sale, the topology needs more standby servers (OQ-4).

### 7.9 Key custody and the SHA-1 question

| Item | Fact or proposal | Status |
|---|---|---|
| Algorithms fixed by the bridge | The stamp is signed with SHA1withRSA using the numbering authorization's private key. The document and envelope signatures use RSA-SHA1 with inclusive canonicalization. They are hard-coded in one module and are not configurable [bridge code `ted.service.ts` header, `signature-profile.ts` header; bridge spec lines 745-755]. | A code comment states that the SII rejects other algorithms. No SII page about it was opened in this job [U] |
| Managed key service and SHA-1 | Whether a managed key service (cloud HSM or key service) can perform RSA signature with SHA-1 is not confirmed. If not, the private key must be decrypted in the memory of the function or process that signs. | UNCONFIRMED (OQ-7 of Deliverable 2). Verify in the provider documentation before choosing custody. |
| Consequence if SHA-1 is not available there | Envelope encryption: the key service protects a data key, the data key decrypts the certificate and the numbering key into function memory for the duration of the call. Keys are never written to disk or logs. | Proposal, depends on the previous row |
| TPM on the branch server | Baseline use: seal the key that decrypts local key material and bind it to the machine, so a copied disk is useless. Whether the TPM can perform the signature itself with this profile is not confirmed. | UNCONFIRMED |
| Certificate distribution | The signer accepts distribution to branch servers and the cloud (D8). The issuer's contract is not reviewed (OQ-6). | Partially decided |
| Do not modernize | The profile is a country property. A stronger algorithm would invalidate documents in this country's system [bridge code header]. | Chile profile, [U] against an SII source |

Branch-server database engine (OQ-19), criteria: single-writer transactional safety with power loss, a hot-standby replication story, backup without key material, update and migration simplicity, memory and disk footprint, operations without an administrator on site.

| Option | Pros | Cons | Verdict |
|---|---|---|---|
| SQLite on the branch server | Smallest footprint, no daemon, same engine as terminals, simple backup | Replication to a standby is custom work. One writer. | Candidate for stores without standby |
| PostgreSQL on the branch server | Mature replication to a standby, same engine as the cloud, room for more terminals | A daemon to operate and update in a store | Candidate for stores with standby |
| MySQL on the branch server | Team skill | Gives nothing over PostgreSQL here, a second engine in the estate [U analyst] | Not preferred |

The choice is decided by a proof of concept on the reference hardware and is not made in this document.

### 7.10 Provisioning a branch server and delivering the certificate

```mermaid
sequenceDiagram
    autonumber
    actor Adm as Tenant administrator
    participant FC as Fiscal configuration (cloud)
    participant BS as New branch server
    participant KS as Key service (per-tenant keys)
    participant TM as Terminal

    Adm->>FC: Register the server for a store, request a one-time code
    FC-->>Adm: One-time code with expiry
    BS->>BS: Generate its own key pair, protected by the TPM or the documented substitute
    BS->>FC: Present code and public key, with hardware attestation if available
    FC->>FC: Verify code, bind server to store and legal entity
    FC->>KS: Unwrap certificate and numbering authorization for this legal entity
    FC-->>BS: Certificate and numbering authorization encrypted to the server public key, with lease and sub-range
    BS->>BS: Decrypt, import into protected storage, never to files or environment variables
    Adm->>BS: Issue local registration codes for terminals, distinct from the terminal PIN of section 8.8
    TM->>BS: Register with a local code
    BS-->>TM: Device credential scoped to tenant, store and terminal
```

Every renewal of range, authorization or lease uses the same encrypted channel (docx 5.5). Revocation: the fiscal configuration service marks the server revoked. The server stops signing at lease expiry, and the certificate is revoked with the issuer if a compromise is suspected (docx 5.10).

### 7.11 Mexico contrast: the fiscal module is a country plug-in (Mexico profile)

All statements about Mexico are UNCONFIRMED unless tagged. The point is the interface, not the Mexican rule.

| Plug-in capability | Chile profile | Mexico profile |
|---|---|---|
| Document catalogue | Chile profile: boleta, factura, nota de credito at checkout (Q9) | CFDI of income and credit, global CFDI for public sales [V S-MEX-02, S-MEX-04] |
| Numbering model | Pre-authorised ranges leased to instances [V S-SII-04] | No pre-authorised range. The certified provider stamps. Local series and the fiscal identifier assignment are not confirmed [U] |
| Signer or stamper | Local or cloud signing with the entity certificate and the numbering key. Algorithms fixed [bridge code header] | The provider validates, sends the tax authority a copy and stamps [V S-MEX-01]. Local signing of the final document is not the model [U] |
| Offline issuance | Proposed: local signing from a lease (unvalidated, OQ-2) | Queue the sale and stamp on reconnect, a named-customer document cannot complete offline [U S-MEX-01]. A 72-hour issue-date freshness rule comes from a provider page [C S-MEX-07]. |
| Submission | Envelope signed in the cloud, then dispatched (the bridge) | Through the provider at stamping [V S-MEX-01] |
| Summary documents | Summary receipt after a contingency [V S-SII-01] | Global CFDI for public sales, within 24 hours after the period closes [V S-MEX-04] |
| Correction | Credit note, annulment of unused numbers | Cancellation with reason codes [V S-MEX-02] |

The MFL API stays the same. For the Mexico profile, "sign document" returns a state "pending stamping" instead of a signed document, the numbering step reduces to a local series, and the instance becomes a queue plus a provider client. The checkout shows the same "pending" state it shows for any deferred document. The terminal, the sync, the journal and the outbox do not change. A new profile is a new signer, numbering model, offline policy and submitter behind the same ports:

| Port of the fiscal module | Question the profile answers |
|---|---|
| Document builder | Which fields and structure does this document type need? |
| Numbering policy | Who assigns the number, in what form, valid how long? |
| Signer or stamper | Who signs or stamps, with what key, where? |
| Submitter | What is sent, to whom, when, and with what retry rules? |
| Offline policy | What can be issued, queued or deferred with no connection? |
| Correction policy | How is a document reversed or corrected? |

---
## 8. Security (T7)

### 8.1 Authentication

| Principal | Mechanism | Notes |
|---|---|---|
| Vendor staff (platform admin unit) | Sign-in at the issuer with multi-factor authentication, short-lived tokens, separate user pool and separate roles from tenant users | Highest-privilege population. Sensitive actions need a second approver (section 3.3). |
| Tenant users (administrators, managers, fiscal administrators, auditors) | Sign-in at the issuer, multi-factor authentication required for tenant administrators and fiscal administrators, short-lived access token with scope claims (tenant, store, terminal, roles) | Tokens are validated by each unit with the published key set (K2). |
| Cashier and supervisor at the lane | Local credential (PIN or password) verified against a protected verifier stored on the terminal (8.4). Online sign-in is optional and refreshes the permission snapshot. | A user never seen by a terminal cannot sign in offline (Deliverable 2 section 10.4). |
| Terminal and branch server | Device credential issued at enrolment, bound to a device key pair (ES256 on P-256). In the cloud the device presents it to get a short-lived access token (K2). On the local network the terminal sends that access token plus a proof of possession signed with the device key (`X-Device-Proof`, header `typ` `k2-device-lan-pop+jwt`, bound to the method, path, body hash and token hash). There is no LAN certificate, no store certificate authority and no mutual TLS. TLS on the local network is server-only and the terminal pins the server certificate at enrolment. A terminal obtains the credential in a single-use exchange of its 10-digit PIN (section 8.8). | The private key is generated on the device, in protected storage where it exists [U analyst]. LAN servers verify the token against the cached key set, check that the proof key equals the token's `cnf` thumbprint, accept `iat` within 60 s and a `jti` once in 300 s. A grace after token expiry (default 86,400 s, UNCONFIRMED) keeps a store without a cloud link working. The local signing instance also needs an active device registration for the key, so revocation is immediate there. Decision D13 of change `pos-device-credential-k2-extension` (round 7, S-1 review). |
| Services between units and functions | Cloud identity roles with least privilege, no long-lived secrets in code or environment files | Same model as the bridge (IAM, usage plan) [bridge spec lines 22-33]. |
| Platform to bridge | IAM principal and usage-plan key [bridge spec lines 22-33] | Terminals and branch servers cannot reach the bridge. Only the central outbox can. |

### 8.2 Authorization (RBAC per tenant, store and terminal)

| Topic | Design |
|---|---|
| Model | A role is a set of permissions. An assignment binds a user to a role at a scope. Scopes nest as tenant, store, terminal. A narrower scope never implies a wider one (Deliverable 2 section 10.1). |
| Roles | The role set and capability matrix of Deliverable 2 section 10.2 is the starting point. Platform operator roles are separate (sales, support, security, vendor auditor) and live in the admin unit. A platform role never gives a tenant role. |
| Enforcement points | API layer of each unit (every call, from the token), branch server (for terminal requests, from the device scope), terminal (domain library evaluating the permission snapshot, for approvals and discounts offline) |
| Tenant check | The tenant comes from the token. A request body field is never trusted for tenant or store. |
| Limits | Amount, discount percentage, void and return limits are part of the role scope and are enforced in the domain library on every runtime. |
| Change propagation | A cloud change applies to the next token (short lifetime). A terminal applies it at the next sync. Section 8.5 bounds the exposure. |
| Separation of duties | A user cannot approve their own override. A fiscal administrator cannot sell. Tenant administrators cannot read private fiscal material (no operation exposes it). |
| Support access | Time-boxed read access approved by a second person, written to the audit visible to the tenant (K6). |

### 8.3 Audit

The event classes A1 to A10 and their content are in Deliverable 2 section 10.3. The technical design:

| Topic | Design |
|---|---|
| Write path | An append-only audit store. The application role can add records and cannot change or remove them. |
| Tamper evidence | Fiscal events are hash-chained at the signing instance and the chain head is copied to the cloud with each upload. Gaps in the chain are an alert. |
| Scope | Every record carries tenant, store, terminal, user, time at the device and time at the server. A tenant sees only its own trail (I7). |
| Sources | Cloud APIs, branch servers, terminals, signing instances, platform admin console. Local audit is uploaded when connected and never skipped. |
| Data minimization | Audit records hold identifiers and changed field names and values only when needed. No keys, no passwords, no full documents with personal data in logs. |
| Retention | Per tenant policy and per country profile rules (unconfirmed per country, Deliverable 2 section 10.3). |
| Export | Read-only export for auditors, scoped by role. |

### 8.4 Encryption and local credential protection

| Layer | Protection |
|---|---|
| In transit | TLS on every external connection. Mutual TLS between terminals and the branch server. Certificate pinning to the platform CA on devices [U analyst]. |
| Cloud data at rest | Storage encryption by the platform. Per-tenant data keys, wrapped by a master key in the key service, for fiscal secrets and sensitive fields (section 4.4 item 6). |
| Branch server at rest | Disk encryption, key sealed by the TPM or the documented substitute (D10). Fiscal key material in an additional protected store, not in readable files or environment variables. Backups exclude keys (docx 5.10). |
| Terminal at rest | Encrypted local database, key in the device key store where one exists [U analyst]. No fiscal key. |
| Local credential verifiers | Only a salted, slow, memory-hard hash of the PIN or password, never the secret itself. Stored only for users who have a role on that terminal. Attempt counter with growing delay and lockout. Supervisor approvals use a separate verifier set. |
| Device private key | Generated on the device. Not exportable where the platform allows it [U analyst]. |
| Backups | Encrypted. Keys for backups kept separately from the backup. |
| Logs | Never contain keys, passwords, tokens or full documents with personal data. Tests scan logs for patterns in the pipeline. |

### 8.5 Offline for long periods: credentials, permissions, revocation

All durations are configuration values. The numbers in Deliverable 2 section 4.3 are examples and not recommendations. The table gives the mechanism and the bound of the exposure.

| Item | Mechanism | Bound of exposure if the terminal stays offline |
|---|---|---|
| Operator credential | Local verifier from the POS-owned operator directory (round 7), valid until the permission snapshot expires | Snapshot expiry |
| Permission snapshot | Versioned, with an expiry set per tenant. After expiry the terminal asks for reconnection before a new sale starts. | Snapshot expiry, plus amount and discount limits inside the snapshot |
| Supervisor approvals offline | Local verifier check. Limited by amount and by time. Listed in a report at reconnection. | Per-approval limit and the report |
| Device lease | The device certificate has a lease. A terminal offline from every server loses the right to start a sale when the lease expires. Open sales can be finished. | Device lease length |
| User revocation | Takes effect at the next connection. For a terminal that never reconnects, the snapshot expiry is the bound. | Snapshot expiry |
| Device revocation | The branch server blocks a revoked device immediately on the local network. The cloud blocks it for direct connections. A terminal that sees neither is bounded by the device lease. | Device lease length |
| Revocation list | A versioned list carried by the sync. Terminals check it at each connection. The list has a maximum age after which the terminal warns and then blocks new sales. | List maximum age |
| Signing instance lease | An instance that cannot renew stops signing after a configurable time (docx 5.10). | Instance lease length |
| Tenant suspension | The issuer revokes tokens. Terminals follow the snapshot and lease rules. A suspended tenant's terminals stop at the next expiry. | Same bounds |
| Lost or stolen terminal | Revoke on the branch server and the cloud. The local database is encrypted. No fiscal key is on the device. | Until revoked, local data only |
| Clock | A jump backwards raises a flag. The device time is compared with the server time at each contact. Documents use the instance's time. | Flagged events in the report |

Challenge to the brief: the brief says "define credential, permission and revocation handling for terminals offline for long periods". Revocation cannot be immediate for a device that cannot be reached. The honest design is to bound the damage with leases, snapshot expiry, amount limits and audit, and to say so, not to promise instant revocation.

### 8.6 Threat model summary

| # | Asset | Threat | Controls | Residual |
|---|---|---|---|---|
| T-1 | Numbering and signing keys on a branch server | Theft or intrusion | Disk encryption, TPM sealing, hardened host with no open remote access, own service account, lease expiry, revocation with the issuer, hash-chained audit | Main residual risk of this design (docx 5.13). Needs the hardware proof of concept. |
| T-2 | Certificate and keys in the cloud | Compromise of the cloud account | Per-tenant encryption keys, least privilege, access logging and alarms, no export operation | Moderate. Signing in function memory if the managed key service lacks the algorithm (7.9). |
| T-3 | A terminal | Stolen or cloned | Device lease, revocation, UUID and high-water-mark checks (6.3), encrypted local database, no keys | Local sales data and unsent sales on that device |
| T-4 | Signing API | A compromised terminal requests false documents | Per-credential limits and rate, format validation, audit chain, sale reconciliation | A moderate number of false documents until detected |
| T-5 | Tenant data | Cross-tenant read or write | Section 4.4 defences, tests in the pipeline | Residual bug risk, found by tests and review |
| T-6 | Vendor staff access | Abuse of the highest-privilege accounts | Separate unit and pool, multi-factor authentication, two-person rule, grants with expiry, tenant-visible audit | Insider collusion |
| T-7 | Sales data | Duplicate or replay of uploads | Idempotency layers L1 to L8 (6.10) | Detected late in rare failover cases (7.6) |
| T-8 | Branch server and terminal software | A malicious or broken update | Signed releases, staged rings, rollback (9.7, 9.8) | A signing key compromise on the release side |
| T-9 | Time | Clock manipulation to backdate documents | Instance refuses earlier or far times, trusted cloud time | Short windows |
| T-10 | Availability | A sync storm or a flood of requests | Per-tenant limits, queues, silo option | One tenant's own terminals may slow |
| T-11 | Logs and backups | Secrets or personal data leak | Log rules and scans, encrypted backups, keys apart | Human error |
| T-12 | Bridge credentials | Theft of IAM principal or key | Least-privilege roles, no static keys, usage plan limits [bridge spec lines 22-33] | A stolen role can send documents the platform signs |

### 8.7 Data protection scope

Card data: external payment terminals handle card payments and the platform stores no card data. This is an assumption under Q12 and is open. Personal data: the platform stores user accounts and customer identifiers typed for invoices. Data minimization applies. The region of storage and residency rules are open (Q12) and affect the choice of cloud region and of the silo option (section 4.6).

### 8.8 Terminal enrolment by PIN (round 5)

Decision: the POS identifies its terminal at start by a unique 10-digit PIN per terminal. This section implements that decision and records the weakness of a short numeric PIN as a risk (RK18) and an open question (OQ-20). It does not override the decision.

Entropy. Ten decimal digits give 10 to the power 10 values, about 33.2 bits. The PIN is unique across the platform because it alone identifies the terminal, so a random guess is valid when it equals any currently valid PIN. With A valid PINs the chance of one random guess is A divided by 10 to the power 10. Illustration (analyst arithmetic): with A equal to 100 about 69 million guesses give an even chance, and with A equal to 1,000 about 6.9 million guesses do. That is out of reach for one source under rate limiting. It is not out of reach for a distributed attacker with no global throttle. A PIN used as the only credential at every start would be a long-lived secret of 33 bits, which is too weak. Hence the exchange below.

| # | Mitigation | Detail |
|---|---|---|
| M1 | Single-use exchange for a device credential | The PIN is valid only for the first enrolment of a terminal in state pending. The exchange presents the PIN and a device public key. It returns a device credential bound to tenant, store and terminal. The PIN is spent in the same transaction and later starts use the credential. Two concurrent exchanges with one PIN give exactly one success. |
| M2 | Expiry | A PIN expires after a configurable time. An expired PIN is replaced by a reissue. The number of valid PINs A stays small because only pending terminals hold one. |
| M3 | Rate limiting | Limits per source and a global limit on exchange attempts. The values are configuration and are not decided here. |
| M4 | Lockout | A source is locked for a growing time after repeated failures. A terminal whose valid PIN is presented with a bad request repeatedly is locked and needs a reissue. A global failure rate above a threshold raises an alert and tightens the limits. |
| M5 | Binding to the store | The PIN identifies one terminal, which belongs to one store for life. The response names the store. The caller may state the store it expects (for example a branch server that knows its store) and a mismatch is refused. A closed store accepts no enrolment. |
| M6 | Generation | Generated by the platform from a cryptographically secure random source, uniform over the whole range, never chosen by a user. A collision with an existing PIN is retried. |
| M7 | Storage | Only a keyed hash (HMAC with a server-side key held in the secret store, with a key id for rotation) is stored, never the PIN. A plain salted slow hash cannot be used because the lookup is by PIN alone. The keyed hash protects against a database leak without the key. With the key, 10 to the power 10 values can be tried offline, so the key is as sensitive as the PIN data. |
| M8 | Show once | The PIN is shown once on creation and reissue, with no caching. It never appears in logs, events, audit records or error messages. |
| M9 | No oracle | Every failure answers the same way to the caller, whether the PIN is unknown, expired, spent or locked. The reason is kept in the audit record. |
| M10 | Audit | Creation, reissue, enrolment, retirement and every rejected attempt are audited. Attempts with an unknown PIN belong to no tenant and are kept in an operations table with a short retention and no PIN. |
| M11 | Optional approval | An optional setting makes a successful exchange wait for the administrator to approve the new device in the console. It is a human check against a guessed PIN. Default and need: OQ-20. |

Residual risk: a distributed guessing attack below the global threshold, an administrator who shows the PIN to the wrong person, and the key of M7. The contract tests of the registry change include the lockout, expiry, single-use and uniform-failure cases.

What would change this section: a decision that the PIN is typed at every start (then the single-use rule cannot hold, and a second factor or a much longer secret is needed), or a store code typed together with the PIN (this removes the global uniqueness requirement and raises the effective entropy, OQ-20).

---

## 9. Infrastructure and deployment

### 9.1 Environments

| Environment | Purpose | Data | Fiscal environment (the bridge's required parameter) | Hardware |
|---|---|---|---|---|
| Local development | Developer work | Synthetic | Not applicable | Workstation |
| Continuous integration | Tests, ephemeral | Synthetic | Not applicable | None |
| Shared test | Integration between units | Synthetic | Not applicable | Emulated branch server |
| Staging | Production-like rehearsal, proof of concept | Synthetic or anonymised, never production data | Certification | Reference branch-server hardware and reference terminals |
| Production | Customers | Real | Certification or production, set per legal entity | Customer hardware |

The bridge requires a fiscal environment value on every call and refuses to infer it from the deployment stage [bridge spec lines 137-143]. The platform therefore stores the fiscal environment per legal entity, not per platform environment. A new customer's legal entity starts in certification and moves to production by a dated, audited action. Chile profile: the software must be certified by the tax authority before issuing boletas [V S-SII-16] (the schedule of that certification is unknown and is a project dependency).

### 9.2 Infrastructure as code

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| IaC-1. Serverless Framework `^3.40.0` (round 6) per unit plus provider templates for shared resources | Functions and their triggers in the framework. Databases, queues, key service, identity and networking in template files in the same repository. | Matches the team's skill and the existing estate [U analyst]. One tool for application and most infrastructure. | Two layers of configuration to keep consistent. | Low | Recommended |
| IaC-2. Terraform for all infrastructure, framework for functions | A common tool for infrastructure across providers. | Portability, mature state handling. | A new skill. Two tools. | Medium | Alternative when portability matters |
| IaC-3. Provider CDK in TypeScript | Infrastructure in TypeScript. | Same language. | Provider-specific. A new skill. | Medium | Not preferred |
| IaC-4. Manual | Console changes. | None. | No history, no repeatability. | Low now, high later | Rejected |

What would change the recommendation: a decision to run on more than one cloud (then IaC-2), or a team change.

Rules: no resource is created by hand outside a documented break-glass. Secrets are references to the secret store, never values. Each unit's infrastructure is in its own repository and its own stack, with outputs shared only through the contracts of section 3. Drift is detected by a scheduled comparison. The branch-server image is built by the pipeline from code, not by hand.

### 9.3 CI/CD and versions

| Stage | Content |
|---|---|
| Per commit | Type check, lint, unit tests. The domain library runs the conformance vectors. The signing library runs the signature test vectors. |
| Per pull request | Contract tests in both directions between units (consumer-driven). Cross-tenant isolation tests (4.4). Dependency and secret scans. |
| Build | Cloud functions, web apps, terminal packages, branch-server image, domain and signing libraries as signed versioned packages. |
| Deploy | Test, staging, production with approvals. Database changes use expand then contract: add, dual write or read, migrate, then remove in a later release. |
| Rollout | Tenant rings (internal tenant, early adopters, everyone) in the cloud. Release channels for branch servers and terminals owned by the platform (Deliverable 2 section 2.3). |
| Rollback | Every release can be rolled back without a data change that the previous release cannot read. |
| Feature flags | Per tenant and per store. Flags have an owner and a removal date. |

Version skew policy (proposal): the cloud supports the current and the previous version of the sync contract and of the signing API for a defined window (C10). A branch server or a terminal that falls outside the window can still sell and sign locally and is shown as "update required" in the supervisor view. A forced block is a tenant policy, not a default, because a block at a lane costs sales.

### 9.4 Observability

| Signal | What is measured | Alert examples |
|---|---|---|
| Logs | Structured, tenant id and correlation id on every line, no secrets or personal data | Error rate per function |
| Correlation | The sale idempotency key is the correlation id across terminal, branch server, cloud and the bridge correlation id | Not applicable |
| Sync | Per-terminal upload queue depth and age, last cloud-ack time, version age of replicas | Queue age above a limit, a store behind the current version |
| Signing | Requests, latency, failures, in-doubt count, unchecked in-doubt count, pair detections, level N1 minutes, count of blocked sales | Any pair detection, no instance reachable |
| Fiscal numbers | Balance per instance and document type, lease time left, gaps, orphans | Low balance, lease close to expiry |
| Outbox and bridge (Chile profile bridge codes) | Age of the oldest unsent document, SII_IN_DOUBT count, DUPLICATE_FOLIO count, rejection count | Oldest document age above a limit, any DUPLICATE_FOLIO |
| Branch server health | Heartbeat, disk, TPM state, UPS state, clock offset, package version | Missing heartbeat, UPS on battery, clock drift |
| Security | Failed logins, revocations, support grants used, key access | Any key access outside the signing path |
| Cost | Cost per tenant by tag | Growth above a limit |

Telemetry from the store is buffered locally and sent when connected, so an outage does not blind support. Heartbeats (K9) are the exception: they are never buffered, because an old status is not a status. The fleet dashboard of the customer console unit shows the latest heartbeat of each node. Targets and alert thresholds are not set here because Q8 is open. They are a Deliverable 5 item.

### 9.5 Backups, recovery and high availability

| Data | Backup and recovery | Notes |
|---|---|---|
| Cloud databases | Continuous backup with point-in-time restore, plus a copy in a second region. Restore drills on a schedule. Per-tenant restore for pool tenants by restore-and-extract tooling (4.4 item 10). | Recovery point and time objectives are not defined (OQ-16). |
| Document archive | Versioned, write-once-style object storage. The bridge archives under a deterministic key that is never overwritten or deleted [bridge spec line 753]. | Platform archive follows the same rule. |
| Numbering authorizations and certificates | System of record in the cloud, encrypted per legal entity, with backup that does not leave the key service boundary in clear. Branch servers hold copies, not originals. | Loss of a branch server never loses an authorization. |
| Branch server | Encrypted database backup to the cloud at intervals. Keys excluded (docx 5.10). Restore follows the counter rule of 7.6. | Restore time depends on spare hardware. |
| Terminal | No backup of the terminal database. It is rebuilt from sync. Unsynced sales are protected by the early upload to the branch server (6.8). | |
| Secrets and keys | Key service keys are not exportable. Recovery is by re-provisioning from the cloud copy. | |
| High availability | Cloud: multi-zone database, managed queues, serverless functions. Store: hot standby (optional). Lanes: other lanes of the store. | A cloud region failure is a disaster-recovery case (OQ-16). |

### 9.6 Deployment per unit

| Unit | Deployables | Own database | Release cadence | Depends on at runtime |
|---|---|---|---|---|
| Platform admin unit | Admin web app, admin API, event publishers, issuer configuration | Yes (tenant catalogue, entitlements, platform audit) | Independent. Low traffic. | None in the sale path |
| Product master unit | Master web app, master API, price engine functions, change-feed functions, optional SAP adapter | Yes | Independent. Contract K4 versioned. | Admin unit for tenant events and tokens (not in the sale path) |
| Customer console unit | Console API, store and terminal registry, enrolment verification API, fleet read model and dashboard, event publishers | Yes (stores, terminals, fleet status) | Independent. Contracts K3 and K9 versioned. | Admin unit for tenant events and tokens, the POS unit gateway for heartbeats (not in the sale path) |
| POS unit (cloud) | Enrolment handshake support, sync service with the hint and heartbeat gateway, operator directory, reporting, audit | Yes | Independent. | Master feed for catalogue, admin unit for tenants and tokens |
| POS unit (store) | Branch-server containers (sync relay, store database), terminal packages | Local databases | Staged by ring. Slower than the cloud. | Cloud for sync, the master directly for catalogue data |
| Signing Module unit (`CC_SUIT_MFL`, cloud) | Fiscal configuration, cloud MFL instance, central outbox and bridge client, fiscal console web app | Yes | Independent. Highest operational weight. Key-bearing release channel. | Admin unit for tenants and tokens, the bridge for submission |
| Signing Module unit (store) | Local MFL instance container on the branch server | Local database | Staged by ring, standby first. | Cloud for leases and outbox relay |

Deploy order: a provider of a contract deploys the new version first and keeps the old one for the window. A consumer adopts it afterwards. Contract changes are therefore always additive first.

### 9.7 Branch server: packaging, update strategy, hardware minimum

Hardware minimum (decision D10, accepted as proposed, to be adjusted later after the proof of concept). The items are requirements and not product models. Nothing in this table gives a specification number, because the capacity depends on Q8 and on the proof of concept.

| Requirement | Purpose | Status |
|---|---|---|
| Disk encryption with the key sealed to the machine (TPM or documented substitute) | A stolen or copied disk is useless | Accepted (D10). The substitute is not yet defined. |
| Uninterruptible power supply with a signal to the server for a clean shutdown | A power cut must not corrupt the counter or the outbox. | Accepted (D10) |
| Storage with protection against power-loss corruption and enough wear life | Database durability | Proposed |
| Real-time clock with battery, time synchronisation with the cloud and a check for drift | Document time rules | Proposed |
| Wired network connection to the store network | Reliability | Proposed |
| Secure boot and a locked firmware setup | Resist tampering | Proposed |
| Physical protection (locked cabinet, tamper-evident seal) | Resist theft and tampering | Proposed |
| No open inbound remote access. Management through an outbound connection only | Smaller attack surface | Proposed |
| Capacity for at least the number of terminals of the largest planned store, and a second unit for the hot standby | Capacity | Not defined, set by the proof of concept |

The documented substitute for a TPM is an open item. Options for the proof of concept: a key unlocked at boot by a request to the cloud (fails when the internet is down at boot), a hardware token held by the store (a person is needed at boot), or a software-sealed key with a stricter lease and a stronger audit. Each trades availability against theft resistance [U analyst]. The choice is part of D10's adjustment.

Packaging and update options:

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| P1. Immutable appliance image with two system partitions | A signed image of the operating system and services. An update writes to the idle partition and switches at the next reboot. Rollback is switching back. | Reproducible, easy to roll back, small attack surface. | Image tooling to build. More effort than packages. | Medium | Recommended for the MVP target |
| P2. Containers managed by a small updater agent on a standard Linux | Services as signed container images. A minimal agent pulls signed releases and restarts services. | Fits team skills (Node.js services). Services update independently of the operating system. | Operating system patching is a separate task. A runtime daemon to harden. | Medium | Decided for Phase 2 (round 7): Docker containers running Node.js with Express. P1 stays a later option for the operating system layer. |
| P3. Package manager updates by hand or script | Standard packages updated with scripts. | Lowest effort. | Drift between stores, hard to roll back, weak provenance. | Low now, high later | Rejected |

Update strategy (applies to P1 and P2):

1. Releases are signed. The server verifies the signature before applying.
2. The server downloads when connected and applies in a maintenance window configured per store, outside trading hours, and never while a lease is about to expire.
3. With a hot standby: update the standby first, switch roles in a controlled way, update the former primary, then switch back or stay. Without a standby: the update takes the local instance down briefly and terminals use the cloud fallback if the store has connectivity, or the sale is blocked if not. Stores without standby update at the quietest time and the supervisor is told.
4. Rings: internal, early adopters, everyone, with an automatic stop on health signals.
5. Version skew: the server runs at most one version behind the cloud contract (9.3).
6. Database migrations on the server are backward compatible and run with a backup first. Counter tables are never rewritten by a migration.
7. A rollback on a failed health check is automatic.
8. Remote support is by an outbound, audited session approved by the tenant, never an open port.
9. The server never needs a person for a normal update.

What would change the recommendation: a hardware proof of concept that cannot run an image-based update on the reference unit (then P2), or an operations team with strong fleet-management tooling already in place.

Challenge to the brief: the brief lists "branch server" as a topology and does not mention updating it. The update strategy is a primary cost and risk driver of Scenario B, as important as the choice of database. A fleet of servers that cannot be updated safely makes the offline-first design unmaintainable.

### 9.8 Terminal packaging and update

| Terminal type | Packaging | Update |
|---|---|---|
| Supermarket lane (desktop) | A desktop shell around the Angular app, native SQLite binding, device drivers (OQ-14) | Signed auto-update with a ring, applied between sales, rollback to the previous package. The local database migrates with a backup first. |
| Android or tablet | Capacitor application with SQLite and Bluetooth printer plugins | Store or device-management distribution. Forced update only by tenant policy. |
| Future devices | The same Angular code and the domain library with a new shell and device adapters | As above |

### 9.9 Deployment diagram

```mermaid
flowchart TB
    subgraph CLOUD["Cloud (AWS assumed, A-C1)"]
        subgraph ADM["Admin unit stack"]
            a1["Admin web app and API"]
            a2[("Tenant catalogue database")]
            a3["Identity service"]
        end
        subgraph MAS["Master unit stack"]
            m1["Master web app and API"]
            m2[("Master database, pooled with silo option")]
            m3["Feed and snapshot storage"]
        end
        subgraph POS["POS unit stack"]
            p1["Registry, sync, fiscal configuration"]
            p2["Cloud MFL"]
            p3[("POS database, pooled with silo option")]
            p4["Queues and central outbox"]
            p5["Key service and secret store"]
        end
        bridge["Fiscal bridge (separate stack, unchanged)"]
    end
    subgraph STORE["Store"]
        s1["Branch server image: local MFL, sync relay, store database"]
        s2["Hot standby (optional)"]
        s3["Terminals: shell, Angular app, SQLite"]
    end
    a1 --> a2
    a1 --> a3
    m1 --> m2
    m1 --> m3
    p1 --> p3
    p2 --> p3
    p1 --> p4
    p2 --> p4
    p2 --> p5
    p4 --> bridge
    m3 --> p1
    p1 <-->|"TLS"| s1
    s1 <--> s2
    s3 <-->|"mutual TLS, local network"| s1
    s3 -.->|"TLS, store without server or fallback"| p1
```

---

## 10. Stack comparison (ADR-002)

Criteria are those of the brief: performance, concurrency, transactions, offline, maintainability, scalability, cost, hiring availability, hardware integration. Ratings are relative analyst judgements [U analyst]. Hiring availability was not assessed with market data [U], so it is listed as the team's own skill (yes or no) and nothing more.

### 10.1 Backend language and runtime

| Criterion | Node.js with TypeScript (serverless) | Java with Spring Boot | .NET | Go |
|---|---|---|---|---|
| Performance | Adequate for input and output bound work. Not CPU-heavy here. | High | High | High |
| Concurrency | Event loop. Parallelism by many function instances. Enough at the example rate (section 1.3). | Threads. Mature. | Threads and tasks. Mature. | Lightweight concurrency. |
| Transactions | Defined by the database and a data-access module, same for all four | Same, with strong framework support | Same, with strong framework support | Same |
| Offline and edge reuse | Strong. The same domain library runs in the terminal, the branch server and the cloud (5.3). | Weak. The library would be rewritten for the lane. | Weak | Weak |
| Maintainability | One language across the whole platform | Two languages (front end and back end) | Two languages | Two languages |
| Scalability | Scales by instances. Cold starts matter on the checkout path and need provisioned capacity for the cloud MFL [U analyst]. | Heavier cold starts in serverless [U analyst]. Fine in containers. | Medium cold starts [U analyst] | Light, fast start |
| Cost | Lowest: no new skill | Training or hiring | Training or hiring | Training or hiring |
| Team skill | Yes | No | No | No |
| Hardware integration | Through the terminal shell and native modules. The branch server has little hardware to drive. | Mature ecosystems for retail devices [U analyst] | Mature ecosystems for retail devices on Windows [U analyst] | Libraries for serial and USB [U analyst] |

Others considered and not chosen: Kotlin on the JVM (no team skill, the Android benefit applies to the terminal and not to the server), Python (not adequate for the lane code sharing), Rust (no skill, no benefit at this load).

Recommendation: Node.js with TypeScript, serverless in the cloud, Docker containers with Node.js and Express on the branch server (round 7). The deciding factors are the shared domain library and signing library (TypeScript on all runtimes), the team skill (Q4), and the existing estate. Performance and concurrency are not deciding at the example rate. Where hardware integration matters (the lane), it is a terminal-shell question, not a backend one.

What would change the recommendation: a measured need for CPU-heavy work (for example large price recomputation) that serverless handles poorly, or a hiring plan that brings JVM or .NET skill and a decision to accept two implementations of the domain library.

### 10.2 Frontend and terminal runtime

| Criterion | Angular | React | Ionic (on Angular) with Capacitor | Native Android (Kotlin) |
|---|---|---|---|---|
| Fit for keyboard-first lane | Good with standard components and a custom shortcut layer | Good | Components are touch-oriented. The lane can use Angular without most of the kit. | Good with effort |
| Offline and local database | Through the shell | Through the shell | Native SQLite and plugins | Native, strongest |
| Hardware integration (printer, scanner, scale, drawer) | Through the shell | Through the shell | Plugins for Bluetooth and USB. Gaps need a custom plugin. | Best direct access |
| Code reuse with the domain library | Full (TypeScript) | Full | Full | None without a bridge to JavaScript |
| Maintainability | One framework | A second framework | Same framework as the lane | A second code base |
| Cost | No new skill | New skill | No new skill | New skill |
| Team skill | Yes | No | Yes | No |

Terminal shell options for the lane (Q7 open, OQ-14):

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| H1. Desktop shell around the Angular app (Node-based) | The app runs in a packaged desktop runtime with native modules for SQLite, serial, USB and printing. | Same skills. Full device access. Offline by design. | A shell to package, sign and update. | Medium | Recommended, to confirm by a spike |
| H2. Browser (PWA) in kiosk mode with a small local device agent | The app runs in a browser. A separate local service drives devices. | Easy distribution. | A second local component to install and secure. Browser storage limits (6.2). | Medium | Alternative |
| H3. Browser only | No local agent. | Simplest. | Limited device access, limited storage guarantees [U analyst]. | Low | Rejected for the lane |
| H4. Android for the lane | Capacitor on an Android terminal. | Same app for lane and handheld. | Keyboard-first is weaker on touch devices. Hardware for supermarkets is mostly PC-based [U analyst]. | Medium | Used for Android and tablet modalities, not the default lane |

Recommendation: Angular for all front ends, Ionic and Capacitor for the Android and tablet modalities, H1 for the supermarket lane after a spike with the real peripherals (Q7). Native Android is held as a contingency only for a peripheral that no plugin can drive, as a native plugin and not a second application.

What would change the recommendation: Q7 shows peripherals that only a native SDK supports (then a native plugin or H4), or a customer fleet of tablets only.

### 10.3 Persistence

| Store | Role | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| PostgreSQL | Cloud databases of the three units | RLS wall (4.5), strong transactions, JSON support [U analyst] | Connection management in serverless (a proxy) | Medium | Recommended |
| MySQL | Cloud databases | Existing estate and team skill | No native RLS (4.5) | Medium | Alternative if RLS loss is accepted |
| SQLite | Terminal database, optionally branch server | Embedded, transactional, tiny footprint | Single writer, custom replication | Low | Recommended for the terminal. Branch server by proof of concept (7.9) |
| Redis (in-memory store) | Cache, locks, counters | Fast | A new component to run. Durability is weaker than a database, which is unacceptable for fiscal counters. | Medium | Not for the MVP (YAGNI). Fiscal counters and idempotency tables stay in the transactional database. |
| Object store | Snapshots, documents, archives, backups | Cheap and durable | Not transactional | Low | Recommended for files |

### 10.4 Infrastructure and communication

| Question | Options | Recommendation |
|---|---|---|
| Cloud compute | Serverless functions, containers, virtual machines | Serverless functions for APIs, consumers and the cloud MFL. Containers only if a measured need appears (for example long-lived connections). |
| Where the store runs code | Terminal only, branch server, host terminal | Branch server for stores that can host one. Cloud only for the rest (section 5). |
| APIs | REST with versioned schemas, GraphQL, RPC | REST with versioned JSON schemas, one contract file per interface. GraphQL and RPC are not needed. |
| Messaging and events | Managed queue and topic, streaming platform | Managed queue and topic (3.5). |
| Hybrid | Cloud plus branch plus terminal | Yes. This is the design. |

### 10.5 Recommendation summary (ADR-002, proposed)

TypeScript on every runtime. Angular for every front end. Ionic with Capacitor for Android and tablet. A desktop shell for the supermarket lane after a spike (OQ-14). Node.js serverless on AWS (assumption A-C1, OQ-15) for the cloud, built and deployed with the Serverless Framework `^3.40.0` (`frameworkVersion` '3', Lambda runtime `nodejs22.x`, decisions round 6, 2026-12-03). PostgreSQL for the cloud databases. SQLite on the terminal. A branch-server engine chosen by proof of concept (OQ-19). Managed queues and topics. No Redis, no streaming platform and no extra services in the MVP.

Mandatory stack (decisions round 6, 2026-12-03, binding): every backend service is a Serverless Framework `^3.40.0` project on AWS Lambda `nodejs22.x`; the `node:http` servers are allowed only as local development harnesses that call the same Lambda handlers.

Round 7 (2026-12-04, binding): the branch server runs as Docker containers with Node.js and Express, not as a Lambda. This applies to the POS branch-server sync relay and to the MFL local instance. The Serverless Framework `^3.40.0` stays mandatory for every cloud service, including the cloud MFL. The Express apps reuse the same handlers and domain code as the cloud where both exist. Every front end stays Angular (terminal: Angular 21 with Capacitor; consoles: Angular 21 under `web/`). Round 6 read as applying to cloud services only. Every front end is Angular (standalone components and signals, the same major as the existing `cc-frontend`, Angular 21, with Tailwind v4 and Vitest): the platform administration console, the tenant console with stores, terminals and the fleet dashboard, the catalogue administration UI, and the POS lane (Angular with Ionic and Capacitor). The three consoles live in a `web/` folder of their unit repository. OpenSpec changes: `pos-serverless-v3-alignment`, `pos-admin-console-web`, `pos-tenant-admin-console-web`, `pos-master-catalogue-web`.

Challenge to the brief: the brief lists popular alternatives side by side. The deciding factor is not the popularity of a stack but whether one language lets a single domain library run on the lane, the branch server and the cloud. That favours TypeScript end to end for a team that already writes it.

What would change the recommendation: a hardware requirement that rules out a JavaScript shell, a team change, or a proof of concept that shows serverless cold starts or connection management cannot meet the checkout path (then containers for the sync and MFL services, the code stays the same).

---

## 11. Costs (coarse, no prices)

No price is assumed. The table lists cost drivers and what each scales with. Relative levels are analyst judgements [U analyst]. Q10 (commercial model) and Q8 (scale) are open, so no unit economics are computed.

| Cost driver | Scales with | Level | Notes |
|---|---|---|---|
| Team build effort for three units, shared libraries, terminal shell, branch image | Scope | High | Largest cost. The signing module and sync are the heaviest parts. |
| Proof of concept for hardware, shell, connection pooling and key service | Fixed | Medium | Before committing (section 15). |
| Cloud compute (functions) | Requests | Low | Serverless scales to low use. Cold-start mitigation adds cost on the cloud MFL. |
| Cloud databases (pooled) | Data and load | Medium | One pooled database serves many tenants. Silos add cost per silo tenant. |
| Per-tenant keys and secrets | Tenants and legal entities | Low to medium | One key and a few secrets per tenant or legal entity. |
| Queues, object storage, logs | Events and retention | Low to medium | Logs and retention can grow. Retention policy matters. |
| Branch servers | Stores with a server (plus standby) | Medium to high | Hardware, installation, spares, field support, replacement. The supplied-server standard of OQ-9 puts this on the vendor. |
| Update and remote-support tooling | Fleet size | Medium | Needed from the first store. |
| Fiscal operations | Legal entities | Medium | Obtaining authorizations, certificates and software certification (Chile profile: certification of own software [V S-SII-16], timeline unknown). |
| Contract and compliance review | Fixed per country | Medium | Issuer contract (OQ-6), tax-authority and accountant validation (OQ-2 to OQ-4, OQ-17). |
| Support and operations | Tenants and stores | Medium | Platform admin unit reduces manual work. |
| Second country (Mexico) | Fixed | Medium | A new country plug-in and a provider relation. |

Cost comparison of the main options (relative): topology A is cheaper than topology B per store and more expensive in lost sales when connectivity is poor (the cost is not quantified). Option C of multi-tenancy costs more than A to build and less than B to run. Serverless is cheaper than containers at low load and may be more expensive at sustained high load [U analyst].

---

## 12. ADR proposals

All ADRs are proposed. None is accepted. The signing-module topology decisions D1 to D12 are decisions of the user and are carried as given. The ADR records the technical form.

| ADR | Title | Status | Proposed decision | Main alternatives rejected | Depends on | Revisit when |
|---|---|---|---|---|---|---|
| ADR-001 | Multi-tenancy | Proposed (amended 2026-12-10) | Option C, amended to database per customer by default (a schema and roles per service, shared instances for small customers; see 4.6) with forced row-level policies kept inside, per-tenant keys, least-privilege roles, a tenant catalogue and a rehearsed move to a silo. Edge data siloed by construction. | A alone (no exit for heavy or regulated tenants), B alone (cost for the long tail) | Q8, Q12, Deliverable 4 key strategy | Q8 or Q12 answered, or a tenant needs a silo |
| ADR-002 | Technology stack | Proposed (updated 2026-12-03, round 6) | TypeScript everywhere, Angular 21 for every front end (standalone components, signals, Tailwind v4, Vitest), Ionic with Capacitor for Android and tablet, desktop shell for the lane after a spike, Node.js serverless on AWS with the Serverless Framework ^3.40.0 (`frameworkVersion` '3', `nodejs22.x`; `node:http` only as a local harness over the same handlers), PostgreSQL in the cloud, SQLite on the terminal, managed queues. Round 7: the branch server is Docker with Node.js and Express, Serverless `^3.40.0` for cloud services only. | Java and .NET (no skill, no library reuse), React, native Android as the main app, Redis, a streaming platform | Q4, Q7, A-C1 | Spike results, Q7 |
| ADR-003 | Offline-first and sync | Proposed (updated 2026-12-03, round 5) | SQLite local store, journal and event log, idempotency key of terminal id, monotonic sequence and UUID, pull deltas down, acknowledged batch upload, layered duplicate protection L1 to L8, one domain library with no IO. Added in round 5: a hint channel in the MVP (outbound socket opened by the branch server, hint carries only the new sequence number, data still travels by pull), a 20 second price propagation requirement with its measurement and budget (section 6.12), a poll fallback interval derived from that target, and the heartbeat of contract K9. | Browser storage, full event sourcing, database replication, push-only sync (data over the socket) | ADR-002, Deliverable 4 (versions, sale line) | A measured result that misses the 20 second target, a change of the target, a future inventory module |
| ADR-004 | Fiscal numbering and the Signing Module | Proposed (decisions D1 to D12 are decided by the user) | One numbering authority per signing instance with exclusive leased sub-ranges, terminals hold no key, local instance on the branch server, cloud instance and optional hot standby as fallback, envelope signed in the cloud, outbox in the same transaction as the number, a country plug-in interface. Flagged unvalidated: OQ-2, OQ-3, OQ-4, SHA-1 and managed-key question (OQ-7). Round 7: the Signing Module is the separate unit `CC_SUIT_MFL`, with no N2 (no instance reachable means no document and the sale is blocked). | Terminal requests ranges (brief A), branch server distributes ranges to terminals (brief B), cloud only | OQ-2 to OQ-4, OQ-6, OQ-7, OQ-18 | A ruling from the tax authority, a failed hardware proof of concept |
| ADR-005 | Platform admin unit and identity placement | Proposed | Third unit owns tenant registry, entitlements, country profiles, support grants, and the human identity issuer. The POS unit owns device identity on the device. Round 5: the terminal registry and the PIN verification are in the customer console unit, and who issues the device credential is open (OQ-21). | Identity in the POS unit, one directory per unit | OQ-1 answer, OQ-13 | A decision to merge teams or a federation requirement |
| ADR-006 | Contract between units | Proposed | Versioned pull feed for catalogue, managed queue and topic events for lifecycle and sale events, schemas in the provider repository, consumer-driven contract tests. Round 5 adds K9 (fleet status: heartbeat and hint over an outbound socket with an HTTP fallback), schema in the repository of the receiver, and terminal events in K3. | Synchronous calls, shared database, streaming platform | Q2 | Event volume, ordering need |
| ADR-007 | In-doubt failover and the duplicate-document path | Proposed | Layered mitigation of OQ-5: sale-derived key, bounded wait and query, central sale registry check, hold and pair detection, annulment path AN-1 and AN-2, optional fail-closed. | Resend only (M-1), fail closed by default (M-4), synchronous replication only (M-3) | OQ-4, OQ-5, OQ-17 | A tax-authority ruling |
| ADR-008 | Branch server hardware baseline, packaging and update | Proposed | Baseline of 9.7 (D10), signed immutable image or signed containers with an updater, staged rings, automatic rollback, outbound-only management. Round 7: Docker containers with Node.js and Express for Phase 2. | Manual package updates, host terminal | D10, hardware proof of concept, OQ-9 | Proof of concept |
| ADR-009 | Store topology | Proposed | One product, a per-store topology setting, one sync and signing contract. Branch server standard, cloud only for reliable stores. | Cloud only for all, branch server for all | OQ-2, connectivity data | Connectivity measurements |

Dependencies on the open data model (Deliverable 4) are listed in section 14. ADR-001 and ADR-003 cannot be accepted before it closes.

---

## 13. Risks

| # | Risk | Consequence | Mitigation | Detection |
|---|---|---|---|---|
| RK1 | Local signing and local numbering not accepted by the tax authority (OQ-2, OQ-3) | The branch-server signing design must change (cloud signing only) | Validate before building the signing module. Keep the plug-in boundary so signing location is configuration. | Written answer or provider opinion |
| RK2 | One sale with two legal documents after failover (OQ-5) | Revenue and tax declared twice, correction effort | Layers of 7.6.3 | Pair detections, in-doubt metrics |
| RK3 | Duplicate fiscal number | Rejected or invalid document | Exclusive leases, counter committed before response, no promoted standby on the primary's range | Bridge duplicate-number answers, gap and orphan reports |
| RK4 | Branch-server compromise | Fraudulent documents with a valid key | Baseline (9.7), lease expiry, revocation, audit chain | Anomaly alerts on rate and amount |
| RK5 | Duplicate sale on sync | Revenue and stock counted twice | Layers L1 to L8 | Duplicate-key and UUID mismatch alerts |
| RK6 | Terminal database loss | Unsynced sales lost | Early upload to the branch server, signed document content in the instance | Queue age alerts, till reconciliation |
| RK7 | Connection-pool tenant leak (4.4 item 2) | Cross-tenant exposure | Per-transaction tenant setting, tests, proxy chosen by proof of concept | Isolation tests in the pipeline |
| RK8 | Version skew across the fleet | Terminals cannot sync or sign | N-1 policy, rings, update-required indicator | Version report |
| RK9 | Update failure on a branch server | Store loses local signing | Staged rings, A/B or signed containers, automatic rollback, standby updated first | Health checks |
| RK10 | Managed key service lacks the required algorithm (OQ-7) | Keys must be decrypted in function memory | Envelope encryption, least-privilege functions, memory handling | Access logs and alarms |
| RK11 | Shared signing library needs extraction from the bridge repository (OQ-18) | A hidden dependency or a drifting copy | A separate job with its own acceptance, version pinning and signature test vectors | Contract tests between the bridge and the library |
| RK12 | Desktop shell cannot drive the real peripherals (Q7, OQ-14) | Re-work of the terminal layer | Early spike with the real devices | Spike report |
| RK13 | Serverless cold starts or connection limits hurt the checkout path | Slow signing in cloud-only stores | Provisioned capacity, proxy, containers fallback | Latency metrics |
| RK14 | Platform admin unit becomes a single point of failure for sign-in | Admin users cannot sign in | Cached key sets, not in the sale path, redundancy of the issuer | Availability metrics |
| RK15 | Scope creep into future modules | Delay | Only extension points (Deliverable 2 section 5.4) | Review |
| RK16 | Removed in round 7 (N2 no longer exists) | Not applicable | No instance reachable means no document and the sale is blocked | Blocked-sale metric (section 9.4) |
| RK17 | Unverified technology statements in this document | Wrong decision | List of proof-of-concept items in section 15 | PoC reports |
| RK18 | Brute force of the 10-digit terminal PIN (about 33 bits, section 8.8) | A device enrols as a terminal of another store or tenant, and gets its device credential | Single-use exchange for a credential, expiry, rate limiting, lockout, store binding, keyed hash, uniform failure, audit, optional approval (M1 to M11) | Failed-exchange rate alerts, enrolment audit |
| RK19 | The hint channel is not needed for correctness but is needed for the 20 second target | If the channel is down or lossy the system stays correct but prices arrive later than 20 seconds, and nobody notices | The propagation lag is measured and reported per price version (section 6.12). An alert fires when the share within 20 seconds falls. Poll fallback as below | Propagation report, socket health in the fleet dashboard |
| RK20 | The poll fallback interval is chosen without reference to the target | The target is missed whenever the hint is missing | The interval is derived from the target by the rule of section 6.12 and a configuration that breaks the rule is rejected. The request cost is reported | Configuration validation, request-rate metrics |

---

## 14. Dependencies on Deliverable 4 (not closed)

Deliverable 4 is `03-phase1-product-master-data-model.md`. It is being written in parallel and is not closed. This document does not edit it and refers to topics by name. Section names in it may differ.

| Topic of Deliverable 4 | What this document assumes | What would change if Deliverable 4 differs |
|---|---|---|
| Multi-tenant strategy section | Every row carries a tenant key. The master database follows ADR-001 (pooled with forced policies, silo option). | ADR-001 is re-tested against the proposed keys and indexes. |
| Base-unit rule and conversions | Stock and cost are in one base unit per product. Presentations are conversions only (R3 of Deliverable 2). The domain library holds the conversion logic. | Library API and sale record change. |
| Sale line fields (C5) | A sale line carries presentation id, quantity in the sold unit and in base unit, price applied with price list and master version, tax category. | Sync record format changes. |
| Decimal and money representation | Minor units for amounts and decimal scale per unit of measure, no floating point (5.3 rule 2). | Domain library data types. |
| Version and effective-date fields | Every published record has an id, a version and an effective-from date, and is deactivated, not removed (C4). | Change-feed cursor design. |
| Barcode resolution strategy | Resolution is done locally on the replica, with uniqueness inside a tenant. | Local index design and unknown-code events (C8). |
| Price engine model and snapshot | A snapshot of rules can be evaluated by the domain library with no IO. | The size and shape of the replica. |
| Tax categories and country profile binding | Tax category per product, rates from the country profile. | Fiscal document builder inputs. |
| Extra attributes | Configurable attributes are data, and are part of the replica only if the checkout needs them. | Replica size. |
| Inventory extension points | Sale events carry base-unit quantities (C5, C7). | Event schema. |

What this document gives to Deliverable 4: the tenant key and isolation rules (4.6), the version and effective-date rule, the quantity and money type rule, the change-feed contract (3.4), the replica scope (6.1), and the sale event content.

---

## 15. Open questions and proof-of-concept items

### 15.1 Decisions needed from the user

| Id | Decision | Options | Recommendation | Blocks |
|---|---|---|---|---|
| OQ-13 | Where does human identity live? | I-1, I-2, I-3 (3.6) | I-2 | ADR-005, the admin unit scope |
| OQ-14 | Terminal shell for the lane | H1 to H4 (10.2) | H1 after a spike with real peripherals (needs Q7) | ADR-002, ADR-008 |
| OQ-15 | Confirm AWS as the cloud (A-C1) | AWS, another provider | AWS | ADR-002, section 9 |
| OQ-16 | Recovery point and recovery time objectives, and latency targets. The price propagation latency is decided (20 seconds, round 5, section 6.12). Other latencies (scan to line, signing, fleet status freshness) stay open | Not defined | Define per tier before the MVP | Section 9.5, PoC-5 |
| OQ-20 | Terminal PIN: is the PIN alone the identifier (as decided), or typed together with a store code, and is an administrator approval step wanted after a valid PIN? | PIN alone with the mitigations M1 to M11. PIN plus store code. PIN plus approval | Keep the decision, add M1 to M10, and decide on M11 and on a store code after a threat review | Registry change, section 8.8 |
| OQ-21 | Who issues the device credential after a valid PIN: the platform identity (K2 issuer, as the registry change assumes) or the POS unit device identity (as sections 2.3 and 8.1 said before round 5)? | Issuer in the platform admin unit through a port. POS device identity service | The issuer, behind a port, until decided. K2 currently issues only tenant scope tokens (change `pos-admin-tenant-lifecycle`) | Registry change, Phase 2 enrolment |
| OQ-22 | Where does the cloud end of the outbound socket run: the sync service of the POS unit, or the customer console unit? | POS sync service. Customer console unit | POS sync service, which already relays the feed to the stores. It forwards heartbeats to the fleet read model | K9 contract, Phase 2 |
| OQ-23 | The 20 second target: does it hold when the hint channel is down (poll interval derived, more requests) or only with the hint? Which percentile or share must meet it in production, and what are N and the heartbeat interval? | All terminals in the population. A percentile such as 99 percent. Hint-dependent with an alert | Test: all terminals in the population. Production objective to be set after the spike | Section 6.12, Phase 2 acceptance |
| OQ-24 | Thresholds of the green, amber and red indicator of a store in the fleet dashboard | The rule proposed in change `pos-tenant-admin-fleet-dashboard` | The proposed rule, tagged [U] | Phase 1 fleet API |
| OQ-25 | May a store with active terminals be closed? | Refuse. Allow and refuse new enrolments | Allow, new enrolments refused (default in the registry change) | Registry change (extends OQ-S2 of the store registry) |
| OQ-17 | Hold window length and which annulment path is acceptable | AN-1, AN-2, fail-closed | Layered (7.6.3), to validate | ADR-007 |
| OQ-18 | Extract the shared signing library from the bridge repository | New job, or copy | A separate job with its own acceptance | ADR-004 |
| OQ-19 | Branch-server database engine | SQLite, PostgreSQL | Proof of concept | ADR-008 |
| OQ-9 | Standard for stores without a server | Supplied server, host terminal, cloud only | Supplied server (docx 5.8.1) | Costs |

### 15.2 Questions for the tax authority, a provider, an accountant (not answerable from the repository)

The questions OQ-2, OQ-3, OQ-4, OQ-6, OQ-7 and OQ-8 of Deliverable 2 section 13.2 remain open and block the signing module. OQ-5 is answered by the user (resend), and its legal correction path is added as OQ-17.

### 15.3 Proof-of-concept items

| # | Item | Question | Result needed for |
|---|---|---|---|
| PoC-1 | Reference branch-server hardware | Does the TPM or the substitute work unattended after a power cut? How many terminals does one unit serve? | ADR-008, D10 |
| PoC-2 | Connection pooling with row-level policies | Does the tenant value stay safe with the chosen proxy and serverless concurrency? | ADR-001 |
| PoC-3 | Managed key service and the signature profile | Can it sign with the required algorithm? If not, is envelope encryption acceptable? | ADR-004, OQ-7 |
| PoC-4 | Desktop shell with real peripherals | Printer, scanner, scale, drawer, payment terminal | ADR-002, OQ-14 |
| PoC-5 | Cloud MFL latency | Cold starts and atomic counter contention at checkout rates | ADR-002, ADR-009 |
| PoC-6 | Branch standby replication | Replication delay and promotion procedure | ADR-007, OQ-19 |
| PoC-7 | Tenant move from pool to silo | Time and tooling to move one tenant | ADR-001 |
| PoC-8 | Terminal SQLite with encryption in the shells | Native binding and encryption in the desktop shell and on Android | ADR-003 |
| PoC-9 | Hint channel and the 20 second measurement | Does the outbound socket (opened by a branch server behind a store firewall) deliver a hint and carry heartbeats at the example scale, and what are the measured shares of the budget of section 6.12? What poll interval meets the target without the hint? | ADR-003, OQ-22, OQ-23 |

### 15.4 Status of the baseline questions

| Id | Used here as |
|---|---|
| Q6 | Not used |
| Q7 | Hardware needed for the shell decision. Blocks OQ-14. |
| Q8 | One illustrative sizing in 1.3. Blocks capacity targets and the choice between A, B and C weights. |
| Q10 | Tenant, store and terminal stay countable and metered through the admin unit (K3). |
| Q11 | Not assumed. |
| Q12 | Card data assumed absent. Residency open. Affects region and silo option. |

---

## Appendix A. Evidence used

| Topic | Where | Notes |
|---|---|---|
| Hierarchy, configuration, module map, flows, risks, contract rules C1 to C10 | `01-functional-architecture.md` | Reused, not repeated. |
| Competitor offline, regulators, country dimensions | `00-market-analysis.md` sections 9 to 11 | Regulator statements are tagged as in that document. |
| Signing design D1 to D12, MFL sections 5.2 to 5.14 | `POS-comparativa-y-modulo-de-firma-offline.docx` section 5 | Binding decisions. Section 5.12 items stay UNCONFIRMED. |
| Bridge contract | `DTE-SII-BRIDGE/docs/api-spec.yml`, cited by line | Not restated from memory. Not changed. |
| Bridge signing code | `DTE-SII-BRIDGE/src/services/ted.service.ts`, `src/services/caf.service.ts`, `src/utils/signature-profile.ts` | Evidence of what the bridge does. A code comment is not a regulator source. |
| Answers | `factory/jobs/003-pos-platform-discovery/answers.md` | Q3, Q9, Q13, D4, OQ-1, OQ-5 are binding. |
| Technology claims about databases, cloud services and runtimes | Analyst knowledge | Tagged `[U analyst]`. Listed for proof of concept in 15.3. |
