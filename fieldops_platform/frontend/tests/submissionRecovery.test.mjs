import test from 'node:test';
import assert from 'node:assert/strict';
import { clearGpsAnswers, needsManualCorrection } from '../src/submissionRecovery.js';

test('permanent client responses require correction while transient failures stay retryable', () => {
  assert.equal(needsManualCorrection(Object.assign(Error('invalid answer'), { status: 422 })), true);
  assert.equal(needsManualCorrection(Object.assign(Error('assignment changed'), { status: 409 })), true);
  assert.equal(needsManualCorrection(Object.assign(Error('sign in again'), { status: 401 })), false);
  assert.equal(needsManualCorrection(Object.assign(Error('request timeout'), { status: 408 })), false);
  assert.equal(needsManualCorrection(Object.assign(Error('rate limited'), { status: 429 })), false);
  assert.equal(needsManualCorrection(Object.assign(Error('server unavailable'), { status: 503 })), false);
  assert.equal(needsManualCorrection(Error('offline')), false);
});

test('correction copies clear stale GPS answers at top level and in repeat rows', () => {
  const schema = {
    fields: [{ name: 'visit_point', type: 'gps' }, { name: 'note', type: 'text' }],
    groups: [{
      name: 'visits',
      type: 'repeat',
      fields: [{ name: 'location', type: 'geopoint' }, { name: 'result', type: 'text' }],
      groups: [],
    }],
  };
  const source = {
    visit_point: { latitude: 6, longitude: 3 },
    note: 'keep this',
    visits: [{ location: '6,3', result: 'complete' }],
  };

  assert.deepEqual(clearGpsAnswers(schema, source), {
    note: 'keep this',
    visits: [{ result: 'complete' }],
  });
  assert.deepEqual(source.visits[0], { location: '6,3', result: 'complete' });
});
