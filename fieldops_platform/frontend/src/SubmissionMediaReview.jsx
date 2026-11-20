import React, { useEffect, useRef, useState } from 'react';
import './SubmissionMediaReview.css';

const API = import.meta.env.VITE_API_URL ?? '';
const token = () => localStorage.getItem('field_token') || sessionStorage.getItem('field_token');

async function request(path) {
  const response = await fetch(API + path, {
    credentials: 'include',
    headers: token() ? { Authorization: `Bearer ${token()}` } : {},
  });
  if (!response.ok) {
    let message = 'Request failed';
    try {
      const body = await response.json();
      if (typeof body.detail === 'string') message = body.detail;
    } catch {}
    throw new Error(message);
  }
  return response;
}

function releaseUrls(urls) {
  Object.values(urls).forEach(url => URL.revokeObjectURL(url));
}

export default function SubmissionMediaReview({ submissionId }) {
  const [open, setOpen] = useState(false);
  const [media, setMedia] = useState([]);
  const [previews, setPreviews] = useState({});
  const [loading, setLoading] = useState(false);
  const [loadingPreview, setLoadingPreview] = useState({});
  const [error, setError] = useState('');
  const previewsRef = useRef(previews);
  previewsRef.current = previews;

  useEffect(() => () => releaseUrls(previewsRef.current), []);

  const clearPreviews = () => {
    releaseUrls(previewsRef.current);
    previewsRef.current = {};
    setPreviews({});
  };

  const loadMedia = async () => {
    setLoading(true);
    setError('');
    clearPreviews();
    try {
      const response = await request(`/api/submissions/${submissionId}/media`);
      setMedia(await response.json());
    } catch (requestError) {
      setError(requestError.message);
    } finally {
      setLoading(false);
    }
  };

  const loadPreview = async item => {
    setLoadingPreview(old => ({ ...old, [item.id]: true }));
    setError('');
    try {
      const response = await request(`/api/media/${item.id}`);
      const url = URL.createObjectURL(await response.blob());
      setPreviews(old => {
        if (old[item.id]) URL.revokeObjectURL(old[item.id]);
        const next = { ...old, [item.id]: url };
        previewsRef.current = next;
        return next;
      });
    } catch (requestError) {
      setError(requestError.message);
    } finally {
      setLoadingPreview(old => ({ ...old, [item.id]: false }));
    }
  };

  const close = () => {
    clearPreviews();
    setOpen(false);
  };

  return (
    <section className="submission-media-review">
      <button
        className="secondary"
        type="button"
        aria-expanded={open}
        onClick={() => {
          if (open) close();
          else {
            setOpen(true);
            loadMedia();
          }
        }}
      >
        {open ? 'Hide attachments' : 'Review attachments'}
      </button>
      {open && (
        <div>
          <div className="section-head">
            <h4>Interview media</h4>
            <button className="text-btn" type="button" onClick={loadMedia} disabled={loading}>
              {loading ? 'Loading…' : 'Refresh'}
            </button>
          </div>
          {error && <p className="error" role="alert">{error}</p>}
          {media.length === 0 && !loading && !error && <p className="muted">No media is attached to this submission.</p>}
          {media.map(item => (
            <article className="form-row" key={item.id}>
              <div>
                <b>{item.name}</b>
                <small>{item.content_type} · {(item.size_bytes / 1024 / 1024).toFixed(2)} MB · SHA-256 {item.sha256}</small>
                {!item.available && <small className="error">Stored media file is unavailable.</small>}
                {previews[item.id] && item.content_type.startsWith('image/') && (
                  <img className="media-review-image" src={previews[item.id]} alt={`Attachment ${item.name}`} />
                )}
                {previews[item.id] && item.content_type.startsWith('audio/') && (
                  <audio controls preload="metadata" src={previews[item.id]} />
                )}
                {previews[item.id] && item.content_type.startsWith('video/') && (
                  <video controls preload="metadata" src={previews[item.id]} />
                )}
                {previews[item.id] && !/^(image|audio|video)\//.test(item.content_type) && (
                  <a href={previews[item.id]} download={item.name}>Download attachment</a>
                )}
              </div>
              {item.available && !previews[item.id] && (
                <button
                  className="secondary"
                  type="button"
                  disabled={loadingPreview[item.id]}
                  onClick={() => loadPreview(item)}
                >
                  {loadingPreview[item.id] ? 'Loading…' : 'Load media'}
                </button>
              )}
            </article>
          ))}
        </div>
      )}
    </section>
  );
}
