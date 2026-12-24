# Step 7 Report - Real Run of the K5 Relay and Its Upload Source (task 7.1)

- Date: 2026-12-23
- Change: pos-sync-sale-events-k5 (P13)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`)

This change adds no HTTP route: the relay is a scheduled function (`k5Relay`) and a CLI. The only route used is `POST /sync/v1/uploads` of P12, as the source of the events. No AWS call of any kind.

## How it was run

| Item | Value |
|---|---|
| Build | `npm run build --workspace @cc-suit/sync` (esbuild bundle of `dist/src/**`, including `handlers/k5-relay.js` and `local/k5-relay.js`), built from HEAD `a65ce79` |
| Database | Docker project `par-c13` (`scripts/with-docker-slot.sh`), container `par-c13-db-1` on 55435, database `pos_sync`, after `db:reset` (15 change sets) |
| Dev server | `node dist/src/local/server.js` with `ADAPTERS=local`, `POS_SYNC_PORT=3300`, `DB_HOST=127.0.0.1`, `DB_PORT=55435`, `DB_NAME=pos_sync`, `DB_USER=pos_sync_app`, local dev password, `K2_JWKS_URL=http://127.0.0.1:3190/jwks`, `K2_ISSUER=cc-suit-admin`; ports 3300 and 3190 were free (`lsof`) before the start |
| Token | A throwaway script outside the repository (scratchpad) made a key set with `createTestKeySet`, signed one terminal token with `signTestToken` (terminal `T1`, store `STORE_1`, tenant A, valid 2 hours) and served the JWKS on 127.0.0.1:3190. Printed here as `<token>`. No real credential |
| Bodies | `buildBatch` of the conformance fixtures. `up_sales`: 3 sales (`lineTotal` `1590.50`, `quantityBase` `2.000`, tender with `referenceText` `CARD-ABC`, a `note` `body-probe-77`). `up_mixed`: a return (positive line, tender `-1590.50`, `originalSaleKey` of sale 1), a sale without `total`, and an `AUDIT_EVENT` `UNKNOWN_CODE_SCANNED` |
| Relay entries | the function entry `require('./dist/src/handlers/k5-relay.js').handler()` called by `node -e` with `ADAPTERS=local` and no `K5_PUBLISHER` (the deployed configuration), then `npm run k5:relay` (log-only publisher), then `node dist/src/local/k5-relay.js` |
| Restore | after each write group `TRUNCATE sync_terminal, sync_item, sync_gap, sync_alert, k5_outbox` as `postgres` (`sync_item` refuses `DELETE` by trigger), then the full listing of every table of the three databases was compared with the baseline listing: `restored: row counts equal the baseline` after both groups |
| Stop | the dev server (pid 25085) and the JWKS script (pid 25087) were stopped by their own pids; `lsof` shows nothing on 3300 and 3190 |

## Group A: three sales, a replay, the relay without a broker, then with the log-only publisher

```
== baseline
    rows: sync_item=0 sync_terminal=0 sync_gap=0 sync_alert=0 k5_outbox=0
[u1] POST /sync/v1/uploads <token> up_sales => HTTP/1.1 200 OK | ACCEPTED, ACCEPTED, ACCEPTED
    k5_outbox (id, event_type, status, reason, published, attempts):
      71|pos.sale.completed|PENDING|-|f|0
      72|pos.sale.completed|PENDING|-|f|0
      73|pos.sale.completed|PENDING|-|f|0
[u2-replay] POST /sync/v1/uploads <token> up_sales => HTTP/1.1 200 OK | ALREADY_KNOWN x3
    rows: sync_item=3 sync_terminal=1 sync_gap=0 sync_alert=0 k5_outbox=3
-- k5Relay function entry (no K5_PUBLISHER)
    {"event":"k5.relay.pass","tenants":1,"published":0,"deleted":0,"failed":1,"oldestPendingSeconds":1}
    {"event":"k5.relay.tenant-failed","tenantId":"a0000000-0000-4000-8000-000000000001","error":"NO_BROKER_ADAPTER"}
    {"tenants":1,"published":0,"deleted":0,"failures":[{"tenantId":"a0000000-0000-4000-8000-000000000001","error":"NO_BROKER_ADAPTER"}],"oldestPendingSeconds":1}
      71|pos.sale.completed|PENDING|-|f|1      (attempt counted on the first row only, nothing published)
      72|pos.sale.completed|PENDING|-|f|0
      73|pos.sale.completed|PENDING|-|f|0
-- npm run k5:relay (log-only publisher), pass 1
    {"event":"k5.relay.pass","tenants":1,"published":3,"deleted":0,"failed":0,"oldestPendingSeconds":12}
    {"tenants":1,"published":3,"deleted":0,"failed":0}
      71|pos.sale.completed|PENDING|-|t|1      (the three rows now have published_at)
      72|pos.sale.completed|PENDING|-|t|0
      73|pos.sale.completed|PENDING|-|t|0
-- pass 2
    {"event":"k5.relay.pass","tenants":0,"published":0,"deleted":0,"failed":0,"oldestPendingSeconds":null}
    restored: row counts equal the baseline
```

- The replay created no second event (`k5_outbox` 3 after both uploads).
- The deployed configuration publishes nothing and keeps every event pending (finding F-4: no broker adapter), as the design decided.
- The status column stays `PENDING`: the column says "eligible"; `published_at` says "done".

## Group B: a return, an unmappable sale and an unknown-code scan in one batch

```
[u3] POST /sync/v1/uploads <token> up_mixed => HTTP/1.1 200 OK | ACCEPTED_WITH_GAP, ACCEPTED, ACCEPTED
      74|pos.return.completed|PENDING|-|f|0
      75|pos.sale.completed|UNMAPPABLE|MISSING:total|f|0
      76|pos.unknown-code.scanned|PENDING|-|f|0
    {"event":"k5.relay.pass","tenants":1,"published":2,"deleted":0,"failed":0,"oldestPendingSeconds":1}
      74|pos.return.completed|PENDING|-|t|0
      75|pos.sale.completed|UNMAPPABLE|MISSING:total|f|0   (never published)
      76|pos.unknown-code.scanned|PENDING|-|t|0
    restored: row counts equal the baseline
```

- The first answer is `ACCEPTED_WITH_GAP` because the tables were emptied by the restore of group A, so the terminal's high-water mark was 0 and the sequence 4 is a jump. It is the receiver's behaviour, not a K5 one.
- Return payload (from `k5_outbox.payload`): `lineTotal` `1590.50`, `total` `1590.50`, tender `amount` `-1590.50` byte for byte, `originalSale` equal to the body's `originalSaleKey`, `storeId` and `terminalId` of the item row. Unknown-code payload: `symbology` `EAN13`, `normalizedCode`, identity from the item.
- The unmappable sale was accepted by the ingest (200, answer `ACCEPTED`), stored, logged and never published.

## Finding: the backlog age was null when the publisher failed

The first run of group A printed `"oldestPendingSeconds":null` for the pass of the function entry although three events were pending: the age came from the batch result, which a failing publisher throws away. Failing publishers are the case in which the backlog grows (and QA has no broker adapter). Artifacts first (`CLAUDE.md` section 7): scenario "Backlog age is logged when the publisher fails" in `specs/k5-relay-and-fake-consumer/spec.md`, task 4.7 and difference B-1 of `design.md`; then a failing test and the fix `a65ce79`; the run above (`oldestPendingSeconds` 1) is the second run.

## Service log scan

`service.log` (9 lines): 1 start line, 6 `sync.request` lines, 2 `k5.unmappable` lines (key string and reason `MISSING:total`).

| Scan | Matches |
|---|---|
| `body-probe-77`, `CARD-ABC`, `7801234567890`, `1590.50`, `bodySha256` | 0 each |
| `eyJ`, `Bearer`, the first 40 characters of the token | 0 each |

The relay prints counts, tenant ids and the error name only; no payload.

## Order of the rows

The real run read ids 65 to 76 (71 to 76 in the second run), so it never crossed a power of ten and could not show that `fetchPending` sorted the id as text (found afterwards by the contract test with the identity restarted at 9, fixed in `6ce2823`, step 6 report). The run was not repeated after the fix, which changes the sort only.

## Retention

Not exercised by the real run (no row is 30 days old): the retention rule is proved by `outbox.db.test.ts` (31 and 29 days), the contract test of both stores (limit 5 of 7, then 2) and `relay.test.ts` (1,000 per pass).

## Outcome

- Task 7.1: done. Route behaviour agrees with the spec; one defect found and fixed (above).
