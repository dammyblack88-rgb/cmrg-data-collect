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
  ['supervisor', 'Supervisor'],
  ['research_manager', 'Research Manager'],
  ['researcher', 'Researcher / Survey Author'],
  ['data_analyst', 'Data Analyst'],
  ['situation_room_officer', 'Situation Room Officer'],
  ['org_admin', 'Organization Administrator'],
];

export default function StaffDirectoryManager({
  api,
  currentUserId,
  onUsersUpdated,
  setError,
  setNotice,
}) {
  const [users, setUsers] = useState([]);
  const [invitations, setInvitations] = useState([]);
  const [fullName, setFullName] = useState('');
  const [email, setEmail] = useState('');
  const [phone, setPhone] = useState('');
  const [role, setRole] = useState('enumerator');
  const [department, setDepartment] = useState('Field Operations');
  const [sending, setSending] = useState(false);
  const [importFile, setImportFile] = useState(null);
  const [importPreview, setImportPreview] = useState(null);
  const [importing, setImporting] = useState(false);

  const load = async () => {
    try {
      const [people, invitationPage] = await Promise.all([
        api('/api/admin/users'),
        api('/api/admin/staff-invitations?offset=0&limit=100'),
      ]);
      setUsers(people);
      setInvitations(invitationPage.items || []);
      onUsersUpdated?.(people);
    } catch (error) {
      setError(`Could not load staff accounts and invitations: ${error.message}`);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const inviteOne = async event => {
    event.preventDefault();
    setSending(true);
    try {
      await api('/api/admin/staff-invitations', {
        method: 'POST',
        body: JSON.stringify({ full_name: fullName, email, phone, role, department }),
      });
      setNotice(`Individual invitation sent to ${email}.`);
      setFullName('');
      setEmail('');
      setPhone('');
      await load();
    } catch (error) {
      setError(`Could not send staff invitation: ${error.message}`);
    } finally {
      setSending(false);
    }
  };

  const previewImport = async event => {
    event.preventDefault();
    if (!importFile) {
      setError('Choose a CSV or Excel staff file first.');
      return;
    }
    setImporting(true);
    try {
      const form = new FormData();
      form.append('file', importFile);
      const result = await api('/api/admin/staff-import/preview', {
        method: 'POST',
        body: form,
      });
      setImportPreview(result);
      setNotice(`Previewed ${result.rows.length} staff rows: ${result.valid_count} valid and ${result.invalid_count} invalid.`);
    } catch (error) {
      setImportPreview(null);
      setError(`Could not preview staff import: ${error.message}`);
    } finally {
      setImporting(false);
    }
  };

  const confirmImport = async () => {
    if (!importPreview || importPreview.invalid_count > 0) {
      setError('Correct or remove all invalid rows before confirming this import.');
      return;
    }
    setImporting(true);
    try {
      const result = await api('/api/admin/staff-import/confirm', {
        method: 'POST',
        body: JSON.stringify({ rows: importPreview.rows }),
      });
      setNotice(`Bulk import created ${result.created_count} invitation(s); ${result.sent_count} email(s) sent and ${result.failed_count} delivery(s) need attention.`);
      setImportFile(null);
      setImportPreview(null);
      await load();
    } catch (error) {
      setError(`Could not confirm staff import: ${error.message}`);
    } finally {
      setImporting(false);
    }
  };

  const resend = async invitation => {
    try {
      await api(`/api/admin/staff-invitations/${invitation.id}/resend`, { method: 'POST' });
      setNotice(`Invitation resent to ${invitation.email}.`);
      await load();
    } catch (error) {
      setError(`Could not resend invitation: ${error.message}`);
    }
  };

  const revoke = async invitation => {
    if (!window.confirm(`Revoke the pending invitation for ${invitation.email}?`)) return;
    try {
      await api(`/api/admin/staff-invitations/${invitation.id}`, { method: 'DELETE' });
      setNotice(`Invitation for ${invitation.email} was revoked.`);
      await load();
    } catch (error) {
      setError(`Could not revoke invitation: ${error.message}`);
    }
  };

  const updateUser = async (person, changes) => {
    try {
      await api(`/api/admin/users/${person.id}`, {
        method: 'PATCH',
        body: JSON.stringify(changes),
      });
      setNotice('Staff account updated. Historical submissions and audit records are retained.');
      await load();
    } catch (error) {
      setError(`Could not update staff account: ${error.message}`);
    }
  };

  return (
    <>
      <section className="panel">
        <h3>Invite one staff member</h3>
        <p className="muted">
          Invitations are sent only when an administrator submits this individual form.
          Email domain does not grant access; enumerators may use a personal email address.
          No company directory is imported or invited automatically.
        </p>
        <form className="auth-form" onSubmit={inviteOne}>
          <div className="auth-field-grid">
            <label>
              Full name
              <input required minLength={2} maxLength={160} value={fullName} onChange={event => setFullName(event.target.value)} />
            </label>
            <label>
              Individual email
              <input required type="email" maxLength={255} value={email} onChange={event => setEmail(event.target.value)} />
            </label>
            <label>
              Phone (optional)
              <input type="tel" maxLength={40} value={phone} onChange={event => setPhone(event.target.value)} />
            </label>
            <label>
              Role
              <select value={role} onChange={event => setRole(event.target.value)}>
                {roles.map(([value, label]) => <option value={value} key={value}>{label}</option>)}
              </select>
            </label>
            <label>
              Department
              <select value={department} onChange={event => setDepartment(event.target.value)}>
                {departments.map(value => <option value={value} key={value}>{value}</option>)}
              </select>
            </label>
          </div>
          <button className="primary" type="submit" disabled={sending}>
            {sending ? 'Sending invitation…' : 'Send individual invitation'}
          </button>
        </form>
      </section>

      <section className="panel">
        <h3>Bulk staff import</h3>
        <p className="muted">
          Upload a CSV or Excel file with <code>full_name</code>, <code>email</code>,
          <code> role</code>, <code>department</code>, and optional <code>phone</code> columns.
          Preview and correct the file before invitations are created.
        </p>
        <form className="auth-form" onSubmit={previewImport}>
          <label>
            Staff CSV or Excel file
            <input
              type="file"
              accept=".csv,.xlsx,text/csv,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
              onChange={event => {
                setImportFile(event.target.files?.[0] || null);
                setImportPreview(null);
              }}
            />
          </label>
          <button className="secondary" type="submit" disabled={importing || !importFile}>
            {importing ? 'Checking…' : 'Preview import'}
          </button>
        </form>
        {importPreview && (
          <div className="bulk-import-preview">
            <div className="section-head">
              <div>
                <b>{importPreview.filename}</b>
                <small>{importPreview.valid_count} valid · {importPreview.invalid_count} invalid</small>
              </div>
              <button
                className="primary"
                type="button"
                disabled={importing || importPreview.invalid_count > 0}
                onClick={confirmImport}
              >
                {importing ? 'Importing…' : 'Create validated invitations'}
              </button>
            </div>
            <div className="table-scroll">
              <table>
                <thead>
                  <tr><th>Row</th><th>Name</th><th>Email</th><th>Role</th><th>Department</th><th>Status</th></tr>
                </thead>
                <tbody>
                  {importPreview.rows.map(row => (
                    <tr key={row.row} className={row.valid ? '' : 'error-row'}>
                      <td>{row.row}</td>
                      <td>{row.full_name}</td>
                      <td>{row.email}</td>
                      <td>{row.role || '—'}</td>
                      <td>{row.department || '—'}</td>
                      <td>{row.valid ? 'Valid' : row.errors.join(' ')}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}
      </section>

      <section className="panel">
        <div className="section-head">
          <div><h3>Staff invitations</h3><p className="muted">Pending links expire after seven days and can be resent or revoked.</p></div>
          <button className="secondary" type="button" onClick={load}>Refresh</button>
        </div>
        {invitations.length === 0 && <p className="empty">No invitations have been sent.</p>}
        {invitations.map(invitation => (
          <div className="form-row" key={invitation.id}>
            <div>
              <b>{invitation.name} · {invitation.email}</b>
              <small>{invitation.role} · {invitation.department} · {invitation.status.replaceAll('_', ' ')}</small>
              <small>{invitation.status === 'accepted' ? `Accepted ${new Date(invitation.accepted_at).toLocaleString()}` : `Expires ${new Date(invitation.expires_at).toLocaleString()}`}</small>
            </div>
            {invitation.status === 'pending' || invitation.status === 'expired' ? (
              <div className="actions">
                <button className="secondary" type="button" onClick={() => resend(invitation)}>Resend</button>
                <button className="secondary" type="button" onClick={() => revoke(invitation)}>Revoke</button>
              </div>
            ) : null}
          </div>
        ))}
      </section>

      <section className="panel">
        <div className="section-head">
          <div><h3>Application users</h3><p className="muted">Change an assigned role or deactivate/reactivate access. Accounts and history are not deleted.</p></div>
          <button className="secondary" type="button" onClick={load}>Refresh</button>
        </div>
        {users.map(person => (
          <div className="form-row" key={person.id}>
            <div>
              <b>{person.name} · {person.email}</b>
              <small>{person.department} · Email {person.email_verified ? 'verified' : 'unverified'} · {person.active ? 'Active' : 'Deactivated'}</small>
            </div>
            <div className="actions">
              <label>
                Role
                <select
                  value={person.role}
                  disabled={!roles.some(([value]) => value === person.role)}
                  onChange={event => updateUser(person, { role: event.target.value })}
                >
                  {!roles.some(([value]) => value === person.role) && <option value={person.role}>{person.role} (platform managed)</option>}
                  {roles.map(([value, label]) => <option value={value} key={value}>{label}</option>)}
                </select>
              </label>
              <button
                className="secondary"
                type="button"
                disabled={person.id === currentUserId}
                onClick={() => updateUser(person, { active: !person.active })}
              >
                {person.active ? 'Deactivate' : 'Reactivate'}
              </button>
            </div>
          </div>
        ))}
      </section>
    </>
  );
}
