import { readOfflineJson, writeOfflineJson } from './offlineCrypto.js';

const LEGACY_KEYS = ['field_drafts', 'field_finals', 'field_forms_cache'];

export function getOfflineAccountScope(user) {
  const organizationId = user?.organization?.id;
  const userId = user?.id;
  if (organizationId === undefined || organizationId === null || userId === undefined || userId === null) {
    throw new Error('An authenticated user and workspace are required for offline storage');
  }
  return `${organizationId}:${userId}`;
}

function storageKey(scope, kind) {
  if (!scope) throw new Error('Offline storage scope is required');
  return `cmrg:${kind}:${encodeURIComponent(scope)}`;
}

export async function readOfflineRecords(storage, scope, key, allowLegacy = false) {
  const storageName = storageKey(scope, 'records');
  const value = await readOfflineJson(storage, storageName, key, { drafts: [], finals: [] }, allowLegacy);
  if (!value || !Array.isArray(value.drafts) || !Array.isArray(value.finals)) {
    throw new Error('Saved offline records have an invalid format');
  }
  return value;
}

export async function writeOfflineRecords(storage, scope, drafts, finals, key) {
  await writeOfflineJson(storage, storageKey(scope, 'records'), { drafts, finals }, key);
}

export async function upsertOfflineDraft(storage, scope, draft, key, allowLegacy = false) {
  if (!draft || draft.formId === undefined || draft.formId === null) {
    throw new Error('A questionnaire is required to save an offline draft');
  }
  const current = await readOfflineRecords(storage, scope, key, allowLegacy);
  const drafts = current.drafts.filter(item => (
    item.formId !== draft.formId
    || (item.formVersionId ?? null) !== (draft.formVersionId ?? null)
  ));
  const updated = [...drafts, draft];
  await writeOfflineRecords(storage, scope, updated, current.finals, key);
  return { drafts: updated, finals: current.finals };
}

export async function readCachedForms(storage, scope, key, allowLegacy = false) {
  const value = await readOfflineJson(storage, storageKey(scope, 'forms'), key, [], allowLegacy);
  if (!Array.isArray(value)) throw new Error('Saved offline questionnaires have an invalid format');
  return value;
}

export async function writeCachedForms(storage, scope, forms, key) {
  await writeOfflineJson(storage, storageKey(scope, 'forms'), forms, key);
}

export function hasUnscopedLegacyData(storage) {
  return LEGACY_KEYS.some(key => storage.getItem(key) !== null);
}
