# Spec: 003-pos-platform-discovery

Inputs: `brief.md`, `architecture.md`, `answers.md` (answers override architecture defaults), `factory/config.yaml`.
Type: documents only. No code, no DDL, no final SQL. `targetRepos: []`.
Output folder: `docs/pos-platform/` in this repo (CC_SUIT_SPECS).
Language: English only (AGENTS.md section 2). Spanish SII/Mexican tax terms get an English gloss on first use.

## 1. Summary

This job produces the discovery documents for a multichannel, offline-first, multi-tenant SaaS POS platform. It is sold first in Chile and must be configurable per country, with Mexico as the likely second market. The work is split into ordered deliverables, each ending in a user review gate. Deliverable 1 (current scope) is Phase 0: a market analysis of competing POS products with every claim tagged VERIFIED, CLAIMED or UNCONFIRMED, backed by a URL and access date. Later deliverables (functional architecture, technical architecture, Phase 1 product master data model, roadmap) are specified with lighter criteria and will be refined when each is reached. No deliverable starts before the previous one is accepted.

### Decisions from answers.md (binding)

| Id | Decision | Consequence for the documents |
|---|---|---|
| Q1 | The POS is an independent SaaS product with its own product master. SAP B1 is an optional adapter. | SAP is modelled as a future adapter behind a port. The SAP mirror tables are not the base model. |
| Q2 | All five documents stay in this repo under `docs/pos-platform/`. Product master implementation will live in a separate new repo. The POS will live in another separate new repo. Neither repo exists yet. | Documents must treat product master and POS as two deployable units with a contract between them. `architecture.md` proposed the master inside the POS; this is overridden. No entry is added to `config.yaml` by this job. |
| Q3 | Comercial Castro is a potential customer, not a defined pilot. | No document may use Comercial Castro volumes, stores or connectivity as a design basis. Sizing uses stated, labelled assumptions. |
| Q4 | Team skills: Angular, Ionic, Node.js serverless TypeScript, MySQL or PostgreSQL (both acceptable). | Stack comparison must start from these skills. PostgreSQL vs MySQL stays an open comparison (affects multi-tenancy, see Deliverable 3). |
| Q5 | Chile only for MVP. Design must not be Chile-limited. Per-country configuration of tax documents, taxes, currency, rounding and fiscal rules. Mexico is the likely second market. | Cross-cutting design requirement, see section 2.0. |

Still unanswered and not blocking Deliverable 1: Q6 (extra competitors), Q7 (hardware), Q8 (scale), Q9 (documents at checkout, contingency policy), Q10 (commercial model), Q11 (languages and currencies), Q12 (data residency, PCI), Q13 (job 002 option C). Each document must list which of these it assumed and how the assumption was labelled.

## 2. Acceptance Criteria

### 2.0 Cross-cutting criteria (apply to every document)

| # | Criterion | Verifiable by |
|---|---|---|
| X1 | All files are in English and under `docs/pos-platform/`. | File listing and a read-through. |
| X2 | No code, no DDL, no `CREATE`/`ALTER` statements, no final SQL in any file. The logical model (Deliverable 4) uses entity/attribute/type/constraint tables. | Search for SQL keywords and code fences other than Mermaid. |
| X3 | Diagrams use Mermaid fenced blocks. | Search for fences. |
| X4 | Per-country configuration is a design requirement, not a Chile feature. Tax documents, taxes (rates, inclusive/exclusive display), currency and minor units, rounding rules, fiscal rules and numbering authority (for example Chile CAF folios, Mexico CFDI/timbrado) are country-scoped configuration. No Chile-specific constant (19% IVA, CLP, CAF, RUT) appears as an unmarked default in a generic model. Chile-specific items are labelled "Chile profile". | Search for "IVA", "CLP", "CAF", "RUT" and check each is inside a Chile-profile context. |
| X5 | Mexico statements about SAT, CFDI, IVA or similar are either sourced with URL and date, or tagged UNCONFIRMED. Chile SII statements follow the same rule. | Per-claim check. |
| X6 | Each document opens with a status line (draft, in review, accepted), the assumptions it relies on (referencing Q-ids), and open questions. | Header check. |
| X7 | Each design topic has an options table, pros, cons, cost, a recommendation, and "what would change the recommendation". Where a better solution than the brief exists, a line starting "Challenge to the brief:" states it. | Per-topic check. |
| X8 | Canonical terms are used consistently: product, variant, presentation, unit of measure, base unit. Defined once in `README.md`. | Glossary exists, no conflicting definitions. |
| X9 | Comercial Castro is never the sole sizing or pilot basis (Q3). | Search for "Comercial Castro" and "pilot". |
| X10 | Documents treat product master and POS as separate deployable units with a stated contract between them (Q2). | Architecture documents name both and the contract. |

### 2.1 Deliverable 1: Phase 0 market analysis (current scope)

Files: `docs/pos-platform/00-market-analysis.md`, `docs/pos-platform/sources.md`, and a minimal `docs/pos-platform/README.md` (index, status table, VERIFIED/CLAIMED/UNCONFIRMED legend, glossary, "Decisions and assumptions" copied from section 1 above).

#### Evidence rules

| Tag | Definition (must be stated in README and at the top of 00-market-analysis.md) |
|---|---|
| VERIFIED | Confirmed in an official technical source (product documentation, API reference, help center, pricing page, release notes, or terms) that was actually opened during this job. |
| CLAIMED | Stated only on marketing material (landing pages, blog, press release, case studies) or by a third party (review sites, resellers) that the vendor does not confirm in technical docs. |
| UNCONFIRMED | Not found, source unreachable, contradictory sources, or only recalled from memory. Default tag when in doubt. |

#### Acceptance criteria

| # | Criterion |
|---|---|
| P1 | Competitors covered: Bsale, Defontana, Toteat, Vendus, Shopify POS, Odoo POS, Lightspeed, Oracle MICROS, NCR Voyix, Square, Loyverse. All 11 have a matrix row and a profile section. |
| P2 | "Others" in the brief is handled explicitly. The document adds at most a short, justified list of additional candidates (for example players relevant to Chile supermarkets or Mexico). Each addition is labelled "added by analyst, not in brief". If none are added, the document states so and notes Q6 is unanswered. |
| P3 | The matrix has one row per competitor and these columns: name, target market, commercial model, offline capability, inventory, products, prices, branches, terminals, tax documents, integrations, hardware, apps, reports, differentiators, limitations. No column is dropped. A wide table may be split into two linked tables sharing the competitor name, as long as all 16 fields are present. |
| P4 | Every non-empty matrix cell and every profile statement carries a tag and a source reference (see P5). A cell with no evidence says `UNCONFIRMED` and does not contain a guess. Cells may not be left blank. |
| P5 | Every source reference points to an entry in `sources.md`. Each `sources.md` entry has: id, vendor, page title, full URL, access date (ISO 8601, the day the page was opened), source type (official docs, pricing page, marketing, third party), and the language of the page. Official sources are preferred; third-party sources always yield CLAIMED at most. |
| P6 | Every URL in `sources.md` was opened during this job. A URL that could not be reached is listed in a separate "Unreachable" section with the attempt date, and any claim that depended on it is UNCONFIRMED. No URL is reproduced from memory. |
| P7 | No invented features, prices, plan names or limits. Any price appears only with currency, billing period, plan name, source id, access date and tag. Prices are not converted or normalized across currencies without stating the rate and its date. If a price is not public, the cell says "not public" (UNCONFIRMED). |
| P8 | Offline behaviour is analysed per competitor with the specific mode where known (full offline sales, limited offline, none), what works offline and what does not, and sync behaviour. Offline fiscal document issuance is analysed separately from offline sales, because it is the key risk in the architecture (CAF/stamping offline). Unknown stays UNCONFIRMED. |
| P9 | Tax document support is stated per country the competitor actually sells in, with focus on Chile (boleta, factura, nota de crédito via SII) and Mexico (CFDI). Where a competitor has no fiscal support in these countries, this is stated with a source or tagged UNCONFIRMED. |
| P10 | A "Supermarket checkout fit" section assesses, for each competitor, evidence for: barcode scan speed workflow, weighted/variable-weight items (scale barcodes), multiple barcodes per item, units/presentations (box, pack, fractional), keyboard-first operation, suspend/recall sale, till open/close and reconciliation. Evidence tagged per item. |
| P11 | A "Product master and pricing" section states, per competitor where evidence exists, how product, variant, presentation and unit of measure are modelled, whether per-store pricing exists, and whether fractional unit conversion (the butter 250 g example) is supported. Unknown stays UNCONFIRMED. |
| P12 | A "Multi-tenant / multi-store / multi-terminal" section states how each competitor models account, store and terminal and what is configurable per level. Evidence tagged. |
| P13 | A "Mexico lens" section states, from sourced evidence, which competitors support Mexican fiscal requirements and which do not, and what a per-country configuration model must cover (tax documents, taxes, currency, rounding, fiscal rules). Statements about Mexican law are sourced or UNCONFIRMED. This section is where the per-country configuration requirement (X4) is first made concrete as a list of configurable dimensions. |
| P14 | Conclusions section contains all of: (a) standard features (what nearly every competitor offers), (b) competitive advantages observed, (c) gaps (what competitors do not offer or do poorly, with evidence tags), (d) differentiation opportunities, (e) proposed positioning statement, (f) a table "Match / Improve / Differentiate" listing at least one concrete item per column and, for each item, the evidence behind it and a tag. |
| P15 | Each conclusion references the matrix rows or source ids it rests on. A conclusion based mainly on CLAIMED or UNCONFIRMED evidence says so explicitly. |
| P16 | The document includes a short "Method and limits" section: when and how sources were opened, which competitors have thin or no official documentation, which pages require login or were unreachable, and the date of the analysis. |
| P17 | The document records the evidence totals: number of cells (or statements) tagged VERIFIED, CLAIMED, UNCONFIRMED per competitor. |
| P18 | The Phase 0 document does not contain architecture decisions, stack choices or data model proposals. It may list "implications for later deliverables" in a final short section. |
| P19 | The deliverable ends with a review gate: status set to "in review" in the README, and open questions for the user (including Q6 and any competitor that could not be assessed). |

#### Definition of done for Deliverable 1

- P1 to P19 and X1 to X10 hold.
- A reviewer can pick any five random matrix cells and reach the cited page from `sources.md` in one step, finding the stated information, or the cell says UNCONFIRMED.
- The count of VERIFIED cells is reported honestly. A document with mostly CLAIMED/UNCONFIRMED tags is acceptable. A document with unsupported VERIFIED tags is not.

### 2.2 Deliverable 2: `01-functional-architecture.md` (lighter, refine when reached)

Depends on Deliverable 1 accepted.

| # | Criterion |
|---|---|
| F1 | Defines the hierarchy Platform > Tenant > Store > Terminal > Device, with cardinalities and what each level owns. |
| F2 | Defines configuration inheritance and precedence. Starting proposal: platform default < country profile < tenant < store < terminal, most specific wins, with a "locked at tenant" flag. The country profile level is new relative to `architecture.md` and is required by Q5. |
| F3 | Lists modules with responsibilities and marks each as MVP or future. Future modules from the brief are listed with extension points only, not designed. |
| F4 | Shows context diagrams (system context and container level) and shows product master and POS as separate units (Q2). |
| F5 | Describes main flows: sale, offline sale, folio/fiscal-number assignment, price update, till close. Flows use country-neutral terms with a Chile profile example. |
| F6 | Includes a country-configuration model (what is configurable per country: tax documents, taxes, currency, rounding, fiscal rules) validated against Chile and Mexico evidence from Deliverable 1. |

### 2.3 Deliverable 3: `02-technical-architecture.md` (lighter, refine when reached)

Depends on Deliverable 2 and Q4 (answered). Draft with ADR proposals, not a final stack, until Deliverable 4 closes.

| # | Criterion |
|---|---|
| T1 | Comparison tables with a recommendation for: multi-tenancy (A shared DB + tenant_id + RLS, B DB per tenant, C hybrid), stack (starting from Angular, Ionic, Node.js serverless TypeScript, MySQL/PostgreSQL), Scenario A (terminal to cloud) vs B (terminal to branch server), and fiscal folio alternative A (terminal requests from central service) vs B (branch server distributes). |
| T2 | Multi-tenancy comparison covers security, isolation, cost, scale, administration, backup/restore, migrations, audit, encryption, operations complexity, HA. It states that RLS alone is not full isolation and covers authorization, connection pooling and credential separation. It addresses PostgreSQL vs MySQL consequence for RLS. |
| T3 | Offline-first and sync design covers: local store per terminal, what must be local, incremental sync, master download, sales upload, idempotency key (terminal id + monotonic sequence + UUID), conflict resolution, retries, event log, crash recovery, disconnect detection. Duplicate-sale prevention is explicit. |
| T4 | One domain library with no IO (pricing, UoM conversion, folio accounting) is proposed so Scenario A and B do not duplicate business logic. Domain is separated from sync/transport. |
| T5 | Fiscal numbering section separates four processes: CAF/authorization administration, folio assignment, document issuance, submission to the tax authority. It states the existing bridge covers only issuance and submission and is stateless, citing `DTE-SII-BRIDGE/docs/api-spec.yml` and not restating from memory. |
| T6 | The offline stamping risk (CAF private key on terminal or branch, local signing, or deferred document) is analysed with options and a recommendation, and flagged for confirmation against SII rules. Two terminals must never use the same folio. A Mexico (CFDI) contrast is included so the fiscal module is a country plug-in. |
| T7 | Security section covers authn, RBAC per tenant/store/terminal, audit, encryption, local credential protection, session management, device authorization, and credential/permission/revocation handling for terminals offline for long periods. |
| T8 | ADR table (ADR-001 multi-tenancy, ADR-002 stack, ADR-003 offline/sync, ADR-004 fiscal numbering) with status proposed/accepted. Includes infrastructure and deployment, and the contract between product master and POS units. |

### 2.4 Deliverable 4: `03-phase1-product-master-data-model.md` (lighter, refine when reached)

Depends on Deliverables 2 and 3 (multi-tenancy ADR and base-unit rule). The conceptual model is reviewed before the logical model. No SQL.

| # | Criterion |
|---|---|
| D1 | Defines product, variant, presentation and unit of measure as distinct concepts with a worked distinction. |
| D2 | Conceptual model first (entities and relations), logical model after user review. Logical model gives entities, attributes, types, constraints, cardinalities, indexes and multi-tenant strategy as tables. Mermaid ER diagram included. |
| D3 | Evaluates explicitly, with data records, the butter case: bought per kg, stored in kg, sold in 250 g units. States base unit, conversion, stock quantity, unit cost and cost per presentation, and the effect on receipts, issues and inventory differences. |
| D4 | Evaluates explicitly the box of 12 units and the pack of 6 units, including that stock and cost are held in one base unit per product and presentations are conversions only. |
| D5 | Covers multiple barcodes per presentation or variant (EAN-8, EAN-13, UPC-A, UPC-E, ITF-14, GS1-128, GS1 DataBar, scale-embedded weight/price), with a resolution strategy that avoids duplicates across tenants and within a tenant. |
| D6 | Covers pricing (per presentation, tenant, store, price list, customer segment, promotions with validity, precedence, tax inclusive/exclusive, rounding driven by country profile, quantity scales, history/audit), and costs (last, weighted average, preferred supplier, cost per base unit, history, update rules). |
| D7 | Covers inventory model room (per store and warehouse, base-unit storage, available/reserved/in transit/physical, movements, counts) without tables for future modules beyond extension points. |
| D8 | Covers variable-weight, fractional and decimal-precision products, mandatory vs optional vs configurable attributes, and tax information driven by country profile. |
| D9 | At least one concrete example record set for Chile and one for Mexico (tax and currency differ, product structure is the same). |
| D10 | States the SAP B1 adapter boundary (optional import) and which job 002 findings it carries forward. Q13 status is stated. |

### 2.5 Deliverable 5: `04-roadmap.md` (lighter, refine when reached)

| # | Criterion |
|---|---|
| R1 | MVP separated from future evolution. Proposed MVP: Phase 1 product master plus Phase 2 supermarket checkout (offline, Chile fiscal document). Inventory, purchasing, promotions management, loyalty and ERP integration are future evolution. |
| R2 | Each phase has objective, scope, components, dependencies, risks, acceptance criteria and expected result. |
| R3 | Includes a country-expansion phase (Mexico first) stating what is configuration and what is new code. |
| R4 | Risks list covers financial and inventory inconsistency risks identified in `architecture.md` (offline stamping, folio duplication, duplicate sales, UoM drift, tenant isolation, interim POS defects, unverified market data, scope creep). |
| R5 | Lists the two new repos (product master, POS) as prerequisites needing user decisions, without creating them. |

## 3. Target Repos

None (`targetRepos: []`). The only location written to is this repo, `docs/pos-platform/`.

| Item | Change |
|---|---|
| CC_SUIT_SPECS `docs/pos-platform/` | New documents (see deliverables). No existing file is modified. `docs/data-model.md` and the other existing docs are not touched. |
| cc-suite-services, cc-frontend, dte-ftn-sii, dte-sii-bridge | No change. Read-only inputs (interim POS, bridge contract). |
| Product master repo, POS repo | Do not exist. Not created. Future owners are a user decision (Q2). |
| `factory/config.yaml` | Not changed by this job. |

## 4. API Changes

None. Documents may describe the contract between the product master unit and the POS unit, and the bridge contract by reference, but no endpoint is created or modified.

## 5. DB Changes

None. Deliverable 4 produces a conceptual and logical model as documentation only. No migration, DDL or SQL.

## 6. Frontend Changes

None. Deliverable 2 and the later Phase 2 documents may propose POS UI layout and shortcuts as analysis only.

## 7. Out of Scope

- Any code, DDL, final SQL, migrations, repos or infrastructure.
- Creating the product master repo or POS repo, or editing `config.yaml`.
- Implementing any future module (purchasing, suppliers, goods receipt, transfers, ecommerce, loyalty, promotions management, accounting/ERP integration). Only extension points are described.
- Changes to the bridge contract (`dte-bridge-invocation`). If the design needs one, it becomes a separate job.
- Legal advice. Tax-authority rules are cited and tagged, and flagged for confirmation by a qualified person.
- Designing around Comercial Castro as sole pilot.
- Currency conversion or competitive price benchmarking beyond sourced public prices.
- Starting Deliverable 2 or later before Deliverable 1 is accepted.

## 8. Risk Notes

1. **Unverifiable market data.** Competitor pages change, require login, or overstate. Mitigation: evidence tags, access dates, UNCONFIRMED as default, honest totals (P17). Highest risk to Deliverable 1 quality is filling gaps from memory. Reviewers should reject any VERIFIED tag without a URL opened in this job.
2. **Source access.** Web access may be limited in the execution environment. If sources cannot be opened, the analysis must say so and deliver a mostly UNCONFIRMED document plus the list of pages to open. It must not substitute memory for evidence.
3. **Mexico regulatory uncertainty.** CFDI/SAT requirements are not checked from repos. Treat as UNCONFIRMED unless sourced. Per-country configuration must stay generic enough that a wrong Mexico assumption does not leak into the core model.
4. **Offline fiscal stamping (architecture Risk 1).** Decides the folio design. Raise it in Deliverable 1 only as a competitor question (P8) and resolve it in Deliverable 3.
5. **Folio duplication, duplicate sales, UoM drift, tenant isolation.** Carried into Deliverables 3 and 4 as stated in `architecture.md` risks 2 to 5.
6. **Repo split (Q2) vs `architecture.md`.** `architecture.md` placed the product master inside the POS. Q2 overrides this. The contract between the two units must be defined in Deliverable 3, otherwise the data model and sync design diverge.
7. **PostgreSQL vs MySQL.** Both accepted (Q4). The choice affects the multi-tenancy ADR (RLS exists only in PostgreSQL). Do not pre-decide it in Deliverable 1.
8. **Unanswered Q6 to Q13.** Deliverable 1 proceeds on the brief's competitor list. Q9 (checkout documents, contingency policy) and Q13 (job 002 option C) should be answered before Deliverables 3 and 4.
9. **Shared contracts.** `dte-bridge-invocation` and `sii-dte-issuance` are not touched. No cross-repo contract breaks from this job.
10. **Scope creep.** The brief lists many future modules. Reviewers should reject any table or design for them beyond extension points.
