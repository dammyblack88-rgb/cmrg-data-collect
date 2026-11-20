import React, { useRef, useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';
import BackgroundVideo from './BackgroundVideo.jsx';
import CmrgBrandLogo from './CmrgBrandLogo.jsx';
import HelpAssistant from './HelpAssistant.jsx';

const requestedRoles = [
  'Enumerator',
  'Field Supervisor',
  'Research Manager',
  'Researcher / Survey Author',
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
  inviteCode,
  setInviteCode,
  requestedRole,
  setRequestedRole,
  onAuthenticate,
  mfaChallenge = '',
  setMfaChallenge = () => {},
  mfaCode = '',
  setMfaCode = () => {},
  onVerifyMfa = async () => {},
  onBootstrap,
  onRequestAccess,
  error,
  setError,
  message,
}) {
  const [submitting, setSubmitting] = useState(false);
  const [showPassword, setShowPassword] = useState(false);
  const [themeMode, setThemeMode] = useState(() => {
    try {
      return localStorage.getItem('cmrg-ui-theme') === 'dark' ? 'dark' : 'light';
    } catch {
      return document.documentElement.dataset.cmrgTheme === 'dark' ? 'dark' : 'light';
    }
  });
  const submittingRef = useRef(false);

  const changeMode = nextMode => {
    setMfaChallenge('');
    setMode(nextMode);
    setError('');
  };

  const emailIsValid = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
  const phoneIsValid = /^\+234[789]\d{9}$/.test(phone.trim());
  const passwordRequirements = [
    { label: 'Must contain 8 characters', valid: password.length >= 8 },
    { label: 'Must contain a letter', valid: /\p{L}/u.test(password) },
    { label: 'Must contain a number', valid: /\d/.test(password) },
  ];
  const passwordMeetsServerPolicy = mode === 'login'
    ? password.length > 0
    : mode === 'register'
      ? password.length >= 10 && passwordRequirements.every(rule => rule.valid)
      : password.length >= 12
        && /[A-Z]/.test(password)
        && /[a-z]/.test(password)
        && /\d/.test(password)
        && /[^A-Za-z0-9]/.test(password);
  const formIsValid = emailIsValid && passwordMeetsServerPolicy && (
    mode === 'login'
      ? true
      : fullName.trim().length >= 2
        && /^[a-z0-9-]{2,100}$/.test(slug)
        && (mode === 'register'
          ? orgName.trim().length >= 2
            && (!phone.trim() || phoneIsValid)
          : phoneIsValid
            && requestedRoles.includes(requestedRole))
  );

  const handleSubmit = async event => {
    event.preventDefault();
    if (submittingRef.current || !formIsValid) return;
    setError('');
    submittingRef.current = true;
    setSubmitting(true);
    const payload = mode === 'register'
      ? {
          organization_name: orgName,
          organization_slug: slug,
          full_name: fullName,
          email,
          phone,
          password,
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
      if (mode === 'register' || (mode === 'enumerator' && inviteCode.trim())) {
          await onBootstrap(payload);
      } else if (mode === 'enumerator') {
          await onRequestAccess({ ...payload, requested_role: requestedRole });
      } else {
          await onAuthenticate(payload);
      }
    } finally {
      submittingRef.current = false;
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

  const toggleThemeMode = () => {
    const nextMode = themeMode === 'dark' ? 'light' : 'dark';
    setThemeMode(nextMode);
    try {
      localStorage.setItem('cmrg-ui-theme', nextMode);
    } catch (storageError) {
      setError(`Appearance changed, but the preference could not be saved: ${storageError.message}`);
    }
    window.dispatchEvent(new CustomEvent('cmrg-theme-change', { detail: nextMode }));
  };

  return (
    <main className="auth-page">
      <aside className="auth-story" aria-label="CMRG fieldwork">
        <BackgroundVideo
          videoId="welcome"
          poster="/market-interview.jpg"
          className="auth-story-video"
          delayMs={1300}
        />
        <a className="site-brand" href="#top" onClick={event => { event.preventDefault(); onBack(); }}>
          <CmrgBrandLogo compact />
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
          <button
            className="cmrg-theme-toggle"
            type="button"
            onClick={toggleThemeMode}
            aria-label={themeMode === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
          >
            {themeMode === 'dark' ? '☀ Light mode' : '◐ Dark mode'}
          </button>
          <button className="auth-back" type="button" onClick={onBack}>
            <span aria-hidden="true">←</span> Back to CMRG Data Collect
          </button>

          <div className="auth-heading">
            <CmrgBrandLogo compact />
            <h2 id="auth-title">
              {mfaChallenge ? 'Verify your identity' : mode === 'login' ? 'Welcome back' : mode === 'register' ? 'Create your workspace' : 'Join your field team'}
            </h2>
          </div>
          <p className="auth-subtitle">
            {mfaChallenge
              ? 'Enter a current six-digit authenticator code or an unused recovery code.'
              : mode === 'login'
              ? 'Sign in to continue to your research workspace.'
              : mode === 'register'
                ? 'Set up a workspace for your research team.'
                : 'Use your workspace details and invitation to get started.'}
          </p>

          {mfaChallenge ? (
            <form
              className="auth-form"
              onSubmit={async event => {
                event.preventDefault();
                setSubmitting(true);
                try {
                  await onVerifyMfa();
                } finally {
                  setSubmitting(false);
                }
              }}
            >
              <label>
                Authenticator or recovery code
                <input
                  autoComplete="one-time-code"
                  autoFocus
                  inputMode="numeric"
                  value={mfaCode}
                  onChange={event => setMfaCode(event.target.value)}
                  placeholder="123456"
                  required
                />
              </label>
              {error && <p className="auth-error" role="alert">{error}</p>}
              <button className="auth-primary" type="submit" disabled={submitting}>
                {submitting ? 'Verifying…' : 'Verify and sign in'}
              </button>
              <button
                className="auth-secondary-link"
                type="button"
                onClick={() => {
                  setMfaChallenge('');
                  setMfaCode('');
                  setError('');
                }}
              >
                Cancel and return to sign in
              </button>
            </form>
          ) : <>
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
                      pattern="[a-z0-9\-]+"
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
                      pattern="\+234[789][0-9]{9}"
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
                        placeholder="Optional — leave blank to request admin approval"
                      />
                    </label>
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
              <span className="auth-password-control">
                <input
                  type={showPassword ? 'text' : 'password'}
                  autoComplete={mode === 'login' ? 'current-password' : 'new-password'}
                  minLength={mode === 'login' ? undefined : mode === 'register' ? 10 : 12}
                  value={password}
                  onChange={event => setPassword(event.target.value)}
                  placeholder={mode === 'login' ? 'Enter your password' : 'Enter a strong password'}
                  required
                />
                <button
                  type="button"
                  aria-label={showPassword ? 'Hide password' : 'Show password'}
                  aria-pressed={showPassword}
                  onClick={() => setShowPassword(value => !value)}
                >
                  {showPassword ? 'Hide' : 'Show'}
                </button>
              </span>
            </label>
            {mode !== 'login' && (
              <div className="auth-password-rules" aria-live="polite">
                {passwordRequirements.map(({ label, valid }) => (
                  <div className={valid ? 'is-valid' : ''} key={label}>
                    <span aria-hidden="true">{valid ? '✓' : '○'}</span>
                    {label}
                  </div>
                ))}
                <p>
                  {mode === 'register'
                    ? 'Workspace setup also requires at least 10 characters.'
                    : 'Join requests require 12+ characters, upper and lower case, a number, and a symbol.'}
                </p>
              </div>
            )}

            {error && <p className="auth-error" role="alert">{error}</p>}

            <button
              className="auth-primary"
              type="submit"
              disabled={submitting || !formIsValid}
              aria-busy={submitting}
            >
              {submitting
                ? <><span className="auth-spinner" aria-hidden="true" />Please wait…</>
                : mode === 'login'
                  ? 'Sign in to workspace'
                  : mode === 'register'
                    ? 'Create workspace'
                    : inviteCode.trim()
                      ? 'Join workspace'
                      : 'Request administrator approval'}
            </button>
          </form>
          </>}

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
      <HelpAssistant context="welcome" />
    </main>
  );
}
