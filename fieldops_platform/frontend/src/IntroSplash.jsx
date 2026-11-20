import React, { useEffect, useState } from 'react';

export default function IntroSplash() {
  const [visible, setVisible] = useState(() => {
    try {
      if (sessionStorage.getItem('cmrg-intro-seen') === 'true') return false;
      sessionStorage.setItem('cmrg-intro-seen', 'true');
    } catch {
      return true;
    }
    return true;
  });

  useEffect(() => {
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const timer = window.setTimeout(() => setVisible(false), reducedMotion ? 50 : 1550);
    return () => window.clearTimeout(timer);
  }, []);

  if (!visible) return null;

  return (
    <div className="intro-splash" role="status" aria-label="Opening CMRG Data Collect">
      <div className="intro-splash-content">
        <span className="brand-mark" aria-hidden="true">C</span>
        <strong>CMRG <em>DATA COLLECT</em></strong>
        <span>REAL PEOPLE · REAL DATA</span>
      </div>
    </div>
  );
}
