# User answers to blocking questions (2026-12-01)

- Q1: The POS is an independent SaaS product with its own product master. SAP B1 is an optional adapter.
- Q2: All definitions (the five documents) stay in this repo (CC_SUIT_SPECS, docs/pos-platform/). Product master implementation goes in a separate new repo. The POS also goes in its own separate new repo. Repos not created yet.
- Q3: Comercial Castro is a potential customer, not defined yet. Do not design around it as the sole pilot.
- Q4: Team skills: Angular, Ionic, Node.js serverless TypeScript, MySQL or PostgreSQL (both acceptable).
- Q5: Chile only for MVP, but design must not be Chile-limited: per-country configuration (tax documents, taxes, currency, rounding, fiscal rules). Mexico is the likely second market.

# Design decisions on the signing module (MFL), 2026-12-01
- MFL runs on the branch server; each POS keeps a journal of requests and responses and holds no keys.
- A cloud serverless MFL serves online services ("online POS") with the same API.
- Server-down fallback: BOTH the cloud MFL and a hot standby branch server.
- The certificate signer must accept the certificate being distributed (branch servers and cloud).
- The envelope sent to the SII is signed in the cloud.
- Minimum branch server hardware (TPM, disk encryption, UPS): not defined yet.

# Answers to Q3, Q9, Q13 and D4 (2026-12-01)
- Q3: reference customer has 4 stores x 6 POS terminals (24 terminals). Connectivity quality: medium. Each store may or may not have a server. The current POS (Advicom) is replaced. Comercial Castro remains a potential customer, not the sole basis.
- Q9: documents at checkout for now: boleta, factura, nota de credito only. The business has NO contingency policy for when signing is impossible.
- Q13: accepted. Option C of job 002 (own price model, SAP as adapter) is accepted; its logical sketch is reused in Phase 1.
- D4: minimum branch server hardware accepted as proposed (disk encryption, UPS, TPM or documented substitute); to be adjusted later.

# Answers to OQ-1 and OQ-5 (2026-12-01)
- OQ-1: tenant (customer) creation is done by a separate back-office capability operated by the vendor's support and sales staff (a "platform admin" unit, a third unit besides product master and POS). Stores (sucursales) are created by the customer itself through the platform (self-service).
- OQ-5: when a signing request is in doubt at failover, the terminal RESENDS it. Analyst note: resending to a different MFL instance can create a second folio if the first instance had already signed; must be mitigated by sale-level idempotency checked centrally and an annulment path.
- Next: Deliverable 3 (technical architecture, draft) and Deliverable 4 (Phase 1 data model, conceptual then logical).

# Answers to the pre-construction questions (2026-12-01, round 3)
Accepted by the user: Documents 1, 3 and 4 (ADRs of Document 3 become accepted; Part A and Part B of Document 4 accepted).
Tax-side statements made by the user (NOT verified against an SII source; keep tagged UNCONFIRMED until a source is opened):
- The SII allows signing locally (no connection) and documents may be regularised within one month (submission window ~1 month).
- A CAF can be split between instances.
- With no MFL available, no document can be issued (this withdraws the provisional-voucher idea of N2; whether the till may still sell without a document is open and defaults to: sale blocked).
- The signing certificate is supplied by the customer, issued by a certifying entity.
Other decisions:
- OQ-13: user identity lives in the platform administration unit.
- Cloud: AWS.
- Standard mini server for stores without a server: yes.
- Extraction of the signing library from the bridge: a separate job, yes.
- Repositories (already created empty by the user, no commits): CC_SUIT_MAESTRA (product master), CC_SUIT_POS (POS), CC_SUIT_ADMIN, CC_SUIT_TENANT_ADMIN. Assumed meaning: ADMIN = platform administration for vendor support/sales staff (tenant creation, issuer/identity); TENANT_ADMIN = customer-facing tenant administration (stores, users, configuration, self-service). TO BE CONFIRMED.
- Factory manifest: to be declared by the assistant. OpenSpec: to be created from Documents 3 and 4.
- Environment for now: local, database in Docker, Liquibase for scripts. Database engine follows the accepted ADR-001 (PostgreSQL with forced RLS) unless changed.

# Decisions round 4 (2026-12-03)
- Legacy OpenSpec changes tenant-users-centralization, cc-suite-tenant-identity, saas-platform-foundation and pos-punto-de-venta are ARCHIVED (obsolete, "we start from zero"). Archived with --skip-specs on 2026-12-03 (main specs not updated). Their code in the legacy repos is untouched. The new platform is built from zero.
- Repo meanings confirmed: CC_SUIT_ADMIN = platform administration (vendor support and sales); CC_SUIT_TENANT_ADMIN = customer console (stores, users, configuration).
- D-R1: stores (sucursales) are an attribute of each customer and live in CC_SUIT_TENANT_ADMIN. That unit owns the store registry and publishes the store events (K3).
- D-R8: increment 1.8 (import and SAP adapter) is NOT in the MVP for now.
- OQ-C10: country profile and tax data are loaded from a file.

# Decisions round 5 (2026-12-03): price propagation, fleet status, terminal registry
- Price propagation target: a price saved in the master must be visible at the terminal within 20 seconds (analyst reading: under normal connectivity; offline terminals excluded, they catch up on reconnect; measured from the commit of the price version in the master to the terminal applying it).
- Change hint: part of the MVP. The branch server opens an OUTBOUND connection to the cloud (no inbound ports). Terminals receive the hint from the branch server over the LAN. Stores without a branch server: terminals reach the cloud directly.
- Fleet status contract (new K9): heartbeat or socket. Online/offline is derived from a missing heartbeat for N seconds. Transport interpretation: the outbound socket carries hints and heartbeats; plain HTTP heartbeat is the fallback.
- Fleet dashboard in CC_SUIT_TENANT_ADMIN: store with green/amber/red dot and its terminals underneath; shows price version behind and signing level N0/N1/N2. Full dashboard in Phase 2; contract and read model in Phase 1 against simulated nodes.
- Terminal registry: terminals are created per store (in CC_SUIT_TENANT_ADMIN, same unit as the store registry). When the POS starts, the terminal determines which terminal it is by a unique 10-digit PIN per terminal.
  Analyst note (flag as risk/open question, do not override): a 10-digit numeric PIN has about 33 bits of entropy, so it needs rate limiting, lockout, expiry and binding to the store, and should be exchanged for a device credential at first use instead of being the only credential at every start.
- Changes applied: update Document 2/3 and the roadmap; new OpenSpec changes pos-fleet-status-contract and pos-tenant-admin-fleet-dashboard, plus pos-tenant-admin-terminal-registry for the terminal registry decision.

# Decisions round 6 (2026-12-03): mandatory stack
- All front ends are Angular (standalone components, signals; same major as the existing cc-frontend: Angular 21, Tailwind v4, Vitest). This covers: platform admin console (CC_SUIT_ADMIN), tenant console with stores, terminals and fleet dashboard (CC_SUIT_TENANT_ADMIN), catalogue admin UI (CC_SUIT_MAESTRA), and the POS lane (CC_SUIT_POS, Angular + Ionic/Capacitor).
- All backend services are Serverless Framework, version ^3.40.0 (frameworkVersion '3', devDependency serverless@^3.40.0), AWS Lambda, nodejs22.x. The node:http servers are allowed only as local development harnesses that call the same handlers; deployable entry points are Lambda handlers declared in serverless.yml.
- Audit of the current state (2026-12-03): CC_SUIT_MAESTRA has serverless.yml but with frameworkVersion '4' (non-compliant). CC_SUIT_ADMIN and CC_SUIT_TENANT_ADMIN have no serverless.yml and no Lambda handlers (non-compliant). No Angular front end exists in any repo yet (UIs were deferred in the specs). CC_SUIT_POS is empty.

# Decisions round 7 (2026-12-04): Phase 2
- New repo CC_SUIT_MFL created by the user (bootstrapped with an initial commit on main). It holds the Signing Module: fiscal port, test signer, signing library extracted from DTE-SII-BRIDGE (copy with vectors, bridge untouched), numbering/CAF, MFL local and cloud instances, outbox, in-doubt registry, fiscal console (Angular). The POS repo must not depend on the signing library.
- Branch server: runs as a Docker container with Node.js + Express (not a Lambda). This applies to the POS branch-server sync relay and to the MFL local instance. Serverless ^3.40.0 stays mandatory for every cloud service, including the cloud MFL. The Express apps reuse the same handlers/domain code as the cloud where both exist (no duplicated business logic).
- Cashier operators: a POS-owned operator directory synced to the terminal for offline PIN verification, with no UI in Phase 2. Identity of people (staff, tenant admins) stays in CC_SUIT_ADMIN.
- Scope: the full Phase 2 (POS 2.1-2.11 and MFL 2S.1-2S.10) per factory/jobs/027-phase2-pos-and-signing/parallel-plan.md.
- Defaults of architecture.md "Gates and defaults for open blockers" accepted as written (peripherals behind port fakes until Q7, SQLite behind a store port, key decrypted in function memory behind a custody port for the cloud MFL, Mexico out of scope, no N2: without a reachable MFL no document is issued and the sale is blocked).
