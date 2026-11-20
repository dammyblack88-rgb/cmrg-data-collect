import React, { useEffect, useState } from 'react';

const fieldSteps = [
  {
    icon: '▤',
    title: 'Confirm assignments and download forms',
    detail: 'Open your assigned project and use Get Blank Form / Updates while connected before leaving for the field.',
  },
  {
    icon: '⌖',
    title: 'Prepare location access',
    detail: 'Turn on device Location and grant precise location permission. Ask a supervisor before enabling live sharing. Delivery can depend on OS permissions; app-killed tracking is not guaranteed.',
  },
  {
    icon: '▣',
    title: 'Collect offline and save drafts',
    detail: 'Open a downloaded questionnaire and save progress as a draft. Keep the app installed and do not clear local app data until records have synced or been exported.',
  },
  {
    icon: '◉',
    title: 'Capture evidence with care',
    detail: 'Capture only the photo, audio, or GPS evidence requested by the study. Pause and resume audio using the recording controls; keep recordings concise for reliable transfer.',
  },
  {
    icon: '⇅',
    title: 'Reconnect, sync, and confirm',
    detail: 'When online, send finalized forms and check the receipt or any validation message. A queued record is not proof that the server accepted it.',
  },
  {
    icon: '↧',
    title: 'Export a recovery copy',
    detail: 'Use ZIP/CSV export when needed and verify the archive includes its referenced media before transferring it through an approved secure channel.',
  },
];

const consoleSteps = [
  {
    icon: '▤',
    title: 'Create a project and questionnaire',
    detail: 'Set up the study, build or import a questionnaire, check its logic, and publish the version intended for collection.',
  },
  {
    icon: '♟',
    title: 'Assign the field team',
    detail: 'Select the project, published questionnaire, enumerators, and targets. Confirm each person sees only their authorized assignments.',
  },
  {
    icon: '⌖',
    title: 'Monitor field activity',
    detail: 'The Situation Room refreshes operational data and shows received locations, movement trails, submission counts, and stale/offline states. Location is available only when an enumerator has enabled sharing and the device can deliver it.',
  },
  {
    icon: '◉',
    title: 'Review evidence and quality',
    detail: 'Open submissions to inspect answers, GPS metadata, linked media, and validation flags. Review decisions and charts are based on server-received records, not unsynced device drafts.',
  },
  {
    icon: '↧',
    title: 'Export for analysis',
    detail: 'Use the export and analysis tools for received data. Reconcile exported counts with the selected project, date range, and review status before reporting.',
  },
];

function GuideIllustration({ step, index, total }) {
  return (
    <div className="field-guide-illustration" aria-hidden="true">
      <div className="field-guide-phone">
        <span className="field-guide-phone-camera" />
        <span className="field-guide-phone-brand">CMRG</span>
        <span className="field-guide-phone-card" />
        <span className="field-guide-phone-card short" />
        <span className="field-guide-phone-action">{step.icon}</span>
        <svg className="field-guide-pointer" viewBox="0 0 42 54">
          <path d="M12 5c0-3 5-3 5 0v19l2-4c1-3 6-2 5 2l-1 4 2-3c2-3 6 0 4 3l-1 3c3-2 6 1 4 4l-7 12c-2 4-5 6-10 5l-8-2c-4-1-6-4-6-8V25c0-4 5-4 5 0v7z" />
        </svg>
      </div>
      <div className="field-guide-progress" aria-label={`Step ${index + 1} of ${total}`}>
        {Array.from({ length: total }, (_, dot) => (
          <i key={dot} className={dot === index ? 'active' : ''} />
        ))}
      </div>
    </div>
  );
}

export default function FieldGuide({ open, onClose, role }) {
  const steps = role === 'enumerator' ? fieldSteps : consoleSteps;
  const [index, setIndex] = useState(0);

  useEffect(() => {
    if (!open) return undefined;
    const handleKeyDown = event => {
      if (event.key === 'Escape') onClose();
      if (event.key === 'ArrowRight') setIndex(current => Math.min(current + 1, steps.length - 1));
      if (event.key === 'ArrowLeft') setIndex(current => Math.max(current - 1, 0));
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [open, onClose, steps.length]);

  useEffect(() => setIndex(0), [role]);

  if (!open) return null;
  const step = steps[index];

  return (
    <div className="field-guide-backdrop" onMouseDown={event => {
      if (event.target === event.currentTarget) onClose();
    }}>
      <section
        className="field-guide-dialog"
        role="dialog"
        aria-modal="true"
        aria-labelledby="field-guide-title"
      >
        <header className="field-guide-header">
          <div>
            <p className="field-guide-kicker">CMRG DATA COLLECT · QUICK GUIDE</p>
            <h2 id="field-guide-title">{role === 'enumerator' ? 'Field collection' : 'Research console'}</h2>
          </div>
          <button type="button" className="field-guide-close" onClick={onClose} aria-label="Close guide">×</button>
        </header>
        <GuideIllustration step={step} index={index} total={steps.length} />
        <article className="field-guide-step" aria-live="polite">
          <span className="field-guide-step-icon">{step.icon}</span>
          <p>STEP {String(index + 1).padStart(2, '0')} / {String(steps.length).padStart(2, '0')}</p>
          <h3>{step.title}</h3>
          <p className="field-guide-detail">{step.detail}</p>
        </article>
        <footer className="field-guide-actions">
          <button type="button" className="field-guide-secondary" onClick={() => setIndex(current => Math.max(current - 1, 0))} disabled={index === 0}>
            Back
          </button>
          <button type="button" className="field-guide-primary" onClick={() => index === steps.length - 1 ? onClose() : setIndex(current => current + 1)}>
            {index === steps.length - 1 ? 'Done' : 'Next step'}
          </button>
        </footer>
      </section>
    </div>
  );
}
