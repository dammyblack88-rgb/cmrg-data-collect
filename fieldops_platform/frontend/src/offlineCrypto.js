const METADATA_VERSION = 1;
const DEFAULT_ITERATIONS = 310_000;

function metadataKey(scope) {
  if (!scope) throw new Error('Offline encryption scope is required');
  return `cmrg:offline-key:v${METADATA_VERSION}:${encodeURIComponent(scope)}`;
}

function bytesToBase64(bytes) {
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary);
}

function base64ToBytes(value) {
  const binary = atob(value);
  return Uint8Array.from(binary, character => character.charCodeAt(0));
}

function decodeMetadata(storage, key) {
  const raw = storage.getItem(key);
  if (raw === null) return null;
  let value;
  try {
    value = JSON.parse(raw);
  } catch {
    throw new Error('Offline encryption settings are unreadable');
  }
  if (
    value?.version !== METADATA_VERSION
    || typeof value.salt !== 'string'
    || !Number.isInteger(value.iterations)
    || value.iterations < 100_000
    || typeof value.migrationComplete !== 'boolean'
  ) {
    throw new Error('Offline encryption settings have an invalid format');
  }
  return value;
}

async function deriveKey(passphrase, salt, iterations) {
  if (!globalThis.crypto?.subtle) {
    throw new Error('This browser does not support secure offline encryption');
  }
  const material = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(passphrase),
    'PBKDF2',
    false,
    ['deriveKey'],
  );
  return crypto.subtle.deriveKey(
    { name: 'PBKDF2', hash: 'SHA-256', salt, iterations },
    material,
    { name: 'AES-GCM', length: 256 },
    false,
    ['encrypt', 'decrypt'],
  );
}

export async function unlockOfflineEncryption(storage, scope, passphrase) {
  if (typeof passphrase !== 'string' || passphrase.length < 12) {
    throw new Error('Use an offline passphrase of at least 12 characters');
  }
  const keyName = metadataKey(scope);
  let metadata = decodeMetadata(storage, keyName);
  if (metadata === null) {
    metadata = {
      version: METADATA_VERSION,
      salt: bytesToBase64(crypto.getRandomValues(new Uint8Array(16))),
      iterations: DEFAULT_ITERATIONS,
      migrationComplete: false,
    };
    storage.setItem(keyName, JSON.stringify(metadata));
  }
  const key = await deriveKey(
    passphrase,
    base64ToBytes(metadata.salt),
    metadata.iterations,
  );
  return { key, needsMigration: !metadata.migrationComplete };
}

export function hasOfflineEncryption(storage, scope) {
  return decodeMetadata(storage, metadataKey(scope)) !== null;
}

export function completeOfflineMigration(storage, scope) {
  const keyName = metadataKey(scope);
  const metadata = decodeMetadata(storage, keyName);
  if (!metadata) throw new Error('Offline encryption has not been initialized');
  storage.setItem(keyName, JSON.stringify({ ...metadata, migrationComplete: true }));
}

export async function encryptOfflineJson(value, key) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const plaintext = new TextEncoder().encode(JSON.stringify(value));
  const ciphertext = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, plaintext);
  return JSON.stringify({
    version: METADATA_VERSION,
    iv: bytesToBase64(iv),
    ciphertext: bytesToBase64(new Uint8Array(ciphertext)),
  });
}

export async function encryptOfflineBytes(value, key) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const ciphertext = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, value);
  return { iv: bytesToBase64(iv), ciphertext: new Uint8Array(ciphertext) };
}

export async function decryptOfflineJson(envelope, key, storageKey = 'offline data') {
  try {
    const plaintext = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv: base64ToBytes(envelope.iv) },
      key,
      base64ToBytes(envelope.ciphertext),
    );
    return JSON.parse(new TextDecoder().decode(plaintext));
  } catch {
    throw new Error(`Could not decrypt saved offline data (${storageKey}); check the offline passphrase`);
  }
}

export async function decryptOfflineBytes(value, key) {
  try {
    return await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv: base64ToBytes(value.iv) },
      key,
      value.ciphertext,
    );
  } catch {
    throw new Error('Could not decrypt queued media; check the offline passphrase');
  }
}

export async function readOfflineJson(storage, storageKey, key, fallback, allowLegacy) {
  const raw = storage.getItem(storageKey);
  if (raw === null) return fallback;
  let envelope;
  try {
    envelope = JSON.parse(raw);
  } catch {
    throw new Error(`Saved offline data is unreadable (${storageKey})`);
  }
  if (envelope?.version === METADATA_VERSION && typeof envelope.iv === 'string' && typeof envelope.ciphertext === 'string') {
    return decryptOfflineJson(envelope, key, storageKey);
  }
  if (!allowLegacy) {
    throw new Error(`Saved offline data is not encrypted (${storageKey})`);
  }
  storage.setItem(storageKey, await encryptOfflineJson(envelope, key));
  return envelope;
}

export async function writeOfflineJson(storage, storageKey, value, key) {
  storage.setItem(storageKey, await encryptOfflineJson(value, key));
}
