import {
  decryptOfflineBytes,
  decryptOfflineJson,
  encryptOfflineBytes,
  encryptOfflineJson,
} from './offlineCrypto.js';

const DB = 'cmrg-field-media-v1';
const STORE = 'pending';

function openDb() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB, 2);
    request.onupgradeneeded = () => {
      const store = request.result.objectStoreNames.contains(STORE)
        ? request.transaction.objectStore(STORE)
        : request.result.createObjectStore(STORE, { keyPath: 'id' });
      if (!store.indexNames.contains('owner')) {
        store.createIndex('owner', 'owner', { unique: false });
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

function readOwnedMedia(db, owner) {
  return new Promise((resolve, reject) => {
    const request = db.transaction(STORE).objectStore(STORE).index('owner').getAll(owner);
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

function readAllMedia(db) {
  return new Promise((resolve, reject) => {
    const request = db.transaction(STORE).objectStore(STORE).getAll();
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

function readMedia(db, id) {
  return new Promise((resolve, reject) => {
    const request = db.transaction(STORE).objectStore(STORE).get(id);
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

function writeMedia(db, item) {
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(STORE, 'readwrite');
    transaction.objectStore(STORE).put(item);
    transaction.oncomplete = resolve;
    transaction.onerror = () => reject(transaction.error);
    transaction.onabort = () => reject(transaction.error || new Error('Offline media update was aborted'));
  });
}

function requireOwner(owner) {
  if (!owner) throw new Error('Authenticated storage owner is required for offline media');
}

function requireKey(key) {
  if (!key) throw new Error('Unlock offline storage before accessing media');
}

async function encryptMediaBlob(blob, key, metadata) {
  const encrypted = await encryptOfflineBytes(await blob.arrayBuffer(), key);
  return {
    encrypted: true,
    iv: encrypted.iv,
    ciphertext: encrypted.ciphertext.buffer,
    metadata: await encryptOfflineJson(metadata, key),
  };
}

async function decryptMediaBlob(item, key) {
  const plaintext = await decryptOfflineBytes(item, key);
  const metadata = await decryptOfflineJson(
    JSON.parse(item.metadata),
    key,
    'queued media metadata',
  );
  return { ...metadata, blob: new Blob([plaintext], { type: metadata.type || 'application/octet-stream' }) };
}

export async function queueMedia(file, owner, key) {
  requireOwner(owner);
  requireKey(key);
  const encrypted = await encryptMediaBlob(file, key, {
    name: file.name,
    type: file.type,
    size: file.size,
    createdAt: Date.now(),
    uploaded_asset: null,
  });
  const item = {
    id: crypto.randomUUID(),
    owner,
    ...encrypted,
  };
  const db = await openDb();
  try {
    await writeMedia(db, item);
  } finally {
    db.close();
  }
  return item.id;
}

export async function migrateQueuedMedia(owner, key, allowLegacy) {
  requireOwner(owner);
  requireKey(key);
  const db = await openDb();
  try {
    const rows = await readOwnedMedia(db, owner);
    for (const item of rows) {
      if (item.encrypted === true) {
        await decryptOfflineJson(
          JSON.parse(item.metadata),
          key,
          'queued media metadata',
        );
        continue;
      }
      if (!allowLegacy || !(item.blob instanceof Blob)) {
        throw new Error('Saved offline media is not encrypted or has an invalid format');
      }
      const encrypted = await encryptMediaBlob(item.blob, key, {
        name: item.name,
        type: item.type,
        size: item.size,
        createdAt: item.createdAt,
        uploaded_asset: item.uploaded_asset ?? null,
      });
      await writeMedia(db, { id: item.id, owner: item.owner, ...encrypted });
    }
  } finally {
    db.close();
  }
}

export async function hasUnownedLegacyMedia() {
  const db = await openDb();
  try {
    const rows = await readAllMedia(db);
    return rows.some(item => !item.owner && item.encrypted !== true);
  } finally {
    db.close();
  }
}

export async function getQueuedMedia(owner, key) {
  requireOwner(owner);
  requireKey(key);
  const db = await openDb();
  try {
    const rows = await readOwnedMedia(db, owner);
    return await Promise.all(rows.map(async item => {
      if (item.encrypted !== true) {
        throw new Error('Saved offline media must be migrated before it can be read');
      }
      return {
        id: item.id,
        owner: item.owner,
        encrypted: true,
        ...await decryptMediaBlob(item, key),
      };
    }));
  } finally {
    db.close();
  }
}

export async function removeQueuedMedia(id, owner) {
  requireOwner(owner);
  const db = await openDb();
  try {
    await new Promise((resolve, reject) => {
      const transaction = db.transaction(STORE, 'readwrite');
      const store = transaction.objectStore(STORE);
      const request = store.get(id);
      request.onsuccess = () => {
        if (request.result?.owner === owner) store.delete(id);
      };
      request.onerror = () => reject(request.error);
      transaction.oncomplete = resolve;
      transaction.onerror = () => reject(transaction.error);
      transaction.onabort = () => reject(transaction.error || new Error('Offline media removal was aborted'));
    });
  } finally {
    db.close();
  }
}

export async function markQueuedMediaUploaded(id, asset, owner, key) {
  requireOwner(owner);
  requireKey(key);
  const db = await openDb();
  try {
    const item = await readMedia(db, id);
    if (item?.owner !== owner) return;
    const metadata = await decryptOfflineJson(
      JSON.parse(item.metadata),
      key,
      'queued media metadata',
    );
    metadata.uploaded_asset = asset;
    item.metadata = await encryptOfflineJson(metadata, key);
    await writeMedia(db, item);
  } finally {
    db.close();
  }
}

export async function clearQueuedMedia(owner) {
  requireOwner(owner);
  const db = await openDb();
  try {
    await new Promise((resolve, reject) => {
      const transaction = db.transaction(STORE, 'readwrite');
      const store = transaction.objectStore(STORE);
      const request = store.index('owner').openKeyCursor(IDBKeyRange.only(owner));
      request.onsuccess = () => {
        const cursor = request.result;
        if (cursor) {
          store.delete(cursor.primaryKey);
          cursor.continue();
        }
      };
      request.onerror = () => reject(request.error);
      transaction.oncomplete = resolve;
      transaction.onerror = () => reject(transaction.error);
      transaction.onabort = () => reject(transaction.error || new Error('Offline media clearing was aborted'));
    });
  } finally {
    db.close();
  }
}
