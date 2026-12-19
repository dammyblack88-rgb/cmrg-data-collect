import React, { useEffect, useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';
import CmrgBrandLogo from './CmrgBrandLogo.jsx';
import { detectInstallPlatform } from './installPlatform.mjs';

export default function InstallPage() {
  const [releases, setReleases] = useState({ android: null, windows: null });
  const [errors, setErrors] = useState({});
  const [platform] = useState(() => detectInstallPlatform({
    userAgent: navigator.userAgent,
    platform: navigator.platform,
    maxTouchPoints: navigator.maxTouchPoints,
  }));
  const installUrl = `${window.location.origin}/install`;
  const portalUrl = `${window.location.origin}/`;

  useEffect(() => {
    let active = true;
    const endpoints = {
      android: '/api/install/release',
      windows: '/api/install/windows-release',
    };
    Promise.all(Object.entries(endpoints).map(async ([name, endpoint]) => {
      try {
        const response = await fetch(endpoint, { credentials: 'same-origin' });
        if (!response.ok) throw new Error(`Could not check for a ${name} release.`);
        const release = await response.json();
        if (active) setReleases(current => ({ ...current, [name]: release }));
      } catch (requestError) {
        if (active) {
          setErrors(current => ({ ...current, [name]: requestError.message }));
        }
      }
    }));
    return () => { active = false; };
  }, []);

  const androidRelease = releases.android;
  const windowsRelease = releases.windows;
  const actionStyle = {
    display: 'block',
    padding: '16px 20px',
    borderRadius: 14,
    background: '#F04E45',
    color: '#fff',
    fontWeight: 700,
    textDecoration: 'none',
  };
  const panelStyle = {
    marginTop: 20,
    padding: 18,
    borderRadius: 14,
    background: '#F4F6F8',
    textAlign: 'left',
    lineHeight: 1.6,
  };

  return (
    <main style={{
      minHeight: '100vh',
      display: 'grid',
      placeItems: 'center',
      padding: 24,
      background: '#F4F6F8',
      color: '#0D0F12',
      fontFamily: 'system-ui, sans-serif',
    }}>
      <section style={{
        width: 'min(100%, 620px)',
        padding: 32,
        borderRadius: 24,
        background: '#fff',
        boxShadow: '0 20px 60px rgba(20, 38, 70, .12)',
        textAlign: 'center',
      }}>
        <CmrgBrandLogo />
        <p style={{ margin: 0, color: '#667085', letterSpacing: '.08em' }}>
          CMRG DATA COLLECT
        </p>
        <h1 style={{ margin: '12px 0', fontSize: 'clamp(1.7rem, 7vw, 2.4rem)' }}>
          Install the field app
        </h1>
        <p style={{ color: '#667085', lineHeight: 1.6 }}>
          Open this same secure link on your device, or scan the QR code to
          continue to the correct download instructions.
        </p>
        <div style={{ margin: '20px auto', width: 'fit-content', padding: 12, border: '1px solid #e4e7ec', borderRadius: 16 }}>
          <QRCodeSVG value={installUrl} size={180} level="M" includeMargin />
          <small style={{ display: 'block', color: '#667085' }}>Scan to open this installer page</small>
        </div>

        {(platform === 'android' || platform === 'ios') && (
          <section aria-labelledby="mobile-install-heading">
            <h2 id="mobile-install-heading" style={{ fontSize: 20 }}>
              {platform === 'android' ? 'Android installation' : 'iPhone / iPad'}
            </h2>
            {platform === 'android' ? (
              <>
                {errors.android && <p role="alert" style={{ color: '#B4232F' }}>{errors.android}</p>}
                {androidRelease?.available ? (
                  <>
                    <a href={androidRelease.download_url} style={actionStyle}>
                      Download &amp; Install Android App (.apk)
                    </a>
                    <small style={{ display: 'block', marginTop: 10, color: '#667085' }}>
                      {androidRelease.filename} · {(androidRelease.size_bytes / 1024 / 1024).toFixed(1)} MB
                    </small>
                    <ol style={panelStyle}>
                      <li>Tap <strong>Download</strong> and wait for Chrome to finish.</li>
                      <li>Open the downloaded APK and follow Android's install prompt. If asked, allow Chrome to install this trusted CMRG package.</li>
                    </ol>
                  </>
                ) : androidRelease?.available === false ? (
                  <p role="status" style={panelStyle}>
                    No Android APK release is available on this server yet. Upload a signed APK to the server's <code>releases/</code> directory.
                  </p>
                ) : !errors.android ? (
                  <p role="status">Checking for the latest Android release…</p>
                ) : null}
              </>
            ) : (
              <>
                <a href={portalUrl} style={actionStyle}>Open CMRG Web Portal</a>
                <ol style={panelStyle}>
                  <li>Open the portal in <strong>Safari</strong>, tap the Share icon <strong>↑</strong>.</li>
                  <li>Choose <strong>Add to Home Screen</strong> to add the web portal icon.</li>
                </ol>
                <p role="note" style={{ color: '#8A4B08', textAlign: 'left' }}>
                  This adds the web portal, not an iOS field-collection app. The current Flutter web build does not provide durable offline draft storage; use the native iOS app when it is distributed.
                </p>
              </>
            )}
          </section>
        )}

        {(platform === 'windows' || platform === 'desktop') && (
          <section aria-labelledby="desktop-install-heading">
            <h2 id="desktop-install-heading" style={{ fontSize: 20 }}>Desktop access</h2>
            <a href={portalUrl} style={actionStyle}>Open Situation Room Web Portal</a>
            <div style={panelStyle}>
              {errors.windows && <p role="alert" style={{ color: '#B4232F' }}>{errors.windows}</p>}
              {windowsRelease?.available ? (
                <>
                  <a href={windowsRelease.download_url} style={actionStyle}>
                    Download Windows Desktop App (.zip)
                  </a>
                  <small style={{ display: 'block', marginTop: 10, color: '#667085' }}>
                    {windowsRelease.filename} · {(windowsRelease.size_bytes / 1024 / 1024).toFixed(1)} MB
                  </small>
                </>
              ) : windowsRelease?.available === false ? (
                <p role="status" style={{ margin: 0 }}>
                  Windows desktop packaging is not available yet. The Flutter Windows target must be built and a release ZIP uploaded before download is enabled.
                </p>
              ) : !errors.windows ? (
                <p role="status" style={{ margin: 0 }}>Checking for a Windows desktop release…</p>
              ) : null}
            </div>
          </section>
        )}
      </section>
    </main>
  );
}
