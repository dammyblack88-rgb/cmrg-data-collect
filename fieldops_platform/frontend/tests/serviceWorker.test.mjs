import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { runInNewContext } from 'node:vm';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const source = await readFile(join(dirname(fileURLToPath(import.meta.url)), '../public/sw.js'), 'utf8');

function loadServiceWorker() {
  const listeners = {};
  const self = {
    location: { origin: 'https://collect.example.test' },
    clients: { claim: () => Promise.resolve() },
    skipWaiting: () => Promise.resolve(),
    addEventListener: (name, callback) => { listeners[name] = callback; },
  };
  runInNewContext(source, {
    self,
    URL,
    Promise,
    fetch: async request => ({ ok: true, request, clone: () => ({}) }),
    caches: {
      open: async () => ({ addAll: async () => {}, put: async () => {} }),
      match: async () => null,
      keys: async () => [],
      delete: async () => true,
    },
  });
  return listeners;
}

test('service worker never intercepts or caches API GET requests, including promotional media', () => {
  const listeners = loadServiceWorker();
  const interceptedUrls = [];
  ['/api/forms', '/api/promotional-videos/welcome'].forEach(path => {
    listeners.fetch({
      request: {
        method: 'GET',
        url: `https://collect.example.test${path}`,
        mode: 'cors',
      },
      respondWith: () => { interceptedUrls.push(path); },
    });
  });
  assert.deepEqual(interceptedUrls, []);
});

test('service worker keeps offline app-shell navigation support', () => {
  const listeners = loadServiceWorker();
  let intercepted = false;
  listeners.fetch({
    request: {
      method: 'GET',
      url: 'https://collect.example.test/projects',
      mode: 'navigate',
    },
    respondWith: () => { intercepted = true; },
  });
  assert.equal(intercepted, true);
});
