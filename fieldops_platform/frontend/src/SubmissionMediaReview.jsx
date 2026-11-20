import React, { useEffect, useRef, useState } from 'react';
import './SubmissionMediaReview.css';

const API = import.meta.env.VITE_API_URL ?? '';
const token = () => localStorage.getItem('field_token') || sessionStorage.getItem('field_token');

async function request(path, options = {}) {
  const response = await fetch(API + path, {
    ...options,
    credentials: 'include',
    headers: {
      ...(token() ? { Authorization: `Bearer ${token()}` } : {}),
      ...(options.headers || {}),
    },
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

export default function SubmissionMediaReview({
  submissionId,
  onTranscriptQualityChange = () => {},
}) {
  const [open, setOpen] = useState(false);
  const [media, setMedia] = useState([]);
  const [previews, setPreviews] = useState({});
  const [loading, setLoading] = useState(false);
  const [loadingPreview, setLoadingPreview] = useState({});
  const [transcribing, setTranscribing] = useState({});
  const [copiedTranscript, setCopiedTranscript] = useState({});
  const [error, setError] = useState('');
  const previewsRef = useRef(previews);
  previewsRef.current = previews;

  useEffect(() => () => releaseUrls(previewsRef.current), []);
  useEffect(() => {
    if (!open) return;
    onTranscriptQualityChange(submissionId, media.some(item => (
      item.content_type.startsWith('audio/')
      && item.transcript?.quality_status === 'review'
    )));
  }, [media, onTranscriptQualityChange, open, submissionId]);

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
      const items = await response.json();
      setMedia(items);
    } catch (requestError) {
      setError(requestError.message);
    } finally {
      setLoading(false);
    }
  };

  const transcribeAudio = async item => {
    setTranscribing(old => ({ ...old, [item.id]: true }));
    setError('');
    try {
      const response = await request(`/api/media/${item.id}/transcribe`, {
        method: 'POST',
      });
      const transcript = await response.json();
      setMedia(current => current.map(mediaItem => (
        mediaItem.id === item.id ? { ...mediaItem, transcript } : mediaItem
      )));
    } catch (requestError) {
      setError(requestError.message);
    } finally {
      setTranscribing(old => ({ ...old, [item.id]: false }));
    }
  };

  const copyTranscript = async item => {
    try {
      await navigator.clipboard.writeText(item.transcript.text);
      setCopiedTranscript(old => ({ ...old, [item.id]: true }));
      window.setTimeout(
        () => setCopiedTranscript(old => ({ ...old, [item.id]: false })),
        1800,
      );
    } catch {
      setError('Could not copy the transcript. Check browser clipboard permissions.');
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
                {item.content_type.startsWith('audio/') && (
                  <section className="media-transcript" aria-label="Audio transcript">
                    <h5>Auto-generated transcript</h5>
                    {item.transcript?.text ? (
                      <p className="media-transcript-text">{item.transcript.text}</p>
                    ) : (
                      <p className="muted">No transcript has been generated yet.</p>
                    )}
                    {item.transcript && (
                      <small className="muted">
                        {item.transcript.language || 'Language not detected'} ·{' '}
                        {Math.round(item.transcript.confidence_score * 100)}% heuristic confidence
                        {' · '}{item.transcript.model_name}
                      </small>
                    )}
                    {item.transcript?.quality_status === 'review' && (
                      <p className="media-transcript-warning" role="status">
                        Audio QC review: {item.transcript.quality_warning}
                      </p>
                    )}
                    <div className="media-transcript-actions">
                      <button
                        className="secondary"
                        type="button"
                        disabled={!item.available || transcribing[item.id]}
                        onClick={() => transcribeAudio(item)}
                      >
                        {transcribing[item.id]
                          ? 'Transcribing locally…'
                          : item.transcript ? 'Re-Transcribe Audio' : 'Transcribe Audio'}
                      </button>
                      {item.transcript?.text && (
                        <button
                          className="text-btn"
                          type="button"
                          onClick={() => copyTranscript(item)}
                        >
                          {copiedTranscript[item.id] ? 'Copied' : 'Copy Transcript'}
                        </button>
                      )}
                    </div>
                  </section>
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
