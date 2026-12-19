import React from 'react';

export default function CmrgBrandLogo({ compact = false, animated = true }) {
  return (
    <span
      className={`cmrg-brand-logo${compact ? ' is-compact' : ''}`}
      aria-label="CMRG Ltd, registration RC37852"
    >
      <span className="cmrg-brand-copy">
        <strong>CMRG Ltd</strong>
        <small>RC37852</small>
      </span>
      <span className={`cmrg-data-matrix${animated ? ' is-animated' : ''}`} aria-hidden="true">
        {Array.from({ length: 6 }, (_, index) => (
          <i key={index} style={{ '--matrix-index': index }} />
        ))}
      </span>
    </span>
  );
}
