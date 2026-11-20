import { useEffect, useMemo, useRef, useState } from 'react';
import {
  CrossTabVisualization,
  ExecutiveSummaryCharts,
  FrequencyVisualization,
  GeographicVisualization,
  NumericHistogram,
  NumericRelationshipChart,
} from './ResearchCharts.jsx';
import { analysisReportCsv, buildAnalysisReport } from './analysisData.js';

export default function AnalysisCenter({ api, setError }) {
  const apiRef = useRef(api);
  apiRef.current = api;
  const [projects, setProjects] = useState([]);
  const [projectTotal, setProjectTotal] = useState(0);
  const [forms, setForms] = useState([]);
  const [versions, setVersions] = useState([]);
  const [projectId, setProjectId] = useState('');
  const [formId, setFormId] = useState('');
  const [versionId, setVersionId] = useState('');
  const [question, setQuestion] = useState('');
  const [numericQuestion, setNumericQuestion] = useState('');
  const [xQuestion, setXQuestion] = useState('');
  const [yQuestion, setYQuestion] = useState('');
  const [rowQuestion, setRowQuestion] = useState('');
  const [columnQuestion, setColumnQuestion] = useState('');
  const [reviewStatus, setReviewStatus] = useState('');
  const [dateFrom, setDateFrom] = useState('');
  const [dateTo, setDateTo] = useState('');
  const [result, setResult] = useState(null);
  const [crossTabResult, setCrossTabResult] = useState(null);
  const [numericResult, setNumericResult] = useState(null);
  const [relationshipResult, setRelationshipResult] = useState(null);
  const [geographicResult, setGeographicResult] = useState(null);
  const [executiveSummary, setExecutiveSummary] = useState(null);
  const [frequencyChartType, setFrequencyChartType] = useState('bar');
  const [crossTabChartType, setCrossTabChartType] = useState('table');
  const [loading, setLoading] = useState(true);
  const [loadingVersions, setLoadingVersions] = useState(false);
  const [loadingMoreProjects, setLoadingMoreProjects] = useState(false);
  const [analyzing, setAnalyzing] = useState(false);
  const [summarizing, setSummarizing] = useState(false);

  useEffect(() => {
    let active = true;
    Promise.all([
      apiRef.current('/api/projects?offset=0&limit=100'),
      apiRef.current('/api/forms?include_imported=true'),
    ]).then(([projectPage, formList]) => {
      if (!active) return;
      setProjects(projectPage.items || []);
      setProjectTotal(projectPage.total || 0);
      setForms(formList || []);
    }).catch(error => {
      if (active) setError(`Could not load analysis filters: ${error.message}`);
    }).finally(() => {
      if (active) setLoading(false);
    });
    return () => { active = false; };
  }, [setError]);

  useEffect(() => {
    let active = true;
    if (!formId) {
      setVersions([]);
      setVersionId('');
      setLoadingVersions(false);
      return () => { active = false; };
    }
    setVersions([]);
    setVersionId('');
    setLoadingVersions(true);
    apiRef.current(`/api/forms/${formId}/versions`).then(items => {
      if (!active) return;
      const versionList = Array.isArray(items) ? items : [];
      setVersions(versionList);
      const currentVersion = versionList.find(item => item.current) || versionList[0];
      setVersionId(currentVersion ? String(currentVersion.id) : '0');
    }).catch(error => {
      if (active) setError(`Could not load questionnaire versions: ${error.message}`);
    }).finally(() => {
      if (active) setLoadingVersions(false);
    });
    return () => { active = false; };
  }, [formId, setError]);

  const filteredForms = useMemo(() => (
    projectId
      ? forms.filter(form => String(form.project_id) === projectId)
      : forms
  ), [forms, projectId]);
  const selectedForm = forms.find(form => String(form.id) === formId);
  const selectedVersion = versions.find(version => String(version.id) === versionId);
  const selectedSchema = versionId === '0'
    ? selectedForm?.schema
    : selectedVersion?.schema || selectedForm?.schema;
  const schemaFields = Array.isArray(selectedSchema?.fields) ? selectedSchema.fields : [];
  const questions = schemaFields.filter(field => (
    ['select', 'select_multiple'].includes(field.type)
      && typeof field.name === 'string'
      && field.name.length > 0
  ));
  const singleChoiceQuestions = questions.filter(field => field.type === 'select');
  const numericQuestions = schemaFields.filter(field => (
    field.type === 'number'
      && typeof field.name === 'string'
      && field.name.length > 0
  ));

  const loadMoreProjects = async () => {
    setLoadingMoreProjects(true);
    try {
      const page = await apiRef.current(`/api/projects?offset=${projects.length}&limit=100`);
      setProjects(current => [...current, ...(page.items || [])]);
      setProjectTotal(page.total || 0);
    } catch (error) {
      setError(`Could not load more projects: ${error.message}`);
    } finally {
      setLoadingMoreProjects(false);
    }
  };

  const runExecutiveSummary = async () => {
    if (!projectId) return;
    if (dateFrom && dateTo && dateFrom > dateTo) {
      setError('Analysis start date must not be after end date.');
      return;
    }
    const query = new URLSearchParams({ project_id: projectId });
    if (reviewStatus) query.set('review_status', reviewStatus);
    if (dateFrom) query.set('date_from', dateFrom);
    if (dateTo) query.set('date_to', dateTo);
    setSummarizing(true);
    setExecutiveSummary(null);
    try {
      setExecutiveSummary(
        await apiRef.current(`/api/analysis/executive-summary?${query.toString()}`),
      );
    } catch (error) {
      setError(`Could not generate the executive summary: ${error.message}`);
    } finally {
      setSummarizing(false);
    }
  };

  const runNumericSummary = async () => {
    if (!formId || !versionId || !numericQuestion) return;
    if (dateFrom && dateTo && dateFrom > dateTo) {
      setError('Analysis start date must not be after end date.');
      return;
    }
    const query = new URLSearchParams({
      form_id: formId,
      version_id: versionId,
      question: numericQuestion,
      histogram_bins: '10',
    });
    if (projectId) query.set('project_id', projectId);
    if (reviewStatus) query.set('review_status', reviewStatus);
    if (dateFrom) query.set('date_from', dateFrom);
    if (dateTo) query.set('date_to', dateTo);
    setAnalyzing(true);
    try {
      setNumericResult(await apiRef.current(`/api/analysis/numeric-summary?${query.toString()}`));
    } catch (error) {
      setError(`Could not summarize numeric responses: ${error.message}`);
    } finally {
      setAnalyzing(false);
    }
  };

  const runAnalysis = async () => {
    if (!formId || !versionId || !question) return;
    if (dateFrom && dateTo && dateFrom > dateTo) {
      setError('Analysis start date must not be after end date.');
      return;
    }
    const query = new URLSearchParams({
      form_id: formId,
      version_id: versionId,
      question,
    });
    if (projectId) query.set('project_id', projectId);
    if (reviewStatus) query.set('review_status', reviewStatus);
    if (dateFrom) query.set('date_from', dateFrom);
    if (dateTo) query.set('date_to', dateTo);
    setAnalyzing(true);
    try {
      setResult(await apiRef.current(`/api/analysis/frequency?${query.toString()}`));
    } catch (error) {
      setError(`Could not analyze responses: ${error.message}`);
    } finally {
      setAnalyzing(false);
    }
  };

  const runCrossTab = async () => {
    if (!formId || !versionId || !rowQuestion || !columnQuestion) return;
    if (rowQuestion === columnQuestion) {
      setError('Choose two different questions for a cross-tabulation.');
      return;
    }
    if (dateFrom && dateTo && dateFrom > dateTo) {
      setError('Analysis start date must not be after end date.');
      return;
    }
    const query = new URLSearchParams({
      form_id: formId,
      version_id: versionId,
      row_question: rowQuestion,
      column_question: columnQuestion,
    });
    if (projectId) query.set('project_id', projectId);
    if (reviewStatus) query.set('review_status', reviewStatus);
    if (dateFrom) query.set('date_from', dateFrom);
    if (dateTo) query.set('date_to', dateTo);
    setAnalyzing(true);
    try {
      setCrossTabResult(await apiRef.current(`/api/analysis/crosstab?${query.toString()}`));
    } catch (error) {
      setError(`Could not generate cross-tabulation: ${error.message}`);
    } finally {
      setAnalyzing(false);
    }
  };

  const runRelationship = async () => {
    if (!formId || !versionId || !xQuestion || !yQuestion) return;
    if (xQuestion === yQuestion) {
      setError('Choose two different numeric questions for a scatter plot.');
      return;
    }
    if (dateFrom && dateTo && dateFrom > dateTo) {
      setError('Analysis start date must not be after end date.');
      return;
    }
    const query = new URLSearchParams({
      form_id: formId,
      version_id: versionId,
      x_question: xQuestion,
      y_question: yQuestion,
      bins: '10',
    });
    if (projectId) query.set('project_id', projectId);
    if (reviewStatus) query.set('review_status', reviewStatus);
    if (dateFrom) query.set('date_from', dateFrom);
    if (dateTo) query.set('date_to', dateTo);
    setAnalyzing(true);
    try {
      setRelationshipResult(
        await apiRef.current(`/api/analysis/numeric-relationship?${query.toString()}`),
      );
    } catch (error) {
      setError(`Could not analyze numeric relationships: ${error.message}`);
    } finally {
      setAnalyzing(false);
    }
  };

  const runGeographic = async () => {
    if (!formId || !versionId) return;
    if (dateFrom && dateTo && dateFrom > dateTo) {
      setError('Analysis start date must not be after end date.');
      return;
    }
    const query = new URLSearchParams({
      form_id: formId,
      version_id: versionId,
      grid_degrees: '0.1',
    });
    if (projectId) query.set('project_id', projectId);
    if (reviewStatus) query.set('review_status', reviewStatus);
    if (dateFrom) query.set('date_from', dateFrom);
    if (dateTo) query.set('date_to', dateTo);
    setAnalyzing(true);
    try {
      setGeographicResult(
        await apiRef.current(`/api/analysis/geographic?${query.toString()}`),
      );
    } catch (error) {
      setError(`Could not analyze submission locations: ${error.message}`);
    } finally {
      setAnalyzing(false);
    }
  };

  const downloadPdf = async (kind, data) => {
    try {
      const report = buildAnalysisReport(kind, data, {
        projectName: projects.find(project => String(project.id) === projectId)?.name,
        formTitle: selectedForm?.title,
        versionNumber: selectedVersion?.version_number,
        reviewStatus,
        dateFrom,
        dateTo,
      });
      const [{ jsPDF }, { default: autoTable }] = await Promise.all([
        import('jspdf'),
        import('jspdf-autotable'),
      ]);
      const document = new jsPDF({ orientation: kind === 'crosstab' ? 'landscape' : 'portrait' });
      document.setTextColor(200, 16, 46);
      document.setFontSize(8);
      document.text('CMRG LTD.  |  RESEARCH & FIELD OPERATIONS', 14, 11);
      document.setTextColor(25, 25, 28);
      document.setFontSize(16);
      document.text(report.title, 14, 20);
      document.setFontSize(9);
      let y = 27;
      report.metadata.forEach(line => {
        const wrapped = document.splitTextToSize(line, document.internal.pageSize.getWidth() - 28);
        document.text(wrapped, 14, y);
        y += wrapped.length * 5;
      });
      document.setFontSize(10);
      document.text(report.summary, 14, y + 2);
      autoTable(document, {
        startY: y + 7,
        head: [report.head],
        body: report.rows,
        styles: { fontSize: 8, cellPadding: 2 },
        headStyles: { fillColor: [200, 16, 46] },
      });
      const reportScope = kind === 'executive'
        ? `project-${data.project_id}`
        : `v${versionId === '0' ? 'legacy' : versionId}`;
      document.save(`cmrg-analysis-${kind}-${reportScope}.pdf`);
    } catch (error) {
      setError(`Could not create aggregate PDF report: ${error.message}`);
    }
  };

  const downloadCsv = (kind, data) => {
    try {
      const report = buildAnalysisReport(kind, data, {
        projectName: projects.find(project => String(project.id) === projectId)?.name,
        formTitle: selectedForm?.title,
        versionNumber: selectedVersion?.version_number,
        reviewStatus,
        dateFrom,
        dateTo,
      });
      const blob = new Blob([`\uFEFF${analysisReportCsv(report)}`], {
        type: 'text/csv;charset=utf-8',
      });
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      const reportScope = kind === 'executive'
        ? `project-${data.project_id}`
        : `v${versionId === '0' ? 'legacy' : versionId}`;
      link.download = `cmrg-analysis-${kind}-${reportScope}.csv`;
      link.click();
      link.remove();
      window.setTimeout(() => URL.revokeObjectURL(url), 0);
    } catch (error) {
      setError(`Could not create aggregate CSV report: ${error.message}`);
    }
  };

  return (
    <section className="panel" aria-labelledby="analysis-center-title">
      <h3 id="analysis-center-title">Research analysis centre</h3>
      <p className="muted">
        Version-separated frequency distributions, cross-tabs, numeric summaries,
        histograms and privacy-preserving numeric relationships use stored
        submissions and server-side project, review and date filters. Open-text
        statistics and inferential tests are not yet available. The project
        summary is deterministic local analysis, not a generative AI service.
      </p>
      <div className="builder-controls">
        <label>
          Research project
          <select
            value={projectId}
            onChange={event => {
              setProjectId(event.target.value);
              setFormId('');
              setQuestion('');
              setNumericQuestion('');
              setXQuestion('');
              setYQuestion('');
              setRowQuestion('');
              setColumnQuestion('');
              setResult(null);
              setCrossTabResult(null);
              setNumericResult(null);
              setRelationshipResult(null);
              setGeographicResult(null);
              setExecutiveSummary(null);
            }}
            disabled={loading}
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
            onChange={event => {
              setFormId(event.target.value);
              setQuestion('');
              setNumericQuestion('');
              setXQuestion('');
              setYQuestion('');
              setRowQuestion('');
              setColumnQuestion('');
              setResult(null);
              setCrossTabResult(null);
              setNumericResult(null);
              setRelationshipResult(null);
            }}
            disabled={loading}
          >
            <option value="">Choose questionnaire</option>
            {filteredForms.map(form => (
              <option key={form.id} value={form.id}>{form.title}</option>
            ))}
          </select>
        </label>
        <label>
          Questionnaire version
          <select
            value={versionId}
            onChange={event => {
              setVersionId(event.target.value);
              setQuestion('');
              setNumericQuestion('');
              setXQuestion('');
              setYQuestion('');
              setRowQuestion('');
              setColumnQuestion('');
              setResult(null);
              setCrossTabResult(null);
              setNumericResult(null);
              setRelationshipResult(null);
            }}
            disabled={!formId || loadingVersions}
          >
            {loadingVersions && <option value="">Loading versions…</option>}
            {!loadingVersions && !versions.length && (
              <option value="0">Legacy / unversioned schema</option>
            )}
            {versions.length > 0 && <option value="0">Legacy / unversioned submissions</option>}
            {versions.map(version => (
              <option key={version.id} value={version.id}>
                Version {version.version_number}{version.current ? ' · Current' : ''}
              </option>
            ))}
          </select>
        </label>
        <label>
          Choice question (for example, State/Region)
          <select
            value={question}
            onChange={event => {
              setQuestion(event.target.value);
              setResult(null);
            }}
            disabled={!formId}
          >
            <option value="">Choose question</option>
            {questions.map(field => (
              <option key={field.name} value={field.name}>
                {field.label || field.name}
              </option>
            ))}
          </select>
        </label>
        <label>
          Review status
          <select value={reviewStatus} onChange={event => {
            setReviewStatus(event.target.value);
            setResult(null);
            setCrossTabResult(null);
            setNumericResult(null);
            setRelationshipResult(null);
            setExecutiveSummary(null);
          }}>
            <option value="">All statuses</option>
            <option value="pending">Pending</option>
            <option value="approved">Approved</option>
            <option value="rejected">Rejected</option>
            <option value="needs_correction">Needs correction</option>
          </select>
        </label>
        <label>
          Submitted from (UTC)
          <input type="date" value={dateFrom} onChange={event => {
            setDateFrom(event.target.value);
            setResult(null);
            setCrossTabResult(null);
            setNumericResult(null);
            setRelationshipResult(null);
            setExecutiveSummary(null);
          }} />
        </label>
        <label>
          Submitted through (UTC)
          <input type="date" value={dateTo} onChange={event => {
            setDateTo(event.target.value);
            setResult(null);
            setCrossTabResult(null);
            setNumericResult(null);
            setRelationshipResult(null);
            setExecutiveSummary(null);
          }} />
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
      <div className="analysis-results" aria-labelledby="executive-summary-title">
        <h4 id="executive-summary-title">Local executive research summary</h4>
        <p className="muted">
          Summarizes authorized project submissions and existing server quality
          flags. Audio alerts are based on supervisor correction notes; audio
          files are reviewed in the submission media player, not automatically
          classified.
        </p>
        <button
          className="secondary"
          onClick={runExecutiveSummary}
          disabled={!projectId || loading || analyzing || summarizing}
        >
          {summarizing ? 'Generating summary…' : 'Generate project summary'}
        </button>
        {!projectId && <p className="muted">Choose a research project to generate its summary.</p>}
        {executiveSummary && (
          <div aria-live="polite">
            <h4>{executiveSummary.project_name}</h4>
            <p>{executiveSummary.summary_text}</p>
            <p className="muted">
              {executiveSummary.analysis_method} Generated {new Date(executiveSummary.generated_at).toLocaleString()}.
            </p>
            <div className="builder-controls">
              <p><strong>{executiveSummary.submission_count}</strong> submissions</p>
              <p><strong>{executiveSummary.enumerator_count}</strong> enumerators</p>
              <p><strong>{executiveSummary.approved_percent}%</strong> approved</p>
              <p><strong>{executiveSummary.average_duration_seconds ?? '—'}</strong> average seconds</p>
              <p><strong>{executiveSummary.audio_attachment_count}</strong> audio attachments</p>
              <p><strong>{executiveSummary.audio_transcript_count ?? 0}</strong> local audio transcripts</p>
              <p><strong>{executiveSummary.audio_transcript_review_count ?? 0}</strong> transcripts needing audio QC</p>
              <p><strong>{executiveSummary.audio_qc_alert_count}</strong> audio-related correction notes</p>
            </div>
            {executiveSummary.audio_transcript_keywords?.length > 0 && (
              <p>
                Recurring transcript keywords:{' '}
                {executiveSummary.audio_transcript_keywords
                  .map(item => `${item.keyword} (${item.count})`)
                  .join(' · ')}
              </p>
            )}
            <ul>
              {executiveSummary.findings.map((finding, index) => (
                <li key={`${index}-${finding}`}>{finding}</li>
              ))}
            </ul>
            <p>
              State coverage: {(executiveSummary.state_distribution || [])
                .map(item => `${item.label} (${item.count})`)
                .join(' · ') || 'No state values mapped'}
            </p>
            <ExecutiveSummaryCharts summary={executiveSummary} />
            <h5>Daily review-status cross-tabulation (UTC, last 14 days)</h5>
            <div style={{ overflowX: 'auto' }}>
              <table>
                <thead>
                  <tr>
                    <th>Date</th>
                    <th>Pending</th>
                    <th>Approved</th>
                    <th>Rejected</th>
                    <th>Needs correction</th>
                  </tr>
                </thead>
                <tbody>
                  {executiveSummary.review_status_by_day.map(day => (
                    <tr key={day.date}>
                      <td>{day.date}</td>
                      <td>{day.pending}</td>
                      <td>{day.approved}</td>
                      <td>{day.rejected}</td>
                      <td>{day.needs_correction}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <button className="secondary" onClick={() => downloadPdf('executive', executiveSummary)}>
              Download CMRG Executive PDF
            </button>
            <button className="secondary" onClick={() => downloadCsv('executive', executiveSummary)}>
              Download executive CSV summary
            </button>
          </div>
        )}
      </div>
      {questions.length === 0 && formId && (
        <p className="muted">This questionnaire has no supported choice questions.</p>
      )}
      <button
        className="primary"
        onClick={runAnalysis}
        disabled={loading || loadingVersions || analyzing || !formId || !versionId || !question}
      >
        {analyzing ? 'Analyzing…' : 'Generate frequency table'}
      </button>
      {result && (
        <div className="analysis-results" aria-live="polite">
          <h4>{result.question_label}</h4>
          <p>
            {result.answered_count} answered · {result.missing_count} missing ·{' '}
            {result.total_submissions} submissions with this question
            {result.excluded_version_count > 0
              ? ` · ${result.excluded_version_count} submissions from other questionnaire versions excluded`
              : ''}
            {result.invalid_answer_count > 0
              ? ` · ${result.invalid_answer_count} invalid stored answers excluded`
              : ''}
          </p>
          {result.question_type === 'select_multiple' && (
            <p className="muted">
              Percentages use answered respondents as the denominator, so
              multiple-choice percentages may total over 100%.
            </p>
          )}
          <label>
            Chart type
            <select
              value={frequencyChartType}
              onChange={event => setFrequencyChartType(event.target.value)}
            >
              <option value="bar">Bar</option>
              <option value="pie">Pie</option>
              <option value="doughnut">Doughnut</option>
            </select>
          </label>
          <FrequencyVisualization result={result} type={frequencyChartType} />
          <button className="secondary" onClick={() => downloadPdf('frequency', result)}>
            Download aggregate PDF report
          </button>
          <button className="secondary" onClick={() => downloadCsv('frequency', result)}>
            Download aggregate CSV report
          </button>
          {result.values.length ? (
            <div style={{ overflowX: 'auto' }}>
              <table>
                <thead>
                  <tr><th>Response</th><th>Count</th><th>Percent</th><th>Distribution</th></tr>
                </thead>
                <tbody>
                  {result.values.map(value => (
                    <tr key={value.value}>
                      <td>{value.label}</td>
                      <td>{value.count}</td>
                      <td>{value.percent}%</td>
                      <td>
                        <div
                          role="img"
                          aria-label={`${value.percent}%`}
                          style={{ height: 8, minWidth: 100, background: '#e8ebef', borderRadius: 4 }}
                        >
                          <span style={{
                            display: 'block',
                            height: '100%',
                            width: `${Math.min(100, value.percent)}%`,
                            background: '#F04E45',
                            borderRadius: 4,
                          }} />
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : (
            <p className="muted">No valid answers match these filters.</p>
          )}
        </div>
      )}
      <hr />
      <h4>Cross-tabulate single-choice questions</h4>
      <div className="builder-controls">
        <label>
          Rows
          <select
            value={rowQuestion}
            onChange={event => {
              setRowQuestion(event.target.value);
              setCrossTabResult(null);
              setNumericResult(null);
            }}
            disabled={!formId}
          >
            <option value="">Choose row question</option>
            {singleChoiceQuestions.map(field => (
              <option key={field.name} value={field.name}>{field.label || field.name}</option>
            ))}
          </select>
        </label>
        <label>
          Columns
          <select
            value={columnQuestion}
            onChange={event => {
              setColumnQuestion(event.target.value);
              setCrossTabResult(null);
            }}
            disabled={!formId}
          >
            <option value="">Choose column question</option>
            {singleChoiceQuestions.map(field => (
              <option key={field.name} value={field.name}>{field.label || field.name}</option>
            ))}
          </select>
        </label>
      </div>
      <button
        className="secondary"
        onClick={runCrossTab}
        disabled={loading || loadingVersions || analyzing || !formId || !versionId || !rowQuestion || !columnQuestion}
      >
        {analyzing ? 'Analyzing…' : 'Generate cross-tabulation'}
      </button>
      {crossTabResult && (
        <div className="analysis-results" aria-live="polite">
          <h4>{crossTabResult.row_question_label} × {crossTabResult.column_question_label}</h4>
          <p>
            {crossTabResult.analyzed_count} analyzed · {crossTabResult.missing_count} missing ·{' '}
            {crossTabResult.invalid_answer_count} invalid · {crossTabResult.excluded_version_count} excluded by version
          </p>
          <p className="muted">Cell percentages use each row's respondents as the denominator.</p>
          <label>
            Table / chart
            <select
              value={crossTabChartType}
              onChange={event => setCrossTabChartType(event.target.value)}
            >
              <option value="table">Pivot table</option>
              <option value="grouped">Grouped bar chart</option>
              <option value="stacked">Stacked bar chart</option>
            </select>
          </label>
          {crossTabChartType !== 'table' && (
            <CrossTabVisualization
              result={crossTabResult}
              stacked={crossTabChartType === 'stacked'}
            />
          )}
          {crossTabResult.rows.length && crossTabResult.columns.length ? (
            crossTabChartType === 'table' && <div style={{ overflowX: 'auto' }}>
              <table>
                <thead>
                  <tr>
                    <th>{crossTabResult.row_question_label}</th>
                    {crossTabResult.columns.map(column => (
                      <th key={column.value}>{column.label}</th>
                    ))}
                    <th>Total</th>
                  </tr>
                </thead>
                <tbody>
                  {crossTabResult.rows.map(row => (
                    <tr key={row.value}>
                      <th scope="row">{row.label}</th>
                      {row.cells.map(cell => (
                        <td key={cell.value}>{cell.count} ({cell.row_percent}%)</td>
                      ))}
                      <td>{row.count}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : (
            <p className="muted">No valid response pairs match these filters.</p>
          )}
          <button className="secondary" onClick={() => downloadPdf('crosstab', crossTabResult)}>
            Download aggregate PDF report
          </button>
          <button className="secondary" onClick={() => downloadCsv('crosstab', crossTabResult)}>
            Download aggregate CSV report
          </button>
        </div>
      )}
      <hr />
      <h4>Numeric summary</h4>
      <div className="builder-controls">
        <label>
          Numeric question
          <select
            value={numericQuestion}
            onChange={event => {
              setNumericQuestion(event.target.value);
              setNumericResult(null);
            }}
            disabled={!formId}
          >
            <option value="">Choose numeric question</option>
            {numericQuestions.map(field => (
              <option key={field.name} value={field.name}>{field.label || field.name}</option>
            ))}
          </select>
        </label>
      </div>
      <button
        className="secondary"
        onClick={runNumericSummary}
        disabled={loading || loadingVersions || analyzing || !formId || !versionId || !numericQuestion}
      >
        {analyzing ? 'Analyzing…' : 'Summarize numeric responses'}
      </button>
      {numericResult && (
        <div className="analysis-results" aria-live="polite">
          <h4>{numericResult.question_label}</h4>
          <p>
            {numericResult.answered_count} valid · {numericResult.missing_count} missing ·{' '}
            {numericResult.invalid_answer_count} invalid · {numericResult.excluded_version_count} excluded by version
          </p>
          <div style={{ overflowX: 'auto' }}>
            <table>
              <thead><tr><th>Measure</th><th>Result</th></tr></thead>
              <tbody>
                <tr><th scope="row">Mean</th><td>{numericResult.mean ?? '—'}</td></tr>
                <tr><th scope="row">Median</th><td>{numericResult.median ?? '—'}</td></tr>
                <tr><th scope="row">First quartile (Q1)</th><td>{numericResult.first_quartile ?? '—'}</td></tr>
                <tr><th scope="row">Third quartile (Q3)</th><td>{numericResult.third_quartile ?? '—'}</td></tr>
                <tr><th scope="row">Interquartile range (IQR)</th><td>{numericResult.interquartile_range ?? '—'}</td></tr>
                <tr>
                  <th scope="row">Potential outliers (1.5x IQR)</th>
                  <td>{numericResult.potential_outlier_count ?? 0}</td>
                </tr>
                <tr>
                  <th scope="row">Mode</th>
                  <td>{numericResult.mode_tied ? 'Multiple modes (tied)' : numericResult.mode ?? '—'}</td>
                </tr>
                <tr><th scope="row">Mode frequency</th><td>{numericResult.mode_frequency}</td></tr>
                <tr><th scope="row">Minimum</th><td>{numericResult.minimum ?? '—'}</td></tr>
                <tr><th scope="row">Maximum</th><td>{numericResult.maximum ?? '—'}</td></tr>
              </tbody>
            </table>
          </div>
          <p className="muted">
            Potential outliers are review candidates using the 1.5x IQR rule;
            source responses are never changed or removed.
          </p>
          <NumericHistogram result={numericResult} />
          <button className="secondary" onClick={() => downloadPdf('numeric', numericResult)}>
            Download aggregate PDF report
          </button>
          <button className="secondary" onClick={() => downloadCsv('numeric', numericResult)}>
            Download aggregate CSV report
          </button>
        </div>
      )}
      <hr />
      <h4>Numeric relationship scatter plot</h4>
      <p className="muted">
        Points are binned aggregates; cells with fewer than five responses and cohorts below 20 pairs are suppressed.
      </p>
      <div className="builder-controls">
        <label>
          X-axis question
          <select value={xQuestion} onChange={event => {
            setXQuestion(event.target.value);
            setRelationshipResult(null);
          }} disabled={!formId || loadingVersions}>
            <option value="">Choose numeric question</option>
            {numericQuestions.map(field => (
              <option key={field.name} value={field.name}>{field.label || field.name}</option>
            ))}
          </select>
        </label>
        <label>
          Y-axis question
          <select value={yQuestion} onChange={event => {
            setYQuestion(event.target.value);
            setRelationshipResult(null);
          }} disabled={!formId || loadingVersions}>
            <option value="">Choose numeric question</option>
            {numericQuestions.map(field => (
              <option key={field.name} value={field.name}>{field.label || field.name}</option>
            ))}
          </select>
        </label>
      </div>
      <button
        className="secondary"
        onClick={runRelationship}
        disabled={loading || loadingVersions || analyzing || !formId || !versionId || !xQuestion || !yQuestion}
      >
        {analyzing ? 'Analyzing…' : 'Generate binned scatter plot'}
      </button>
      {relationshipResult && (
        <div className="analysis-results" aria-live="polite">
          <p>
            {relationshipResult.privacy_suppressed
              ? 'Fewer than 20 valid pairs; exact counts are suppressed.'
              : `${relationshipResult.pair_count} valid pairs · ${relationshipResult.missing_count} missing · ${relationshipResult.invalid_answer_count} invalid`}
          </p>
          <NumericRelationshipChart result={relationshipResult} />
          <button className="secondary" onClick={() => downloadPdf('relationship', relationshipResult)}>
            Download aggregate PDF report
          </button>
          <button className="secondary" onClick={() => downloadCsv('relationship', relationshipResult)}>
            Download aggregate CSV report
          </button>
        </div>
      )}
      <hr />
      <h4>Geographic submission analysis</h4>
      <p className="muted">
        Coordinates are grouped into 0.1-degree grid cells. The map and exports show only aggregate cells with at least five submissions; cohorts below 20 located submissions are suppressed.
      </p>
      <button
        className="secondary"
        onClick={runGeographic}
        disabled={loading || loadingVersions || analyzing || !formId || !versionId}
      >
        {analyzing ? 'Analyzing…' : 'Generate geographic grid'}
      </button>
      {geographicResult && (
        <div className="analysis-results" aria-live="polite">
          <p>
            {geographicResult.privacy_suppressed
              ? 'Fewer than 20 located submissions; aggregate coordinates are suppressed.'
              : `${geographicResult.located_count} located submissions · ${geographicResult.missing_count} missing coordinates · ${geographicResult.invalid_coordinate_count} invalid coordinates`}
          </p>
          <GeographicVisualization result={geographicResult} />
        </div>
      )}
    </section>
  );
}
