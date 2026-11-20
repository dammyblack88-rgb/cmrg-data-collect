function isRetryable(error) {
  return !Number.isInteger(error?.status)
    || error.status === 408
    || error.status === 429
    || error.status >= 500;
}

export async function uploadQueuedMedia(items, { upload, saveUploaded, wait }) {
  const uploaded = {};
  for (const item of items) {
    if (item.uploaded_asset) {
      uploaded[item.id] = item.uploaded_asset;
      continue;
    }

    for (let attempt = 0; ; attempt += 1) {
      try {
        const asset = await upload(item);
        await saveUploaded(item.id, asset);
        uploaded[item.id] = asset;
        break;
      } catch (error) {
        if (!isRetryable(error) || attempt >= 2) throw error;
        await wait(500 * (2 ** attempt));
      }
    }
  }
  return uploaded;
}

export function getOfflineMediaIds(value) {
  const ids = new Set();
  const collect = item => {
    if (Array.isArray(item)) {
      item.forEach(collect);
    } else if (item && typeof item === 'object') {
      if (typeof item.offline_media_id === 'string') ids.add(item.offline_media_id);
      Object.values(item).forEach(collect);
    }
  };
  collect(value);
  return ids;
}

export async function cleanupInterviewMedia(answers, { getQueuedMedia, removeQueuedMedia }) {
  const referenced = getOfflineMediaIds(answers);
  const queued = await getQueuedMedia();
  for (const item of queued) {
    if (referenced.has(item.id)) await removeQueuedMedia(item.id);
  }
}
