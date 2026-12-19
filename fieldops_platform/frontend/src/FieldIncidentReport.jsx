import React, { useEffect, useState } from 'react';
import './FieldIncidents.css';

const categories = [
  ['safety', 'Safety concern'],
  ['respondent', 'Respondent concern'],
  ['access', 'Location or access issue'],
  ['technology', 'Device or technology issue'],
  ['gps', 'GPS or geofence concern'],
  ['other', 'Other field incident'],
];

const priorityLabels = {
  low: 'Low',
  normal: 'Normal',
  high: 'High',
  urgent: 'Urgent',
};

function displayTime(value) {
  return value ? new Date(value).toLocaleString() : 'Time unavailable';
}

export default function FieldIncidentReport({ api, assignments, gps, setError, setNotice }) {
  const [category, setCategory] = useState('safety');
  const [priority, setPriority] = useState('normal');
  const [assignmentId, setAssignmentId] = useState('');
  const [description, setDescription] = useState('');
  const [includeLocation, setIncludeLocation] = useState(false);
  const [reports, setReports] = useState([]);
  const [sending, setSending] = useState(false);
  const [online, setOnline] = useState(navigator.onLine);

  const loadReports = async () => {
    try {
      const result = await api('/api/situation-room/my-incidents?limit=50');
      setReports(result.items || []);
    } catch (error) {
      setError(`Could not load your field reports: ${error.message}`);
    }
  };

  useEffect(() => {
    loadReports();
    const wentOnline = () => setOnline(true);
    const wentOffline = () => setOnline(false);
    window.addEventListener('online', wentOnline);
    window.addEventListener('offline', wentOffline);
    return () => {
      window.removeEventListener('online', wentOnline);
      window.removeEventListener('offline', wentOffline);
    };
  }, []);

  const submit = async event => {
    event.preventDefault();
    setSending(true);
    setError('');
    try {
      const payload = {
        category,
        priority,
        description,
        assignment_id: assignmentId ? Number(assignmentId) : null,
        latitude: includeLocation && gps ? gps.lat : null,
        longitude: includeLocation && gps ? gps.lon : null,
      };
      await api('/api/situation-room/incidents', {
        method: 'POST',
        body: JSON.stringify(payload),
      });
      setDescription('');
      setNotice('Field report sent to the CMRG Situation Room.');
      await loadReports();
    } catch (error) {
      setError(`Could not send your field report: ${error.message}`);
    } finally {
      setSending(false);
    }
  };

  return (
    <section className="field-incident-page">
      <div className="section-head">
        <div>
          <p className="situation-kicker">FIELD OPERATIONS / SUPPORT</p>
          <h2>Report a field incident</h2>
          <p className="muted">Reports are sent to authorised CMRG supervisors and retained in the audit history.</p>
          <p className={online ? 'field-incident-connectivity online' : 'field-incident-connectivity offline'} role="status">
            {online ? 'Online — reports can reach supervisors now.' : 'Offline — incident reports are not queued and cannot alert supervisors until you reconnect.'}
          </p>
        </div>
      </div>
      <div className="field-incident-grid">
        <form className="panel field-incident-form" onSubmit={submit}>
          <label>
            Report type
            <select value={category} onChange={event => setCategory(event.target.value)}>
              {categories.map(([value, label]) => <option value={value} key={value}>{label}</option>)}
            </select>
          </label>
          <label>
            Priority
            <select value={priority} onChange={event => setPriority(event.target.value)}>
              <option value="low">Low</option>
              <option value="normal">Normal</option>
              <option value="high">High</option>
              <option value="urgent">Urgent — immediate supervisor attention</option>
            </select>
          </label>
          <label>
            Related assignment <span className="auth-optional">(optional)</span>
            <select value={assignmentId} onChange={event => setAssignmentId(event.target.value)}>
              <option value="">Not linked to an assignment</option>
              {assignments.filter(item => item.status === 'active').map(item => (
                <option key={item.id} value={item.id}>
                  {item.form_title || `Questionnaire #${item.form_id}`} · {item.project_name || `Project #${item.project_id}`}
                </option>
              ))}
            </select>
          </label>
          <label>
            What happened?
            <textarea
              rows="5"
              minLength={5}
              maxLength={2000}
              required
              value={description}
              onChange={event => setDescription(event.target.value)}
              placeholder="Describe the issue, when it happened, and what support you need."
            />
          </label>
          <label className="field-incident-location-toggle">
            <input type="checkbox" checked={includeLocation} onChange={event => setIncludeLocation(event.target.checked)} />
            <span>
              Include my current GPS location
              <small>{includeLocation ? (gps ? `GPS ±${Math.round(gps.accuracy)}m` : 'Location is not currently available') : 'Location will not be added unless selected'}</small>
            </span>
          </label>
          <button className="primary" type="submit" disabled={!online || sending || description.trim().length < 5}>
            {sending ? 'Sending report…' : online ? 'Send to Situation Room' : 'Reconnect to send report'}
          </button>
        </form>

        <section className="panel field-incident-history" aria-labelledby="field-reports-title">
          <div className="section-head">
            <div>
              <h3 id="field-reports-title">Your field reports</h3>
              <p className="muted">Follow supervisor acknowledgement and resolution.</p>
            </div>
            <button type="button" className="secondary" onClick={loadReports}>Refresh</button>
          </div>
          {reports.length === 0 && <p className="empty">No field reports yet.</p>}
          {reports.map(report => (
            <article className="field-incident-entry" key={report.id}>
              <div className="form-row">
                <strong>{categories.find(([value]) => value === report.category)?.[1] || report.category}</strong>
                <span className={`incident-priority ${report.priority}`}>{priorityLabels[report.priority]}</span>
              </div>
              <p>{report.description}</p>
              <small>{displayTime(report.created_at)} · {report.status.replaceAll('_', ' ')}</small>
              {report.supervisor_note && <p className="incident-supervisor-note"><b>Supervisor:</b> {report.supervisor_note}</p>}
            </article>
          ))}
        </section>
      </div>
    </section>
  );
}
