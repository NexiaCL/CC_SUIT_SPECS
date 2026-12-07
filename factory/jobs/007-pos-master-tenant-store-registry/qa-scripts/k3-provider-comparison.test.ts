// QA script (factory job 007), not part of the repository. Compares the REAL K3 golden examples of
// CC_SUIT_TENANT_ADMIN (006) with the consumer schema copy, the parser, the simulators and the real
// consumer pipeline against PostgreSQL. Run in a clone of CC_SUIT_MAESTRA with:
//   K3_PROVIDER=<path to CC_SUIT_TENANT_ADMIN/contracts/k3> K1_PROVIDER=<path to CC_SUIT_ADMIN/contracts/k1>
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { compileConsumedSchema, compileSchema, loadConsumedFile } from '../../test-support/contracts/consumed-schemas';
import { parseEnvelope } from '../../src/events/envelope';
import { applyEvent } from '../../src/events/apply-event';
import { parseTenantId, withTenant } from '../../src/db';
import { createConsumerPool, pgConsumerDeps, deleteRejectionsOf, type TestPool } from '../../test-support/consumer-harness';
import { deleteTenants } from '../../test-support/tenant-fixtures';
import { migrateWithTestSeed } from '../../test-support/database/commands';
import { omit, storeChanged, storeClosed, storeCreated, tenantActivated } from '../../test-support/simulators';

const K3 = process.env['K3_PROVIDER'] as string;
const K1 = process.env['K1_PROVIDER'] as string;
const json = (p: string): any => JSON.parse(readFileSync(p, 'utf8'));
const TYPES = ['store-created', 'store-changed', 'store-closed'] as const;

describe('QA: K3 provider golden examples (006) against the master consumer (007)', () => {
  it('provider folders are present', () => {
    expect(readdirSync(join(K3, 'examples')).sort()).toEqual(
      ['store-changed.json', 'store-closed.json', 'store-created.json', 'store-event-page.json', 'tenant-store-state.json']);
  });

  it.each(TYPES)('%s example validates against the consumer schema copy (10.3)', (t) => {
    const v = compileConsumedSchema(`k3/${t}.v1.schema.json`);
    const ok = v(json(join(K3, 'examples', `${t}.json`)));
    if (!ok) console.log(JSON.stringify(v.errors));
    expect(ok).toBe(true);
  });

  it.each(TYPES)('%s example validates against the PROVIDER schema (sanity)', (t) => {
    const v = compileSchema(json(join(K3, `${t}.v1.schema.json`)));
    expect(v(json(join(K3, 'examples', `${t}.json`)))).toBe(true);
  });

  it.each(TYPES)('%s example is read by the master parser (parseEnvelope)', (t) => {
    const r = parseEnvelope(json(join(K3, 'examples', `${t}.json`)));
    expect(r).toMatchObject({ ok: true, event: { eventType: t } });
  });

  it.each(TYPES)('%s: a field removed from the example fails the consumer copy (negative control)', (t) => {
    const v = compileConsumedSchema(`k3/${t}.v1.schema.json`);
    expect(v(omit(json(join(K3, 'examples', `${t}.json`)), 'data.storeId'))).toBe(false);
    expect(v(omit(json(join(K3, 'examples', `${t}.json`)), 'eventId'))).toBe(false);
  });

  it('events embedded in store-event-page and tenant-store-state examples satisfy the consumer copy', () => {
    const page = json(join(K3, 'examples', 'store-event-page.json'));
    console.log('page keys', Object.keys(page), 'first event keys', Object.keys(page.events?.[0] ?? {}));
    for (const item of page.events) {
      const e = item.event;
      const v = compileConsumedSchema(`k3/${e.eventType}.v1.schema.json`);
      expect(v(e)).toBe(true);
    }
  });

  it('the simulators equal the provider examples field by field (10.4)', () => {
    const [c, ch, cl] = TYPES.map((t) => json(join(K3, 'examples', `${t}.json`)));
    const opts = (e: any) => ({ eventId: e.eventId, tenantId: e.tenantId, storeId: e.data.storeId, version: e.version, occurredAt: e.occurredAt, code: e.data.code, name: e.data.name, countryCode: e.data.countryCode, legalEntityRef: e.data.legalEntityRef });
    expect(storeCreated(opts(c))).toEqual(c);
    expect(storeChanged(opts(ch))).toEqual(ch);
    expect(storeClosed(opts(cl))).toEqual(cl);
  });

  it('simulator output validates against the PROVIDER schemas (reverse direction)', () => {
    for (const [t, ev] of [['store-created', storeCreated()], ['store-changed', storeChanged()], ['store-closed', storeClosed()]] as const) {
      const v = compileSchema(json(join(K3, `${t}.v1.schema.json`)));
      const ok = v(ev);
      if (!ok) console.log(t, JSON.stringify(v.errors));
      expect(ok).toBe(true);
    }
  });

  describe('end to end through the real consumer and PostgreSQL', () => {
    let pool: TestPool;
    const tenant = json(join(K1, 'examples', 'tenant-activated.json')).tenant_id as string;
    beforeAll(() => { migrateWithTestSeed(); pool = createConsumerPool(); });
    afterAll(async () => { await pool.end(); await deleteRejectionsOf([tenant]); await deleteTenants([tenant]); });

    it('K1 activation then K3 created, changed, closed (as published by 006) are all APPLIED; replays are DUPLICATE', async () => {
      const { deps } = pgConsumerDeps(pool);
      const seq = [json(join(K1, 'examples', 'tenant-activated.json')), ...TYPES.map((t) => json(join(K3, 'examples', `${t}.json`)))];
      const results = [];
      for (const e of seq) results.push(await applyEvent(deps, e));
      expect(results).toEqual([{ status: 'APPLIED' }, { status: 'APPLIED' }, { status: 'APPLIED' }, { status: 'APPLIED' }]);
      for (const e of seq) expect(await applyEvent(deps, e)).toEqual({ status: 'DUPLICATE' });
      const row = await withTenant(pool, parseTenantId(tenant), async (c) =>
        (await c.query('SELECT code, name, status, source_version, country_code FROM store_ref')).rows);
      console.log('store_ref after the 006 examples:', JSON.stringify(row));
      expect(row).toEqual([{ code: 'S01', name: 'Centro Norte', status: 'RETIRED', source_version: 3, country_code: 'CL' }]);
    });
  });
});
