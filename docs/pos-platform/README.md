# POS platform discovery (job 003)

Status: in review (Deliverable 1, Phase 0, and Deliverable 2, functional architecture, are written. Deliverable 2 is a draft that follows Deliverable 1, which is not accepted yet). Deliverable 3, technical architecture with ADR proposals, is a draft, because Deliverable 4 (data model) is not closed.
Scope: discovery documents for a multichannel, offline-first, multi-tenant SaaS POS platform. It is sold first in Chile, configurable per country, with Mexico as the likely second market. The first implementation target is a supermarket checkout POS.
Assumptions relied on by this index: Q1 to Q5, Q9 and Q13 (answered, see "Decisions and assumptions"). Q6, Q7, Q8, Q10, Q11 and Q12 are open.
Open questions: Q6, Q7, Q8, Q10, Q11 and Q12, listed below, and the review gate in `00-market-analysis.md` section 14.
Language: English only. Spanish and Mexican tax terms are glossed on first use. No code, no DDL and no final SQL appear in any document of this folder.

## Index and status

| Deliverable | File | Status | Depends on |
|---|---|---|---|
| 1. Phase 0 market analysis | `00-market-analysis.md` | in review | Q5, Q6 |
| 1. Sources for Phase 0 | `sources.md` | in review | none |
| 1. Research notes (inputs, not deliverables) | `research/group-a-chile-and-loyverse.md`, `research/group-b-vendus-shopify-odoo-square.md`, `research/group-c-enterprise-and-regulatory.md` | input | none |
| 2. Functional architecture | `01-functional-architecture.md` | in review | Deliverable 1 accepted |
| 3. Technical architecture (ADR proposals) | `02-technical-architecture.md` | draft | Deliverable 2, Q4. Final stack and ADR acceptance wait for Deliverable 4 |
| 4. Phase 1 product master data model | `03-phase1-product-master-data-model.md` | draft (Part A conceptual in review, Part B logical pending) | Deliverables 2 and 3 |
| 5. Implementation roadmap | `04-roadmap.md` | draft | Deliverables 1 to 4. Inputs are proposals: ADRs proposed, data model Part A in review, SII validations pending |

Status values: draft, in review, accepted. Each deliverable ends in a user review gate and no deliverable starts before the previous one is accepted. File names and the folder are proposals pending user approval. Product master and POS are two separate deployable units, each in its own future repository, with a contract between them (Q2). A third unit, the platform admin unit, creates tenants (OQ-1, see "Decisions and assumptions"). Stores live in the customer console unit (D-R1). Four repositories were created empty by the user: `CC_SUIT_MAESTRA`, `CC_SUIT_POS`, `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN`; this job does not fill them. A fifth, `CC_SUIT_MFL` (the Signing Module), was created by the user in round 7.

## Evidence legend

Every market statement about a competitor or a regulator carries one of three tags, a source id from `sources.md` and the access date (all 2026-12-01).

| Tag | Definition |
|---|---|
| VERIFIED | Confirmed in an official technical source (product documentation, API reference, help center, pricing page, release notes, or terms) that was actually opened during this job. |
| CLAIMED | Stated only on marketing material (landing pages, blog, press release, case studies) or by a third party (review sites, resellers) that the vendor does not confirm in technical docs. |
| UNCONFIRMED | Not found, source unreachable, contradictory sources, or only recalled from memory. Default tag when in doubt. |

Short form used in tables: `[V S-XXX-nn]`, `[C S-XXX-nn]`, `[U S-XXX-nn]`. An analyst inference is always UNCONFIRMED. A claim that depends on a page that could not be opened is UNCONFIRMED.

## Glossary

Canonical terms, defined once here and used with these meanings in every document. Competitors use the same words with other meanings (for example "packaging", "variation", "composite item"). Each document that compares competitors says when it maps a competitor term to one of these.

| Term | Definition |
|---|---|
| Product | The merchandise item a tenant buys, stocks and sells, independent of how it is packaged or sized. Example: butter. |
| Variant | A version of a product that differs by an attribute which changes what is stocked or sold, for example size, flavour or colour, and may have its own identity (code, barcode, price). Example: salted butter versus unsalted butter. |
| Presentation | A commercial pack of a product or variant, with its own barcode and price, defined as a fixed quantity of the base unit. Examples: a box of 12 units, a pack of 6 units, a 250 g portion. A presentation is a conversion and never a separate stock. |
| Unit of measure | A named measurement (unit, kilogram, gram, litre) with conversion factors to other units of the same dimension, and a rule for decimal precision. |
| Base unit | The single unit of measure in which the stock and the cost of a product are held. Every presentation converts to the base unit. |

Chile profile terms (they appear only inside Chile-labelled context, never as defaults of a generic model):

| Term | Gloss |
|---|---|
| SII | Servicio de Impuestos Internos, the Chilean tax authority. |
| DTE | Documento tributario electrónico, electronic tax document. |
| Boleta | Retail sales receipt. |
| Factura | VAT invoice. |
| Nota de crédito | Credit note. |
| CAF | Código de autorización de folios, the authorization file for a range of document numbers issued by the SII. |
| Folio | Document number. |
| IVA | Chilean VAT, shown as a separate line on Chilean documents. |
| UF | Inflation-indexed unit of account used by Chilean vendors to price subscriptions. |
| CLP | Chilean peso. |
| RUT | Chilean tax identification number. |

Mexico profile terms:

| Term | Gloss |
|---|---|
| SAT | Servicio de Administración Tributaria, the Mexican tax authority. |
| CFDI | Comprobante fiscal digital por Internet, the Mexican electronic invoice. |
| PAC | Proveedor autorizado de certificación, a provider authorized to stamp CFDI. |
| Timbrado | Stamping of a CFDI by a PAC. |
| Factura global | Periodic CFDI that groups sales to the public in general. |

## Decisions and assumptions

### Decisions from `answers.md` (binding)

| Id | Decision | Consequence for the documents |
|---|---|---|
| Q1 | The POS is an independent SaaS product with its own product master. SAP B1 is an optional adapter. | SAP is modelled as a future adapter behind a port. The SAP mirror tables are not the base model. |
| Q2 | All five documents stay in this repo under `docs/pos-platform/`. Product master implementation will live in a separate new repo. The POS will live in another separate new repo. Neither repo exists yet. | Documents must treat product master and POS as two deployable units with a contract between them. `architecture.md` proposed the master inside the POS and this is overridden. No entry is added to `config.yaml` by this job. |
| Q3 | Comercial Castro is a potential customer, not defined yet. Answered 2026-12-01: the reference customer has 4 stores x 6 terminals (24 terminals), medium connectivity, stores that may or may not have a server, and replaces its current POS. | No document may use Comercial Castro volumes, stores or connectivity as the sole design basis. The 4 x 6 shape is used only as one labelled sizing example. |
| Q4 | Team skills: Angular, Ionic, Node.js serverless TypeScript, MySQL or PostgreSQL (both acceptable). | Stack comparison must start from these skills. PostgreSQL versus MySQL stays an open comparison (affects multi-tenancy, see Deliverable 3). |
| Q5 | Chile only for MVP. Design must not be Chile-limited. Per-country configuration of tax documents, taxes, currency, rounding and fiscal rules. Mexico is the likely second market. | Cross-cutting design requirement. `00-market-analysis.md` section 10.2 lists the configurable dimensions. |
| Q9 | Answered 2026-12-01: documents at checkout for now are boleta, factura and nota de credito only (Chile profile). The business has no contingency policy for the case where signing is impossible. | The contingency levels N0 and N1 stay an unvalidated proposal (Deliverable 2 section 9.6, Deliverable 3 section 7.8). Round 7 removed N2: without a reachable instance no document is issued and the sale is blocked. |
| Q13 | Answered 2026-12-01: accepted. Option C of job 002 (own price model, SAP as adapter) is accepted and its logical sketch is reused in Phase 1. | Deliverable 4 reuses the sketch. |
| D4 | Accepted 2026-12-01: minimum branch-server hardware as proposed (disk encryption, UPS, TPM or a documented substitute), to be adjusted later. | Baseline in Deliverable 3 section 9.7. |
| OQ-1 | Answered 2026-12-01: tenant (customer) creation is done by a separate back-office unit (platform admin) operated by vendor support and sales staff. Stores are created by the customer in self-service. | Three deployable units: platform admin, product master, POS. Deliverable 2 section 13.1 records it. Deliverable 3 sections 2 and 3 give the container diagram and the three-unit contract. |
| OQ-5 | Answered 2026-12-01: when a signing request is in doubt at failover, the terminal resends it. | The resulting duplicate-document risk is mitigated by central sale-level idempotency and an annulment path (Deliverable 3 section 7.6). The legal form of the correction is UNCONFIRMED. |
| Round 4 | Answered 2026-12-03: the four legacy OpenSpec changes (`tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation`, `pos-punto-de-venta`) are archived and the platform is built from zero. Repository meanings confirmed: `CC_SUIT_ADMIN` is platform administration (vendor support and sales), `CC_SUIT_TENANT_ADMIN` is the customer console (stores, users, configuration). | The new changes do not coexist with the legacy ones. Their code in the old repositories is untouched. |
| D-R1 | Answered 2026-12-03: stores (sucursales) are an attribute of each customer and live in `CC_SUIT_TENANT_ADMIN`, which owns the store registry and publishes the store events (K3). | Increment 1.1 consumes K3 from that unit. Roadmap section 5.1 and Deliverables 2 and 3 are updated. The terminal registry owner was left open here and is decided in round 5 (below). OpenSpec change `pos-tenant-admin-store-registry`. |
| D-R8 | Partly answered 2026-12-03: increment 1.8 (import and SAP adapter) is NOT in the MVP for now. The order of the future phases F1 to F6 stays open. | Roadmap section 5.1 and Deliverable 4 section B15 marked as deferred. |
| Round 5 | Answered 2026-12-03: (1) a price saved in the master must be visible at the terminal within 20 seconds (analyst reading, to confirm: under normal connectivity, offline terminals excluded, measured from the commit of the price version in the master to the terminal applying it). (2) The change hint is in the MVP: the branch server opens an outbound connection to the cloud, terminals receive the hint from it over the LAN, stores without a branch server reach the cloud directly. (3) New contract K9 for fleet status: heartbeat or socket, online or offline derived from a missing heartbeat for N seconds, the socket carries hints and heartbeats and plain HTTP heartbeat is the fallback. (4) A fleet dashboard in `CC_SUIT_TENANT_ADMIN`: store with a green, amber or red indicator and its terminals underneath, price version behind, signing level N0, N1 or N2. Full dashboard in Phase 2, contract and read model in Phase 1 against simulated nodes. (5) Terminals are created per store in `CC_SUIT_TENANT_ADMIN`. The POS identifies its terminal at start by a unique 10-digit PIN per terminal. Analyst note: about 33 bits of entropy, so rate limiting, lockout, expiry, store binding and a single-use exchange for a device credential are needed. | Deliverable 2 sections 1.4, 5.2, 5.3, 6.2, 9.1, 9.7, 9.8. Deliverable 3 sections 2.2, 3.2 to 3.4, 6.4, 6.9, 6.11, 6.12, 8.8, ADR-003, RK18 to RK20, OQ-20 to OQ-25, PoC-9. Deliverable 5 increments 1.10 to 1.12, 2.10, 2.11, risks K-17 to K-19, D-R9, D-R10. OpenSpec changes `pos-fleet-status-contract`, `pos-tenant-admin-fleet-dashboard`, `pos-tenant-admin-terminal-registry`. |
| Round 6 | Answered 2026-12-03: mandatory stack. All front ends are Angular 21 (standalone components, signals, Tailwind v4, Vitest): platform admin console, tenant console with stores, terminals and fleet dashboard, catalogue admin UI, POS lane (Angular with Ionic and Capacitor). All backends are Serverless Framework `^3.40.0` on AWS Lambda `nodejs22.x`; `node:http` servers are local harnesses only. Audit: the master had `frameworkVersion` '4', admin and tenant units had no Lambda handlers, no Angular front end existed. | ADR-002 and the stack section of Deliverable 3 updated. OpenSpec changes `pos-serverless-v3-alignment`, `pos-admin-console-web`, `pos-tenant-admin-console-web`, `pos-master-catalogue-web`. Roadmap section 5.0 and increment 1.A. |
| Round 7 | Answered 2026-12-04: Phase 2. (1) `CC_SUIT_MFL` is a separate repository and unit, the Signing Module: fiscal port, test signer, signing library copied from the bridge with test vectors (bridge untouched), numbering and CAF, local and cloud instances, outbox, in-doubt registry and the fiscal console (Angular). The POS repository must not depend on the signing library. MFL is the K8 consumer. (2) The branch server (POS sync relay and MFL local instance) runs as Docker containers with Node.js and Express, not as a Lambda. Serverless `^3.40.0` stays mandatory for every cloud service, including the cloud MFL, and the Express apps reuse the cloud handlers and domain code. (3) Cashier operators: a POS-owned operator directory synced to the terminal for offline PIN verification, no UI in Phase 2. Identity of people stays in `CC_SUIT_ADMIN`. (4) Scope is the full Phase 2 (POS 2.1 to 2.11, MFL 2S.1 to 2S.10) per `factory/jobs/027-phase2-pos-and-signing/parallel-plan.md`. (5) The defaults of `architecture.md` "Gates and defaults for open blockers" are accepted: peripherals behind port fakes until Q7, SQLite behind a store port, key decrypted in function memory behind a custody port for the cloud MFL, Mexico out of scope, and no N2. | Deliverables 2, 3 and 5 updated: `02-technical-architecture.md` sections 2.1, 2.3, 3.2, 3.4, 6.4, 7.2 to 7.8, 8.5, 9.6, 9.7, 10 and ADR-002, 004, 008. `04-roadmap.md` sections 0.12 to 0.14, 6, 6.1 and 7. `01-functional-architecture.md` sections 9.1, 9.3, 9.6 and 10.4. Phase 2 change list and waves: `factory/jobs/027-phase2-pos-and-signing/` (`architecture.md`, `parallel-plan.md`). |
| OQ-C10 | Answered 2026-12-03: country profile and tax data are loaded from a file. | Loader specified in the OpenSpec change `pos-master-catalog-core`. How the admin unit hands the profile content to consumers is still open. |

### Still unanswered, not blocking Deliverable 1

Q3, Q9 and Q13 were answered on 2026-12-01 and are recorded in the decisions table above. They are no longer open.

| Id | Question | Used by Deliverable 1? |
|---|---|---|
| Q6 | Competitors beyond the list that matter to the business. | Not answered. Three Chile candidates were added by the analyst and are labelled "added by analyst, not in brief". The user should keep, replace or drop them. |
| Q7 | Hardware: scales with embedded-weight barcodes, printers, scanners, payment terminals, payment-provider integration. | Not assumed. Hardware is reported per competitor only. |
| Q8 | Expected scale: tenants, stores per tenant, terminals, transactions per day. | Not assumed. |
| Q10 | Commercial model (per terminal, per store, per transaction). | Not assumed. Competitor models are listed, none is adopted. |
| Q11 | Languages and currencies beyond Spanish and CLP. | Not assumed. |
| Q12 | Data residency and compliance (personal data law, card-data scope). | Not assumed. |

### Assumptions made by Deliverable 1

- A1: The analysis date and the access date of every source is 2026-12-01 (UTC). Competitor facts and prices change, so they need a refresh date before later use.
- A2: Competitor profiles cover the products named in the brief. Where a vendor has several products (Lightspeed, Oracle, NCR Voyix), the product relevant to retail checkout was assessed and the others are named as not assessed.
- A3: Official sources can support VERIFIED. Landing pages and third-party pages support CLAIMED at most. This follows the rules in the spec.
- A4: The three research notes in `research/` are the factual input of `00-market-analysis.md` and `sources.md`. No fact was added from memory.

## Conventions

- Mermaid fenced blocks are the only allowed diagram format. Phase 0 has no diagrams.
- Each document opens with a status line, the assumptions it relies on (by Q-id) and its open questions.
- Each design topic in later documents has an options table with pros, cons and cost, a recommendation, what would change the recommendation, and a "Challenge to the brief:" line where a better solution exists.
