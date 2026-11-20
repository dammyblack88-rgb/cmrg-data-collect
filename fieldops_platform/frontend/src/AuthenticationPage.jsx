import React, { useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';

const departments = [
  'Research and Project Management',
  'Field Operations',
  'Data Processing and Analytics',
  'Situation Room',
  'Quality Assurance',
  'Administration',
  'IT and Technical Support',
];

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

export default function AuthenticationPage({
  mode,
  setMode,
  onBack,
  email,
  setEmail,
  password,
  setPassword,
  recoveryToken,
  onAuthenticate,
  onRequestAccess,
  onRequestReset,
  onResetPassword,
  onResendVerification,
  onSubmitInformation,
  error,
  setError,
  message,
}) {
  const [fullName, setFullName] = useState('');
  const [confirmEmail, setConfirmEmail] = useState('');
  const [department, setDepartment] = useState('');
  const [requestedRole, setRequestedRole] = useState('');
  const [reason, setReason] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [phone, setPhone] = useState('');
  const [rememberDevice, setRememberDevice] = useState(false);
  const [showPassword, setShowPassword] = useState(false);
  const [additionalInformation, setAdditionalInformation] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const changeMode = nextMode => {
    setMode(nextMode);
    setError('');
  };

  const submit = async event => {
    event.preventDefault();
    setError('');
    setSubmitting(true);
    try {
      if (mode === 'register') {
        await onRequestAccess({
          full_name: fullName,
          email,
          confirm_email: confirmEmail,
          phone,
          department,
          requested_role: requestedRole,
          reason,
          password,
          confirm_password: confirmPassword,
        });
      } else if (mode === 'forgot') {
        await onRequestReset(email);
      } else if (mode === 'reset') {
        await onResetPassword({ token: recoveryToken, password, confirm_password: confirmPassword });
      } else if (mode === 'information') {
        await onSubmitInformation({ email, password, additional_information: additionalInformation });
      } else if (mode === 'resend') {
        await onResendVerification({ email, password });
      } else if (mode === 'login') {
        await onAuthenticate({ email, password, remember_device: rememberDevice });
      }
    } finally {
      setSubmitting(false);
    }
  };

  const title = {
    login: 'Welcome back',
    register: 'Request CMRG access',
    forgot: 'Reset your password',
    reset: 'Choose a new password',
    verify: 'Confirming your email',
    information: 'Respond to CMRG',
    resend: 'Resend verification email',
  }[mode] || 'CMRG Data Collect';
  const isPasswordForm = ['login', 'register', 'reset', 'information', 'resend'].includes(mode);
  const isRegistration = mode === 'register';
  const mobileInstallUrl = mobileUrl || '';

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
            <h2 id="auth-title">{title}</h2>
          </div>
          <p className="auth-subtitle">
            {mode === 'login' && 'Sign in to your CMRG staff workspace.'}
            {isRegistration && 'Access is reviewed by an authorised CMRG administrator before an account is activated.'}
            {mode === 'forgot' && 'Enter your account email. If eligible, reset instructions will be sent.'}
            {mode === 'reset' && 'Use a strong password that you have not used before.'}
            {mode === 'verify' && 'Please wait while CMRG confirms the email address.'}
            {mode === 'information' && 'Sign in with the email and password used for your request, then provide the requested details.'}
            {mode === 'resend' && 'Use the email and password from your unverified access request.'}
          </p>

          {(mode === 'login' || isRegistration) && (
            <div className="auth-tabs" role="tablist" aria-label="Account options">
              <button type="button" role="tab" aria-selected={mode === 'login'} className={mode === 'login' ? 'active' : ''} onClick={() => changeMode('login')}>Sign in</button>
              <button type="button" role="tab" aria-selected={isRegistration} className={isRegistration ? 'active' : ''} onClick={() => changeMode('register')}>Request access</button>
            </div>
          )}

          {mode === 'verify' ? (
            <p className="auth-success" role="status">{message || 'Email verification is being checked…'}</p>
          ) : (
            <form className="auth-form" onSubmit={submit}>
              {isRegistration && (
                <>
                  <label>
                    Full name
                    <input autoComplete="name" value={fullName} onChange={event => setFullName(event.target.value)} required maxLength={160} />
                  </label>
                  <div className="auth-fixed-workspace">
                    <strong>CMRG staff workspace</strong>
                    <span>Communication and Marketing Research Group Limited</span>
                    <small>Fixed organisation · No public workspace creation</small>
                  </div>
                  <div className="auth-field-grid">
                    <label>
                      Department
                      <select value={department} onChange={event => setDepartment(event.target.value)} required>
                        <option value="">Select department</option>
                        {departments.map(item => <option key={item} value={item}>{item}</option>)}
                      </select>
                    </label>
                    <label>
                      Requested role
                      <select value={requestedRole} onChange={event => setRequestedRole(event.target.value)} required>
                        <option value="">Select requested role</option>
                        {requestedRoles.map(item => <option key={item} value={item}>{item}</option>)}
                      </select>
                    </label>
                  </div>
                  <label>
                    Why do you need CMRG access? <span className="auth-optional">(optional)</span>
                    <textarea rows="3" maxLength={2000} value={reason} onChange={event => setReason(event.target.value)} />
                  </label>
                </>
              )}

              {mode !== 'reset' && (
                <label>
                  Email address
                  <input type="email" autoComplete="email" value={email} onChange={event => setEmail(event.target.value)} required maxLength={255} />
                </label>
              )}
              {isRegistration && (
                <label>
                  Confirm email address
                  <input type="email" autoComplete="email" value={confirmEmail} onChange={event => setConfirmEmail(event.target.value)} required maxLength={255} />
                </label>
              )}
              {isRegistration && (
                <label>
                  Phone number <span className="auth-optional">(optional)</span>
                  <input type="tel" autoComplete="tel" value={phone} onChange={event => setPhone(event.target.value)} maxLength={40} />
                </label>
              )}
              {isPasswordForm && (
                <>
                  <label>
                    Password
                    <span className="auth-password-control">
                      <input
                        type={showPassword ? 'text' : 'password'}
                        autoComplete={mode === 'login' || mode === 'information' || mode === 'resend' ? 'current-password' : 'new-password'}
                        minLength={mode === 'login' || mode === 'information' || mode === 'resend' ? undefined : 12}
                        value={password}
                        onChange={event => setPassword(event.target.value)}
                        required
                      />
                      <button type="button" aria-label={showPassword ? 'Hide password' : 'Show password'} onClick={() => setShowPassword(value => !value)}>
                        {showPassword ? 'Hide' : 'Show'}
                      </button>
                    </span>
                  </label>
                  {(isRegistration || mode === 'reset') && (
                    <>
                      <label>
                        Confirm password
                        <input type={showPassword ? 'text' : 'password'} autoComplete="new-password" minLength={12} value={confirmPassword} onChange={event => setConfirmPassword(event.target.value)} required />
                      </label>
                      <small className="auth-help">At least 12 characters with uppercase, lowercase, a number and a symbol.</small>
                    </>
                  )}
                </>
              )}
              {mode === 'information' && (
                <label>
                  Additional information
                  <textarea rows="4" maxLength={2000} value={additionalInformation} onChange={event => setAdditionalInformation(event.target.value)} required />
                </label>
              )}
              {mode === 'login' && (
                <label className="auth-check">
                  <input type="checkbox" checked={rememberDevice} onChange={event => setRememberDevice(event.target.checked)} />
                  <span>Remember this device for 30 days</span>
                </label>
              )}

              {error && <p className="auth-error" role="alert">{error}</p>}
              {message && <p className="auth-success" role="status">{message}</p>}
              <button className="auth-primary" type="submit" disabled={submitting}>
                {submitting ? 'Please wait…' : mode === 'login' ? 'Sign in to CMRG' : isRegistration ? 'Submit access request' : mode === 'forgot' ? 'Send reset instructions' : mode === 'reset' ? 'Update password' : mode === 'information' ? 'Send information to CMRG' : mode === 'resend' ? 'Resend verification email' : 'Continue'}
              </button>
            </form>
          )}

          {mode === 'login' && (
            <div className="auth-links">
              <button type="button" onClick={() => changeMode('forgot')}>Forgot password?</button>
              <button type="button" onClick={() => changeMode('resend')}>Resend verification email</button>
              <button type="button" onClick={() => changeMode('information')}>Respond to an information request</button>
            </div>
          )}

          {mode !== 'login' && mode !== 'register' && mode !== 'verify' && (
            <button type="button" className="auth-secondary-link" onClick={() => changeMode('login')}>Return to sign in</button>
          )}

          <p className="auth-security-note">
            <span aria-hidden="true">◈</span>
            <span><strong>Private CMRG workspace.</strong> New accounts require email verification and administrator approval.</span>
          </p>
          <details className="auth-qr">
            <summary>Install CMRG Data Collect on a mobile device</summary>
            <div className="auth-qr-content">
              {mobileInstallUrl
                ? <QRCodeSVG value={mobileInstallUrl} size={68} aria-label="QR code for the CMRG mobile web app" />
                : <span>Mobile installation links become available after deployment to a public HTTPS address.</span>}
              {mobileInstallUrl && <span>Scan to open the CMRG mobile web app. Use your browser’s Add to Home Screen / Install option.</span>}
            </div>
          </details>
        </div>
      </section>
    </main>
  );
}
