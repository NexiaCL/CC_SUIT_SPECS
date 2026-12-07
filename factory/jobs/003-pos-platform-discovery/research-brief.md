# Research brief for Phase 0 (shared by all research agents)

Workspace: /Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_SPECS
Spec (read section 2.0 and 2.1): factory/jobs/003-pos-platform-discovery/spec.md
Context: factory/jobs/003-pos-platform-discovery/brief.md and answers.md

Rules (non-negotiable):
- Open pages with web_fetch (and search tool if available). Record only URLs you actually opened successfully. Never reproduce a URL from memory.
- Tags: VERIFIED = official technical source opened (docs, help center, API ref, pricing page, terms). CLAIMED = marketing or third-party only. UNCONFIRMED = not found/unreachable/contradictory/memory. Default to UNCONFIRMED.
- No invented features, prices, plan names. Price only with currency, billing period, plan, source id, access date, tag.
- Every statement: tag + source id (e.g. [VERIFIED S-BSA-03]). Source ids are prefixed per competitor.
- Per competitor, cover the 16 matrix fields (name, target market, commercial model, offline, inventory, products, prices, branches, terminals, tax documents, integrations, hardware, apps, reports, differentiators, limitations) and also: offline detail (offline SALES vs offline FISCAL issuance, sync behaviour), supermarket checkout fit (scan workflow, weighted/scale barcodes, multiple barcodes, units/presentations/pack/fractional, keyboard-first, suspend/recall, till open/close/reconciliation), product master and pricing model (product/variant/presentation/UoM, per-store pricing, fractional conversion like butter 250 g), multi-tenant/store/terminal model, fiscal support in Chile (SII boleta/factura/nota de credito) and Mexico (CFDI).
- English only. Today's date for access dates: use `date -u +%F` at the time.
- Write your output to the file named in your task. Structure: for each competitor a profile section with the 16 fields as a table (field | statement | tag | source ids) and the extra sections; then a "Sources" table (id, vendor, page title, full URL, access date, source type, page language); then an "Unreachable" table; then evidence counts per competitor (VERIFIED/CLAIMED/UNCONFIRMED).
- Use shell for file writing under docs/pos-platform/research/. Do not modify any other file. No code or SQL.
- Be thorough but time-efficient: prioritise official docs/help-center/pricing pages. If a competitor has thin public docs, say so and mark UNCONFIRMED rather than padding.
