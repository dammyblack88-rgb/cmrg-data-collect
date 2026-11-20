import { useEffect, useMemo, useRef, useState } from 'react';

const PAGE_SIZE = 100;

export default function ExportCenter({ api, download, setError }) {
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

  useEffect(() => {
    let active = true;
    Promise.all([
      apiRef.current(`/api/projects?offset=0&limit=${PAGE_SIZE}`),
      apiRef.current('/api/forms'),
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

  return (
    <section className="panel" aria-labelledby="export-center-title">
      <h3 id="export-center-title">Data export centre</h3>
      <p className="muted">
        Download workspace-authorized submissions as CSV, Excel, JSON, GeoJSON
        or XML. Date filters use inclusive UTC calendar dates. Respondent
        answers may contain sensitive data; store exports only in approved
        locations. Download a questionnaire codebook for variable labels and
        coded choice values; numeric analysis reports flag potential outliers
        without modifying source responses.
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
        <button className="secondary" onClick={() => exportData('xml')}>
          Download XML
        </button>
      </div>
    </section>
  );
}
