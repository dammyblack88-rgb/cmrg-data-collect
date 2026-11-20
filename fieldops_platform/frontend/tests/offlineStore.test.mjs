import test from 'node:test';
import assert from 'node:assert/strict';
import {
  getOfflineAccountScope,
  hasUnscopedLegacyData,
  readCachedForms,
  readOfflineRecords,
  upsertOfflineDraft,
  writeCachedForms,
  writeOfflineRecords,
} from '../src/offlineStore.js';
import { unlockOfflineEncryption } from '../src/offlineCrypto.js';

class MemoryStorage {
  values = new Map();
  getItem(key) { return this.values.has(key) ? this.values.get(key) : null; }
  setItem(key, value) { this.values.set(key, String(value)); }
}

async function createStorage(scope) {
  const storage = new MemoryStorage();
  const { key } = await unlockOfflineEncryption(
    storage,
    scope,
    'long offline passphrase',
  );
  return { storage, key };
}

const userA = { id: 12, organization: { id: 3 } };
const userB = { id: 19, organization: { id: 3 } };

test('offline interviews and questionnaire caches are isolated by account', async () => {
  const scopeA = getOfflineAccountScope(userA);
  const scopeB = getOfflineAccountScope(userB);
  const { storage, key: keyA } = await createStorage(scopeA);
  const { key: keyB } = await unlockOfflineEncryption(
    storage,
    scopeB,
    'another long passphrase',
  );

  await writeOfflineRecords(storage, scopeA, [{ formId: 1 }], [{ instance_id: 'a' }], keyA);
  await writeCachedForms(storage, scopeA, [{ id: 1, title: 'Private form A' }], keyA);

  assert.deepEqual(await readOfflineRecords(storage, scopeA, keyA), {
    drafts: [{ formId: 1 }],
    finals: [{ instance_id: 'a' }],
  });
  assert.deepEqual(await readOfflineRecords(storage, scopeB, keyB), { drafts: [], finals: [] });
  assert.deepEqual(await readCachedForms(storage, scopeB, keyB), []);
});

test('unscoped legacy records are detected but never imported into an account', async () => {
  const scope = getOfflineAccountScope(userA);
  const { storage, key } = await createStorage(scope);
  storage.setItem('field_finals', JSON.stringify([{ instance_id: 'unknown-owner' }]));

  assert.equal(hasUnscopedLegacyData(storage), true);
  assert.deepEqual(await readOfflineRecords(storage, scope, key), { drafts: [], finals: [] });
});

test('corrupt local respondent data is surfaced rather than silently replaced', async () => {
  const scope = getOfflineAccountScope(userA);
  const { storage, key } = await createStorage(scope);
  storage.setItem('cmrg:records:3%3A12', '{invalid');

  await assert.rejects(
    readOfflineRecords(storage, scope, key, true),
    /Saved offline data is unreadable/,
  );
});

test('crash-recovery autosaves replace the matching draft and preserve queued submissions', async () => {
  const scope = getOfflineAccountScope(userA);
  const { storage, key } = await createStorage(scope);
  await writeOfflineRecords(storage, scope, [], [{ instance_id: 'queued-interview' }], key);

  await upsertOfflineDraft(storage, scope, {
    formId: 1,
    formVersionId: 2,
    answers: { age: 30 },
    updatedAt: '2026-01-01T10:00:00Z',
  }, key);
  const result = await upsertOfflineDraft(storage, scope, {
    formId: 1,
    formVersionId: 2,
    answers: { age: 31 },
    updatedAt: '2026-01-01T10:01:00Z',
  }, key);

  assert.equal(result.drafts.length, 1);
  assert.deepEqual(result.drafts[0].answers, { age: 31 });
  assert.deepEqual(result.finals, [{ instance_id: 'queued-interview' }]);
  assert.deepEqual(await readOfflineRecords(storage, scope, key), result);
});
