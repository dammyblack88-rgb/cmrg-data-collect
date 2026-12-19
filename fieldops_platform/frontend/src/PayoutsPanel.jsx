import React, { useCallback, useEffect, useState } from 'react';
import {
  batchStatusLabel, canApproveBatch, canExportBatch, canRunFinance, canSetupStudies,
  formatNaira, itemActions, missingBankNames,
} from './payoutsLogic.js';

const post = (api, path, body) => api(path, { method: 'POST', body: body === undefined ? undefined : JSON.stringify(body) });

export default function PayoutsPanel({ api, download, user, projects, setError, setNotice }) {
  const finance = canRunFinance(user.role);
  const setup = canSetupStudies(user.role);
  const [studies, setStudies] = useState([]);
  const [clients, setClients] = useState([]);
  const [batches, setBatches] = useState([]);
  const [open, setOpen] = useState(null);
  const [roster, setRoster] = useState([]);
  const [waveId, setWaveId] = useState('');
  const [busy, setBusy] = useState(false);
  const [references, setReferences] = useState({});
  const [holdReasons, setHoldReasons] = useState({});
  const [tracker, setTracker] = useState({ people: [], totals: {} });
  const [trackerStatus, setTrackerStatus] = useState('all');
  const [trackerProjectId, setTrackerProjectId] = useState('');
  const [trackerSearch, setTrackerSearch] = useState('');
  const [bank, setBank] = useState({ enumerator_id: '', bank_name: '', bank_code: '', account_number: '', account_name: '' });
  const [newClient, setNewClient] = useState({ code: '', name: '' });
  const [newStudy, setNewStudy] = useState({ client_id: '', study_code: '', name: '' });
  const [newWave, setNewWave] = useState({ study_id: '', wave_code: '', name: '', rate: '' });
  const [link, setLink] = useState({ project_id: '', wave_id: '' });

  const guard = async (work, success) => {
    setBusy(true);
    try { const result = await work(); if (success) setNotice(success); return result; }
    catch (e) { setError(e.message); }
    finally { setBusy(false); }
  };

  const loadTracker = useCallback(async () => {
    if (!finance) return;
    const query = new URLSearchParams();
    if (trackerProjectId) query.set('project_id', trackerProjectId);
    if (trackerStatus !== 'all') query.set('status', trackerStatus);
    const suffix = query.toString() ? `?${query.toString()}` : '';
    const result = await api(`/api/payout-tracker${suffix}`);
    setTracker(result);
  }, [api, finance, trackerProjectId, trackerStatus]);

  const loadAll = useCallback(async () => {
    try {
      const [s, c] = await Promise.all([api('/api/studies'), api('/api/clients')]);
      setStudies(s); setClients(c);
      if (finance) {
        const [b, r] = await Promise.all([api('/api/payout-batches'), api('/api/finance/enumerators')]);
        setBatches(b); setRoster(r);
        await loadTracker();
      }
    } catch (e) { setError(e.message); }
  }, [api, finance, loadTracker, setError]);
  useEffect(() => { void loadAll(); }, [loadAll]);
  useEffect(() => {
    if (!finance) return;
    void loadTracker().catch(error => setError(error.message));
  }, [finance, loadTracker, setError]);

  const openBatch = async id => { const detail = await guard(() => api(`/api/payout-batches/${id}`)); if (detail) setOpen(detail); };
  const refreshOpen = async () => { await loadAll(); if (open) await openBatch(open.id); };
  const waves = studies.flatMap(study => study.waves.map(wave => ({ ...wave, label: `${study.study_code} / ${wave.wave_code} · ${formatNaira(wave.rate_per_submission_ngn)} each` })));

  const exportBatch = async () => {
    try { await download(`/api/payout-batches/${open.id}/export.csv`); }
    catch (e) { setError(e.message); }
  };

  return <section className="panel-stack">
    <div className="section-head"><div><h2>Study setup and payouts</h2>
      <p className="muted">Payments are recorded here and exported as a bank CSV. No money moves from this app. Every batch needs a second administrator's approval before anything can be marked paid.</p></div>
      <button className="secondary" onClick={loadAll} disabled={busy}>Refresh</button></div>

    {finance && <div className="panel">
      <div className="section-head">
        <div>
          <h3>Payment register</h3>
          <p className="muted">See who has been paid, who is still waiting and whose payment is held.</p>
        </div>
        <button className="secondary" onClick={loadTracker} disabled={busy}>Refresh register</button>
      </div>
      <div className="builder-controls">
        <label>
          Project
          <select value={trackerProjectId} onChange={e => setTrackerProjectId(e.target.value)}>
            <option value="">All projects</option>
            {(projects || []).map(project => (
              <option key={project.id} value={project.id}>{project.project_code} · {project.name}</option>
            ))}
          </select>
        </label>
        <label>
          Payment status
          <select value={trackerStatus} onChange={e => setTrackerStatus(e.target.value)}>
            <option value="all">Everyone</option>
            <option value="paid">Paid</option>
            <option value="unpaid">Not yet paid</option>
            <option value="held">Held</option>
          </select>
        </label>
        <label>
          Search participant
          <input
            type="search"
            value={trackerSearch}
            onChange={e => setTrackerSearch(e.target.value)}
            placeholder="Name or account last 4"
          />
        </label>
      </div>
      <div className="builder-controls" aria-label="Payment totals">
        <p><strong>{formatNaira(tracker.totals?.paid_ngn)}</strong><small>Paid</small></p>
        <p><strong>{formatNaira(tracker.totals?.unpaid_ngn)}</strong><small>Not paid</small></p>
        <p><strong>{formatNaira(tracker.totals?.held_ngn)}</strong><small>Held</small></p>
        <p><strong>{tracker.totals?.paid_people || 0}</strong><small>People paid</small></p>
      </div>
      <div style={{ overflowX: 'auto' }}>
        <table>
          <thead>
            <tr>
              <th>Participant</th>
              <th>Account</th>
              <th>Paid</th>
              <th>Not paid</th>
              <th>Held</th>
              <th>Last payment</th>
            </tr>
          </thead>
          <tbody>
            {(tracker.people || [])
              .filter(person => {
                return [person.enumerator_name, person.account_number_last4, person.bank_name]
                  .some(value => String(value || '').toLowerCase().includes(trackerSearch.trim().toLowerCase()));
              })
              .map(person => (
                <tr key={person.enumerator_id}>
                  <td>
                    <b>{person.enumerator_name}</b>
                    {person.account_name && <small>{person.account_name}</small>}
                  </td>
                  <td>
                    {person.has_bank_details
                      ? `${person.bank_name || 'Bank'} · •••• ${person.account_number_last4}`
                      : <span className="error">No account saved</span>}
                  </td>
                  <td>{person.paid_count} · {formatNaira(person.paid_ngn)}</td>
                  <td>{person.unpaid_count} · {formatNaira(person.unpaid_ngn)}</td>
                  <td>{person.held_count} · {formatNaira(person.held_ngn)}</td>
                  <td>
                    {person.last_payment_reference
                      ? `${person.last_payment_reference}${person.last_paid_at ? ` · ${new Date(person.last_paid_at).toLocaleDateString()}` : ''}`
                      : 'Not paid'}
                  </td>
                </tr>
              ))}
          </tbody>
        </table>
      </div>
      {(tracker.people || []).length === 0 && (
        <p className="empty">No payout records match this filter.</p>
      )}
    </div>}

    {setup && <div className="panel"><h3>Study setup</h3>
      <p className="muted">Client → study → wave (sets the rate per approved interview) → project. A project must be linked to a wave before its interviews can be paid.</p>
      <div className="form-row"><input aria-label="Client code" placeholder="Client code" value={newClient.code} onChange={e => setNewClient({ ...newClient, code: e.target.value })} /><input aria-label="Client name" placeholder="Client name" value={newClient.name} onChange={e => setNewClient({ ...newClient, name: e.target.value })} />
        <button className="secondary" disabled={busy} onClick={() => guard(async () => { await post(api, '/api/clients', newClient); setNewClient({ code: '', name: '' }); await loadAll(); }, 'Client added')}>Add client</button></div>
      <div className="form-row"><select aria-label="Client" value={newStudy.client_id} onChange={e => setNewStudy({ ...newStudy, client_id: e.target.value })}><option value="">Client…</option>{clients.map(c => <option key={c.id} value={c.id}>{c.code} · {c.name}</option>)}</select>
        <input aria-label="Study code" placeholder="Study code" value={newStudy.study_code} onChange={e => setNewStudy({ ...newStudy, study_code: e.target.value })} /><input aria-label="Study name" placeholder="Study name" value={newStudy.name} onChange={e => setNewStudy({ ...newStudy, name: e.target.value })} />
        <button className="secondary" disabled={busy || !newStudy.client_id} onClick={() => guard(async () => { await post(api, '/api/studies', { ...newStudy, client_id: Number(newStudy.client_id) }); setNewStudy({ client_id: '', study_code: '', name: '' }); await loadAll(); }, 'Study added')}>Add study</button></div>
      <div className="form-row"><select aria-label="Study" value={newWave.study_id} onChange={e => setNewWave({ ...newWave, study_id: e.target.value })}><option value="">Study…</option>{studies.map(s => <option key={s.id} value={s.id}>{s.study_code} · {s.name}</option>)}</select>
        <input aria-label="Wave code" placeholder="Wave code" value={newWave.wave_code} onChange={e => setNewWave({ ...newWave, wave_code: e.target.value })} /><input aria-label="Wave name" placeholder="Wave name" value={newWave.name} onChange={e => setNewWave({ ...newWave, name: e.target.value })} />
        <input aria-label="Rate in naira per approved interview" type="number" min="1" placeholder="₦ per interview" value={newWave.rate} onChange={e => setNewWave({ ...newWave, rate: e.target.value })} />
        <button className="secondary" disabled={busy || !newWave.study_id} onClick={() => guard(async () => { await post(api, `/api/studies/${newWave.study_id}/waves`, { wave_code: newWave.wave_code, name: newWave.name, rate_per_submission_ngn: newWave.rate }); setNewWave({ study_id: '', wave_code: '', name: '', rate: '' }); await loadAll(); }, 'Wave added')}>Add wave</button></div>
      <div className="form-row"><select aria-label="Project" value={link.project_id} onChange={e => setLink({ ...link, project_id: e.target.value })}><option value="">Project…</option>{(projects || []).map(p => <option key={p.id} value={p.id}>{p.project_code} · {p.name}</option>)}</select>
        <select aria-label="Wave to link" value={link.wave_id} onChange={e => setLink({ ...link, wave_id: e.target.value })}><option value="">Wave…</option>{waves.map(w => <option key={w.id} value={w.id}>{w.label}</option>)}</select>
        <button className="secondary" disabled={busy || !link.project_id || !link.wave_id} onClick={() => guard(async () => { await api(`/api/projects/${link.project_id}/wave`, { method: 'PUT', body: JSON.stringify({ wave_id: Number(link.wave_id) }) }); }, 'Project linked to wave')}>Link project to wave</button></div>
    </div>}

    {finance && <>
      <div className="panel"><h3>New payout batch</h3>
        <div className="form-row"><select aria-label="Wave to pay" value={waveId} onChange={e => setWaveId(e.target.value)}><option value="">Wave…</option>{waves.map(w => <option key={w.id} value={w.id}>{w.label}</option>)}</select>
          <button className="primary" disabled={busy || !waveId} onClick={() => guard(async () => { const b = await post(api, '/api/payout-batches', { wave_id: Number(waveId) }); await loadAll(); await openBatch(b.id); }, 'Batch created. A different administrator must approve it.')}>Create batch from approved interviews</button></div>
        <p className="muted">Includes approved, non-duplicate interviews in projects linked to the wave that are not already in another batch.</p></div>

      <div className="panel"><h3>Batches</h3>
        {batches.length === 0 ? <div className="empty">No payout batches yet.</div> : batches.map(b => <div className="form-row" key={b.id}>
          <div><b>Batch #{b.id}</b><small>{batchStatusLabel(b.status)} · {b.item_count} interviews · {formatNaira(b.total_ngn)} · {b.paid_count} paid</small></div>
          <button className="secondary" onClick={() => openBatch(b.id)}>Open</button></div>)}</div>

      {open && <div className="panel"><div className="section-head"><div><h3>Batch #{open.id} · {batchStatusLabel(open.status)}</h3><small>{open.item_count} interviews · {formatNaira(open.total_ngn)}</small></div><button className="text-btn" onClick={() => setOpen(null)}>Close</button></div>
        {missingBankNames(open.items).length > 0 && <p className="error">Bank details missing for: {missingBankNames(open.items).join(', ')}. Add them below or hold their items; the bank CSV will not export without them.</p>}
        <div className="actions">
          {canApproveBatch(open, user) && <button className="primary" disabled={busy} onClick={() => guard(async () => { await post(api, `/api/payout-batches/${open.id}/approve`); await refreshOpen(); }, 'Batch approved')}>Approve batch (second signature)</button>}
          {open.status === 'pending_approval' && !canApproveBatch(open, user) && <small className="muted">{open.created_by === user.id ? 'You created this batch, so a different administrator must approve it.' : 'Waiting for an administrator to approve.'}</small>}
          {canExportBatch(open, open.items) && <button className="secondary" onClick={exportBatch}>Download bank CSV</button>}
        </div>
        {open.items.map(item => { const actions = itemActions(item, open); return <div className="form-row" key={item.id}>
          <div><b>{item.enumerator_name}</b><small>Interview #{item.submission_id} · {formatNaira(item.amount_ngn)} · {item.status}{item.held_reason ? ` (${item.held_reason})` : ''}{item.payment_reference ? ` · ref ${item.payment_reference}` : ''}</small></div>
          {actions.includes('hold') && <><input aria-label={`Hold reason for item ${item.id}`} placeholder="Reason to hold" value={holdReasons[item.id] || ''} onChange={e => setHoldReasons({ ...holdReasons, [item.id]: e.target.value })} />
            <button className="secondary" disabled={busy || !(holdReasons[item.id] || '').trim()} onClick={() => guard(async () => { await post(api, `/api/payout-items/${item.id}/hold`, { reason: holdReasons[item.id] }); await refreshOpen(); }, 'Item held')}>Hold</button></>}
          {actions.includes('release') && <button className="secondary" disabled={busy} onClick={() => guard(async () => { await post(api, `/api/payout-items/${item.id}/release`); await refreshOpen(); }, 'Hold released')}>Release</button>}
          {actions.includes('mark-paid') && <><input aria-label={`Bank reference for item ${item.id}`} placeholder="Bank transfer reference" value={references[item.id] || ''} onChange={e => setReferences({ ...references, [item.id]: e.target.value })} />
            <button className="primary" disabled={busy || !(references[item.id] || '').trim()} onClick={() => guard(async () => { await post(api, `/api/payout-items/${item.id}/mark-paid`, { payment_reference: references[item.id] }); await refreshOpen(); }, 'Marked paid')}>Mark paid</button></>}
        </div>; })}
      </div>}

      <div className="panel"><h3>Enumerator bank details</h3>
        <p className="muted">Visible to finance and administrators only. Saved account numbers are never shown again; only the last 4 digits appear.</p>
        <div className="form-row"><select aria-label="Enumerator" value={bank.enumerator_id} onChange={e => setBank({ ...bank, enumerator_id: e.target.value })}><option value="">Enumerator…</option>{roster.map(r => <option key={r.id} value={r.id}>{r.name}{r.has_bank_details ? ' ✓' : ' (no bank details)'}</option>)}</select>
          <input aria-label="Bank name" placeholder="Bank name" value={bank.bank_name} onChange={e => setBank({ ...bank, bank_name: e.target.value })} />
          <input aria-label="Bank code" placeholder="Bank code" value={bank.bank_code} onChange={e => setBank({ ...bank, bank_code: e.target.value })} />
          <input aria-label="Account number" inputMode="numeric" maxLength="10" placeholder="10-digit account number" value={bank.account_number} onChange={e => setBank({ ...bank, account_number: e.target.value.replace(/\D/g, '') })} autoComplete="off" />
          <input aria-label="Account name" placeholder="Account name" value={bank.account_name} onChange={e => setBank({ ...bank, account_name: e.target.value })} />
          <button className="secondary" disabled={busy || !bank.enumerator_id || bank.account_number.length !== 10} onClick={() => guard(async () => { const { enumerator_id, ...rest } = bank; const saved = await api(`/api/enumerators/${enumerator_id}/bank-details`, { method: 'PUT', body: JSON.stringify(rest) }); setBank({ enumerator_id: '', bank_name: '', bank_code: '', account_number: '', account_name: '' }); await loadAll(); if (open) await openBatch(open.id); return saved; }, 'Bank details saved')}>Save</button></div></div>
    </>}
  </section>;
}
