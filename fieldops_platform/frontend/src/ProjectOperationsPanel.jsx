import React, { useEffect, useState } from 'react';
import { ProjectFieldworkCharts } from './ResearchCharts.jsx';

const emptyFieldwork = {
  target_count: 0,
  submitted_count: 0,
  pending_estimate: 0,
  approved_count: 0,
  rejected_count: 0,
  review_pending_count: 0,
  assignment_count: 0,
  active_assignment_count: 0,
  paused_assignment_count: 0,
  overdue_assignment_count: 0,
  enumerators: [],
};

export default function ProjectOperationsPanel({ project, canManage, api, onProjectUpdated }) {
  const [expanded, setExpanded] = useState(false);
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');
  const [fieldwork, setFieldwork] = useState(emptyFieldwork);
  const [activity, setActivity] = useState([]);
  const [directory, setDirectory] = useState([]);
  const [memberIds, setMemberIds] = useState([]);
  const [draft, setDraft] = useState({});

  useEffect(() => {
    setDraft({
      name: project.name || '',
      description: project.description || '',
      client_name: project.client_name || '',
      client_organization: project.client_organization || '',
      client_contact: project.client_contact || '',
      objectives: project.objectives || '',
      start_date: project.start_date || '',
      end_date: project.end_date || '',
    });
  }, [project]);

  const load = async () => {
    setLoading(true);
    setError('');
    try {
      const requests = [
        api(`/api/projects/${project.id}/fieldwork`),
        api(`/api/projects/${project.id}/activity`),
      ];
      if (canManage) {
        requests.push(
          api(`/api/projects/${project.id}/team-directory`),
          api(`/api/projects/${project.id}/members`),
        );
      }
      const results = await Promise.all(requests);
      setFieldwork(results[0]);
      setActivity(results[1]);
      if (canManage) {
        setDirectory(results[2]);
        setMemberIds(results[3].map(member => member.id));
      }
    } catch (requestError) {
      setError(requestError.message);
    } finally {
      setLoading(false);
    }
  };

  const toggle = async () => {
    if (!expanded) {
      setExpanded(true);
      await load();
    } else {
      setExpanded(false);
    }
  };

  const save = async () => {
    setSaving(true);
    setError('');
    try {
      const updated = await api(`/api/projects/${project.id}`, {
        method: 'PATCH',
        body: JSON.stringify(draft),
      });
      onProjectUpdated(updated);
      setDraft({
        name: updated.name || '',
        description: updated.description || '',
        client_name: updated.client_name || '',
        client_organization: updated.client_organization || '',
        client_contact: updated.client_contact || '',
        objectives: updated.objectives || '',
        start_date: updated.start_date || '',
        end_date: updated.end_date || '',
      });
    } catch (requestError) {
      setError(requestError.message);
    } finally {
      setSaving(false);
    }
  };

  const saveMembers = async () => {
    setSaving(true);
    setError('');
    try {
      const members = await api(`/api/projects/${project.id}/members`, {
        method: 'PUT',
        body: JSON.stringify({ user_ids: memberIds }),
      });
      setMemberIds(members.map(member => member.id));
    } catch (requestError) {
      setError(requestError.message);
    } finally {
      setSaving(false);
    }
  };

  const setField = (name, value) => setDraft(current => ({ ...current, [name]: value }));

  return (
    <section className="project-operations">
      <button className="secondary" type="button" onClick={toggle} aria-expanded={expanded}>
        {expanded ? 'Hide project operations' : 'Project team, progress and activity'}
      </button>
      {expanded && (
        <div className="project-operations-content">
          {loading && <p className="muted">Loading current project records…</p>}
          {error && <p className="error">{error}</p>}
          {canManage && (
            <section>
              <h4>Project details</h4>
              <label>Project name<input value={draft.name || ''} onChange={event => setField('name', event.target.value)} maxLength={240} required /></label>
              <label>Description<textarea rows="3" value={draft.description || ''} onChange={event => setField('description', event.target.value)} maxLength={2000} /></label>
              <div className="builder-controls">
                <label>Client name<input value={draft.client_name || ''} onChange={event => setField('client_name', event.target.value)} maxLength={240} /></label>
                <label>Client organisation<input value={draft.client_organization || ''} onChange={event => setField('client_organization', event.target.value)} maxLength={240} /></label>
                <label>Client contact<input value={draft.client_contact || ''} onChange={event => setField('client_contact', event.target.value)} maxLength={240} /></label>
                <label>Start date<input type="date" value={draft.start_date || ''} onChange={event => setField('start_date', event.target.value)} /></label>
                <label>End date<input type="date" value={draft.end_date || ''} onChange={event => setField('end_date', event.target.value)} /></label>
              </div>
              <label>Objectives<textarea rows="3" value={draft.objectives || ''} onChange={event => setField('objectives', event.target.value)} maxLength={2000} /></label>
              <button className="primary" type="button" disabled={saving} onClick={save}>Save project details</button>
            </section>
          )}
          {canManage && (
            <section>
              <h4>Supervisors and enumerators</h4>
              {!directory.length && <p className="muted">No eligible team accounts are available.</p>}
              {directory.map(member => (
                <label className="project-member" key={member.id}>
                  <input
                    type="checkbox"
                    checked={memberIds.includes(member.id)}
                    disabled={!member.active && !memberIds.includes(member.id)}
                    onChange={event => setMemberIds(current => event.target.checked
                      ? [...current, member.id]
                      : current.filter(id => id !== member.id))}
                  />
                  <span>{member.name} · User #{member.id} · {member.role} · {member.email}{member.phone ? ` · ${member.phone}` : ''}{member.active ? '' : ' · inactive'}</span>
                </label>
              ))}
              <button className="primary" type="button" disabled={saving} onClick={saveMembers}>Save project team</button>
            </section>
          )}
          <section>
            <h4>Fieldwork progress <small className="muted">Calculated from stored assignment, submission and server-received sync records.</small></h4>
            <div className="project-metrics">
              <span><b>{fieldwork.submitted_count}</b> submitted</span>
              <span><b>{fieldwork.target_count}</b> target</span>
              <span><b>{fieldwork.pending_estimate}</b> pending estimate</span>
              <span><b>{fieldwork.approved_count}</b> approved</span>
              <span><b>{fieldwork.rejected_count}</b> rejected</span>
              <span><b>{fieldwork.review_pending_count}</b> awaiting review</span>
              <span><b>{fieldwork.active_assignment_count}</b> active assignments</span>
              <span><b>{fieldwork.paused_assignment_count}</b> paused assignments</span>
              <span><b>{fieldwork.overdue_assignment_count}</b> overdue assignments</span>
            </div>
            {fieldwork.pending_estimate_is_calculated && <p className="muted">Pending is an estimate based on targets; submitted, approved and rejected counts are actual records.</p>}
            {fieldwork.unconfigured_target_assignments > 0 && <p className="muted">{fieldwork.unconfigured_target_assignments} assignment(s) have no interview target, so project completion percentage is unavailable for those targets.</p>}
            <p className="muted">Last server-received sync: {fieldwork.last_sync_at ? new Date(fieldwork.last_sync_at).toLocaleString() : 'No sync record received'}.</p>
            <ProjectFieldworkCharts
              analytics={fieldwork.analytics}
              enumerators={fieldwork.enumerators || []}
            />
            {fieldwork.enumerators?.map(member => (
              <div className="form-row" key={member.enumerator_id}>
                <span>{member.enumerator_name}{member.enumerator_email ? ` · ${member.enumerator_email}` : ''}</span>
                <small>{member.submitted_count} submitted / {member.target_count} target · {member.active_assignment_count} active assignment(s) · last sync {member.last_sync_at ? new Date(member.last_sync_at).toLocaleString() : 'none'}</small>
              </div>
            ))}
          </section>
          <section>
            <h4>Recent project activity</h4>
            {!activity.length && <p className="muted">No project or assignment activity has been recorded.</p>}
            {activity.map(event => (
              <p className="muted" key={event.id}>{event.action.replaceAll('.', ' ')} · {event.actor_name} · {new Date(event.created_at).toLocaleString()}</p>
            ))}
          </section>
        </div>
      )}
    </section>
  );
}
