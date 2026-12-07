targetRepos: []

# Architecture — 003-pos-platform-discovery

Type: analysis/design only. No existing repo changes in this job. Basis: brief.md, config.yaml, job 002 architecture.md, and a static read of `DTE-SII-BRIDGE` (`docs/api-spec.yml`, `src/services/caf.service.ts`) and `16-CC_SUITE_SERVICES/services-api-ventas/src/api/ventas/reservarFolios.ts`. No live DB, SII or SAP queried. Market facts (Phase 0) are not verifiable from the repos and must come from official competitor sources.

## Scope
targetRepos: [] (empty on purpose).

Every deliverable is a markdown document written to the specs workspace. No file in `cc-suite-services`, `cc-frontend`, `dte-ftn-sii` or `dte-sii-bridge` must change, so none qualifies under the "name a file that must change" rule. The workspace itself (`CC_SUIT_SPECS`) is the only thing written to, and it is the platform repo, not a child repo, so no worktree or child agent is needed. Domain agents are not needed to produce the documents. Read-only consultation of `dte-bridge-agent` and `cc-suite-services-agent` knowledge is useful for sections 3 and 4.

## Out of scope
| Repo | Reason |
|---|---|
| cc-suite-services | Has the SAP-mirror product master and the interim POS backend (`services-api-ventas`, `config/pos`, `reservarFolios.ts`). Only read as input. Job 002 verdict (extend, do not reuse as-is) is a candidate Phase 1 input, not a change here. |
| cc-frontend | Interim in-app POS (`private/pos/*`) is browser/IndexedDB. Read as UX and offline prior art. No change. |
| dte-sii-bridge | Stateless by contract (`api-spec.yml` line 19: platform owns folio sequencing, CAF custody, document state). Nothing to change to be a future dependency. |
| dte-ftn-sii | Legacy issuer. Reads CAF from `public.dte_folio.fol_xml_caf` (`DteDAO.java` ~l.75-92). Superseded by the bridge. Not a dependency of a new POS. |
| New POS repo | Does not exist. Creating it is a decision for the user (Q2). Not created by this job. |

## Future dependencies of the POS (read-only now)
| Dependency | Owner | What the POS needs | Constraint found |
|---|---|---|---|
| dte-bridge-invocation (manifest contract; consumers list is empty) | dte-sii-bridge | Build, stamp, sign, enqueue, transmit DTE. | Bridge takes the CAF XML **in each payload**, never stores or caches it, and rejects folios outside the CAF range (`caf.service.ts`). The POS platform must own CAF custody and folio sequencing. The bridge needs an IAM SigV4 principal and a usage-plan API key, so a terminal can never call it directly. Duplicate folio is answered `DUPLICATE_FOLIO` keyed by correlationId. |
| CAF/folio allocation | Does not exist as a service. Interim: `reservarFolios` (`sucuId, cajaId, tipvId, cantidad`) in `ccsuite_ventas`. | Exclusive folio ranges per terminal and document type. | The interim endpoint is a prior-art model only (per store/till/type, count-based). Its guarantees (uniqueness under concurrency, no CAF-range binding, no expiry) were not verified. It is a Phase 2/3 design input, not something to extend. |
| Product master | cc-suite-services (SAP B1 mirror `ma_productos`, ITM1, OBCD, OUGP/UGP1) | Optional import source for SAP tenants. | Per job 002: `ma_productos` exposes only code, name, unit, category, active. The rich data is in the mirror tables, which have no `tenant_id`. The new model must be CC-POS-owned with SAP as one optional adapter. |
| SAP B1 | external | Optional ERP integration, later. | Not needed for MVP. Keep as a future adapter behind a port. |

## Shared contracts touched
| Contract | Owner in scope | Consumer | Verdict | Reason |
|---|---|---|---|---|
| dte-bridge-invocation | none (dte-sii-bridge not in scope) | future POS platform | compatible (not touched) | Documents only. The design must conform to the contract, not alter it. If the design needs a bridge change (see Risk 1), it becomes a separate job and a new owner entry is evaluated then. |
| sii-dte-issuance | none | none | compatible (not touched) | Superseded by the bridge. |

## Propagation required
None. Recommended manifest follow-up, only after the user answers Q2: add the POS repo to `repos:` and add it to `dte-bridge-invocation.consumers`.

## Placement decisions
### Where the five documents live
Workspace root `docs/` already holds engineering standards (backend/frontend/documentation standards, `data-model.md` for the existing CC Suite). Mixing a new platform's design there would collide with `docs/data-model.md`. Propose a dedicated folder:

```
docs/pos-platform/
  README.md                         index, status table, glossary, VERIFIED/CLAIMED/UNCONFIRMED legend
  00-market-analysis.md             Phase 0 (+ sources.md with official links and access date)
  01-functional-architecture.md
  02-technical-architecture.md      includes ADR table (ADR-001 multi-tenancy, ADR-002 stack, ADR-003 offline/sync, ADR-004 CAF)
  03-phase1-product-master-data-model.md   conceptual + logical + ER (Mermaid) + worked examples
  04-roadmap.md
  decisions/                        one file per ADR once a decision is accepted
```
Rules: English only (AGENTS.md §2). Follow `docs/documentation-standards.md`. Mermaid for diagrams so they diff in git. Competitor facts are tagged inline `[VERIFIED|CLAIMED|UNCONFIRMED]` with a URL. No definitive SQL; the logical model uses table/column names and types as a table, not DDL.
Alternative considered: `openspec/changes/pos-platform-*`. Rejected for now: OpenSpec changes target implementable behaviour, and AGENTS.md §7 would then force artifact edits on each revision. Convert the Phase 1 document into an OpenSpec change when it becomes dev tasks.

### Placement of cross-cutting logic (for the technical document to adopt)
- Pricing engine, UoM conversion and folio-range accounting go in one **pure domain library** with no IO, run unchanged in cloud, branch server and terminal. This is how "no duplicated business logic" across Scenario A and B is met.
- Sync/transport is an adapter outside the domain. The terminal talks to one "sync endpoint" contract, whose server side is either the cloud or the branch server.

## Work split (ordered, independently reviewable)
Each step ends with a user review gate. No step starts before the previous one is accepted.

| # | Deliverable | Depends on | Gate / acceptance |
|---|---|---|---|
| 0 | Answers to blocking questions Q1-Q5, Q9 | none | Recorded in `docs/pos-platform/README.md` under "Decisions and assumptions". |
| 1 | `00-market-analysis.md` + `sources.md` (Phase 0) | Q5 (markets), Q6 (competitors beyond list) | Every competitor row has source links and a verification tag. No price or feature without a source. Conclusions list: match / improve / differentiate. |
| 2 | `01-functional-architecture.md` | 1 | Hierarchy Platform > Tenant > Store > Terminal > Device. Config inheritance and precedence defined (proposal: platform default < tenant < store < terminal, most specific wins, with a "locked at tenant" flag). Module list marks MVP vs future. Main flows: sale, offline sale, folio assignment, price update, till close. |
| 3 | `02-technical-architecture.md` (draft with ADR proposals, not final stack) | 2, Q2-Q4 | Comparison tables for multi-tenancy (A/B/C), stack, scenario A vs B, CAF alternative A vs B, each with a recommendation. Threat model for CAF private keys and offline terminals. |
| 4 | `03-phase1-product-master-data-model.md` | 2, 3 (multi-tenancy ADR, base-unit rule), Q1 | Conceptual model reviewed first, then logical. Must resolve the three brief cases: butter bought per kg / stored in kg / sold 250 g; box of 12; pack of 6. ER diagram and example records. SQL only after sign-off of the conceptual model. |
| 5 | `04-roadmap.md` | 1-4 | MVP separated from evolution. Each phase has objective, scope, components, dependencies, risks, acceptance criteria. |

Notes on ordering. The brief says Phase 0, then architecture, then Phase 1. Step 3 (technical) is a draft until step 4 closes, because the base-unit rule and the multi-tenancy choice constrain the data model. The roadmap is last because it needs all risks. Steps 1 and 2 can run in parallel if the user wants speed, but the user asked for Phase 0 first, so keep them sequential by default.

## Risks
Ordered by severity.

1. **Offline DTE stamping needs the CAF private key on the terminal.** The bridge signs the TED with the CAF `RSASK` key (`ParsedCaf.privateKeyPem`) and takes the CAF per call; terminals cannot call it. Offline boleta issuance therefore requires one of: (a) CAF private key held on the terminal or branch server (key-theft risk, SII compliance review needed), (b) a local stamping component using the same signing code, or (c) offline sale with deferred DTE and a provisional document (probably not legally acceptable at a checkout). This decides the whole CAF design. Detect: raise before the technical document is accepted, and confirm with the SII boleta rules (not verified here).
2. **Folio duplication across terminals.** Two terminals must never share a folio, and offline terminals cannot check. Needs exclusive range leases per terminal, recorded centrally before use. Also the bridge only detects duplicates it sees; a duplicate emitted offline is found late. Detect: reconciliation of consumed ranges at sync, `DUPLICATE_FOLIO` alerts.
3. **Duplicate sales on sync retry.** Each sale needs a client-generated idempotency key (terminal id + monotonic local sequence + UUID) accepted once by the server.
4. **Unit-of-measure drift.** If stock is stored in presentations rather than one base unit per product, the butter case gives inconsistent stock and cost. Rule to adopt: stock and cost are always in the base unit. Presentations are conversions only.
5. **Tenant isolation.** RLS alone is not isolation (connection pool context leaks, admin roles bypass, shared encryption keys). Choose per ADR with credentials and key separation. The existing mirror tables have no `tenant_id` (job 002 D3), so SAP-derived data must not be copied raw.
6. **Reusing the interim POS as a base.** Job 002 found defects (price not persisted, 16% IVA constant, sale line loses product reference). Treating it as foundation would import them. Use it as UX and flow prior art only.
7. **Unverified market data.** Competitor features and prices change and marketing pages overstate. Mitigate with the tag scheme, access dates, and "UNCONFIRMED" as the default.
8. **Scope creep.** The brief lists many future modules. Phase 1 model must hold room (keys, nullable extension points) but no tables for them.
9. **Open Q from job 002 still unanswered** (SAP price/tier rules, gross vs net, special prices). Phase 1 pricing design depends on them.

## Open questions for the user
Blocking (needed before step 1 or 2):
- **Q1. SAP B1 reuse (from job 002).** Is the POS platform a (a) standalone product with its own master and SAP as an optional adapter, or (b) the next UI of Comercial Castro on the existing SAP mirror? Recommendation: (a), since the brief says multi-tenant SaaS for other markets. If (b), job 002 questions 1-6 must be answered, and where wholesale/pack rules live in SAP.
- **Q2. Repo ownership.** Who owns the new repo, where does it live (new directory under `..` and an entry in `config.yaml`), and which domain agent maintains it? Until answered, the documents live only in `CC_SUIT_SPECS/docs/pos-platform/`.
- **Q3. Pilot customer.** Is Comercial Castro the first customer? How many stores/terminals, connectivity quality, whether stores have a server on site, and current POS (Advicom) to be replaced or run alongside.
- **Q4. Stack constraints and team skills.** Languages the team can maintain (existing code is TypeScript/Node, Java, Angular, MySQL, AWS Lambda). Preference for AWS-only, or portable? Android native skills available? Any constraint on MySQL vs PostgreSQL (the existing estate is MySQL; RLS needs PostgreSQL, which affects ADR-001).
- **Q5. Markets.** Chile only for MVP, or which second country, so that tax-document abstraction is designed against a known second case?

Non-blocking (needed before step 3 or 4):
- Q6. Competitors beyond the list that matter to the business (e.g. local supermarket POS vendors).
- Q7. Hardware: scales (embedded-weight barcodes), printers (thermal ESC/POS, BLE), scanners, payment terminals (Transbank or others), and whether the cloud product must integrate with payment providers.
- Q8. Expected scale: tenants, stores per tenant, terminals, transactions per day (drives multi-tenancy and DB choice).
- Q9. Is the SII boleta electronic (boleta electrónica) the only required document at checkout, plus factura and nota de crédito? Is contingency/offline emission policy known to the business?
- Q10. Commercial model (per terminal, per store, per transaction) so that tenant/terminal metering is modelled from Phase 1.
- Q11. Languages and currencies other than CLP/ES for the UI and the price model.
- Q12. Data residency or compliance (Chilean personal data law, PCI scope if cards are handled by the POS).
- Q13. Is job 002's recommendation (Option C: CC-owned price model with SAP adapter) accepted, so Phase 1 can reuse its logical sketch?

## Notes for the spec writer
- Do not write code, DDL or final SQL. Logical model as tables of entity/attribute/type/constraint.
- Each design topic in the brief gets: options table, pros/cons/cost, recommendation, and what would change the recommendation. Include a "challenge to the brief" line where a better solution exists (for example, CAF distribution, see Risk 1; or a hybrid multi-tenancy model).
- Use one canonical term set: product, variant, presentation (commercial pack with its own barcode and price), unit of measure, base unit. Define them once in the README glossary.
- The CAF section must separate four processes: CAF administration, folio assignment, DTE issuance, submission to SII. State that the bridge covers only issuance and submission and is stateless.
- Cite the existing bridge contract (`docs/api-spec.yml`) when describing the integration. Do not restate it from memory.
- Mark every market statement VERIFIED / CLAIMED / UNCONFIRMED with source URL and date. If a source cannot be reached, write UNCONFIRMED and do not fill from memory.
- Roadmap: MVP = Phase 1 product master + Phase 2 supermarket checkout (offline, DTE boleta); inventory, purchasing, promotions, loyalty and ERP integration go to "future evolution".
- Language: English throughout, including Spanish SII terms given with an English gloss on first use.
- Doc folder path and file names above are proposals pending user approval.
