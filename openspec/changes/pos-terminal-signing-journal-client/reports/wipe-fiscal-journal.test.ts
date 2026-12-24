import { openTempStore, type OpenedStore } from '../support/open-store';

const AT = '2026-12-22T10:00:00.000Z';
const SALE = '00000000-0000-4000-8000-000000000001';

// Defect of `src/adapter/wipe.ts` found by change P24: it drops and restores the triggers of the append-only tables by name
// (`event_log`, `till_movement`, `tender`), so a wipe of a store that holds a fiscal journal row fails with
// FISCAL_JOURNAL_APPEND_ONLY until `fiscal_journal` is in that list. The fix restores all three journal triggers: the
// restore reads them from `sqlite_master` by table name.
describe('LocalStore.wipe over SQLite with a fiscal journal row', () => {
  let opened: OpenedStore;
  beforeEach(async () => {
    opened = await openTempStore();
  });
  afterEach(async () => {
    await opened.dispose();
  });

  it('empties the journal, then keeps it append only, immutable and answered once', async () => {
    const journal = opened.store.repositories.fiscalJournal;
    await journal.appendRequest({ idempotencyKey: 'K1', saleId: SALE, requestBody: { a: 1 }, requestedAt: AT });
    await journal.recordResponse('K1', { response: { n: 1 }, respondedAt: AT });

    await opened.store.wipe({ allowUnsynced: true });

    expect(await journal.get('K1')).toBeNull();
    await journal.appendRequest({ idempotencyKey: 'K2', saleId: SALE, requestBody: { a: 1 }, requestedAt: AT });
    await expect(opened.driver.writer.run('DELETE FROM fiscal_journal')).rejects.toThrow('FISCAL_JOURNAL_APPEND_ONLY');
    await expect(opened.driver.writer.run("UPDATE fiscal_journal SET sale_id = 'other'")).rejects.toThrow('FISCAL_JOURNAL_REQUEST_IMMUTABLE');
    await journal.recordResponse('K2', { response: { n: 2 }, respondedAt: AT });
    await expect(opened.driver.writer.run("UPDATE fiscal_journal SET response = '{}'")).rejects.toThrow('RESPONSE_ALREADY_RECORDED');
  });
});
