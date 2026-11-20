function countValue(value) {
  const count = Number(value);
  return Number.isFinite(count) && count >= 0 ? count : 0;
}

export function frequencyChartData(result) {
  return (Array.isArray(result?.values) ? result.values : []).map(item => ({
    label: String(item.label ?? item.value ?? ''),
    value: String(item.value ?? ''),
    count: countValue(item.count),
    percent: countValue(item.percent),
  }));
}

export function crossTabChartData(result) {
  const columns = (Array.isArray(result?.columns) ? result.columns : []).map((column, index) => ({
    key: `series_${index}`,
    value: String(column.value ?? ''),
    label: String(column.label ?? column.value ?? ''),
  }));
  const rows = Array.isArray(result?.rows) ? result.rows : [];
  return {
    columns,
    rows: rows.map(row => {
      const cells = new Map(
        (Array.isArray(row.cells) ? row.cells : []).map(cell => [
          String(cell.value ?? ''),
          countValue(cell.count),
        ]),
      );
      return {
        label: String(row.label ?? row.value ?? ''),
        value: String(row.value ?? ''),
        ...Object.fromEntries(columns.map(column => {
          const value = column.value;
          return [column.key, cells.get(value) ?? 0];
        })),
      };
    }),
  };
}

export function histogramChartData(result) {
  return (Array.isArray(result?.histogram_bins) ? result.histogram_bins : [])
    .map(bin => ({
      label: String(bin.label ?? ''),
      count: countValue(bin.count),
      start: Number(bin.start),
      end: Number(bin.end),
    }));
}

export function relationshipChartData(result) {
  return (Array.isArray(result?.points) ? result.points : [])
    .map(point => ({
      x: Number(point.x),
      y: Number(point.y),
      count: countValue(point.count),
    }))
    .filter(point => Number.isFinite(point.x) && Number.isFinite(point.y));
}

export function projectEnumeratorChartData(enumerators) {
  return (Array.isArray(enumerators) ? enumerators : []).map(person => ({
    name: String(person.enumerator_name ?? `Enumerator ${person.enumerator_id ?? ''}`),
    target: countValue(person.target_count),
    submitted: countValue(person.submitted_count),
    approved: countValue(person.approved_count),
    rejected: countValue(person.rejected_count),
  }));
}

export function buildAnalysisReport(kind, result, context = {}) {
  const metadata = [
    `Project: ${context.projectName || 'All authorized projects'}`,
    `Questionnaire: ${context.formTitle || 'Unknown questionnaire'}`,
    `Version: ${context.versionNumber ?? 'Legacy / unversioned'}`,
    `Review status: ${context.reviewStatus || 'All statuses'}`,
    `Submitted from: ${context.dateFrom || 'Any date'}`,
    `Submitted through: ${context.dateTo || 'Any date'}`,
    `Generated: ${context.generatedAt || new Date().toISOString()}`,
    'Aggregate analysis only; individual respondent records and identifiers are not included.',
  ];

  if (kind === 'frequency') {
    return {
      title: 'Question frequency report',
      metadata,
      summary: [
        `${result.answered_count} answered`,
        `${result.missing_count} missing`,
        `${result.invalid_answer_count} invalid`,
      ].join(' | '),
      head: ['Response', 'Count', 'Percent'],
      rows: frequencyChartData(result).map(item => [
        item.label,
        String(item.count),
        `${item.percent}%`,
      ]),
    };
  }

  if (kind === 'executive') {
    const statusRows = (Array.isArray(result.review_status_counts)
      ? result.review_status_counts
      : []).map(item => [
      'Review status',
      String(item.status || 'unknown').replaceAll('_', ' '),
      countValue(item.count),
    ]);
    const qualityRows = (Array.isArray(result.quality_flag_counts)
      ? result.quality_flag_counts
      : []).map(item => [
      'Quality flag',
      String(item.flag || 'unknown').replaceAll('_', ' '),
      countValue(item.count),
    ]);
    const dailyRows = (Array.isArray(result.review_status_by_day)
      ? result.review_status_by_day
      : []).flatMap(day => [
      ['Daily review status', `${day.date} · pending`, countValue(day.pending)],
      ['Daily review status', `${day.date} · approved`, countValue(day.approved)],
      ['Daily review status', `${day.date} · rejected`, countValue(day.rejected)],
      ['Daily review status', `${day.date} · needs correction`, countValue(day.needs_correction)],
    ]);
    return {
      title: 'CMRG Executive Research Summary',
      metadata: [
        `Project: ${result.project_name || context.projectName || 'Unknown project'}`,
        `Project code: ${result.project_code || 'Not set'}`,
        `Generated: ${result.generated_at || context.generatedAt || new Date().toISOString()}`,
        `Review status: ${context.reviewStatus || 'All statuses'}`,
        `Submitted from: ${context.dateFrom || 'Any date'}`,
        `Submitted through: ${context.dateTo || 'Any date'}`,
        result.analysis_method || 'Deterministic local aggregates; no external AI service is used.',
        'Aggregate analysis only; individual respondent records and identifiers are not included.',
      ],
      summary: result.summary_text || 'No narrative summary is available.',
      head: ['Category', 'Finding', 'Count'],
      rows: [
        ['Submissions', 'Total received', countValue(result.submission_count)],
        ['Field team', 'Enumerators represented', countValue(result.enumerator_count)],
        ['Review', 'Approved', countValue(result.approved_count)],
        ['Review', 'Approved percent', `${countValue(result.approved_percent)}%`],
        ['Duration', 'Average interview seconds', result.average_duration_seconds ?? '—'],
        ['Audio evidence', 'Attached audio files', countValue(result.audio_attachment_count)],
        ['Audio transcript', 'Locally transcribed audio files', countValue(result.audio_transcript_count)],
        ['Audio transcript QC', 'Transcripts needing review', countValue(result.audio_transcript_review_count)],
        ...((result.audio_transcript_keywords || []).map(item => [
          'Audio transcript keyword',
          item.keyword,
          countValue(item.count),
        ])),
        ['Audio QC', 'Correction notes mentioning audio/recording', countValue(result.audio_qc_alert_count)],
        ['Quality alert', 'Short interviews', countValue(result.short_interview_count)],
        ['Quality alert', 'Repeated answer patterns', countValue(result.duplicate_pattern_count)],
        ['Quality alert', 'Geofence verification alerts', countValue(result.geofence_miss_count)],
        ...statusRows,
        ...qualityRows,
        ...dailyRows,
      ].map(row => row.map(String)),
    };
  }

  if (kind === 'crosstab') {
    const data = crossTabChartData(result);
    return {
      title: 'Question cross-tabulation report',
      metadata,
      summary: `${result.analyzed_count} analyzed; cells show count and row percentage.`,
      head: [
        result.row_question_label || 'Row',
        ...data.columns.map(column => column.label),
        'Total',
      ],
      rows: (Array.isArray(result.rows) ? result.rows : []).map(row => {
        const cells = new Map(
          (Array.isArray(row.cells) ? row.cells : []).map(cell => [
            String(cell.value ?? ''),
            cell,
          ]),
        );
        return [
          String(row.label ?? row.value ?? ''),
          ...data.columns.map(column => {
            const cell = cells.get(column.value);
            return `${countValue(cell?.count)} (${countValue(cell?.row_percent)}%)`;
          }),
          String(countValue(row.count)),
        ];
      }),
    };
  }

  if (kind === 'numeric') {
    return {
      title: 'Numeric response report',
      metadata,
      summary: `${result.answered_count} valid; ${result.missing_count} missing; ${result.invalid_answer_count} invalid.`,
      head: ['Measure', 'Value'],
      rows: [
        ['Mean', result.mean ?? '—'],
        ['Median', result.median ?? '—'],
        ['Mode', result.mode_tied ? 'Multiple modes (tied)' : result.mode ?? '—'],
        ['Mode frequency', result.mode_frequency],
        ['Minimum', result.minimum ?? '—'],
        ['Maximum', result.maximum ?? '—'],
        ['First quartile (Q1)', result.first_quartile ?? '—'],
        ['Third quartile (Q3)', result.third_quartile ?? '—'],
        ['Interquartile range (IQR)', result.interquartile_range ?? '—'],
        ['Potential outliers (1.5x IQR)', result.potential_outlier_count ?? 0],
        ...histogramChartData(result).map(bin => [
          `Histogram ${bin.label}`,
          bin.count,
        ]),
      ].map(row => row.map(String)),
    };
  }

  if (kind === 'relationship') {
    return {
      title: 'Numeric relationship report',
      metadata,
      summary: result.privacy_suppressed
        ? 'Fewer than 20 valid pairs; points are suppressed to protect respondent privacy.'
        : `${result.pair_count} valid pairs; values are binned aggregates.`,
      head: ['X', 'Y', 'Pairs in cell'],
      rows: (result.privacy_suppressed ? [] : relationshipChartData(result)).map(point => [
        String(point.x),
        String(point.y),
        String(point.count),
      ]),
    };
  }

  throw new Error('Unsupported analysis report type');
}

export function analysisReportCsv(report) {
  const rows = [
    ['Report', report.title],
    ...report.metadata.map(line => [line]),
    ['Summary', report.summary],
    [],
    report.head,
    ...report.rows,
  ];
  return rows.map(row => row.map(value => {
    const text = String(value ?? '');
    const safeText = /^[\s\u0000-\u001f]*[=+\-@]/.test(text) ? `'${text}` : text;
    return `"${safeText.replaceAll('"', '""')}"`;
  }).join(',')).join('\r\n');
}
