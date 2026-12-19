import React, { useState } from 'react';
import CmrgBrandLogo from './CmrgBrandLogo.jsx';

export default function StaffInvitationAccept({ token, api, onAccepted, onCancel, setError }) {
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const acceptInvitation = async event => {
    event.preventDefault();
    setError('');
    if (password !== confirmPassword) {
      setError('Passwords do not match.');
      return;
    }
    setSubmitting(true);
    try {
      const result = await api('/api/auth/staff-invitations/accept', {
        method: 'POST',
        body: JSON.stringify({ token, password, confirm_password: confirmPassword }),
      });
      onAccepted(result);
    } catch (error) {
      setError(error.message);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <main className="auth-page">
      <section className="auth-form-panel">
        <div className="auth-card">
          <div className="auth-heading">
            <CmrgBrandLogo compact />
            <h2>Accept staff invitation</h2>
          </div>
          <p className="auth-subtitle">
            Set a strong password to accept this individual invitation. The
            emailed link verifies access to the invited email address and can
            only be used once.
          </p>
          <form className="auth-form" onSubmit={acceptInvitation}>
            <label>
              New password
              <input
                type="password"
                autoComplete="new-password"
                minLength={12}
                maxLength={72}
                required
                value={password}
                onChange={event => setPassword(event.target.value)}
              />
              <small>Use at least 12 characters with uppercase, lowercase, a number, and a symbol.</small>
            </label>
            <label>
              Confirm password
              <input
                type="password"
                autoComplete="new-password"
                minLength={12}
                maxLength={72}
                required
                value={confirmPassword}
                onChange={event => setConfirmPassword(event.target.value)}
              />
            </label>
            <button className="primary wide" type="submit" disabled={submitting}>
              {submitting ? 'Accepting invitation…' : 'Accept invitation'}
            </button>
            <button className="text-btn" type="button" onClick={onCancel}>
              Return to sign in
            </button>
          </form>
        </div>
      </section>
    </main>
  );
}
