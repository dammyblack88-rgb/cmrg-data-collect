import React, { useEffect, useState } from 'react';
import CmrgBrandLogo from './CmrgBrandLogo.jsx';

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
    const timer = window.setTimeout(() => setVisible(false), reducedMotion ? 50 : 1200);
    return () => window.clearTimeout(timer);
  }, []);

  if (!visible) return null;

  return (
    <div className="intro-splash" role="status" aria-label="Opening CMRG Data Collect">
      <div className="intro-splash-content">
        <CmrgBrandLogo />
        <span>Initializing field workspace</span>
      </div>
    </div>
  );
}
