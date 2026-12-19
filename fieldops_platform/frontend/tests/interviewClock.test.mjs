import test from 'node:test';
import assert from 'node:assert/strict';
import { activeDurationSeconds } from '../src/interviewClock.js';

test('active interview time excludes hidden periods and carries saved time across recovery', () => {
  assert.equal(activeDurationSeconds(59000, 100000, 103000, true), 62);
  assert.equal(activeDurationSeconds(59000, 100000, 900000, false), 59);
  assert.equal(activeDurationSeconds(59000, 200000, 100000, true), 59);
});
