export function needsManualCorrection(error) {
  return Number.isInteger(error?.status)
    && error.status >= 400
    && error.status < 500
    && error.status !== 401
    && error.status !== 408
    && error.status !== 429;
}

export function clearGpsAnswers(schema, answers) {
  const cleaned = { ...(answers || {}) };
  for (const field of schema?.fields || []) {
    if (field.type === 'gps' || field.type === 'geopoint') delete cleaned[field.name];
  }
  for (const group of schema?.groups || []) {
    if (group.type === 'repeat') {
      const rows = cleaned[group.name];
      if (Array.isArray(rows)) {
        cleaned[group.name] = rows.map(row => clearGpsAnswers(group, row));
      }
    } else {
      Object.assign(cleaned, clearGpsAnswers(group, cleaned));
    }
  }
  return cleaned;
}
