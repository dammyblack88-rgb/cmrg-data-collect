import { useEffect, useMemo, useRef, useState } from 'react';

const PAGE_SIZE = 100;

export default function ExportCenter({
  api,
  download,
  setError,
  setNotice = () => {},
  canImport = false,
  onImported = () => {},
}) {
  const apiRef = useRef(api);
  apiRef.current = api;
  const [projects, setProjects] = useState([]);
  const [projectTotal, setProjectTotal] = useState(0);
  const [forms, setForms] = useState([]);
  const [projectId, setProjectId] = useState('');
  const [formId, setFormId] = useState('');
  const [reviewStatus, setReviewStatus] = useState('');
  const [dateFrom, setDateFrom] = useState('');
  const [dateTo, setDateTo] = useState('');
  const [loadingOptions, setLoadingOptions] = useState(true);
  const [loadingMoreProjects, setLoadingMoreProjects] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [importResult, setImportResult] = useState(null);

  useEffect(() => {
    let active = true;
    Promise.all([
      apiRef.current(`/api/projects?offset=0&limit=${PAGE_SIZE}`),
      apiRef.current('/api/forms?include_imported=true'),
    ]).then(([projectPage, formList]) => {
      if (!active) return;
      setProjects(projectPage.items || []);
      setProjectTotal(projectPage.total || 0);
      setForms(formList || []);
    }).catch(error => {
      if (active) setError(`Could not load export filters: ${error.message}`);
    }).finally(() => {
      if (active) setLoadingOptions(false);
    });
    return () => { active = false; };
  }, [setError]);

  const filteredForms = useMemo(() => (
    projectId
      ? forms.filter(form => String(form.project_id) === projectId)
      : forms
  ), [forms, projectId]);

  const loadMoreProjects = async () => {
    setLoadingMoreProjects(true);
    try {
      const page = await apiRef.current(
        `/api/projects?offset=${projects.length}&limit=${PAGE_SIZE}`,
      );
      setProjects(current => [...current, ...(page.items || [])]);
      setProjectTotal(page.total || 0);
    } catch (error) {
      setError(`Could not load more projects: ${error.message}`);
    } finally {
      setLoadingMoreProjects(false);
    }
  };

  const exportData = async format => {
    if (dateFrom && dateTo && dateFrom > dateTo) {
      setError('Export start date must not be after end date.');
      return;
    }
    const query = new URLSearchParams();
    if (projectId) query.set('project_id', projectId);
    if (formId) query.set('form_id', formId);
    if (reviewStatus) query.set('review_status', reviewStatus);
    if (dateFrom) query.set('date_from', dateFrom);
    if (dateTo) query.set('date_to', dateTo);
    const queryString = query.toString();
    const suffix = queryString ? `?${queryString}` : '';
    await download(`/api/submissions/export.${format}${suffix}`);
  };

  const importData = async event => {
    const file = event.target.files?.[0];
    if (!file) return;
    setImportResult(null);
    try {
      if (!canImport) throw new Error('Data import permission is required.');
      if (!projectId) throw new Error('Choose a project before importing submissions.');
      if (file.size > 20 * 1024 * 1024) {
        throw new Error('CSV and Excel imports must be 20 MB or smaller.');
      }
      if (!/\.(csv|xlsx)$/i.test(file.name)) {
        throw new Error('Choose a .csv or .xlsx submission file.');
      }
      setUploading(true);
      const body = new FormData();
      body.append('file', file);
      const result = await apiRef.current(
        `/api/projects/${projectId}/submissions/import`,
        { method: 'POST', body },
      );
      setImportResult(result);
      if (result.imported_count) {
        setNotice(
          `Imported ${result.imported_count} submission(s) into ${
            projects.find(project => String(project.id) === projectId)?.name
              || `Project #${projectId}`
          }.`,
        );
        onImported();
      } else {
        setNotice('No new rows were imported; this file was already loaded.');
      }
    } catch (error) {
      setError(`Could not import submission data: ${error.message}`);
    } finally {
      setUploading(false);
      event.target.value = '';
    }
  };

  return (
    <section className="panel" aria-labelledby="export-center-title">
      <h3 id="export-center-title">Data export centre</h3>
      <p className="muted">
        Download workspace-authorized submissions as CSV, Excel, JSON, GeoJSON,
        XML, SPSS, Stata, or a ZIP bundle containing the filtered CSV and verified media.
        Date filters use inclusive UTC calendar dates. Respondent
        answers may contain sensitive data; store exports only in approved
        locations. Download a questionnaire codebook for variable labels and
        coded choice values. SPSS and Stata files include labeled single-choice
        codes and one selected/not-selected variable per multiple-choice option.
        Repeated groups, media references, and structured answers remain JSON
        text and may need reshaping before analysis. Numeric analysis reports
        flag potential outliers without modifying source responses.
      </p>
      <div className="builder-controls">
        <label>
          Research project
          <select
            value={projectId}
            onChange={event => {
              setProjectId(event.target.value);
              setFormId('');
            }}
            disabled={loadingOptions}
          >
            <option value="">All projects</option>
            {projects.map(project => (
              <option key={project.id} value={project.id}>{project.name}</option>
            ))}
          </select>
        </label>
        <label>
          Questionnaire
          <select
            value={formId}
            onChange={event => setFormId(event.target.value)}
            disabled={loadingOptions}
          >
            <option value="">All questionnaires</option>
            {filteredForms.map(form => (
              <option key={form.id} value={form.id}>
                {form.title} · #{form.id}
              </option>
            ))}
          </select>
        </label>
        <label>
          Review status
          <select
            value={reviewStatus}
            onChange={event => setReviewStatus(event.target.value)}
          >
            <option value="">All statuses</option>
            <option value="pending">Pending</option>
            <option value="approved">Approved only</option>
            <option value="rejected">Rejected</option>
            <option value="needs_correction">Needs correction</option>
          </select>
        </label>
        <label>
          Submitted from (UTC)
          <input
            type="date"
            value={dateFrom}
            onChange={event => setDateFrom(event.target.value)}
          />
        </label>
        <label>
          Submitted through (UTC)
          <input
            type="date"
            value={dateTo}
            onChange={event => setDateTo(event.target.value)}
          />
        </label>
      </div>
      {projects.length < projectTotal && (
        <button
          className="text-btn"
          onClick={loadMoreProjects}
          disabled={loadingMoreProjects}
        >
          {loadingMoreProjects ? 'Loading projects…' : 'Load more projects'}
        </button>
      )}
      {formId && (
        <button
          className="secondary"
          onClick={() => download(`/api/forms/${formId}/codebook.json`)}
        >
          Download questionnaire codebook
        </button>
      )}
      {canImport && (
        <section className="panel" aria-labelledby="submission-import-title">
          <h4 id="submission-import-title">Upload / import CSV or Excel data</h4>
          <p className="muted">
            Import compatible CSV or Excel submission files into the selected project.
            Source columns are retained as labeled fields; GPS, repeated
            coordinates, missing audio references and interviewer metadata are
            checked locally. This import does not upload audio binaries.
          </p>
          <label className="upload">
            {uploading ? 'Importing…' : 'Choose CSV or XLSX file'}
            <input
              type="file"
              accept=".csv,.xlsx"
              onChange={importData}
              disabled={uploading || loadingOptions || !projectId}
              aria-label="Upload submission CSV or Excel file"
            />
          </label>
          {!projectId && (
            <p className="muted">Select a research project above to enable importing.</p>
          )}
          {importResult && (
            <div className="analysis-results" role="status" aria-live="polite">
              <p>
                <strong>{importResult.imported_count}</strong> imported ·{' '}
                <strong>{importResult.duplicate_count}</strong> already present
                {importResult.aligned_row_count
                  ? ` · ${importResult.aligned_row_count} rows aligned from omitted blank cells`
                  : ''}
              </p>
              <p className="muted">
                Mapped columns: {Object.entries(importResult.mapped_columns || {})
                  .map(([category, column]) => `${category.replaceAll('_', ' ')} → ${column}`)
                  .join(' · ') || 'No recognized import columns'}
              </p>
              {importResult.quality_flag_counts?.length > 0 && (
                <ul>
                  {importResult.quality_flag_counts.map(item => (
                    <li key={item.flag}>
                      {item.flag.replaceAll('_', ' ')}: {item.count}
                    </li>
                  ))}
                </ul>
              )}
              {importResult.warnings?.map((warning, index) => (
                <p className="muted" key={`${index}-${warning}`}>{warning}</p>
              ))}
            </div>
          )}
        </section>
      )}
      <div className="actions">
        <button className="secondary" onClick={() => exportData('csv')}>
          Download CSV
        </button>
        <button className="primary" onClick={() => exportData('xlsx')}>
          Download Excel
        </button>
        <button className="secondary" onClick={() => exportData('json')}>
          Download JSON
        </button>
        <button className="secondary" onClick={() => exportData('geojson')}>
          Download GeoJSON
        </button>
        <button className="secondary" onClick={() => exportData('sav')}>
          Download SPSS (.sav)
        </button>
        <button className="secondary" onClick={() => exportData('dta')}>
          Download Stata (.dta)
        </button>
        <button className="secondary" onClick={() => exportData('xml')}>
          Download XML
        </button>
        <button className="secondary" onClick={() => exportData('zip')}>
          Download ZIP (CSV + media)
        </button>
      </div>
    </section>
  );
}
