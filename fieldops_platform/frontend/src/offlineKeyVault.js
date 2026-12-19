const DATABASE_NAME = 'cmrg-offline-key-vault';
const DATABASE_VERSION = 1;
const STORE_NAME = 'keys';
const KEY_VERSION = 1;
const PASSPHRASE_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

function assertSecureStorageAvailable() {
  if (!globalThis.crypto?.subtle || !globalThis.indexedDB) {
    throw new Error('Protected offline-key storage is unavailable in this browser');
  }
}

function assertCryptoAvailable() {
  if (!globalThis.crypto?.subtle) {
    throw new Error('Secure offline-key encryption is unavailable in this browser');
  }
}

function openDatabase() {
  assertSecureStorageAvailable();
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DATABASE_NAME, DATABASE_VERSION);
    request.onupgradeneeded = () => {
      if (!request.result.objectStoreNames.contains(STORE_NAME)) {
        request.result.createObjectStore(STORE_NAME, { keyPath: 'scope' });
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(
      request.error || new Error('Could not open protected offline-key storage'),
    );
    request.onblocked = () => reject(
      new Error('Protected offline-key storage is blocked by another browser tab'),
    );
  });
}

async function readRecord(scope) {
  const database = await openDatabase();
  try {
    return await new Promise((resolve, reject) => {
      const request = database.transaction(STORE_NAME, 'readonly')
        .objectStore(STORE_NAME)
        .get(scope);
      request.onsuccess = () => resolve(request.result || null);
      request.onerror = () => reject(
        request.error || new Error('Could not read the saved offline key'),
      );
    });
  } finally {
    database.close();
  }
}

async function addRecord(scope, record) {
  const database = await openDatabase();
  try {
    await new Promise((resolve, reject) => {
      const transaction = database.transaction(STORE_NAME, 'readwrite');
      transaction.objectStore(STORE_NAME).add({ ...record, scope });
      transaction.oncomplete = resolve;
      transaction.onabort = () => reject(
        transaction.error || new Error('Could not save the offline key'),
      );
    });
  } finally {
    database.close();
  }
}

export function createOfflinePassphrase() {
  assertCryptoAvailable();
  const bytes = crypto.getRandomValues(new Uint8Array(24));
  return Array.from(bytes, byte => PASSPHRASE_ALPHABET[byte & 63]).join('');
}

async function sealPassphrase(scope, passphrase) {
  const key = await crypto.subtle.generateKey(
    { name: 'AES-GCM', length: 256 },
    false,
    ['encrypt', 'decrypt'],
  );
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const ciphertext = await crypto.subtle.encrypt(
    { name: 'AES-GCM', iv, additionalData: new TextEncoder().encode(scope) },
    key,
    new TextEncoder().encode(passphrase),
  );
  return { version: KEY_VERSION, key, iv, ciphertext };
}

async function openPassphrase(scope, record) {
  if (
    record?.version !== KEY_VERSION
    || !record.key
    || record.key.extractable !== false
    || record.key.algorithm?.name !== 'AES-GCM'
    || !(record.iv instanceof Uint8Array)
    || !(record.ciphertext instanceof ArrayBuffer)
  ) {
    throw new Error('The saved offline key has an invalid protected-storage format');
  }
  try {
    const plaintext = await crypto.subtle.decrypt(
      {
        name: 'AES-GCM',
        iv: record.iv,
        additionalData: new TextEncoder().encode(scope),
      },
      record.key,
      record.ciphertext,
    );
    const passphrase = new TextDecoder().decode(plaintext);
    if (passphrase.length < 12) throw new Error('Invalid offline key length');
    return passphrase;
  } catch {
    throw new Error('The saved offline key could not be opened in this browser profile');
  }
}

export function createOfflinePassphraseVault(storage = { readRecord, addRecord }) {
  async function save(scope, passphrase) {
    if (!scope) throw new Error('Offline encryption scope is required');
    if (typeof passphrase !== 'string' || passphrase.length < 12) {
      throw new Error('Use an offline passphrase of at least 12 characters');
    }
    const existing = await storage.readRecord(scope);
    if (existing) {
      if (await openPassphrase(scope, existing) !== passphrase) {
        throw new Error('A different offline key is already saved for this account');
      }
      return;
    }
    const record = await sealPassphrase(scope, passphrase);
    try {
      await storage.addRecord(scope, record);
    } catch (error) {
      if (error?.name !== 'ConstraintError') throw error;
      const winner = await storage.readRecord(scope);
      if (!winner || await openPassphrase(scope, winner) !== passphrase) {
        throw new Error('A different offline key was saved for this account');
      }
    }
  }

  return {
    async read(scope) {
      if (!scope) throw new Error('Offline encryption scope is required');
      const record = await storage.readRecord(scope);
      return record ? openPassphrase(scope, record) : null;
    },
    async getOrCreate(scope) {
      if (!scope) throw new Error('Offline encryption scope is required');
      const existing = await storage.readRecord(scope);
      if (existing) return openPassphrase(scope, existing);
      const passphrase = createOfflinePassphrase();
      await save(scope, passphrase);
      return passphrase;
    },
    save,
  };
}

export const offlinePassphraseVault = createOfflinePassphraseVault();
