import React, { useEffect, useState } from 'react';

const departments = [
  'Research and Project Management',
  'Field Operations',
  'Data Processing and Analytics',
  'Situation Room',
  'Quality Assurance',
  'Administration',
  'IT and Technical Support',
];

const roles = [
  ['enumerator', 'Enumerator'],
  ['supervisor', 'Field Supervisor'],
  ['research_manager', 'Research Manager'],
  ['researcher', 'Researcher / Survey Author'],
  ['data_analyst', 'Data Analyst'],
  ['situation_room_officer', 'Situation Room Officer'],
  ['org_admin', 'Administrator'],
];

const requestedRoleToAssignedRole = {
  Enumerator: 'enumerator',
  'Field Supervisor': 'supervisor',
  'Research Manager': 'research_manager',
  'Researcher / Survey Author': 'researcher',
  'Data Analyst': 'data_analyst',
  'Situation Room Officer': 'situation_room_officer',
  Administrator: 'org_admin',
};

export default function AccessRequestManager({ api, setError, setNotice }) {
  const [requests, setRequests] = useState([]);
  const [search, setSearch] = useState('');
  const [status, setStatus] = useState('');
  const [department, setDepartment] = useState('');
  const [review, setReview] = useState({});
  const [history, setHistory] = useState({});
  const [loading, setLoading] = useState(false);

  const loadRequests = async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams({ offset: '0', limit: '100' });
      if (search.trim()) params.set('q', search.trim());
      if (status) params.set('status', status);
      if (department) params.set('department', department);
      const page = await api(`/api/admin/access-requests?${params}`);
      setRequests(page.items || []);
    } catch (error) {
      setError(`Could not load access requests: ${error.message}`);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadRequests();
  }, [search, status, department]);

  const setField = (id, field, value) => {
    setReview(previous => ({ ...previous, [id]: { ...previous[id], [field]: value } }));
  };

  const reviewRequest = async (item, action) => {
    const values = review[item.id] || {};
    const note = values.note || '';
    if (action === 'request_info' && !note.trim()) {
      setError('Add a note explaining what information is required.');
      return;
    }
    try {
      const result = await api(`/api/admin/access-requests/${item.id}/review`, {
        method: 'POST',
        body: JSON.stringify({
          action,
          assigned_role: values.role || requestedRoleToAssignedRole[item.requested_role],
          department: values.department || item.department,
          note,
        }),
      });
      setNotice(`Access request ${result.status.replaceAll('_', ' ')}.`);
      await loadRequests();
    } catch (error) {
      setError(`Could not update access request: ${error.message}`);
    }
  };

  const resendVerification = async item => {
    try {
      await api(`/api/admin/access-requests/${item.id}/resend-verification`, { method: 'POST' });
      setNotice(`Verification email sent to ${item.email}.`);
    } catch (error) {
      setError(`Could not resend verification email: ${error.message}`);
    }
  };

  const toggleHistory = async item => {
    if (history[item.id]) {
      setHistory(previous => ({ ...previous, [item.id]: null }));
      return;
    }
    try {
      const events = await api(`/api/admin/access-requests/${item.id}/history`);
      setHistory(previous => ({ ...previous, [item.id]: events }));
    } catch (error) {
      setError(`Could not load request history: ${error.message}`);
    }
  };

  return (
    <section className="panel">
      <div className="section-head">
        <div>
          <h3>Staff access requests</h3>
          <p className="muted">Review verified applications, assign actual CMRG roles, and keep an audit history.</p>
        </div>
        <button className="secondary" type="button" onClick={loadRequests} disabled={loading}>
          {loading ? 'Loading…' : 'Refresh'}
        </button>
      </div>
      <div className="auth-field-grid">
        <label>Search applicants<input value={search} onChange={event => setSearch(event.target.value)} placeholder="Name or email" /></label>
        <label>Filter by status<select value={status} onChange={event => setStatus(event.target.value)}><option value="">All statuses</option><option value="pending_email">Pending email</option><option value="pending_review">Pending review</option><option value="info_requested">More information requested</option><option value="approved">Approved</option><option value="rejected">Rejected</option></select></label>
        <label>Filter by department<select value={department} onChange={event => setDepartment(event.target.value)}><option value="">All departments</option>{departments.map(item => <option key={item}>{item}</option>)}</select></label>
      </div>
      {requests.length === 0 && !loading && <p className="empty">No access requests match these filters.</p>}
      {requests.map(item => {
        const values = review[item.id] || {};
        const canReview = item.email_verified && ['pending_review', 'info_requested'].includes(item.status);
        return (
          <article className="access-request" key={item.id}>
            <div className="form-row">
              <div>
                <b>{item.full_name}</b>
                <small>{item.email} · {item.department} · Requested: {item.requested_role}</small>
                <small>Status: {item.status.replaceAll('_', ' ')} · Email {item.email_verified ? 'verified' : 'not verified'} · Submitted {new Date(item.created_at).toLocaleString()}</small>
              </div>
              <button className="text-btn" type="button" onClick={() => toggleHistory(item)}>History</button>
            </div>
            {item.reason && <p className="muted access-request-reason">{item.reason}</p>}
            {item.admin_note && <p className="muted access-request-reason"><b>Administrator note:</b> {item.admin_note}</p>}
            {item.status === 'pending_email' && <button className="secondary" type="button" onClick={() => resendVerification(item)}>Resend verification email</button>}
            {canReview && (
              <>
                <div className="auth-field-grid access-review-fields">
                  <label>Assigned role<select value={values.role || requestedRoleToAssignedRole[item.requested_role] || 'enumerator'} onChange={event => setField(item.id, 'role', event.target.value)}>{roles.map(([value, label]) => <option value={value} key={value}>{label}</option>)}</select></label>
                  <label>Assigned department<select value={values.department || item.department} onChange={event => setField(item.id, 'department', event.target.value)}>{departments.map(value => <option value={value} key={value}>{value}</option>)}</select></label>
                </div>
                <label className="access-review-note">Review note / requested information<textarea rows="2" maxLength={2000} value={values.note || ''} onChange={event => setField(item.id, 'note', event.target.value)} /></label>
                <div className="actions">
                  <button className="secondary" type="button" onClick={() => reviewRequest(item, 'request_info')}>Request information</button>
                  <button className="secondary" type="button" onClick={() => reviewRequest(item, 'reject')}>Reject</button>
                  <button className="primary" type="button" onClick={() => reviewRequest(item, 'approve')}>Approve and create account</button>
                </div>
              </>
            )}
            {history[item.id] && (
              <ol className="access-request-history">
                {history[item.id].map(event => <li key={event.id}><b>{event.action.replaceAll('.', ' ')}</b><small>{new Date(event.created_at).toLocaleString()} · {event.actor_id ? `Administrator #${event.actor_id}` : 'Applicant/system'}</small>{Object.keys(event.details || {}).length > 0 && <small>{JSON.stringify(event.details)}</small>}</li>)}
              </ol>
            )}
          </article>
        );
      })}
    </section>
  );
}
