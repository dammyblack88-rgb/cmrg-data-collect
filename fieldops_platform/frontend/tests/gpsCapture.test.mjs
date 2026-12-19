import test from 'node:test';
import assert from 'node:assert/strict';
import { captureGpsPosition } from '../src/gpsCapture.js';

test('GPS capture requests a fresh high-accuracy fix and preserves its evidence', async () => {
  let options;
  const capturedAt = Date.UTC(2026, 0, 1);
  const result = await captureGpsPosition({
    getCurrentPosition(success, _failure, requestedOptions) {
      options = requestedOptions;
      success({
        coords: { latitude: 6.5244, longitude: 3.3792, accuracy: 8.5 },
        timestamp: capturedAt,
      });
    },
  });

  assert.deepEqual(options, { enableHighAccuracy: true, maximumAge: 0, timeout: 15000 });
  assert.deepEqual(result, {
    latitude: 6.5244,
    longitude: 3.3792,
    accuracy: 8.5,
    captured_at: new Date(capturedAt).toISOString(),
  });
});

test('GPS capture rejects unsupported devices and invalid coordinates', async () => {
  await assert.rejects(captureGpsPosition(null), /does not support GPS capture/);
  await assert.rejects(
    captureGpsPosition({
      getCurrentPosition(success) {
        success({ coords: { latitude: 200, longitude: 3, accuracy: 5 }, timestamp: Date.now() });
      },
    }),
    /invalid GPS coordinates/,
  );
});

test('GPS capture propagates device permission and signal errors', async () => {
  const denied = Object.assign(new Error('denied'), { code: 1 });
  await assert.rejects(
    captureGpsPosition({
      getCurrentPosition(_success, failure) { failure(denied); },
    }),
    error => error === denied,
  );
});
