# Doc updates applied for job 027 (S-0)

Date: 2026-12-04. Source: `architecture.md` (end of file, "Spec updates this job requires"), "Gates and defaults for open blockers", `parallel-plan.md`, and `factory/jobs/003-pos-platform-discovery/answers.md` round 7 (binding). Applied by one writer. Section numbers are unchanged. `openspec/` was not edited.

## N2 removed, roadmap items, downstream hop (architecture items 1 to 3)

| File | Section | Change |
|---|---|---|
| `04-roadmap.md` | 2.2 (what is not in the MVP) | N2 row says removed in round 7. K9 keeps the value, nothing emits it |
| `04-roadmap.md` | 3.2 (waiting chain), 4 Phase 0 (item 0.7), 8 Phase 2G (risk table), 9 Phase 3 (customer without a server), 12 (OQ-2, OQ-4) | "cloud signing with N2" becomes "cloud signing only". OQ-4 asks about N1 only. Customer without a server: sales blocked when cloud is unreachable |
| `04-roadmap.md` | 4 Phase 0, items 0.12, 0.13, 0.14 | 0.12 decided as copy with vectors, bridge untouched. 0.13 lists five repositories with `CC_SUIT_MFL`. 0.14 adds `CC_SUIT_MFL` (not POS) to `dte-bridge-invocation.consumers` |
| `04-roadmap.md` | 5.1 (increment 1.12 acceptance text) | Node reporting N2 noted as a value K9 keeps and nothing emits |
| `04-roadmap.md` | 6 Phase 2 (objective, registry and identity scope, fleet status scope) | Fiscal port owned by `CC_SUIT_MFL`. Operator directory in scope, no UI. Signing level N0 or N1 |
| `04-roadmap.md` | 6.1 (rows 2.9 and the paragraph after the table) | 2.9 is the port, plug-in interfaces and conformance suite, owned by MFL and copied into POS. New paragraph "Phase 2 change list and waves" points to `architecture.md` and `parallel-plan.md` of this job folder (48 changes, waves 0 to 6) |
| `04-roadmap.md` | 7 Phase 2S (objective, components, 2S.3, 2S.9, risks RK1 and RK16, criterion 7) | Local instance is a Docker container with Node.js and Express. Cloud instance on Serverless `^3.40.0`. 2S.9 is N0 and N1 only. Criterion 7 rewritten: no instance reachable means no document and the sale is blocked |
| `04-roadmap.md` | 9 Phase 3O (functional scope), 11.1 (K-13), 14 (D-R7) | Blocked sales metric. K-13 removed. D-R7 answered by round 7 |
| `02-technical-architecture.md` | 7.8 | Rewritten as N0 and N1. The Mermaid state diagram has a "Blocked" state instead of N2. K9 note |
| `02-technical-architecture.md` | 7.5 | O-4 row rejected. Recommendation and "what would change" text without N2 |
| `02-technical-architecture.md` | 5.2 (availability row), 6.9 (indicator row), 7.4 (recovery text), 7.6 (M-4 row and the "what would change" paragraph), 9.4 (signing metrics row), 9.7 (update strategy text), 13 (RK1, RK16) | N2 wording removed. The sale is blocked instead |
| `02-technical-architecture.md` | 6.4 | Mermaid diagram and new row "Downstream hop (round 7)": the terminal and the branch server pull K4 from the master directly, the cloud sync service hop is dropped for catalogue data |
| `02-technical-architecture.md` | 3.4 (K8 row, K9 heartbeat row, new table "Contracts added or moved by round 7") | K8 consumer is the Signing Module unit. `signingLevel` keeps `N2` in the schema, nothing emits it. The table lists fiscal port v1, signing profile copy, K8, K1 and K2 for MFL |
| `02-technical-architecture.md` | 2.3 | Legal entity in fiscal configuration (Signing Module). Fiscal configuration, cloud MFL and central outbox rows owned by `CC_SUIT_MFL`. Branch server row (Docker, Node.js and Express). New row "Cashier operator directory". Sync service row mentions the directory |

## Separate MFL unit, ownership and contracts

| File | Section | Change |
|---|---|---|
| `02-technical-architecture.md` | 2.1 | New unit row "Signing Module unit (`CC_SUIT_MFL`)", a round 7 paragraph (POS must not depend on the signing library, link to the job folder), POS row updated. Container diagram: branch server node text |
| `02-technical-architecture.md` | 3.2 | Rows for legal entity, fiscal documents and numbering moved to MFL. New row for cashier operators. New table "Ownership of the Signing Module unit" (fiscal port, signing profile copy, K8 consumer, K1 and K2 consumer, legal entity and certificates) |
| `02-technical-architecture.md` | 7.2 | New row "Unit and runtime (round 7)". "Origin of the library" row decided: copy with vectors and parity script, bridge untouched |
| `02-technical-architecture.md` | 9.6 | POS unit rows split. New rows for the Signing Module unit (cloud and store) |

## Docker, Express and Serverless

| File | Section | Change |
|---|---|---|
| `02-technical-architecture.md` | 10.1 (recommendation), 10.5 (new round 7 paragraph after the round 6 mandatory stack), 9.7 (P2 row), 12 (ADR-002, ADR-004, ADR-008 rows) | The branch server and the MFL local instance run as Docker containers with Node.js and Express. Serverless `^3.40.0` for cloud services only. Express apps reuse the cloud handlers and domain code. P2 decided for Phase 2 |
| `04-roadmap.md` | 6.1 (paragraph), 7 | Same statement |

## POS operator directory

| File | Section |
|---|---|
| `02-technical-architecture.md` | 2.3 (new row), 3.2 (new row), 8.5 (operator credential row) |
| `01-functional-architecture.md` | 10.4 (operator login offline row) |
| `04-roadmap.md` | 6 (registry and identity scope) |

## 01-functional-architecture.md (N2)

| Section | Change |
|---|---|
| Open questions list at the top, 12 (R12), 13.2 (OQ-4) | Mention N1 only. OQ-4 notes Q9 is answered by round 7 |
| 9.1 (state table rows S3 and S5, note, K9 sentence) | Result is "No document, sale blocked". N2 removal and K9 schema note |
| 9.3 (option table row F-E, recommendation text) | F-E rejected. Fallback is cloud signing only |
| 9.6 | Title, table row, limits paragraph and authority paragraph rewritten without N2 |
| 10.4 | Operator login offline row names the POS-owned operator directory |
| 11.1 (K18 status display) | Signing level N0, N1 |

## README.md

| Section | Change |
|---|---|
| Text under the index table | `CC_SUIT_MFL` is the fifth repository |
| Decisions table, row Q9 | N0 and N1 only, N2 removed in round 7 |
| Decisions table, new row "Round 7" | Decisions of round 7 and the sections updated |

## Not done

- `answers.md` item 4 of the architecture list: round 7 is already in `factory/jobs/003-pos-platform-discovery/answers.md`, so nothing was added there.
- Section numbers of `docs/pos-platform` were not changed. Titles that say "three units" are kept and explained in 2.1.
- The `docs/pos-platform` folder is not tracked by git, so no diff exists. Edits were made in place.

## Checks run

- Mermaid fences: every file has an even number of fence lines, and the number of `mermaid` openers equals half of all fences (01: 11, 02: 13, 04: 2, README: 0).
- No SQL statement keywords (select from, insert into, update set, delete from, create, alter or drop table) appear in the four files. The only hit is the description of this scan in `04-roadmap.md` section 16.
- Remaining `N2` mentions are the removal statements, the K9 schema note, and historical round 5 text.

## S-2 group D follow-ups from the S-1 review (applied by the single doc writer of this step)

Date: 2026-12-04. Source: `s1-review.md` section 4 item 3 ("Documents outside my edit scope") and section 1 decisions 3, 6 and 11. The LAN model is decision D13 of `pos-device-credential-k2-extension`. The status query replaces per-key acks in K9 (decision 6, `pos-sync-upload-contract` D6). The totals wording is finding A-2 of `pos-mfl-fiscal-port`.

| File | Section | Change |
|---|---|---|
| `factory/jobs/027-phase2-pos-and-signing/architecture.md` | D-4 item 4 | Rewritten: no store-local device certificate, no store CA, no mutual TLS. LAN calls carry the K2 device access token plus `X-Device-Proof` (compact JWS, header `typ` `k2-device-lan-pop+jwt`). TLS on the LAN is server-only and the terminal pins the server certificate. Verifier rules, `LAN_TOKEN_GRACE_SECONDS` 86,400 (UNCONFIRMED, OQ-E1-11), immediate revocation at the local MFL instance through its device registration |
| `factory/jobs/027-phase2-pos-and-signing/architecture.md` | D-1 layout, line for `services/local-instance/` | "mTLS API" replaced by "LAN API (K2 device token plus device proof, server-only TLS)" |
| `factory/jobs/027-phase2-pos-and-signing/architecture.md` | table "Signing Module (CC_SUIT_MFL)", row M06 | "mTLS server" replaced by "LAN server with K2 token and device proof" |
| `factory/jobs/027-phase2-pos-and-signing/architecture.md` | risk R-10 | The test signer "recomputes totals independently from the vendored library" replaced: it checks the five arithmetic equalities without a domain library, and POS compares its own total (vendored domain library) with the echoed `document.totals` (finding A-2) |
| `factory/jobs/027-phase2-pos-and-signing/architecture.md` | note 12 (open questions to carry), item OQ-P2-2 | "LAN device certificate lease length" replaced by OQ-E1-11 (LAN token grace) and OQ-E1-12 (how the server certificate pin reaches the terminal) |
| `docs/pos-platform/02-technical-architecture.md` ("doc 3" of the review) | 8.1 Authentication, row "Terminal and branch server" | Rewritten to the D13 model: device credential bound to an ES256 P-256 key, K2 access token in the cloud, access token plus `X-Device-Proof` on the LAN, no LAN certificate, no store certificate authority, no mutual TLS, server-only TLS with a pinned server certificate, verifier checks, grace, revocation at the local instance |
| `docs/pos-platform/02-technical-architecture.md` ("doc 2 section 6.5 diagram" of the review) | 6.5 sequence diagram | The line "Cloud-ack state for the keys, on the next heartbeat" replaced by the status query of route `queryUploadStatus` (`POST /sync/v1/uploads/status`) and its answer with the level per key. The K9 heartbeat acknowledgement has no per-key data |

Note on names: the review calls the technical architecture "doc 3" in some places and "doc 2" in others. Both are `02-technical-architecture.md` (Deliverable 3). The sync diagram is its section 6.5 and the authentication table its section 8.1.

### Found and not changed (outside the three items of the review)

`02-technical-architecture.md` still says mutual TLS or a device certificate in these places. They belong to the same decision and need the same edit by the next doc writer, or an explicit decision to leave them as history: line 222 (section 2.1 row "Device identity and enrolment handshake": "device certificates, revocation list"), line 255 (section 3.2 row "Device identity": "device certificate"), line 870 (section 7 table of the local signing instance, row "Authentication": "Mutual TLS with a device certificate on the local network"), line 1215 (section 8.3 in transit: "Mutual TLS between terminals and the branch server. Certificate pinning to the platform CA on devices"), line 1233 (section 8.5 "Device lease": "The device certificate has a lease"), line 1466 (container diagram edge "mutual TLS, local network"). The lease row 1233 also needs a decision: with no LAN certificate the offline lease is the credential and token rules of E1, not a certificate lease.

### Checks run (this step)

- `grep -n "mTLS\|mutual"` on `architecture.md` returns only the sentence that states there is no mutual TLS.
- Mermaid fences in `02-technical-architecture.md`: the sequence diagram of 6.5 still opens and closes (one participant line added, same fence count).
- No SQL keyword was added to `docs/pos-platform`.
