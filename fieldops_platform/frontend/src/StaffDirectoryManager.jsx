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
