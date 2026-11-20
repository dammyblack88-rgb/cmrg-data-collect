import React, { useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';

const requestedRoles = [
  'Enumerator',
  'Field Supervisor',
  'Research Manager',
  'Data Analyst',
  'Situation Room Officer',
  'Administrator',
];

const mobileUrl = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(window.location.origin)
  ? ''
  : window.location.origin;

const modes = [
  ['login', 'Sign in'],
  ['register', 'Create workspace'],
  ['enumerator', 'Join as enumerator'],
];

export default function AuthPage({
  mode,
  setMode,
  onBack,
  email,
  setEmail,
  password,
  setPassword,
  fullName,
  setFullName,
  orgName,
  setOrgName,
  slug,
  setSlug,
  phone,
  setPhone,
  bootstrapToken,
  setBootstrapToken,
  inviteCode,
  setInviteCode,
  otpCode,
  setOtpCode,
  otpSent,
  setOtpSent,
  phoneVerified,
  setPhoneVerified,
  requestedRole,
  setRequestedRole,
  onRequestOtp,
  onVerifyOtp,
  onAuthenticate,
  onBootstrap,
  onRequestAccess,
  error,
  setError,
  message,
}) {
  const [submitting, setSubmitting] = useState(false);

  const changeMode = nextMode => {
    setMode(nextMode);
    setError('');
  };

  const handleSubmit = async event => {
    event.preventDefault();
    setError('');
    setSubmitting(true);
    const payload = mode === 'register'
      ? {
          organization_name: orgName,
          organization_slug: slug,
          full_name: fullName,
          email,
          phone,
          password,
          bootstrap_token: bootstrapToken,
        }
      : mode === 'enumerator'
        ? {
            organization_name: 'Existing workspace',
            organization_slug: slug,
            full_name: fullName,
            email,
            phone,
            password,
            role: 'enumerator',
            invite_code: inviteCode,
          }
        : { email, password };

    try {
      if (mode === 'register') {
          await onBootstrap(payload);
      } else if (mode === 'enumerator') {
          await onRequestAccess({ ...payload, requested_role: requestedRole });
      } else {
          await onAuthenticate(payload);
      }
    } finally {
      setSubmitting(false);
    }
  };

  const updatePhone = event => {
    setPhone(event.target.value);
    setPhoneVerified(false);
    setOtpSent(false);
    setOtpCode('');
    setError('');
  };

  return (
    <main className="auth-page">
      <aside className="auth-story" aria-label="CMRG fieldwork">
        <a className="site-brand" href="#top" onClick={event => { event.preventDefault(); onBack(); }}>
          <span className="brand-mark" aria-hidden="true">C</span>
          <span>
            <strong>CMRG <em>DATA COLLECT</em></strong>
            <small>REAL PEOPLE · REAL DATA</small>
          </span>
        </a>
        <div className="auth-story-copy">
          <p className="site-eyebrow">COMMUNICATION &amp; MARKETING RESEARCH GROUP</p>
          <h1>Research that<br />moves with <span>people.</span></h1>
          <p>Prepare your study, support your field team and keep every interview connected to the research behind it.</p>
          <ul className="auth-benefits">
            <li>One workspace for projects and questionnaires</li>
            <li>Field collection designed for changing connectivity</li>
            <li>Clear review and export workflows</li>
          </ul>
        </div>
        <div className="auth-story-footer">A connected research workspace from CMRG.</div>
      </aside>

      <section className="auth-form-panel" aria-labelledby="auth-title">
        <div className="auth-card">
          <button className="auth-back" type="button" onClick={onBack}>
            <span aria-hidden="true">←</span> Back to CMRG Data Collect
          </button>

          <div className="auth-heading">
            <span className="brand-mark" aria-hidden="true">C</span>
            <h2 id="auth-title">
              {mode === 'login' ? 'Welcome back' : mode === 'register' ? 'Create your workspace' : 'Join your field team'}
            </h2>
          </div>
          <p className="auth-subtitle">
            {mode === 'login'
              ? 'Sign in to continue to your research workspace.'
              : mode === 'register'
                ? 'Set up a workspace for your research team.'
                : 'Use your workspace details and invitation to get started.'}
          </p>

          <div className="auth-tabs" role="tablist" aria-label="Account options">
            {modes.map(([value, label]) => (
              <button
                type="button"
                role="tab"
                aria-selected={mode === value}
                className={mode === value ? 'active' : ''}
                key={value}
                onClick={() => changeMode(value)}
              >
                {label}
              </button>
            ))}
          </div>

          <form className="auth-form" onSubmit={handleSubmit}>
            {mode !== 'login' && (
              <>
                <label>
                  Full name
                  <input
                    autoComplete="name"
                    value={fullName}
                    onChange={event => setFullName(event.target.value)}
                    placeholder="Your name"
                    required
                  />
                </label>

                {mode === 'register' && (
                  <>
                    <label>
                      Organisation name
                      <input
                        autoComplete="organization"
                        value={orgName}
                        onChange={event => setOrgName(event.target.value)}
                        placeholder="Your research organisation"
                        required
                      />
                    </label>
                    <label>
                      Platform bootstrap token
                      <input
                        type="password"
                        autoComplete="off"
                        value={bootstrapToken}
                        onChange={event => setBootstrapToken(event.target.value)}
                        placeholder="Only for the configured platform owner"
                      />
                    </label>
                  </>
                )}

                <div className="auth-field-grid">
                  <label>
                    Workspace URL slug
                    <input
                      autoComplete="organization"
                      value={slug}
                      onChange={event => setSlug(event.target.value.toLowerCase().replace(/[^a-z0-9-]/g, ''))}
                      placeholder="your-workspace"
                      pattern="[a-z0-9-]+"
                      required
                    />
                  </label>
                  <label>
                    Phone number
                    <input
                      type="tel"
                      autoComplete="tel"
                      value={phone}
                      onChange={updatePhone}
                      placeholder="+2348012345678"
                      required={mode === 'enumerator'}
                    />
                  </label>
                </div>

                {mode === 'enumerator' && (
                  <>
                    <label>
                      Requested role
                      <select value={requestedRole} onChange={event => setRequestedRole(event.target.value)} required>
                        {requestedRoles.map(role => <option value={role} key={role}>{role}</option>)}
                      </select>
                    </label>
                    <label>
                      Workspace invitation code
                      <input
                        autoComplete="off"
                        value={inviteCode}
                        onChange={event => setInviteCode(event.target.value.toUpperCase())}
                        placeholder="Enter the code from your administrator"
                        required
                      />
                    </label>
                    <div className="auth-inline">
                      <label>
                        SMS verification code
                        <input
                          inputMode="numeric"
                          autoComplete="one-time-code"
                          maxLength={6}
                          value={otpCode}
                          onChange={event => setOtpCode(event.target.value.replace(/\D/g, '').slice(0, 6))}
                          placeholder={otpSent ? '6-digit code' : 'Request a code first'}
                          disabled={!otpSent || phoneVerified}
                        />
                      </label>
                      <button type="button" onClick={onRequestOtp} disabled={phoneVerified}>
                        {otpSent ? 'Resend code' : 'Send code'}
                      </button>
                      {otpSent && !phoneVerified && (
                        <button type="button" onClick={onVerifyOtp}>Verify</button>
                      )}
                    </div>
                    {phoneVerified && <p className="auth-success">Phone number verified.</p>}
                  </>
                )}
              </>
            )}

            <label>
              Email address
              <input
                type="email"
                autoComplete="email"
                value={email}
                onChange={event => setEmail(event.target.value)}
                placeholder="you@organisation.org"
                required
              />
            </label>
            <label>
              Password
              <input
                type="password"
                autoComplete={mode === 'login' ? 'current-password' : 'new-password'}
                minLength={mode === 'login' ? undefined : 10}
                value={password}
                onChange={event => setPassword(event.target.value)}
                placeholder={mode === 'login' ? 'Enter your password' : 'At least 10 characters'}
                required
              />
            </label>

            {error && <p className="auth-error" role="alert">{error}</p>}

            <button className="auth-primary" type="submit" disabled={submitting}>
              {submitting
                ? 'Please wait…'
                : mode === 'login'
                  ? 'Sign in to workspace'
                  : mode === 'register'
                    ? 'Create workspace'
                    : phoneVerified
                      ? 'Create enumerator account'
                      : 'Verify your phone to continue'}
            </button>
          </form>

          {message && <p className="auth-success" role="status">{message}</p>}
          <p className="auth-security-note">
            <span aria-hidden="true">◈</span>
            <span><strong>Private workspace access.</strong> Sign in with the account provided for your organisation.</span>
          </p>
          <details className="auth-qr">
            <summary>Install CMRG Data Collect on a mobile device</summary>
            <div className="auth-qr-content">
              {mobileUrl
                ? <QRCodeSVG value={mobileUrl} size={68} aria-label="QR code for this app" />
                : <span>Mobile installation links become available after deployment to a public HTTPS address.</span>}
              {mobileUrl && <span>Scan this code to open the app on your device.</span>}
            </div>
          </details>
        </div>
      </section>
    </main>
  );
}
