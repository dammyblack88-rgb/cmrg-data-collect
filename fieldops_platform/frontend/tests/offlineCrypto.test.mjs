import test from 'node:test';
import assert from 'node:assert/strict';
import { webcrypto } from 'node:crypto';
import {
  completeOfflineMigration,
  hasOfflineEncryption,
  readOfflineJson,
  unlockOfflineEncryption,
  writeOfflineJson,
} from '../src/offlineCrypto.js';

if (!globalThis.crypto) globalThis.crypto = webcrypto;

class MemoryStorage {
  values = new Map();
  getItem(key) { return this.values.has(key) ? this.values.get(key) : null; }
  setItem(key, value) { this.values.set(key, String(value)); }
}

test('account data is encrypted at rest and decrypts only with the offline passphrase', async () => {
  const storage = new MemoryStorage();
  const scope = '3:12';
  const { key } = await unlockOfflineEncryption(storage, scope, 'long offline passphrase');

  await writeOfflineJson(storage, 'cmrg:records:test', {
    drafts: [{ answers: { respondent: 'Private respondent' } }],
    finals: [],
  }, key);

  const ciphertext = storage.getItem('cmrg:records:test');
  assert.equal(ciphertext.includes('Private respondent'), false);
  assert.deepEqual(
    await readOfflineJson(storage, 'cmrg:records:test', key, null, false),
    { drafts: [{ answers: { respondent: 'Private respondent' } }], finals: [] },
  );

  const wrongKey = await unlockOfflineEncryption(
    new MemoryStorage(),
    scope,
    'different offline passphrase',
  );
  await assert.rejects(
    readOfflineJson(storage, 'cmrg:records:test', wrongKey.key, null, false),
    /check the offline passphrase/,
  );
});

test('legacy scoped JSON is migrated to ciphertext before normal reads', async () => {
  const storage = new MemoryStorage();
  const scope = '3:12';
  const { key } = await unlockOfflineEncryption(storage, scope, 'long offline passphrase');
  storage.setItem('cmrg:forms:test', JSON.stringify([{ id: 8, title: 'Private form' }]));

  const forms = await readOfflineJson(storage, 'cmrg:forms:test', key, [], true);

  assert.deepEqual(forms, [{ id: 8, title: 'Private form' }]);
  assert.equal(storage.getItem('cmrg:forms:test').includes('Private form'), false);
  assert.deepEqual(
    await readOfflineJson(storage, 'cmrg:forms:test', key, [], false),
    forms,
  );
  completeOfflineMigration(storage, scope);
  assert.equal(hasOfflineEncryption(storage, scope), true);
});

test('unreadable legacy offline data is not overwritten during migration', async () => {
  const storage = new MemoryStorage();
  const { key } = await unlockOfflineEncryption(storage, '3:12', 'long offline passphrase');
  storage.setItem('cmrg:records:bad', '{not json');

  await assert.rejects(
    readOfflineJson(storage, 'cmrg:records:bad', key, null, true),
    /unreadable/,
  );
  assert.equal(storage.getItem('cmrg:records:bad'), '{not json');
});
