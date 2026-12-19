import assert from 'node:assert/strict';
import test from 'node:test';
import {
  canApproveBatch, canExportBatch, canSeePayoutsTab, explainExportError,
  formatNaira, itemActions, missingBankNames,
} from '../src/payoutsLogic.js';

const batch = (status, created_by = 1) => ({ status, created_by });

test('only a different administrator is offered approval', () => {
  assert.equal(canApproveBatch(batch('pending_approval', 1), { id: 2, role: 'org_admin' }), true);
  assert.equal(canApproveBatch(batch('pending_approval', 1), { id: 1, role: 'org_admin' }), false);
  assert.equal(canApproveBatch(batch('pending_approval', 1), { id: 2, role: 'finance' }), false);
  assert.equal(canApproveBatch(batch('approved', 1), { id: 2, role: 'org_admin' }), false);
  assert.equal(canApproveBatch(null, { id: 2, role: 'org_admin' }), false);
});

test('item actions follow the state machine and paid is immutable', () => {
  assert.deepEqual(itemActions({ status: 'unpaid' }, batch('pending_approval')), ['hold']);
  assert.deepEqual(itemActions({ status: 'unpaid' }, batch('approved')), ['hold', 'mark-paid']);
  assert.deepEqual(itemActions({ status: 'held' }, batch('approved')), ['release']);
  assert.deepEqual(itemActions({ status: 'paid' }, batch('completed')), []);
});

test('export only for approved batches with unpaid items', () => {
  assert.equal(canExportBatch(batch('approved'), [{ status: 'unpaid' }]), true);
  assert.equal(canExportBatch(batch('approved'), [{ status: 'paid' }]), false);
  assert.equal(canExportBatch(batch('pending_approval'), [{ status: 'unpaid' }]), false);
});

test('missing bank details are listed once per enumerator, unpaid items only', () => {
  const items = [
    { status: 'unpaid', has_bank_details: false, enumerator_id: 5, enumerator_name: 'Ada' },
    { status: 'unpaid', has_bank_details: false, enumerator_id: 5, enumerator_name: 'Ada' },
    { status: 'held', has_bank_details: false, enumerator_id: 6, enumerator_name: 'Bayo' },
    { status: 'unpaid', has_bank_details: true, enumerator_id: 7, enumerator_name: 'Chi' },
  ];
  assert.deepEqual(missingBankNames(items), ['Ada']);
});

test('naira formatting and tab visibility', () => {
  assert.equal(formatNaira(4500), '₦4,500');
  assert.equal(formatNaira('abc'), '₦0');
  assert.equal(canSeePayoutsTab('finance'), true);
  assert.equal(canSeePayoutsTab('research_manager'), true);
  assert.equal(canSeePayoutsTab('enumerator'), false);
  assert.equal(canSeePayoutsTab('supervisor'), false);
});

test('export errors surface the server message and ids', () => {
  assert.equal(explainExportError({ detail: 'Nope' }, 409), 'Nope');
  assert.match(explainExportError({ detail: { message: 'Bank details are missing', enumerator_ids: [3, 4] } }, 409), /3, 4/);
  assert.equal(explainExportError({}, 500), 'Export failed (500)');
});
