# POS terminal discounts, suspend and recall (P08)

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P08 of `architecture.md`. Roadmap increment 2.3 (authorised discounts, suspend and recall). Doc 3 sections 6.5 (rule 1) and 6.6 (suspended sale across terminals), E5 D12 (recall claim), acceptance criteria 1 (discount in the 200-sale script), 7 (approvals), and the Phase 2S rule that with no instance reachable the cart can be suspended and completed later.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.3.
- **Wave**: 2. Lane L7, after P07 in the lane.
- **Depends on**: P07 (the page, `CHECKOUT_COMMANDS`, `CheckoutService`), P01 (discount, transitions, summary, approvals, context contracts), P04 (`createLanFetch`, the single owner of the LAN proof, S-1 amendment A-2), E5 (routes 5 to 9 and their types).
- **Depended on by**: P06 (provides the `ApprovalRequester` that this change calls), P10 (a blocked sale is suspended from the same command), P23.
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-sync-upload-contract` (E5): design D2 routes 5 to 9, D3 `CallerContext`, D12 recall claim (publish, list, claim with `GRANTED`, `ALREADY_HELD_BY_YOU`, `DENIED` 409, lease 900 s, release, complete), the offline rule, the `NOT_SUPPORTED` answer of a cloud receiver, the in-memory server (role `BRANCH`) of `@cc-suit/sync-core/conformance`, `contracts/sync-v1/routes.json` and `schemas/`.
  - `openspec/changes/pos-terminal-store-contract` (E4): `SaleRepository.suspend`, `resume`, `cancel`, `listByStatus`, `LocalStore`.
  - `openspec/changes/pos-device-credential-k2-extension` (E1 D13 as amended by A-1 and A-2): LAN proof, built only by P04's `createLanFetch`; this change never builds a proof.
  - Same-repo changes of earlier waves: `pos-terminal-sale-domain` (P01: `applyManualDiscount`, `removeManualDiscount`, `transitionSale`, `buildSuspendSummary`, `markSuspendPublished`, `evaluatePermission`, `recordApproval`, `ApprovalRequester`, `FiscalGateway` default), `pos-terminal-checkout-ui` (P07), `pos-terminal-enrolment-and-identity` (P04).
- **Owned paths** (lane L7, `parallel-plan.md` section 6): `apps/terminal/src/app/features/checkout/**` (new files only: `discount-*`, `suspend-*`, `recall-*`, `suspended-sales.client.ts`) and the i18n key `checkout` (same key as P07, same lane).

## Why

Cashiers give small discounts, put a cart aside while the customer fetches a forgotten item, and call it back later, sometimes at another lane. All three need rules that survive a crash and the network being down, and the third must not produce two completions of one basket. The roadmap also wants, when no signing instance is reachable, a cart that can be set aside and finished later (the sale is blocked, not lost).

## What Changes

- **Discount flow** (`F4`): dialog for percent or per-unit amount, reason code, permission evaluation, supervisor approval through the `ApprovalRequester`, application through P01, removal, the marker of a master promotion versus a manual discount.
- **Suspend** (`F6`): to `SUSPENDED` through P01, written to the store, published to the branch server when reachable (summary, version), retried while unpublished.
- **Recall** (`F7`): list of own suspended sales and, when the branch server is reachable, of the store; own sale resumes with the claim dance; another terminal's sale is recalled through a claim, rebuilt as a **new** sale from the summary items and re-priced with the local replica, then the claim is completed; the original terminal retires its copy when it learns of it.
- **Offline rule** of doc 3 section 6.6: with no branch server reachable a terminal recalls only its own suspended sales and takes no claim.
- **Client** `suspended-sales.client.ts` for routes 5 to 9 over the LAN fetch of P04, tested against the E5 in-memory server.
- **A blocked sale** (no instance reachable) can be suspended with the same key and recalled later.

No new domain rule beyond P01, no sale-level discount, no promotion editor, no expiry of suspended sales, no change to E5.

## Capabilities

### New Capabilities

- `checkout-discounts`: the discount dialog, approvals, markers.
- `checkout-suspend-and-local-recall`: suspend, publish, own recall, the blocked-sale case.
- `checkout-store-wide-recall`: list, claim, rebuild, complete, reconcile, offline rule, the client.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written, inside the checkout feature folder.
- Network calls only to the branch server over the LAN (never the cloud: routes 5 to 9 answer `NOT_SUPPORTED` there).

## Open questions and findings (defaults in `design.md`)

OQ-P08-1 discount reason codes; OQ-P08-2 summary content and the 40-item bound; OQ-P08-3 own-sale resume through a claim; OQ-P08-4 re-publish after a completed claim; OQ-P08-5 reachability timeout; OQ-P08-6 no expiry of suspended sales.
Contract or port needed that no S-1 contract provides: see `design.md` section "Needed but not in an S-1 contract".
