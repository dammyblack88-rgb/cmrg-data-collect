import test from 'node:test';
import assert from 'node:assert/strict';
import { webcrypto } from 'node:crypto';
import { IDBFactory, IDBKeyRange } from 'fake-indexeddb';
import {
  hasUnownedLegacyMedia,
  getQueuedMedia,
  markQueuedMediaUploaded,
  migrateQueuedMedia,
  queueMedia,
} from '../src/offlineMedia.js';
import { unlockOfflineEncryption } from '../src/offlineCrypto.js';

if (!globalThis.crypto) globalThis.crypto = webcrypto;

const DB_NAME = 'cmrg-field-media-v1';

class MemoryStorage {
  values = new Map();
  getItem(key) { return this.values.has(key) ? this.values.get(key) : null; }
  setItem(key, value) { this.values.set(key, String(value)); }
}

function openTestDb() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, 2);
    request.onupgradeneeded = () => {
      const store = request.result.createObjectStore('pending', { keyPath: 'id' });
      store.createIndex('owner', 'owner', { unique: false });
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

async function setup(owner = '3:12') {
  globalThis.indexedDB = new IDBFactory();
  globalThis.IDBKeyRange = IDBKeyRange;
  const { key } = await unlockOfflineEncryption(
    new MemoryStorage(),
    owner,
    'long offline media passphrase',
  );
  return { owner, key };
}

async function readMediaRecord(id) {
  const db = await openTestDb();
  try {
    return await new Promise((resolve, reject) => {
      const request = db.transaction('pending').objectStore('pending').get(id);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  } finally {
    db.close();
  }
}

async function writeMediaRecord(record) {
  const db = await openTestDb();
  try {
    await new Promise((resolve, reject) => {
      const transaction = db.transaction('pending', 'readwrite');
      transaction.objectStore('pending').put(record);
      transaction.oncomplete = resolve;
      transaction.onerror = () => reject(transaction.error);
    });
  } finally {
    db.close();
  }
}

test('queued media is encrypted, account-scoped, and decrypts only with its offline key', async () => {
  const { owner, key } = await setup();
  const file = new Blob(['private respondent media'], { type: 'text/plain' });
  file.name = 'respondent-private.txt';

  const id = await queueMedia(file, owner, key);
  const raw = await readMediaRecord(id);

  assert.equal(raw.encrypted, true);
  assert.equal(raw.owner, owner);
  assert.equal(raw.metadata.includes(file.name), false);
  assert.equal(new TextDecoder().decode(raw.ciphertext).includes('private respondent media'), false);

  const [media] = await getQueuedMedia(owner, key);
  assert.equal(await media.blob.text(), 'private respondent media');
  assert.equal(media.name, file.name);
  assert.deepEqual(await getQueuedMedia('another-owner', key), []);

  const { key: wrongKey } = await unlockOfflineEncryption(
    new MemoryStorage(),
    'another-owner',
    'another long offline media passphrase',
  );
  await assert.rejects(getQueuedMedia(owner, wrongKey), /check the offline passphrase/);

  await markQueuedMediaUploaded(id, { id: 'asset-1' }, owner, key);
  const [updated] = await getQueuedMedia(owner, key);
  assert.deepEqual(updated.uploaded_asset, { id: 'asset-1' });
  assert.equal((await readMediaRecord(id)).metadata.includes('asset-1'), false);
});

test('owned plaintext media migrates while ownerless legacy media stays untouched and is detected', async () => {
  const { owner, key } = await setup();
  const legacy = {
    id: 'owned-legacy',
    owner,
    name: 'legacy-photo.jpg',
    type: 'image/jpeg',
    size: 12,
    createdAt: 123,
    uploaded_asset: null,
    blob: new Blob(['legacy private bytes'], { type: 'image/jpeg' }),
  };
  const ownerless = {
    id: 'ownerless-legacy',
    name: 'unknown-owner.jpg',
    type: 'image/jpeg',
    blob: new Blob(['unowned legacy bytes'], { type: 'image/jpeg' }),
  };
  await writeMediaRecord(legacy);
  await writeMediaRecord(ownerless);

  await migrateQueuedMedia(owner, key, true);

  const migrated = await readMediaRecord(legacy.id);
  const retained = await readMediaRecord(ownerless.id);
  assert.equal(migrated.encrypted, true);
  assert.equal('blob' in migrated, false);
  assert.equal((await getQueuedMedia(owner, key)).find(item => item.id === legacy.id).name, legacy.name);
  assert.equal(retained.blob instanceof Blob, true);
  assert.equal(await retained.blob.text(), 'unowned legacy bytes');
  assert.equal(await hasUnownedLegacyMedia(), true);
});
