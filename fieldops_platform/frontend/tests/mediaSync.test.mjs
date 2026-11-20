import test from 'node:test';
import assert from 'node:assert/strict';
import { cleanupInterviewMedia, getOfflineMediaIds, uploadQueuedMedia } from '../src/mediaSync.js';

test('media uploads retry transient failures and persist the successful receipt before continuing', async () => {
  const saved = [];
  const calls = [];
  const assets = await uploadQueuedMedia(
    [{ id: 'media-a', blob: {} }, { id: 'media-b', uploaded_asset: { id: 8 } }],
    {
      upload: async item => {
        calls.push(item.id);
        if (calls.length === 1) throw Error('connection reset');
        return { id: 7 };
      },
      saveUploaded: async (id, asset) => saved.push([id, asset.id]),
      wait: async () => {},
    },
  );

  assert.deepEqual(calls, ['media-a', 'media-a']);
  assert.deepEqual(saved, [['media-a', 7]]);
  assert.deepEqual(assets, { 'media-a': { id: 7 }, 'media-b': { id: 8 } });
});

test('media uploads do not retry permanent client errors', async () => {
  let calls = 0;
  await assert.rejects(
    uploadQueuedMedia([{ id: 'media-a' }], {
      upload: async () => {
        calls += 1;
        throw Object.assign(Error('unsupported media'), { status: 415 });
      },
      saveUploaded: async () => {},
      wait: async () => {},
    }),
    /unsupported media/,
  );
  assert.equal(calls, 1);
});

test('media uploads stop after three transient failures', async () => {
  let calls = 0;
  await assert.rejects(
    uploadQueuedMedia([{ id: 'media-a' }], {
      upload: async () => {
        calls += 1;
        throw Object.assign(Error('server unavailable'), { status: 503 });
      },
      saveUploaded: async () => {},
      wait: async () => {},
    }),
    /server unavailable/,
  );
  assert.equal(calls, 3);
});

test('accepted interview media cleanup can resume after a partial cleanup failure', async () => {
  const queued = new Set(['photo-a', 'photo-b']);
  let failSecondRemoval = true;
  const deps = {
    getQueuedMedia: async () => [...queued].map(id => ({ id })),
    removeQueuedMedia: async id => {
      if (id === 'photo-b' && failSecondRemoval) {
        failSecondRemoval = false;
        throw Error('storage temporarily unavailable');
      }
      queued.delete(id);
    },
  };
  const answers = { photo: { offline_media_id: 'photo-a' }, repeat: [{ photo: { offline_media_id: 'photo-b' } }] };

  assert.deepEqual([...getOfflineMediaIds(answers)].sort(), ['photo-a', 'photo-b']);
  await assert.rejects(cleanupInterviewMedia(answers, deps), /storage temporarily unavailable/);
  await cleanupInterviewMedia(answers, deps);
  assert.deepEqual([...queued], []);
});
