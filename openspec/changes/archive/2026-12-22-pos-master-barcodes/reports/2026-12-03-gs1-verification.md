# GS1 verification note (task 1, OQ-D4-16)

Date: 2026-12-03. Executed by the factory builder of job 011.

## 1.1 Source actually opened

| Item | Value |
|---|---|
| Title | GS1 General Specifications Standard |
| Release | 26.0, Ratified, Jan 26 (579 pages, PDF created 2026-01-23) |
| URL opened | https://ref.gs1.org/standards/genspecs/ (HTTP 200, `application/pdf`, 12,175,796 bytes, fetched with curl, text extracted with `pdftotext -layout`) |
| Access date | 2026-12-03 |
| Not reachable | `https://www.gs1.org/standards/...`, `https://www.gs1.org/docs/barcodes/GS1_General_Specifications.pdf` answer HTTP 403 to curl |

Proposed `docs/pos-platform/sources.md` row (NOT written by this job, the brief forbids editing that file):

| Id | Vendor | Page title | Full URL | Access date | Source type | Page language |
|---|---|---|---|---|---|---|
| S-GS1-01 | GS1 | GS1 General Specifications Standard, Release 26.0 (Jan 2026) | https://ref.gs1.org/standards/genspecs/ | 2026-12-03 | Official specification | English |

## 1.2 Rule by rule

| Rule | Section (Release 26.0) | Result |
|---|---|---|
| Check digit for GTIN-8, 12, 13, 14, weights 3 and 1 from the right, check digit = distance to the next multiple of ten | 7.9.1, Tables 7-8 and 7-9 | CONFIRMED |
| Normalisation of GTIN-8, 12, 13 to 14 digits by left padding with zeros; leading zeros do not change the GTIN | Table 1-9, 2.1.1.10 Tables 2-2 and 2-3 | CONFIRMED |
| UPC-E to UPC-A expansion for last digit 0, 1, 2, 3, 4, 5 to 9; check digit is D12 of the expanded UPC-A | 5.2.2.4.1 (encodation rules), 5.2.2.4.2 Table 5-7 (decoding) | CONFIRMED |
| UPC-E number systems 0 and 1 | 5.2.2.4: "UPC-E may only be used to encode GTIN-12 that commence with a zero"; 5.2.2.4.1: "D1 SHALL always be zero" | CORRECTED: number system 0 only. Number system 1 is rejected |
| UPC-E 8-digit form (number system and check digit around the six symbol characters) | not described. The text defines six symbol characters, with the check digit encoded implicitly | NOT FOUND. Kept as a scanner convenience, flagged in code |
| Restricted-circulation prefixes `02`, `20` to `29` | 1.2.3.1 Table 1-4, 2.1.11, 2.1.11.4 | CONFIRMED |
| Additional restricted ranges in Table 1-4: `04` (company internal RCN) and `0000000` | Table 1-4 | NEW FINDING, not seeded (open question OQ-B8) |
| Publication prefixes `977` (ISSN), `978` and `979` (ISBN, part of 979 to ISMN) | Table 1-4 | CONFIRMED |
| Coupon prefixes `981` to `984` and `99` | Table 1-4, 2.6.3.3, 2.6.3.4 | CORRECTED: coupons are `981` to `983` and `99`. `984` to `989` are "Reserved for future use". `980` is refund receipts (not seeded) |
| Application identifier 01: 14 digits, fixed length | 3.3.2, AI table row `01 ... N2+N14` | CONFIRMED |
| Packaging indicator in a GTIN-14 | Tables 2-16 and 2-17: indicator 1 to 8 groups trade items, 9 is variable measure, the rest is the contained GTIN without its check digit plus a new check digit | CONFIRMED. ITF-14 relation to the inner item is as described in the table |
| How a prefix rule is evaluated for UPC-A and GTIN-14 (assumption A5) | Table 1-9 shows UPC-A as `00` plus 12 digits and GTIN-13 as `0` plus 12 digits; no text on prefix rules for GTIN-14 with indicator | NOT FOUND for GTIN-14 with an indicator. Assumption A5 stays (classification on the 13-digit form only when the indicator is 0, STANDARD_GTIN otherwise) |
| RCNs only in EAN-8, EAN-13, UPC-A, UPC-E, never with an AI | 1.2.2.2.1 | CONFIRMED (supports rejecting RCN prefixes for GS1-128 and ITF-14) |

## 1.3 Independent vectors (taken from the specification text, not produced by this code)

| Rule | Vector | Source |
|---|---|---|
| Check digit, 17 digits + check | `37610425002123456` gives check digit 9 | Table 7-9 |
| Check digit GTIN-13 | `061414112345` gives 2 | Table 2-17, row "Single" |
| Check digit GTIN-14 indicator 1 and 8 | `10614141123459`, `80614141123458` valid | Table 2-17 |
| UPC-E last digit 5 | UPC-A `012345000058` is UPC-E `123455` | Figure 5-14, Example 1 |
| UPC-E last digit 4 | `045670000080` is `456784` | Example 2 |
| UPC-E last digit 0 | `034000005673` is `345670` | Example 3 |
| UPC-E last digit 3 | `098400000751` is `984753` | Example 4 |
| UPC-E last digit 1, 2, 6, 7, 8, 9 | no worked example in the text. Expansion pattern taken from Table 5-7, check digit computed by hand (independent script, not the library): `123451` to `012100003454`, `123452` to `012200003453`, `123456` to `012345000065`, `123457` to `012345000072`, `123458` to `012345000089`, `123459` to `012345000096` | Table 5-7 plus manual check digit |
| Prefix `02`, `20` to `29` | table text | Table 1-4 |
| Padding | Table 2-3 pattern | Table 2-3 |

## 1.5 Artifact updates made before coding

`specs/gtin-validation/spec.md` and `design.md` were updated (UPC-E number system 0 only, coupon rows `981` to `983` and `99`, last-digit scenario now lists the vectors above). Decision date 2026-12-03.

## 1.6 Gate result

PASS for check digit, normalisation, UPC-E expansion (number system 0), restricted, publication and coupon prefixes, AI 01. Remaining UNCONFIRMED: UPC-E 8-digit form (NOT FOUND), prefix evaluation of a GTIN-14 with a non-zero indicator (A5), `04` and `0000000` company RCN ranges (not seeded). The user acceptance of the UNCONFIRMED items is not given; they are implemented as documented assumptions and listed in the final report.

## 1.7 Re-check and closing decision (continuation run, 2026-12-03)

The official page https://ref.gs1.org/standards/genspecs/ was opened again in this run (HTTP 200, `application/pdf`, 12,175,796 bytes, 579 pages, Release 26.0). The coupon rows were re-read in the extracted text: `981 - 983` and `99` coupons, `984 - 989` reserved for future use. No other page was opened and no other source is cited.

Decision for the rules that stay UNCONFIRMED: they are config-driven and off by default.

| Rule | State |
|---|---|
| Eight-digit UPC-E form | Not in the text. Rule flag `acceptEightDigit` in the library, `BARCODE_RULE_UPC_E_8_DIGIT=on` in the deployment, default off (`gtin-validation` spec updated first) |
| Prefix evaluation of a GTIN-14 with a non-zero indicator (A5) | No rule applied: the result is `STANDARD_GTIN` |
| `04` and `0000000` company ranges (OQ-B8) | Not seeded |

The source row `S-GS1-01` is now in `docs/pos-platform/sources.md` (task 1.4).
