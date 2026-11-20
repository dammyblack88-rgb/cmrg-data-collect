import { useState } from 'react';
import { CircleMarker, MapContainer, Popup, TileLayer } from 'react-leaflet';
import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Legend,
  Line,
  LineChart,
  Pie,
  PieChart,
  ResponsiveContainer,
  Scatter,
  ScatterChart,
  Tooltip,
  XAxis,
  YAxis,
  ZAxis,
} from 'recharts';
import './ResearchCharts.css';
import {
  crossTabChartData,
  frequencyChartData,
  histogramChartData,
  projectEnumeratorChartData,
  relationshipChartData,
} from './analysisData.js';

const chartColors = ['#F04E45', '#10B981', '#0D0F12', '#D88A21', '#6750A4', '#667085'];
const reviewColors = {
  approved: '#10B981',
  rejected: '#F04E45',
  needs_correction: '#d88a21',
  pending: '#64748b',
};

function ChartFrame({ title, children }) {
  return (
    <section className="research-chart panel">
      <h4>{title}</h4>
      <div className="research-chart-canvas">{children}</div>
    </section>
  );
}

export function FrequencyVisualization({ result, type }) {
  const data = frequencyChartData(result);
  if (!data.length) return <p className="muted">No valid answers to chart.</p>;
  if (type === 'pie' || type === 'doughnut') {
    return (
      <ChartFrame title={result.question_type === 'select_multiple' ? 'Share of selections' : 'Response distribution'}>
        <ResponsiveContainer width="100%" height="100%">
          <PieChart accessibilityLayer>
            <Pie
              data={data}
              dataKey="count"
              nameKey="label"
              innerRadius={type === 'doughnut' ? '48%' : 0}
              outerRadius="78%"
              paddingAngle={1}
            >
              {data.map((item, index) => (
                <Cell key={item.value} fill={chartColors[index % chartColors.length]} />
              ))}
            </Pie>
            <Tooltip />
            <Legend />
          </PieChart>
        </ResponsiveContainer>
      </ChartFrame>
    );
  }
  return (
    <ChartFrame title="Response counts">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ bottom: 42, left: 8, right: 12 }} accessibilityLayer>
          <CartesianGrid strokeDasharray="3 3" />
          <XAxis dataKey="label" angle={-25} textAnchor="end" interval={0} height={58} />
          <YAxis allowDecimals={false} />
          <Tooltip />
          <Bar dataKey="count" name="Responses" fill={chartColors[0]} />
        </BarChart>
      </ResponsiveContainer>
    </ChartFrame>
  );
}

export function CrossTabVisualization({ result, stacked }) {
  const chart = crossTabChartData(result);
  if (!chart.rows.length || !chart.columns.length) {
    return <p className="muted">No valid response pairs to chart.</p>;
  }
  return (
    <ChartFrame title={stacked ? 'Stacked response counts' : 'Grouped response counts'}>
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={chart.rows} margin={{ bottom: 42, left: 8, right: 12 }} accessibilityLayer>
          <CartesianGrid strokeDasharray="3 3" />
          <XAxis dataKey="label" angle={-25} textAnchor="end" interval={0} height={58} />
          <YAxis allowDecimals={false} />
          <Tooltip />
          <Legend />
          {chart.columns.map((column, index) => (
            <Bar
              key={column.key}
              dataKey={column.key}
              name={column.label}
              stackId={stacked ? 'responses' : undefined}
              fill={chartColors[index % chartColors.length]}
            />
          ))}
        </BarChart>
      </ResponsiveContainer>
    </ChartFrame>
  );
}

export function NumericHistogram({ result }) {
  const data = histogramChartData(result);
  if (!data.length) return <p className="muted">No valid numeric answers to chart.</p>;
  return (
    <ChartFrame title="Numeric response histogram">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ bottom: 36, left: 8, right: 12 }} accessibilityLayer>
          <CartesianGrid strokeDasharray="3 3" />
          <XAxis dataKey="label" angle={-25} textAnchor="end" interval={0} height={54} />
          <YAxis allowDecimals={false} />
          <Tooltip />
          <Bar dataKey="count" name="Responses" fill={chartColors[2]} />
        </BarChart>
      </ResponsiveContainer>
    </ChartFrame>
  );
}

export function NumericRelationshipChart({ result }) {
  const data = relationshipChartData(result);
  if (result?.privacy_suppressed) {
    return (
      <p className="muted">
        The selected cohort has fewer than 20 valid pairs. Points are suppressed to protect respondent privacy.
      </p>
    );
  }

  if (!data.length) return <p className="muted">No numeric response pairs to chart.</p>;
  return (
    <ChartFrame title="Binned numeric relationship (cells with fewer than five responses are hidden)">
      <ResponsiveContainer width="100%" height="100%">
        <ScatterChart margin={{ bottom: 20, left: 8, right: 16, top: 12 }} accessibilityLayer>
          <CartesianGrid strokeDasharray="3 3" />
          <XAxis type="number" dataKey="x" name={result.x_question_label} />
          <YAxis type="number" dataKey="y" name={result.y_question_label} />
          <ZAxis type="number" dataKey="count" range={[48, 240]} />
          <Tooltip cursor={{ strokeDasharray: '3 3' }} />
          <Scatter data={data} name="Aggregated response cells" fill={chartColors[4]} />
        </ScatterChart>
      </ResponsiveContainer>
    </ChartFrame>
  );
}

export function GeographicVisualization({ result }) {
  const points = Array.isArray(result?.points) ? result.points : [];
  if (result?.privacy_suppressed) {
    return (
      <p className="muted">
        Fewer than 20 located submissions match these filters. Coordinates are suppressed to protect respondent privacy.
      </p>
    );
  }
  if (!points.length) {
    return <p className="muted">No located response grid cells match these filters.</p>;
  }
  const center = [
    points.reduce((total, point) => total + point.latitude, 0) / points.length,
    points.reduce((total, point) => total + point.longitude, 0) / points.length,
  ];
  return (
    <ChartFrame title="Privacy-binned submission locations">
      <MapContainer center={center} zoom={6} style={{ height: '100%', width: '100%' }} scrollWheelZoom>
        <TileLayer
          attribution="&copy; OpenStreetMap contributors"
          url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
        />
        {points.map((point, index) => (
          <CircleMarker
            key={`${point.latitude}-${point.longitude}-${index}`}
            center={[point.latitude, point.longitude]}
            radius={8 + Math.min(18, Math.sqrt(point.count) * 2)}
            pathOptions={{ color: '#F04E45', fillColor: '#F04E45', fillOpacity: 0.45 }}
          >
            <Popup>
              <strong>{point.count} submissions</strong>
              <br />
              Aggregate grid center
            </Popup>
          </CircleMarker>
        ))}
      </MapContainer>
    </ChartFrame>
  );
}

export function ExecutiveSummaryCharts({ summary }) {
  const regions = Array.isArray(summary?.regional_distribution)
    ? summary.regional_distribution
    : [];
  const daily = (Array.isArray(summary?.review_status_by_day)
    ? summary.review_status_by_day
    : []).map(day => ({
    date: day.date,
    count: ['pending', 'approved', 'rejected', 'needs_correction']
      .reduce((total, status) => total + (Number(day[status]) || 0), 0),
  }));
  const outletTypes = Array.isArray(summary?.outlet_type_counts)
    ? summary.outlet_type_counts
    : [];
  if (!regions.length && !daily.length && !outletTypes.length) return null;

  return (
    <div className="research-chart-grid" aria-label="Executive project charts">
      {regions.length > 0 && (
        <ChartFrame title="Coverage by region">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart
              data={regions}
              layout="vertical"
              margin={{ left: 8, right: 18 }}
              accessibilityLayer
            >
              <CartesianGrid strokeDasharray="3 3" />
              <XAxis type="number" allowDecimals={false} />
              <YAxis type="category" dataKey="label" width={120} />
              <Tooltip />
              <Bar dataKey="count" name="Submissions" fill={chartColors[0]} />
            </BarChart>
          </ResponsiveContainer>
        </ChartFrame>
      )}
      {daily.length > 0 && (
        <ChartFrame title="Submissions by day (UTC, last 14 days)">
          <ResponsiveContainer width="100%" height="100%">
            <LineChart data={daily} margin={{ bottom: 20, left: 8, right: 12, top: 12 }} accessibilityLayer>
              <CartesianGrid strokeDasharray="3 3" />
              <XAxis dataKey="date" tickFormatter={value => String(value).slice(5)} />
              <YAxis allowDecimals={false} />
              <Tooltip />
              <Line
                type="monotone"
                dataKey="count"
                name="Submissions"
                stroke={chartColors[2]}
              />
            </LineChart>
          </ResponsiveContainer>
        </ChartFrame>
      )}
      {outletTypes.length > 0 && (
        <ChartFrame title="Retailer vs distributor mix">
          <ResponsiveContainer width="100%" height="100%">
            <PieChart accessibilityLayer>
              <Pie data={outletTypes} dataKey="count" nameKey="label" innerRadius="48%" outerRadius="76%">
                {outletTypes.map((item, index) => (
                  <Cell key={item.label} fill={chartColors[index % chartColors.length]} />
                ))}
              </Pie>
              <Tooltip />
              <Legend />
            </PieChart>
          </ResponsiveContainer>
        </ChartFrame>
      )}
    </div>
  );
}

export function ProjectFieldworkCharts({ analytics, enumerators }) {
  const [trendType, setTrendType] = useState('area');
  const daily = Array.isArray(analytics?.daily_received) ? analytics.daily_received : [];
  const statusData = (Array.isArray(analytics?.review_status_counts)
    ? analytics.review_status_counts
    : []).map(item => ({
    label: String(item.status || 'unknown').replaceAll('_', ' '),
    status: String(item.status || 'unknown'),
    count: Number(item.count) || 0,
  }));
  const qualityData = (Array.isArray(analytics?.quality_flag_counts)
    ? analytics.quality_flag_counts
    : []).map(item => ({
    label: String(item.flag || 'unknown').replaceAll('_', ' '),
    count: Number(item.count) || 0,
  }));
  const people = projectEnumeratorChartData(enumerators)
    .sort((left, right) => right.submitted - left.submitted)
    .slice(0, 20);
  if (!daily.length && !statusData.length && !qualityData.length && !people.length) return null;

  return (
    <div className="research-chart-grid" aria-label="Project analytics">
      {daily.length > 0 && (
        <ChartFrame title="Submissions received by day (last 14 days)">
          <div className="research-chart-toggle" role="group" aria-label="Trend chart type">
            <button type="button" className={trendType === 'line' ? 'active' : ''} onClick={() => setTrendType('line')}>Line</button>
            <button type="button" className={trendType === 'area' ? 'active' : ''} onClick={() => setTrendType('area')}>Area</button>
          </div>
          <ResponsiveContainer width="100%" height="100%">
            {trendType === 'area' ? (
              <AreaChart data={daily} margin={{ bottom: 20, left: 8, right: 12, top: 12 }} accessibilityLayer>
                <CartesianGrid strokeDasharray="3 3" />
                <XAxis dataKey="date" tickFormatter={value => String(value).slice(5)} />
                <YAxis allowDecimals={false} />
                <Tooltip />
                <Area type="monotone" dataKey="count" name="Submissions" stroke={chartColors[0]} fill={chartColors[0]} fillOpacity={0.16} />
              </AreaChart>
            ) : (
              <LineChart data={daily} margin={{ bottom: 20, left: 8, right: 12, top: 12 }} accessibilityLayer>
                <CartesianGrid strokeDasharray="3 3" />
                <XAxis dataKey="date" tickFormatter={value => String(value).slice(5)} />
                <YAxis allowDecimals={false} />
                <Tooltip />
                <Line type="monotone" dataKey="count" name="Submissions" stroke={chartColors[0]} />
              </LineChart>
            )}
          </ResponsiveContainer>
        </ChartFrame>
      )}
      {statusData.length > 0 && (
        <ChartFrame title="Review status">
          <ResponsiveContainer width="100%" height="100%">
            <PieChart accessibilityLayer>
              <Pie data={statusData} dataKey="count" nameKey="label" innerRadius="48%" outerRadius="76%">
                {statusData.map(item => (
                  <Cell key={item.status} fill={reviewColors[item.status] || '#8b94a3'} />
                ))}
              </Pie>
              <Tooltip />
              <Legend />
            </PieChart>
          </ResponsiveContainer>
        </ChartFrame>
      )}
      {people.length > 0 && (
        <ChartFrame title={`Enumerator target vs submissions (top ${people.length} of ${enumerators.length})`}>
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={people} margin={{ bottom: 48, left: 8, right: 12 }} accessibilityLayer>
              <CartesianGrid strokeDasharray="3 3" />
              <XAxis dataKey="name" angle={-25} textAnchor="end" interval={0} height={64} />
              <YAxis allowDecimals={false} />
              <Tooltip />
              <Legend />
              <Bar dataKey="target" name="Target" fill="#aab4c2" />
              <Bar dataKey="submitted" name="Submitted" fill={chartColors[0]} />
            </BarChart>
          </ResponsiveContainer>
        </ChartFrame>
      )}
      {qualityData.length > 0 && (
        <ChartFrame title="Quality flags by type">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={qualityData} layout="vertical" margin={{ left: 8, right: 18 }} accessibilityLayer>
              <CartesianGrid strokeDasharray="3 3" />
              <XAxis type="number" allowDecimals={false} />
              <YAxis type="category" dataKey="label" width={130} />
              <Tooltip />
              <Bar dataKey="count" name="Flagged submissions" fill={chartColors[1]} />
            </BarChart>
          </ResponsiveContainer>
        </ChartFrame>
      )}
    </div>
  );
}
