import React, { useState } from 'react';
import { offlinePassphraseVault } from './offlineKeyVault.js';

export default function OfflineKeySettings({ scope }) {
  const [passphrase, setPassphrase] = useState('');
  const [visible, setVisible] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  const loadKey = async () => {
    setError('');
    setMessage('');
    try {
      const saved = await offlinePassphraseVault.read(scope);
      if (!saved) throw new Error('No protected offline key is saved for this account on this browser.');
      setPassphrase(saved);
      setVisible(true);
      return saved;
    } catch (loadError) {
      setError(loadError.message);
      return null;
    }
  };

  const copyKey = async () => {
    const value = passphrase || await loadKey();
    if (!value) return;
    try {
      if (!navigator.clipboard?.writeText) {
        throw new Error('Clipboard access is unavailable. Use View to copy the key manually.');
      }
      await navigator.clipboard.writeText(value);
      setMessage('Offline key copied to the clipboard.');
    } catch (copyError) {
      setError(copyError.message);
    }
  };

  return (
    <section className="panel">
      <h3>Offline data recovery</h3>
      <p className="muted">
        The generated key is kept in this browser&apos;s protected key vault and is never sent to the server.
        Save an authorized recovery copy before clearing this browser profile.
      </p>
      <div className="actions">
        <button className="secondary" onClick={loadKey}>View / Copy My Offline Key</button>
        <button className="secondary" onClick={copyKey}>Copy offline key</button>
        {visible && (
          <button className="secondary" onClick={() => { setVisible(false); setPassphrase(''); }}>
            Hide offline key
          </button>
        )}
      </div>
      {visible && (
        <label>
          Offline key
          <input type={visible ? 'text' : 'password'} value={passphrase} readOnly />
        </label>
      )}
      {message && <p role="status">{message}</p>}
      {error && <p className="error" role="alert">{error}</p>}
    </section>
  );
}
