VERDICT: CHANGES

# QA: 003-pos-platform-discovery, Deliverable 1 (Phase 0)

Date of QA run: 2026-12-01 (UTC). Scope: `docs/pos-platform/README.md`, `00-market-analysis.md`, `sources.md`, `research/*.md`. No documents were edited. No code, no worktrees (`targetRepos: []`).

Summary: structure, coverage, source-id integrity, tag arithmetic and the Chile/Mexico labelling hold. Two VERIFIED tags are not supported by the cited page (one price row, one Mexico row). Several smaller defects would stop a reviewer from reaching the cited page or reading a table correctly. The definition of done says unsupported VERIFIED tags are not acceptable, so the verdict is CHANGES. The fixes are small.

Method note: `web_fetch` is not available in this QA session. Pages were fetched with `curl` (browser user agent), tags stripped to text, and the cited claim searched in the text. Two Lightspeed and Shopify help pages could not be re-opened (see spot-check table).

## Criteria

### Cross-cutting (section 2.0)

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| X1 | English, under `docs/pos-platform/` | PASS | `ls` shows only `README.md`, `00-market-analysis.md`, `sources.md`, `research/` (3 files) in that folder. Spanish stop-word count (`el/los/las/para/con/una/que`) is 0 in all 6 files. Spanish appears only as quoted page titles and glossed terms. |
| X2 | No code, DDL, SQL | PASS | `grep -n '^\s*\`\`\`'` over all files: 0 hits. Search for `CREATE/ALTER/SELECT/INSERT/DROP` and `create table/insert into/delete from` etc.: 0 hits. |
| X3 | Mermaid for diagrams | PASS (vacuous) | 0 fences of any kind. README states Phase 0 has no diagrams. No non-Mermaid diagram exists. |
| X4 | Chile constants only in Chile-profile context | PASS | `grep -E '\b(IVA|CLP|CAF|RUT)\b'` on `00-market-analysis.md`, lines outside the matrices: every hit is in the "Chile profile note" (lines 21-23), a bullet or row marked "(Chile profile)", the 9.3 Chile table, or the Chile column of 10.2. The generic column of 10.2 uses neutral wording ("numbering authority", "taxes", "currency"). README glossary lists them under "Chile profile terms ... never as defaults of a generic model". Matrix cells quote UF/CLP/IVA as vendor price facts, not as model defaults. |
| X5 | Mexico and SII statements sourced or UNCONFIRMED | CHANGES | Every Mexico and SII statement carries a tag and id. Re-fetch confirmed S-MEX-05 (16%), S-MEX-04 (24 h, MXN 100.00, global CFDI), S-MEX-02 (reason codes 01-04, three business days), S-MEX-07 (72 h), S-SII-01 (one summary boleta), S-SII-14 (six months from 2018-07-01), S-SII-11 (offline DTE mode if solution supports it). One failure: section 10.2, row "Numbering authority", Mexico column, says "Fiscal folio (UUID) assigned at PAC stamping ... [V S-MEX-01; U]". S-MEX-01 (SAT PAC page) says the PAC validates, sends SAT a copy and "timbra o certifica", but the fetched text has no UUID or folio-assignment statement. See fix F2. |
| X6 | Status line, assumptions (Q-ids), open questions in each doc | PASS | `README.md`, `00-market-analysis.md`, `sources.md` lines 3-5 each have status, Q-ids and open-question pointer. Research notes have a status line and assumptions line (e.g. group B lines 3-5). |
| X7 | Options tables, recommendation, "Challenge to the brief:" per design topic | N/A | Phase 0 has no design topics (P18 forbids them). No "Challenge to the brief:" line is expected. |
| X8 | Canonical terms defined once in README | PASS | README "Glossary" defines product, variant, presentation, unit of measure, base unit. `00-market-analysis.md` section 7 says competitor words differ and maps Odoo "packaging", Square "variation", Loyverse "composite". No conflicting definition found. |
| X9 | Comercial Castro never the sizing/pilot basis | PASS | `grep -Ei 'comercial castro|pilot'`: 2 hits, README Q3 row and group B header, both restating "not a design basis". No "pilot" hit. |
| X10 | Product master and POS as separate units with a contract | PASS | README line 21 and Q2 row state two deployable units, two future repos, "a contract between them". Phase 0 is not required to define the contract. |

### Deliverable 1 (section 2.1)

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| P1 | 11 competitors, row and profile each | PASS | Section 4 headings 4.1-4.11 (Bsale ... Loyverse). Python parse of Matrix A and B found 14 rows each (11 brief + 3 added), row ids 1-11 and A1-A3. |
| P2 | "Others" handled; additions labelled | PASS | Section 3 lists Zplus, Pudú, Aces, each "added by analyst, not in brief", with a justification paragraph and Q6 noted unanswered. Labelled again in 4.12-4.14, matrices, README Q6 row. |
| P3 | 16 fields | PASS | Matrix A: 8 columns (name, target market, commercial model, offline, inventory, products, prices, branches). Matrix B: 9 cells per row (name + terminals, tax documents, integrations, hardware, apps, reports, differentiators, limitations). Total 16 distinct fields, shared by competitor name, as the spec allows. Section 5 intro lists all 16. |
| P4 | Every cell and profile statement tagged; none blank | PASS | Script over both matrices (28 rows x 7-8 cells): every non-name cell matches `[V|C|U ...]`; no empty cell. The only "untagged" cells were the name cells of Matrix B, which contain only the competitor name. Profile bullets: 63 of 64 carry a tag. The exception is the NCR Voyix "Evidence:" bullet (line 123), which is a method note, not a market claim. |
| P5 | Source ids resolve; entries have 7 fields | PASS with defect | 158 ids used across all docs, 158 defined in `sources.md`, 0 used-but-undefined, 0 duplicate definitions. 156 of 158 entries parse as 7 columns with ISO date and `http` URL. The other two (S-LIG-01, S-LIG-02) have a `\|` inside the page title, which splits the row into 8 cells in rendered markdown. See fix F4. Five ids (S-SII-09, S-SII-13, S-SII-18, S-TOT-06, S-VEN-11) are defined but not cited in the analysis; harmless. |
| P6 | URLs opened; unreachable listed separately | PASS with defect | "Unreachable" section has 34 rows (matches the "34 entries" claim in section 2). 20 URLs re-fetched by QA returned HTTP 200 (17 cited + 3 related). The header of `sources.md` says "No URL here was reproduced from memory", while rows U-01 to U-03 say "URL guessed from memory". Those rows are in the Unreachable section and are disclosed, but the two statements contradict. See fix F5. |
| P7 | No invented prices; price format complete | CHANGES | 9 price rows re-fetched and confirmed (table below). One failed: Aces (see F1). Every other price has currency or unit, plan, period, id, date, tag. No cross-currency conversion appears. |
| P8 | Offline sales vs offline fiscal analysed separately | PASS | Section 9.1 (sales) and 9.2 (fiscal) are separate tables covering all 11 plus the 3 added. Re-fetch confirmed Defontana S-DEF-03 (offline invoicing, movements pending sync), Odoo S-ODO-02 (offline POS, 20.0), Loyverse S-LOY-01 (unsynced receipts, no refunds, no stock display, sign-out blocked), Square S-SQU-01. |
| P9 | Tax documents per country, Chile and Mexico focus | PASS | Matrix B "Tax documents" and section 10.1 table cover every competitor for Chile and Mexico, each with a tag or U. |
| P10 | Supermarket checkout fit, 7 items per competitor | PASS | Section 6 table has the 7 spec items as columns for all 14 rows, each cell tagged. |
| P11 | Product master and pricing section | PASS | Section 7 includes variant, presentation, UoM and conversion, per-store pricing and the butter case for each competitor. |
| P12 | Multi-tenant / store / terminal | PASS | Section 8 table: account, store, terminal, per-level config, isolation, for 11 competitors plus Zplus. Pudú and Aces are not in this table, but they are covered as U in the "Added candidates" pattern elsewhere; a one-line note would remove the doubt (optional). |
| P13 | Mexico lens with configurable dimensions | PASS | Sections 9.3 and 10; 10.2 lists 14 dimensions with generic, Chile and Mexico columns. |
| P14 | Conclusions (a) to (f) | PASS | 11.1 standard, 11.2 advantages, 11.3 gaps, 11.4 opportunities, 11.5 positioning, 11.6 Match/Improve/Differentiate with 6, 4 and 3 items, each with evidence and tag. |
| P15 | Conclusions reference rows or ids and flag weak basis | PASS with note | Every conclusion row in 11.1-11.6 has ids and a Basis or Tag. Gaps and opportunities are labelled U (inference). Positioning says it rests mainly on UNCONFIRMED inference. One mislabel: 11.1 a7 ("Offline selling is not standard") has Basis V, but a statement about what most vendors lack is an absence inference. The same row cites C S-VEN-03. See fix F6. |
| P16 | Method and limits | PASS | Section 2 gives date, tool, unreachable and login-gated pages, thin-documentation vendors, version and region caveats. |
| P17 | Evidence totals per competitor | PASS | Section 12. Recount by script from the research notes: Bsale 40/5/22=67, Defontana 35/10/15=60, Toteat 22/8/26=56, Loyverse 42/11/14=67, Vendus 29/16/15=60, Shopify 26/15/16=57, Odoo 55/0/11=66, Square 42/0/10=52, Lightspeed 40/7/14=61, NCR 0/17/16=33, SII 28/0/7=35, SAT 16/3/16=35. All equal section 12. Oracle: my recount of the statement tables only (lines 140-218 of group C) gives 33/3/14=50, equal to section 12 and not to the note's own "33/3/15=51", as section 12 states. Subtotal row: V 364, C 92, U 173, total 629; recomputed from the rows, correct. VERIFIED shares recomputed and match to the rounded percentage. Limitation: totals count research-note statements, not matrix cells. The document says so. |
| P18 | No architecture, stack, data model | PASS | No stack, DB or schema proposals. Section 13 is a short "implications" list. 11.4 d6 and 10.2 "legal entity versus tenant" come close to design statements but are labelled inference. |
| P19 | Review gate | PASS | Section 14 has open questions Q6-Q13, thin-evidence table, regulator items. README status table shows "in review". |

### Definition of done

| Item | Verdict | Evidence |
|---|---|---|
| P1-P19 and X1-X10 hold | CHANGES | X5 and P7 fail on one cell each (F1, F2). Minor items F3-F8. |
| Any 5 cells reach the page in one step and match | PASS with exceptions | 20 pages re-fetched. All matched except as listed in the spot-check table. The group A note still uses the old id `S-SII-01` for the SII provider list (F3). |
| VERIFIED count honest, no unsupported V | CHANGES | Section 12 reports 364 V of 629 (58%) honestly, including NCR at 0. Unsupported V: Aces kit prices (F1) and Mexico UUID (F2). |

## Spot-check of sources (live fetch)

Fetched during this QA run on 2026-12-01. "Match" means the claim in the document was found in the page text.

| # | Source id | Claim checked in the document | Result |
|---|---|---|---|
| 1 | S-BSA-02 | Estándar 1.9 UF + IVA/month, 5,000 SKU, 1,000 DTE, 0% commission; Digital 1.3, Full 2.9 | Match. |
| 2 | S-BSA-10 | Mexico Básico 860, Estándar 1,060, Full 1,660 MXN/month, IVA included | Match. |
| 3 | S-DEF-01 | Digital 2 UF, Pro 2.5, Avanzado 3.5, Full 5.5 UF + IVA/month; Digital 3 users, 2,000 DTE, unlimited locals | Match. |
| 4 | S-TOT-01 | Básico 39,900 + 0.7%, Avanzado 69,900 + 0.5%, Corporativo 179,900 + 0.35% of monthly net sales + IVA | Match. The page shows "$" with a country selector, so the document's U on currency and percentage reading is correct. |
| 5 | S-VEN-04 | Base 9, Flex 17, Pro 22 EUR per month, price excludes VAT | Match. Page says "Aos preços indicados acresce IVA". Other columns (8.33, 16.33 ...) are unlabelled in the extract, matching the document's U. |
| 6 | S-SHO-02 | POS Pro USD 89 per month per location | Match. |
| 7 | S-SQU-08 | Free USD 0, Plus 49, Premium 149 per month per location | Match. |
| 8 | S-LOY-03 | Unlimited sales history 7, Employee management 5 per employee, Advanced inventory 25 USD per month | Match. |
| 9 | S-SII-19 | "Bsale Chile" (IMAGINEX) and "TOTEAT S.A." listed; Defontana, Zplus, Pudú, Aces, Loyverse absent | Match (0 hits for the absent names). |
| 10 | S-SII-01 | One summary boleta after a power cut; copies on request | Match. |
| 11 | S-SII-14 | CAFs authorized from 2018-07-01 valid six months | Match. |
| 12 | S-MEX-05 | IVA rate 16%, not part of the values | Match. |
| 13 | S-MEX-04 | Global CFDI daily/weekly/monthly, 24 h to send, no receipt below MXN 100.00 | Match. |
| 14 | S-MEX-02 | Reason codes 01-04, receiver acceptance within three business days | Match. |
| 15 | S-MEX-07 | PAC checks issue date not older than 72 h (tagged C) | Match. |
| 16 | S-ODO-02 | Offline POS keeps order creation and management | Match. |
| 17 | S-DEF-03 | Billing continues in offline mode with S.O.S.; unsent movements listed | Match. |
| 18 | S-LOY-01 | Unsynced receipts, no refunds, no new customers, no stock display, sign-out blocked | Match. |
| 19 | S-SQU-01 | Offline payments, 72-hour limit | Partial. Page says "within 24 hours (no later than 72 hours)". For Square Reader gen 1-2 and Stand the session ends after 24 h. The document states only 72 h (F7). |
| 20 | S-ADD-01 / S-ADD-02 | Zplus base UF 1/month; Pudú 0.85 / 1.49 / 1.99 UF + IVA | Match. Both pages are vendor landing pages with prices ("Marketing and pricing"). |
| 21 | S-ADD-03 | Aces software 1 UF + IVA incl. certification; kits 500,000 to 990,000 IVA included | Fail. See F1. |
| 22 | S-BSA-04 | Only the price finder works offline in the app | Match. |
| 23 | S-LIG-03 | Lightspeed backup mode | Not re-verified. The Dutch help page returned HTTP 403 (Cloudflare) to curl, as did the English URL. The document cites it as V. Needs a browser check (see Manual verification). |

## Required fixes

| # | Doc and place | Problem | Fix |
|---|---|---|---|
| F1 | `00-market-analysis.md` 4.14 (line 154), Matrix A row A3 "Commercial model", 5.2/other Aces cells; `sources.md` S-ADD-03; research group A section 5.3 | Aces prices tagged `[V S-ADD-03]` although the source type is "Marketing (store page)" and the document itself (14.4) says it may be downgraded. Live page also contradicts the figures: kits start at "Desde $460.000" (not 500,000), the page lists items up to $1,049,000 and above, and the software line reads "desde 0,7 UF + IVA" in one place and "1 UF + IVA al mes" in another. | Downgrade the kit price to C (store page, vendor marketing). State the range as read on the page, or drop it. Report both software figures (0.7 UF "desde" and 1 UF), and name the plan if the page names one. Update section 12 Aces counts if a tag changes (V 1 to 0, C 2 to 3). |
| F2 | `00-market-analysis.md` 10.2, "Numbering authority", Mexico column | "Fiscal folio (UUID) assigned at PAC stamping" is tagged V on S-MEX-01. The fetched S-MEX-01 text says the PAC validates, copies to SAT and stamps ("timbra o certifica") and says nothing about a UUID or folio. | Reword to what S-MEX-01 states (PAC stamps and certifies) and tag the UUID/folio assignment U, or cite a source that states it. |
| F3 | `research/group-a-chile-and-loyverse.md` lines 16, 40, 116, 205, 219, 286, 395, 412, 506 | The note still uses `S-SII-01` for the SII provider list. In `sources.md` and the analysis `S-SII-01` is the power-cut FAQ and the provider list is `S-SII-19`. A reviewer following a note statement to `sources.md` lands on the wrong page. | Replace those occurrences with `S-SII-19`, or add a one-line banner at the top of the note stating the id remap. Keep the note's own sources table consistent. |
| F4 | `sources.md` rows S-LIG-01 and S-LIG-02 | The title contains a `\|` ("Retail POS System \| Point of Sale Software", "POS System Price for Retail \| Lightspeed Commerce"), which breaks the table row into 8 cells when rendered. | Replace the pipe in the titles with a dash or `\|`. |
| F5 | `sources.md` intro (line 7) vs Unreachable rows U-01, U-02, U-03, U-B-07 to U-B-09 | Header says "No URL here was reproduced from memory". Those rows say the URL was guessed from memory. | Reword the header to say that no cited URL was taken from memory and that guessed URLs appear only in the Unreachable section. |
| F6 | `00-market-analysis.md` 11.1 a7 | Basis V on "Offline selling is not standard", which is an absence inference and cites a C source. | Set Basis to "V for the individual limits, U for the generalisation", as done in c3/c5. |
| F7 | `00-market-analysis.md` Matrix A and B Square rows, 9.1, 11.3 c3, 11.6 Improve | Square offline expiry stated as 72 hours only. S-SQU-01 gives 24 hours for Reader gen 1-2 and Stand, 72 hours for Register, Terminal, Handheld. | State both limits and the hardware split, or write "24 or 72 hours depending on hardware". |
| F8 | `00-market-analysis.md` 10.2 intro | Says the table "carries no evidence tag of its own", but many cells carry `[V ...]`/`[U]` tags. | Say the example columns carry tags for the cited facts and the table as a whole is inference. |

Optional, not blocking: add a one-line note in section 8 for Pudú and Aces (not assessed, landing pages only); tag or reword the NCR "Evidence:" bullet at line 123.

## Tests added

None. This job produces documents only, so no test files were created or changed. Verification was by shell scripts run ad hoc (Python parsers for matrix tagging, source ids and tag counts; `grep` scans; `curl` fetches). Temporary files were written under `/tmp/qa`, outside the repo.

## Suite result

No test suite applies (`targetRepos: []`). Commands run and what they printed:

- Fence and SQL scan (`grep` over 6 files): 0 hits each.
- Source ids: `used 158`, `defined 158`, `used not defined: (none)`, duplicates: none; defined but unused in `00-market-analysis.md`: S-SII-09, S-SII-13, S-SII-18, S-TOT-06, S-VEN-11.
- Matrix parse: Matrix A 14 rows x 8 cells; Matrix B 14 rows x 9 cells; untagged cells: none except competitor-name cells.
- Sources table parse: 158 entries, 2 with 8 cells (S-LIG-01, S-LIG-02).
- Tag recount: all per-competitor totals equal section 12 (Oracle by the document's stated recount).

## Pre-existing failures

None applicable.

## Behaviour changes to existing tests

None.

## Manual verification needed

1. Lightspeed S-LIG-03 ("backup mode, not a full offline solution") and S-LIG-04: open in a normal browser and confirm the Dutch page text. QA could not pass Cloudflare with `curl`.
2. Shopify help pages (U-B-01 to U-B-06) remain unreachable (HTTP 403). The matrix marks the dependent cells C or U, so no tag change is needed. A browser capture would raise the evidence.
3. After fix F1, open `https://www.acesspa.cl/` and confirm the kit and software prices against the final text. Pages may change after 2026-12-01.
4. The user must still decide Q6 (keep, replace or drop Zplus, Pudú, Aces), per section 14.1.
