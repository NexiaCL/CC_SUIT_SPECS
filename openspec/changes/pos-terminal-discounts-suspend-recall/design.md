# Design: POS terminal discounts, suspend and recall (P08)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L7, wave 2 (after P07). Sources: `docs/pos-platform/02-technical-architecture.md` sections 6.5 (rule 1: a suspended sale is local to the terminal that suspended it), 6.6 (recall takes a claim; offline a terminal recalls only its own), 8.5 (supervisor approvals), `docs/pos-platform/04-roadmap.md` sections 6 (checkout scope) and 7 (criterion 7 of Phase 2S: the cart can be suspended and completed when an instance is reachable), E5 design D2 and D12, P01 design D4b, D5, D9, D12, and the frozen inputs of `proposal.md`.

## Context

P01 gives the discount through the price engine (a synthetic override), the permission decision and the transitions. E5 fixed the recall protocol on the branch server: a published suspended sale is an index entry with a summary of at most 4,096 bytes, claims are leases of 900 s, the first claim wins, and "the claimant's new sale is a new sale with a new key; the recalled sale's own key is retired by the original terminal". The residual risk (the original terminal resumes offline while another holds the claim) is stated by E5 and not removable by the contract.

## Goals / Non-goals

**Goals**
- A discount that the displayed total, the draft and the document all agree on (P01), with the approval path when the cashier's limit is exceeded.
- A suspended sale that survives a restart and can be recalled at the same lane or, when the branch server is reachable, at another.
- No second completion of a basket through the normal paths; the abnormal path is detected at the cloud (E5 layers) and documented.

**Non-goals**
- Sale-level discounts, coupons, loyalty (later phases). Expiry or purge of old suspended sales. Cloud-side recall (the claim lives on the branch server). Changing E5 or P01.

## Decisions

### D1. Discount flow (`F4`)

The command is enabled when a line is selected. The dialog has: type (percent or amount per unit, `PERCENT_OFF` default), value (decimal text), reason code (select), confirm. The keyboard path: `F4`, type the value, Tab to the reason, Enter. Steps on confirm:
1. `evaluatePermission(policy, roles, { permission: 'sale.discount.apply', percent | amount })` with the policy of `OperatorContext` (the context default is the placeholder table).
2. `ALLOW`: `applyManualDiscount` with no approval; `REQUIRES_APPROVAL`: `ApprovalRequester.request({ permission: 'sale.discount.apply', percent | amount, saleId, requesterId, context: 'DISCOUNT' })`; null (no approval, or the default refusing requester) shows `checkout.error.approvalRequired` and changes nothing; an approval is recorded with `recordApproval` and passed to `applyManualDiscount`; `DENY`: shows `checkout.error.notAllowed`.
3. P01 errors (`DISCOUNT_VALUE_INVALID`, `DISCOUNT_WORSE_THAN_PRICE`, `APPROVAL_REQUIRED`) are shown with their texts and nothing changes.
4. The line shows a marker: a tag `checkout.line.discount` with the percent or amount for a manual discount, `checkout.line.promotion` for a master override (`quote.override` present and not `manual:`), so the cashier sees what price rule applied.
`F4` on a line that already has a manual discount offers "change" and "remove" (`removeManualDiscount`). Reason codes (OQ-P08-1, placeholders): `DAMAGED`, `NEAR_EXPIRY`, `PRICE_MATCH`, `MANAGER_DECISION`, `OTHER`; stored in `manualDiscount.reasonCode` and in the upload body. Worked numbers (fixture values, recomputed in the tests): 2 butter packs at 1,990 with 5 percent: unit price 1,890.5000, exact line 3,781.0000, gross 3,781, net 3,177, tax 604; with 10 percent on 3 packs (needs approval for a cashier, limit 5): 5,373 gross, net 4,515, tax 858.
A discount is applied while the sale is `DRAFT`; once in `TENDERING` the cashier must return to the cart (allowed with no tender captured, P01 D2).

### D2. Suspend (`F6`)

Enabled when the cart has an active line and the state is `DRAFT` (a sale in `TENDERING` with no tender returns to `DRAFT` first through the same command, with a confirmation; with a tender captured the command is disabled and says why). Steps: (1) the cashier may type a label (up to 40 characters, default the time `HH:mm`); (2) `transitionSale(..., 'SUSPENDED')` and `suspendSale` in one `store.transaction` (the count rises); (3) the cart clears and focus returns to the scan field; (4) **after** the commit, publish: `PUT /sync/v1/suspended-sales/{saleId}` through the LAN fetch with `{ apiVersion: "1", saleId, terminalId, sequence, suspendedAt, version: suspend.count, summary }` (summary from P01 `buildSuspendSummary`); a 200 triggers `markSuspendPublished` and a store write; a failure (transport, 404 `NOT_SUPPORTED`, 5xx) leaves `publishedVersion` as it was and the suspension stands. `retryPublish()` runs when the recall list opens and every 60 s while the checkout page is open, for suspended sales whose `publishedVersion` is below `suspend.count`, at most 5 per run. No branch server in the configuration means no publish at all (a store without a branch server recalls only locally; this is normal, not an error).
**A blocked sale can be suspended.** A sale that cannot get a document because no instance is reachable stays `DRAFT` (P10 checks readiness before the first tender, P01 D2), so `F6` works; the test uses `UNAVAILABLE_FISCAL_GATEWAY` (the P01 default) and recalls the sale later with a gateway that is ready (roadmap 2S, criterion 7: "the cart can be suspended and completed when an instance is reachable").
The suspended sale keeps its sequence, its UUID and its lines with stamps; recalling it on the same terminal re-prices only if the replica changed (P01 D4 re-stamping rule), so the cashier sees the new price before paying.

### D3. Recall list and the offline rule (`F7`)

The dialog lists two groups:
- **This terminal**: `listByStatus('SUSPENDED', {limit: 50})` of the local store, newest first, with the label (`body.suspend.label`, or the time `HH:mm` of the suspension when null), the line count, the total and the age.
- **Other terminals of the store**: only when the branch server answers `GET /sync/v1/suspended-sales` within 3,000 ms (placeholder, OQ-P08-5): the entries whose `terminalId` differs from this terminal, with label, line count, total, age, the short id of the terminal (last 6 characters) and the claim state.
**Offline rule** (doc 3 6.6): when the branch server is not reachable, or no branch server is configured, the second group is replaced by the text `checkout.recall.localOnly` and the terminal recalls only its own sales and takes no claim. The test names this scenario "offline recall is local only".
The dialog is keyboard-first: arrows, Enter recalls, Delete cancels an own suspended sale (confirm), Escape closes, focus restored. It shows a loading state while the list is requested and an error with a retry when the request fails.

### D4. Recall of an own sale

Own sale with `publishedVersion` null: `resumeSale` locally (no network). Own sale with `publishedVersion` set: when the branch server answers, the client **claims it for itself**: `POST .../claims` with a fresh `claimId` and its own `terminalId`; `GRANTED` or `ALREADY_HELD_BY_YOU`: `resumeSale` in the store, then `POST .../claims/{claimId}/complete` (this removes the index entry, because E5 has no unpublish route); `DENIED` (409, another terminal holds the claim): the recall is refused with `checkout.recall.heldBy` naming the short terminal id and the lease end; 404 (the entry is gone: another terminal completed a recall of it): see D6; transport failure or no answer within 3,000 ms: resume locally anyway (the offline rule; the residual double-completion risk of E5 D12 is accepted and written in the report; the cloud ingest and the K5 consumers see two different sales if it happens, never one sale counted twice). After the resume the sale is `DRAFT` and the page loads it into the cart.

### D5. Recall of another terminal's sale

1. `claimSuspendedSale` with a fresh `claimId`. `GRANTED`: continue. `DENIED`: show who holds it. 404: the sale is gone.
2. The `summary.items` is required (`null` means the sale can only be recalled where it was suspended: `checkout.recall.notTransferable`; the claim is released at once with `releaseClaim`).
3. Permission: recalling another terminal's sale needs `sale.recall.any` (`evaluatePermission`); a cashier without it needs an approval through the `ApprovalRequester` (`context: 'RECALL'`); no approval releases the claim.
4. Rebuild: start a **new** sale (`startSale`, new sequence and UUID), then for each item `CatalogueCache.resolvePresentation(p)` and `addLineFromResolution(..., q)` (re-priced with this terminal's replica and master version, so the totals may differ from the original; the dialog tells the cashier "prices were recalculated" when any line total differs from the summary's total). A presentation that is unknown, retired or not sold here aborts the rebuild: the new draft is cancelled, the claim is released, and the error names the code of the first failing item.
5. On success: the new draft is saved and loaded; **then** `POST .../claims/{claimId}/complete` (the index entry disappears). If `complete` fails (network) the claim lease (900 s) expires and the entry reappears in the list: the cashier of the first terminal may then see it again; the rebuilt sale here is a new sale and the old one is retired at the original terminal as in D6. The call is retried up to 3 times with 1 s between them before giving up.
6. The recalled lines carry the new operator and the new till (new sale, `SaleBody.operatorId` of the recalling operator); `reference` stays null; an event log entry `sale.recalled.from` records `{ originalSaleKey, claimId }` (event only, not uploaded) so an audit can link them.

### D6. The original terminal retires its copy

On opening the recall dialog and on page start, for each own `SUSPENDED` sale with `publishedVersion` not null, when the list is reachable: an entry that is **absent** from the store's list (or `COMPLETED`) means another terminal completed the recall; the sale is cancelled locally with `cancelSale` and an event log entry `sale.suspended.retired` (`reason: 'RECALLED_ELSEWHERE'`); its sequence stays used and E5's gap protocol will confirm it as `CANCELLED`. An entry that is present with a claim held by another terminal is shown as "being recalled at <terminal>" and cannot be resumed (D4). A published sale that is absent for a reason other than a completed claim (an administrator purge of the branch server database) is treated the same; this is the only case where a sale could be cancelled wrongly, and the cancel asks for a confirmation with the lines shown before it runs (the cashier can instead keep it: `Escape`, it stays local).

### D7. The client (`suspended-sales.client.ts`)

```ts
createSuspendedSalesClient({ fetch: HttpPort['fetch'], baseUrl: string, terminalId: Uuid, timeoutMs: 3000 }): {
  publish(input): Promise<'OK' | 'UNREACHABLE' | 'NOT_SUPPORTED' | 'REJECTED'>;
  list(): Promise<{ ok: true; entries: SuspendedEntry[] } | { ok: false; reason: 'UNREACHABLE' | 'NOT_SUPPORTED' | 'REJECTED' }>;
  claim(saleId, claimId): Promise<{ outcome: 'GRANTED' | 'ALREADY_HELD_BY_YOU' } | { outcome: 'DENIED'; holderTerminalId; claimedAt; leaseExpiresAt } | { outcome: 'NOT_FOUND' | 'UNREACHABLE' | 'NOT_SUPPORTED' }>;
  release(saleId, claimId): Promise<'OK' | 'UNREACHABLE' | 'NOT_FOUND'>;
  complete(saleId, claimId): Promise<'OK' | 'UNREACHABLE' | 'NOT_FOUND'>;
}
```
It uses the E5 request and response types and `routes.json`, sends `X-Sync-Api-Version: 1`, reads `X-Sync-Max-Api-Version` (a 426 `UNSUPPORTED_API_VERSION` is `REJECTED` and the dialog shows "update required"), uses the fetch returned by `createLanFetch` of P04 (single owner of the LAN proof, amendment A-2: it adds the LAN headers and on a 401 calls `recoverLanAuth()` and repeats once; this change builds no proof and hashes no body), never sends the cloud URL (a base URL that is not the branch server is a configuration error: `NOT_SUPPORTED` answers from a cloud receiver mean "no store-wide recall" and are shown as local only), and never logs a summary or a body. Request bodies are `canonicalJson` bytes under 8 KiB. Tests run the client against `createInMemorySyncServer({role: 'BRANCH'})` through `testing/in-memory-fetch.ts`, which dispatches by `routes.json` to the server's operations (if the server exposes an HTTP-like handler the helper uses it).

### D8. Strings, states, accessibility

Keys under `checkout.discount.*`, `checkout.suspend.*`, `checkout.recall.*` (same top-level key as P07). The dialogs trap and restore focus; errors are visible and have retry where retry makes sense; buttons are disabled while their request runs; a double Enter runs once; the `F4`, `F6`, `F7` commands register through `CHECKOUT_COMMANDS` with their keys and appear as buttons; the live regions announce "Suspended sale Maria, 2 lines" and "Recalled sale from terminal 3F9A21". No colour-only signals.

### D9. End-to-end specs (written by P23, listed here)

`discount-within-limit`, `discount-needs-approval`, `suspend-and-recall-same-lane`, `recall-at-another-lane`, `recall-denied-held-by-other`, `offline-recall-local-only`, `blocked-sale-suspended-then-completed`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Two terminals complete one basket (E5 residual) | Revenue counted twice, a second legal document | Claim in the normal path, local-only offline rule, original retires its copy (D6), cloud ingest and registry see two sales and the fiscal layers R-2 apply; stated, not removed |
| Rebuilt sale has other prices | Surprise at the till | Re-pricing notice, line totals shown before paying |
| A cashier cancels a copy by mistake | Lost cart | Confirmation with lines shown, `Escape` keeps it |
| Approval path unavailable (no supervisor) | Cannot discount above the limit | Visible message; limit within the cashier's own role works with no approval |
| Branch server slow | The dialog hangs | 3,000 ms timeout, local group shows at once, store-wide group loads after |
| Published summary leaks data | Privacy | Presentation ids and quantities only (D4b of P01) |

## Needed but not in an S-1 contract

1. **The label and the publication mark live in `SaleBody.suspend`** (`label`, `publishedVersion`), which is P01's type (P01 design D3, written for this change): no E4 change is needed because the body is opaque JSON to the store.
2. **The client of routes 5 to 9.** No change owns it (E5 says "client behaviour (P08, P14, P15)"); it is built here, in the feature folder.
3. **Re-publishing a sale after a completed claim.** E5 D12 says a completed claim removes the sale from the list; it does not say whether a later `PUT` with a higher `version` re-lists it. This change relies on it for "resume, suspend again" (OQ-P08-4). If P15 refuses, the second suspension stays local only. **The build found that the reference handler does refuse**, and built the fallback (differences, item 2); E5 D12 still needs the re-list rule.
4. **The approval context `RECALL`** is part of `ApprovalRequest` (P01 D12) and is used here.
5. **E5 route response shapes** are read through the E5 types; if the in-memory server's operations differ from the HTTP shape, the test helper maps them and the difference is reported.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P08-1 | Discount reason codes | `DAMAGED`, `NEAR_EXPIRY`, `PRICE_MATCH`, `MANAGER_DECISION`, `OTHER` | Constant list or tenant data |
| OQ-P08-2 | Summary carries items, at most 40 | Yes (P01 D4b) | Larger carts recall only locally |
| OQ-P08-3 | Own published sale resumes through a claim | Yes, to remove the index entry | An unpublish route in E5 |
| OQ-P08-4 | Re-publish after a completed claim | Assumed allowed. **Answered by the build: NOT allowed.** The reference handler (`recall.ts`) keeps `completed: true` on a publish with a higher version, so a re-suspended sale is accepted (200) but never listed again | E5 D12 must say that a publish with a higher version after a completed claim lists the sale again (a `completed: false` reset); until then a re-suspended sale is recalled only at its own terminal and is not offered for retirement by absence (see differences, item 2) |
| OQ-P08-5 | Reachability timeout | 3,000 ms | Constant |
| OQ-P08-6 | Expiry of suspended sales | None in Phase 2 | A later supervisor view |
| OQ-P08-7 | Label length | 40 | Constant |

## Differences found by the build (2026-12-24)

1. **The reference server does not load under `ng test`** (D7, task 2.1). `createInMemorySyncServer` resolves `contracts/sync-v1` from `__dirname`, which the terminal test bundle does not give it (the 200-sale run of P07 hits the same limit and drains in a Node process). The helper `testing/in-memory-fetch.ts` therefore dispatches by `routes.json` to a receiver, and `testing/branch-server-fake.ts` is that receiver: the five recall handlers of E5 D12 (statuses, bodies, 900 s lease, completed sales hidden, 404 `NOT_SUPPORTED` as a cloud role) without schema validation. The conformance suite keeps proving the reference server; nothing proves the fake equals it except reading `recall.ts`.
2. **OQ-P08-4 is answered no, and the fallback of the table is built.** The reference handler keeps a completed sale hidden when a higher version is published. A sale recalled by its own terminal (claim completed) and suspended again is therefore accepted by the server (200, `publishedVersion` 2) but never listed. Without a rule the next list would offer to cancel it as "recalled elsewhere", a false prompt in the ordinary flow (suspend, recall at the same lane, suspend again, F7). The build applies the design's own fallback: a sale suspended more than once (`suspend.count` above 1) is never offered for retirement by absence, and when its claim answers 404 it is resumed locally (the second suspension stays local). Cost: if such a sale was resumed without a claim (silent server) and another terminal then recalled it, the original terminal is not told; the cancel offer after a 404 on a first suspension still works. The proper fix is the E5 D12 re-list rule (a higher version after a completed claim lists the sale again), for the integration.
3. **P01 has no re-stamp and no till change on resume** (D4). `resumeSale` only changes the state. The active till is written by the service (`{ ...body, tillId }` then `saveSale`) and a replica change is applied by calling `changeQuantity` of the first active line with its own quantity, which re-stamps every line (marked `shortcut:` in `CheckoutService.resumeSuspended`). No `pos-core` change was needed.
4. **Amount discounts always ask for an approval** (D1). The policy table measures `sale.discount.apply` against `maxDiscountPercent` only, so a request with an amount has no number to compare and fails closed (`REQUIRES_APPROVAL`). The cashier limit therefore applies to percent discounts; an amount limit is a P01 policy question.
5. **The value is validated before the approval is asked** (D1). The service runs `applyManualDiscount` once with an `ALLOW` decision on the current body (nothing is saved) so `DISCOUNT_VALUE_INVALID` and `DISCOUNT_WORSE_THAN_PRICE` show before a supervisor is bothered. A change of an existing discount removes the old one first, so the new value is measured against the price without it.
6. **Reading the own list** (D3). `listByStatus` returns the oldest sales first and limits from there, so the service reads up to 1,000 suspended sales of the terminal, sorts newest first by suspension time (later sequence first among equal instants) and keeps 50.
7. **Writing `publishedVersion` on a suspended sale** (D2). The store accepts a body change only on a draft, so `markPublished` runs `resume`, `updateDraft` and `suspend` in one transaction with the original `updatedAt`, which keeps the suspension time and the order of the list.
8. **Commands and dialogs** (D8). Enter on a button of a confirmation answers with that button only (the container handles Enter for the others), the retire offer focuses "Keep it" first, and the "completion failed" warning goes to the screen notice because the recall dialog has closed by then. `CheckoutCommand` gained `disabledReason` (the title of a disabled button); `CheckoutService` gained `commandDialog` (the page keeps the cart keys quiet while a P08 dialog is open), `tenderCount`, `askReturnToCart` and the discount, suspend, resume and rebuild operations. The marker string `checkout.cart.discounted` was replaced by `checkout.line.discount` (`5 %`) and `checkout.line.promotion`.
9. **`pos-terminal-navigation-menu` is not in the base of this lane**, so no `NAV_ITEM` is registered; the three commands stay on the toolbar of the screen. The integration registers three menu entries (discount, suspend, recall) when both changes meet.
10. **Terminal fixture ids** (`terminal-1`, `store-1`) are not UUIDs, so the tests of the signing key and of the server pass UUID identities through `HarnessOptions.identity`, which also builds the catalogue for that tenant and store.

