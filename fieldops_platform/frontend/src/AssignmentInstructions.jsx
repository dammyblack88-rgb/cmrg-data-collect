import React, { useEffect, useState } from 'react';

function localDateTimeValue(value) {
  if (!value) return '';
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) return '';
  return new Date(parsed.getTime() - parsed.getTimezoneOffset() * 60000)
    .toISOString()
    .slice(0, 16);
}

export default function AssignmentInstructions({
  assignment,
  api,
  canManage,
  onUpdated,
  setError,
  setNotice,
}) {
  const [instructions, setInstructions] = useState(assignment.instructions || '');
  const [targetCount, setTargetCount] = useState(String(assignment.target_count ?? 0));
  const [dueAt, setDueAt] = useState(localDateTimeValue(assignment.due_at));
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    setInstructions(assignment.instructions || '');
    setTargetCount(String(assignment.target_count ?? 0));
    setDueAt(localDateTimeValue(assignment.due_at));
  }, [assignment.instructions, assignment.target_count, assignment.due_at, assignment.id]);

  const save = async () => {
    setSaving(true);
    try {
      const updated = await api(`/api/assignments/${assignment.id}`, {
        method: 'PATCH',
        body: JSON.stringify({ instructions }),
      });
      onUpdated(updated);
      setNotice('Assignment instructions saved');
    } catch (error) {
      setError(`Could not save assignment instructions: ${error.message}`);
    } finally {
      setSaving(false);
    }
  };

  const acknowledge = async () => {
    setSaving(true);
    try {
      const result = await api(`/api/assignments/${assignment.id}/acknowledge`, {
        method: 'POST',
      });
      onUpdated(result);
      setNotice('Instructions acknowledged');
    } catch (error) {
      setError(`Could not acknowledge assignment instructions: ${error.message}`);
    } finally {
      setSaving(false);
    }
  };

  const saveDetails = async () => {
    const target = Number(targetCount);
    if (!Number.isInteger(target) || target < 0 || target > 1000000) {
      setError('Interview target must be a whole number between 0 and 1,000,000.');
      return;
    }
    setSaving(true);
    try {
      const updated = await api(`/api/assignments/${assignment.id}`, {
        method: 'PATCH',
        body: JSON.stringify({
          target_count: target,
          due_at: dueAt ? new Date(dueAt).toISOString() : null,
        }),
      });
      onUpdated(updated);
      setNotice('Assignment target and deadline saved');
    } catch (error) {
      setError(`Could not update assignment target and deadline: ${error.message}`);
    } finally {
      setSaving(false);
    }
  };

  if (canManage) {
    return (
      <div className="assignment-instructions">
        <div className="builder-controls">
          <label>
            Interview target
            <input
              aria-label={`Interview target for assignment ${assignment.id}`}
              type="number"
              min="0"
              max="1000000"
              step="1"
              value={targetCount}
              onChange={event => setTargetCount(event.target.value)}
            />
          </label>
          <label>
            Assignment deadline
            <input
              aria-label={`Deadline for assignment ${assignment.id}`}
              type="datetime-local"
              value={dueAt}
              onChange={event => setDueAt(event.target.value)}
            />
          </label>
          <button
            className="secondary"
            type="button"
            onClick={saveDetails}
            disabled={saving}
          >
            Save target and deadline
          </button>
        </div>
        <label>
          Field instructions
          <textarea
            rows="3"
            maxLength={2000}
            value={instructions}
            onChange={event => setInstructions(event.target.value)}
            placeholder="Add interview guidance, site access details, or safety reminders."
          />
        </label>
        <div className="assignment-instructions-footer" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
          <small>
            {assignment.instructions_acknowledged_at
              ? `Acknowledged ${new Date(assignment.instructions_acknowledged_at).toLocaleString()}`
              : assignment.instructions
                ? 'Waiting for enumerator acknowledgement'
                : 'No instructions sent'}
          </small>
          <button
            className="secondary"
            type="button"
            onClick={save}
            disabled={saving || instructions === (assignment.instructions || '')}
          >
            {saving ? 'Saving…' : 'Save instructions'}
          </button>
        </div>
      </div>
    );
  }

  if (!assignment.instructions) return null;

  return (
    <div className="panel assignment-instructions">
      <b>Field instructions</b>
      <p className="assignment-instructions-text" style={{ whiteSpace: 'pre-wrap' }}>{assignment.instructions}</p>
      {assignment.instructions_acknowledged_at ? (
        <small>
          Acknowledged {new Date(assignment.instructions_acknowledged_at).toLocaleString()}
        </small>
      ) : (
        <div className="assignment-instructions-footer" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
          <small>
            {assignment.status === 'active'
              ? (navigator.onLine
                ? 'Confirm that you have read these instructions.'
                : 'Reconnect to acknowledge these instructions.')
              : 'This assignment is not active.'}
          </small>
          <button
            className="primary"
            type="button"
            onClick={acknowledge}
            disabled={saving || !navigator.onLine || assignment.status !== 'active'}
          >
            {saving ? 'Saving…' : 'Acknowledge'}
          </button>
        </div>
      )}
    </div>
  );
}
