import test from 'node:test';
import assert from 'node:assert/strict';
import { detectInstallPlatform } from '../src/installPlatform.mjs';

test('detects Android browsers before desktop fallback', () => {
  assert.equal(detectInstallPlatform({
    userAgent: 'Mozilla/5.0 (Linux; Android 14) Chrome/125.0 Mobile',
  }), 'android');
});

test('detects iOS devices and touch-enabled iPadOS desktop user agents', () => {
  assert.equal(detectInstallPlatform({
    userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)',
  }), 'ios');
  assert.equal(detectInstallPlatform({
    userAgent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15)',
    platform: 'MacIntel',
    maxTouchPoints: 5,
  }), 'ios');
});

test('distinguishes Windows from other desktop browsers', () => {
  assert.equal(detectInstallPlatform({
    userAgent: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
  }), 'windows');
  assert.equal(detectInstallPlatform({
    userAgent: 'Mozilla/5.0 (X11; Linux x86_64)',
  }), 'desktop');
});
