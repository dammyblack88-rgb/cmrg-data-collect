import React, { useCallback, useEffect, useRef, useState } from 'react';
import './FieldMessenger.css';

const qcPresets = [
  'Audio recording is unclear/bad — please redo the interview.',
  'GPS location is outside the target zone — please re-verify on site.',
  'Missing required photo/evidence — please recapture and sync.',
];

function messageId() {
  return globalThis.crypto?.randomUUID?.() || `${Date.now()}-${Math.random().toString(36).slice(2)}`;
}

async function fileToBase64(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('Could not read the selected photo.'));
    reader.onload = () => {
      const encoded = String(reader.result || '').split(',')[1];
      if (!encoded) reject(new Error('The selected photo is empty.'));
      else resolve(encoded);
    };
    reader.readAsDataURL(file);
  });
}

function MessagePhoto({ message, apiBlob }) {
  const [url, setUrl] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    let active = true;
    let objectUrl = '';
    if (!message.photo_url) return undefined;
    apiBlob(message.photo_url)
      .then(blob => {
        if (!active) return;
        objectUrl = URL.createObjectURL(blob);
        setUrl(objectUrl);
      })
      .catch(() => {
        if (active) setError('Photo unavailable');
      });
    return () => {
      active = false;
      if (objectUrl) URL.revokeObjectURL(objectUrl);
    };
  }, [apiBlob, message.photo_url]);

  if (error) return <small className="messenger-photo-error">{error}</small>;
  if (!url) return <small className="messenger-photo-loading">Loading photo…</small>;
  return <img className="messenger-photo" src={url} alt="Attached field photo" />;
}

export default function FieldMessenger({
  api,
  apiBlob,
  projects = [],
  enumerators = [],
  initialEnumeratorId = null,
  initialProjectId = null,
  initialSubmission = null,
  onSubmissionReviewed = () => {},
  requestKey = 0,
  refreshKey = 0,
  onClose,
}) {
  const [threads, setThreads] = useState([]);
  const [activeThread, setActiveThread] = useState(null);
  const [messages, setMessages] = useState([]);
  const [projectId, setProjectId] = useState(initialProjectId ? String(initialProjectId) : '');
  const [draft, setDraft] = useState('');
  const [photo, setPhoto] = useState(null);
  const [gps, setGps] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [sending, setSending] = useState(false);
  const [qcThreadId, setQcThreadId] = useState(null);
  const fileInput = useRef(null);
  const activeThreadRef = useRef(activeThread);
  const handledDirectRequest = useRef(null);
  activeThreadRef.current = activeThread;

  const loadThreads = useCallback(async () => {
    try {
      const result = await api('/api/messenger/threads');
      setThreads(Array.isArray(result) ? result : []);
    } catch (loadError) {
      setError(`Could not load dispatch threads: ${loadError.message}`);
    }
  }, [api]);

  const openThread = useCallback(async thread => {
    setActiveThread(thread);
    setLoading(true);
    setError('');
    try {
      const result = await api(`/api/messenger/threads/${thread.id}/messages`);
      setMessages(Array.isArray(result) ? result : []);
      await api(`/api/messenger/threads/${thread.id}/read`, { method: 'POST' });
      setThreads(previous => previous.map(item => (
        item.id === thread.id ? { ...item, unread_count: 0 } : item
      )));
    } catch (loadError) {
      setError(`Could not load this conversation: ${loadError.message}`);
    } finally {
      setLoading(false);
    }
  }, [api]);

  const startDirect = useCallback(async enumeratorId => {
    if (!enumeratorId) return;
    setError('');
    try {
      const thread = await api('/api/messenger/direct', {
        method: 'POST',
        body: JSON.stringify({
          enumerator_id: enumeratorId,
          ...(projectId ? { project_id: Number(projectId) } : {}),
        }),
      });
      await loadThreads();
      await openThread(thread);
      setQcThreadId(
        initialSubmission && Number(enumeratorId) === Number(initialSubmission.enumeratorId)
          ? thread.id
          : null,
      );
    } catch (loadError) {
      setError(`Could not open field support chat: ${loadError.message}`);
    }
  }, [api, initialSubmission, loadThreads, openThread, projectId]);

  useEffect(() => {
    loadThreads();
  }, [loadThreads, refreshKey]);

  useEffect(() => {
    if (!initialEnumeratorId) return;
    const requestId = `${requestKey}:${initialEnumeratorId}`;
    if (handledDirectRequest.current === requestId) return;
    handledDirectRequest.current = requestId;
    void startDirect(initialEnumeratorId);
  }, [initialEnumeratorId, requestKey, startDirect]);

  useEffect(() => {
    const thread = activeThreadRef.current;
    if (!thread) return;
    api(`/api/messenger/threads/${thread.id}/messages`)
      .then(result => setMessages(Array.isArray(result) ? result : []))
      .catch(loadError => setError(`Could not refresh messages: ${loadError.message}`));
  }, [api, refreshKey]);

  const createBroadcast = async () => {
    if (!projectId) return;
    setError('');
    try {
      const thread = await api(`/api/messenger/projects/${projectId}/broadcast`, {
        method: 'POST',
      });
      await loadThreads();
      await openThread(thread);
    } catch (loadError) {
      setError(`Could not open the project dispatch channel: ${loadError.message}`);
    }
  };

  const attachGps = () => {
    if (!navigator.geolocation) {
      setError('Location is not available in this browser.');
      return;
    }
    setError('');
    navigator.geolocation.getCurrentPosition(
      position => setGps({
        latitude: position.coords.latitude,
        longitude: position.coords.longitude,
      }),
      locationError => setError(`Could not capture location: ${locationError.message}`),
      { enableHighAccuracy: true, timeout: 15000, maximumAge: 0 },
    );
  };

  const sendMessage = async ({
    text = draft.trim(),
    submissionId = null,
    reviewNote = null,
  } = {}) => {
    if (!activeThread || sending) return;
    setSending(true);
    setError('');
    let submissionFlagged = false;
    const includeComposerAttachments = reviewNote == null;
    try {
      if (submissionId && reviewNote) {
        await api(`/api/submissions/${submissionId}/review`, {
          method: 'POST',
          body: JSON.stringify({ status: 'needs_correction', note: reviewNote }),
        });
        submissionFlagged = true;
        await onSubmissionReviewed(submissionId, reviewNote);
      }
      const body = {
        client_id: messageId(),
        body: text,
        ...(submissionId ? { submission_id: submissionId } : {}),
        ...(includeComposerAttachments && gps
          ? { latitude: gps.latitude, longitude: gps.longitude }
          : {}),
      };
      if (includeComposerAttachments && photo) {
        body.photo_base64 = await fileToBase64(photo);
        body.photo_mime = photo.type;
      }
      const sent = await api(`/api/messenger/threads/${activeThread.id}/messages`, {
        method: 'POST',
        body: JSON.stringify(body),
      });
      setMessages(previous => [...previous.filter(item => item.client_id !== sent.client_id), sent]);
      if (includeComposerAttachments) {
        setDraft('');
        setPhoto(null);
        setGps(null);
        if (fileInput.current) fileInput.current.value = '';
      }
      await loadThreads();
    } catch (sendError) {
      setError(submissionFlagged
        ? `Submission #${submissionId} was flagged for correction, but its dispatch message failed: ${sendError.message}`
        : `Message was not sent: ${sendError.message}`);
    } finally {
      setSending(false);
    }
  };

  const send = event => {
    event.preventDefault();
    void sendMessage();
  };

  const sendQcPreset = text => {
    if (!initialSubmission || activeThread?.id !== qcThreadId) return;
    void sendMessage({
      text,
      submissionId: initialSubmission.id,
      reviewNote: text,
    });
  };

  return (
    <div className="messenger-backdrop" role="presentation" onMouseDown={event => {
      if (event.target === event.currentTarget) onClose();
    }}>
      <aside className="field-messenger" role="dialog" aria-modal="true" aria-labelledby="messenger-title">
        <header className="messenger-header">
          <div>
            <p className="messenger-kicker">FIELD OPERATIONS</p>
            <h2 id="messenger-title">Dispatch messenger</h2>
          </div>
          <button type="button" className="messenger-close" onClick={onClose} aria-label="Close messenger">×</button>
        </header>
        <div className="messenger-controls">
          <label>
            <span>Project</span>
            <select value={projectId} onChange={event => setProjectId(event.target.value)}>
              <option value="">Choose project</option>
              {projects.map(project => (
                <option key={project.project_id} value={project.project_id}>{project.project_name}</option>
              ))}
            </select>
          </label>
          <button type="button" className="messenger-secondary" disabled={!projectId} onClick={createBroadcast}>
            Open project channel
          </button>
          {initialEnumeratorId == null && enumerators.length > 0 && (
            <label>
              <span>Field support</span>
              <select value="" onChange={event => startDirect(Number(event.target.value))}>
                <option value="">Message an enumerator</option>
                {enumerators.map(person => (
                  <option key={person.user_id} value={person.user_id}>{person.name}</option>
                ))}
              </select>
            </label>
          )}
        </div>
        <div className="messenger-body">
          <nav className="messenger-thread-list" aria-label="Dispatch conversations">
            {threads.map(thread => (
              <button
                type="button"
                key={thread.id}
                className={`messenger-thread ${activeThread?.id === thread.id ? 'selected' : ''}`}
                onClick={() => openThread(thread)}
              >
                <strong>{thread.title}</strong>
                <small>{thread.kind === 'project_broadcast' ? 'Project channel' : 'Direct support'} · {thread.project_name}</small>
                <span>{thread.last_message?.body || (thread.last_message?.latitude != null ? 'GPS pin' : thread.last_message?.photo_url ? 'Photo' : 'No messages yet')}</span>
                {thread.unread_count > 0 && <b className="messenger-unread">{thread.unread_count}</b>}
              </button>
            ))}
            {threads.length === 0 && <p className="messenger-empty">No dispatch conversations yet.</p>}
          </nav>
          <section className="messenger-conversation" aria-label="Selected conversation">
            {activeThread ? (
              <>
                <div className="messenger-conversation-heading">
                  <strong>{activeThread.title}</strong>
                  <small>{activeThread.project_name}</small>
                </div>
                {initialSubmission && (
                  <div className="messenger-submission-context">
                    <strong>
                      QC target · Submission #{initialSubmission.id}
                      {initialSubmission.outletCode ? ` · ${initialSubmission.outletCode}` : ''}
                    </strong>
                    <small>{initialSubmission.formTitle || 'Interview'} · Flagging requests a correction.</small>
                  </div>
                )}
                {initialSubmission && activeThread.id === qcThreadId && (
                  <div className="messenger-qc-presets" aria-label="Quality control presets">
                    <strong>Flag &amp; send a redo instruction</strong>
                    {qcPresets.map(preset => (
                      <button
                        type="button"
                        key={preset}
                        disabled={sending}
                        onClick={() => sendQcPreset(preset)}
                      >
                        {preset}
                      </button>
                    ))}
                  </div>
                )}
                <div className="messenger-message-list" aria-live="polite">
                  {loading && <p className="messenger-empty">Loading messages…</p>}
                  {!loading && messages.length === 0 && <p className="messenger-empty">Start the conversation with a text, photo or GPS pin.</p>}
                  {messages.map(message => (
                    <article className="messenger-message" key={message.client_id || message.id}>
                      <div className="messenger-message-meta"><strong>{message.sender_name}</strong><time>{new Date(message.created_at).toLocaleString()}</time></div>
                      {message.body && <p>{message.body}</p>}
                      {message.submission_id != null && (
                        <small className="messenger-submission-reference">
                          Interview reference · Submission #{message.submission_id}
                        </small>
                      )}
                      {message.photo_url && <MessagePhoto message={message} apiBlob={apiBlob} />}
                      {message.latitude != null && message.longitude != null && (
                        <a
                          className="messenger-gps-link"
                          href={`https://www.openstreetmap.org/?mlat=${message.latitude}&mlon=${message.longitude}#map=16/${message.latitude}/${message.longitude}`}
                          target="_blank"
                          rel="noreferrer"
                        >⌖ GPS pin · {message.latitude.toFixed(5)}, {message.longitude.toFixed(5)}</a>
                      )}
                      {message.read_receipts?.length > 0 && (
                        <small className="messenger-read-receipt">
                          {message.read_count > message.read_receipts.length
                            ? `Read by ${message.read_count} people`
                            : `Read by ${message.read_receipts.map(receipt => receipt.name).join(', ')}`}
                        </small>
                      )}
                    </article>
                  ))}
                </div>
                <form className="messenger-compose" onSubmit={send}>
                  {(photo || gps) && (
                    <div className="messenger-attachments">
                      {photo && <span>{photo.name} <button type="button" onClick={() => setPhoto(null)} aria-label="Remove photo">×</button></span>}
                      {gps && <span>GPS pin ready <button type="button" onClick={() => setGps(null)} aria-label="Remove GPS pin">×</button></span>}
                    </div>
                  )}
                  <textarea value={draft} maxLength={4000} onChange={event => setDraft(event.target.value)} placeholder="Write a field instruction or reply…" rows={2} />
                  <div className="messenger-compose-actions">
                    <input
                      ref={fileInput}
                      type="file"
                      accept="image/jpeg,image/png,image/webp"
                      onChange={event => {
                        const selected = event.target.files?.[0] || null;
                        if (selected && selected.size > 2 * 1024 * 1024) {
                          setError('Choose an image under 2 MB.');
                          event.target.value = '';
                          return;
                        }
                        setPhoto(selected);
                      }}
                      aria-label="Attach a photo"
                    />
                    <button type="button" className="messenger-icon-button" onClick={attachGps}>⌖ GPS pin</button>
                    <button type="submit" className="messenger-send" disabled={sending || (!draft.trim() && !photo && !gps)}>
                      {sending ? 'Sending…' : 'Send'}
                    </button>
                  </div>
                </form>
              </>
            ) : <p className="messenger-empty">Choose a project channel or a conversation to view dispatch messages.</p>}
          </section>
        </div>
        {error && <p className="messenger-error" role="status">{error}</p>}
      </aside>
    </div>
  );
}
