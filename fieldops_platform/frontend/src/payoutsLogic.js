// Pure helpers for the payouts screen. The server enforces every rule below;
// these only decide what to show so people are not offered actions that will fail.

export const FINANCE_ROLES = ['finance', 'org_admin', 'platform_admin', 'super_admin'];
export const SETUP_ROLES = ['research_manager', 'org_admin', 'platform_admin', 'super_admin'];
export const APPROVER_ROLES = ['org_admin', 'platform_admin', 'super_admin'];

export const canSeePayoutsTab = role => FINANCE_ROLES.includes(role) || SETUP_ROLES.includes(role);
export const canRunFinance = role => FINANCE_ROLES.includes(role);
export const canSetupStudies = role => SETUP_ROLES.includes(role);

export function formatNaira(amount) {
  const value = Number(amount);
  if (!Number.isFinite(value)) return '₦0';
  return '₦' + Math.round(value).toLocaleString('en-NG');
}

export function batchStatusLabel(status) {
  return ({ pending_approval: 'Awaiting second approval', approved: 'Approved', completed: 'Completed' })[status] || status;
}

// A different administrator must approve; the creator never can.
export function canApproveBatch(batch, user) {
  return Boolean(batch && user)
    && batch.status === 'pending_approval'
    && APPROVER_ROLES.includes(user.role)
    && batch.created_by !== user.id;
}

export function itemActions(item, batch) {
  if (!item || !batch) return [];
  const approved = batch.status === 'approved' || batch.status === 'completed';
  if (item.status === 'unpaid') return approved ? ['hold', 'mark-paid'] : ['hold'];
  if (item.status === 'held') return ['release'];
  return []; // paid items are immutable
}

export function canExportBatch(batch, items) {
  return Boolean(batch) && batch.status === 'approved' && (items || []).some(item => item.status === 'unpaid');
}

export function missingBankNames(items) {
  const names = new Map();
  for (const item of items || []) {
    if (item.status === 'unpaid' && !item.has_bank_details) names.set(item.enumerator_id, item.enumerator_name);
  }
  return [...names.values()];
}

export function explainExportError(body, status) {
  const detail = body?.detail;
  if (typeof detail === 'string') return detail;
  if (detail?.message) {
    const ids = Array.isArray(detail.enumerator_ids) && detail.enumerator_ids.length
      ? ` (enumerator IDs: ${detail.enumerator_ids.join(', ')})` : '';
    return detail.message + ids;
  }
  return `Export failed (${status})`;
}
