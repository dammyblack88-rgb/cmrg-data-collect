import test from 'node:test';
import assert from 'node:assert/strict';
import {
  analysisReportCsv,
  buildAnalysisReport,
  crossTabChartData,
  frequencyChartData,
  histogramChartData,
  relationshipChartData,
} from '../src/analysisData.js';

test('frequency chart values preserve aggregate counts and percentages', () => {
  const data = frequencyChartData({
    values: [
      { value: 'yes', label: 'Yes', count: 3, percent: 75 },
      { value: 'no', label: 'No', count: 1, percent: 25 },
    ],
  });

  assert.deepEqual(data.map(({ label, count, percent }) => ({ label, count, percent })), [
    { label: 'Yes', count: 3, percent: 75 },
    { label: 'No', count: 1, percent: 25 },
  ]);
  assert.equal(data.reduce((total, item) => total + item.count, 0), 4);
});

test('cross-tab chart and PDF pivot preserve database cell counts and row percentages', () => {
  const result = {
    row_question_label: 'Region',
    column_question_label: 'Consent',
    analyzed_count: 4,
    columns: [
      { value: 'yes', label: 'Yes', count: 3 },
      { value: 'no', label: 'No', count: 1 },
    ],
    rows: [
      {
        value: 'north',
        label: 'North',
        count: 4,
        cells: [
          { value: 'yes', count: 3, row_percent: 75 },
          { value: 'no', count: 1, row_percent: 25 },
        ],
      },
    ],
  };

  const chart = crossTabChartData(result);
  assert.deepEqual(chart.columns.map(column => column.key), ['series_0', 'series_1']);
  assert.deepEqual(
    [chart.rows[0].series_0, chart.rows[0].series_1],
    [3, 1],
  );
  assert.equal(chart.rows[0].series_0 + chart.rows[0].series_1, 4);

  const report = buildAnalysisReport('crosstab', result, {
    projectName: 'North study',
    versionNumber: 2,
    reviewStatus: 'approved',
    dateFrom: '2026-01-01',
    dateTo: '2026-01-31',
  });
  assert.deepEqual(report.rows, [['North', '3 (75%)', '1 (25%)', '4']]);
  assert.ok(report.metadata.includes('Review status: approved'));
  assert.ok(report.metadata.includes('Submitted from: 2026-01-01'));
  assert.ok(report.metadata.some(line => line.includes('individual respondent records and identifiers are not included')));
});

test('histogram and scatter transforms retain counts and reject nonnumeric points', () => {
  assert.deepEqual(histogramChartData({
    histogram_bins: [{ label: '1-2', start: 1, end: 2, count: 5 }],
  }), [{ label: '1-2', count: 5, start: 1, end: 2 }]);
  assert.deepEqual(relationshipChartData({
    points: [
      { x: 2, y: 3, count: 5 },
      { x: 'bad', y: 1, count: 7 },
    ],
  }), [{ x: 2, y: 3, count: 5 }]);
});

test('relationship report suppresses exact counts for small cohorts', () => {
  const report = buildAnalysisReport('relationship', {
    pair_count: 7,
    privacy_suppressed: true,
    points: [{ x: 1.5, y: 4.5, count: 7 }],
  });

  assert.match(report.summary, /Fewer than 20 valid pairs/);
  assert.deepEqual(report.rows, []);
});

test('executive report includes aggregate QC alerts and date-by-review cross-tab', () => {
  const report = buildAnalysisReport('executive', {
    project_name: 'Synthetic Lagos study',
    project_code: 'DEMO-01',
    generated_at: '2026-03-01T10:00:00Z',
    summary_text: 'Two submissions were received.',
    submission_count: 2,
    enumerator_count: 1,
    approved_count: 1,
    approved_percent: 50,
    average_duration_seconds: 32.5,
    audio_attachment_count: 1,
    audio_qc_alert_count: 1,
    short_interview_count: 1,
    duplicate_pattern_count: 0,
    geofence_miss_count: 1,
    review_status_counts: [{ status: 'needs_correction', count: 1 }],
    quality_flag_counts: [{ flag: 'geofence_breach', count: 1 }],
    review_status_by_day: [{
      date: '2026-03-01',
      pending: 0,
      approved: 1,
      rejected: 0,
      needs_correction: 1,
    }],
  });

  assert.equal(report.title, 'CMRG Executive Research Summary');
  assert.equal(report.metadata[0], 'Project: Synthetic Lagos study');
  assert.ok(report.rows.some(row => (
    row[0] === 'Quality alert'
      && row[1] === 'Geofence verification alerts'
      && row[2] === '1'
  )));
  assert.ok(report.rows.some(row => (
    row[0] === 'Daily review status'
      && row[1] === '2026-03-01 · needs correction'
      && row[2] === '1'
  )));
  assert.ok(report.metadata.some(line => line.includes('individual respondent records and identifiers are not included')));
});

test('aggregate CSV includes report filters and neutralizes spreadsheet formulas', () => {
  const csv = analysisReportCsv({
    title: 'Frequency report',
    metadata: ['Project: Study A'],
    summary: '2 answered',
    head: ['Response', 'Count'],
    rows: [['=HYPERLINK("https://example.test")', '2']],
  });

  assert.match(csv, /"Project: Study A"/);
  assert.match(csv, /"'\=HYPERLINK\(""https:\/\/example\.test""\)","2"/);
});

test('aggregate PDF renderer produces a valid PDF from summary rows', async () => {
  const [{ jsPDF }, { default: autoTable }] = await Promise.all([
    import('jspdf'),
    import('jspdf-autotable'),
  ]);
  const report = buildAnalysisReport('frequency', {
    question_label: 'Consent',
    answered_count: 3,
    missing_count: 1,
    invalid_answer_count: 0,
    values: [{ value: 'yes', label: 'Yes', count: 3, percent: 100 }],
  });
  const document = new jsPDF();
  document.text(report.title, 14, 18);
  autoTable(document, {
    head: [report.head],
    body: report.rows,
  });

  const output = document.output('arraybuffer');
  const signature = new TextDecoder().decode(new Uint8Array(output).slice(0, 5));
  assert.equal(signature, '%PDF-');
  assert.ok(output.byteLength > 1000);
});
