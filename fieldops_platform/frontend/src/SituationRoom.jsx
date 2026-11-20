import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  CircleMarker,
  GeoJSON,
  MapContainer,
  Marker,
  Polyline,
  Popup,
  TileLayer,
  useMap,
} from 'react-leaflet';
import L from 'leaflet';
import './SituationRoom.css';
import './SituationRoomMap.css';
import './SituationRoomCharts.css';
import './FieldIncidents.css';
import SubmissionMediaReview from './SubmissionMediaReview.jsx';

const markerIcon = new L.Icon({
  iconUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-icon.png',
  iconRetinaUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-icon-2x.png',
  shadowUrl: 'https://unpkg.com/leaflet@1.9.4/dist/images/marker-shadow.png',
  iconSize: [25, 41],
  iconAnchor: [12, 41],
});

function formatAge(seconds) {
  if (seconds == null) return 'No location yet';
  if (seconds < 60) return `Last seen ${seconds}s ago`;
  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) return `Last seen ${minutes}m ago`;
  return `Last seen ${Math.floor(minutes / 60)}h ${minutes % 60}m ago`;
}

function submissionTime(value) {
  return value ? new Date(value).toLocaleString() : 'Time unavailable';
}

function formatDuration(seconds) {
  if (!Number.isFinite(Number(seconds)) || seconds < 0) return 'Unavailable';
  const total = Math.floor(Number(seconds));
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  const remainingSeconds = total % 60;
  return hours
    ? `${hours}h ${minutes}m`
    : minutes
      ? `${minutes}m ${remainingSeconds}s`
      : `${remainingSeconds}s`;
}

function boundaryCoordinates(boundary) {
  const positions = [];
  const visit = coordinates => {
    if (!Array.isArray(coordinates)) return;
    if (
      coordinates.length >= 2 &&
      Number.isFinite(coordinates[0]) &&
      Number.isFinite(coordinates[1])
    ) {
      positions.push([coordinates[1], coordinates[0]]);
      return;
    }
    coordinates.forEach(visit);
  };
  const visitGeometry = geometry => {
    if (geometry?.type === 'GeometryCollection') {
      geometry.geometries?.forEach(visitGeometry);
    } else {
      visit(geometry?.coordinates);
    }
  };
  if (boundary?.type === 'FeatureCollection') {
    boundary.features?.forEach(feature => visitGeometry(feature?.geometry));
  } else if (boundary?.type === 'Feature') {
    visitGeometry(boundary.geometry);
  } else {
    visitGeometry(boundary);
  }
  return positions;
}

function SubmissionTrendChart({ points }) {
  const values = (Array.isArray(points) ? points : []).map(point => ({
    date: point.date,
    count: Number.isFinite(Number(point.count)) ? Math.max(0, Number(point.count)) : 0,
  }));
  if (!values.length) return <p className="situation-chart-empty">No trend data available.</p>;

  const width = 720;
  const height = 220;
  const padding = { top: 16, right: 18, bottom: 36, left: 34 };
  const plotWidth = width - padding.left - padding.right;
  const plotHeight = height - padding.top - padding.bottom;
  const maxCount = Math.max(1, ...values.map(point => point.count));
  const coordinates = values.map((point, index) => ({
    ...point,
    x: padding.left + (values.length === 1 ? plotWidth / 2 : index * plotWidth / (values.length - 1)),
    y: padding.top + plotHeight - point.count / maxCount * plotHeight,
  }));
  const labels = [0, Math.floor((values.length - 1) / 3), Math.floor((values.length - 1) * 2 / 3), values.length - 1];
  const line = coordinates.map(point => `${point.x},${point.y}`).join(' ');

  return (
    <svg className="situation-trend-chart" viewBox={`0 0 ${width} ${height}`} role="img" aria-label="Accepted submissions per day over the last 14 days">
      <line x1={padding.left} y1={padding.top + plotHeight} x2={width - padding.right} y2={padding.top + plotHeight} className="situation-chart-axis" />
      <line x1={padding.left} y1={padding.top} x2={padding.left} y2={padding.top + plotHeight} className="situation-chart-axis" />
      <polyline points={line} className="situation-trend-line" />
      {coordinates.map(point => (
        <circle key={point.date} cx={point.x} cy={point.y} r="3.5" className="situation-trend-point">
          <title>{point.date}: {point.count} submissions</title>
        </circle>
      ))}
      {labels.map(index => (
        <text key={`${index}-${values[index].date}`} x={coordinates[index].x} y={height - 10} textAnchor="middle" className="situation-chart-label">
          {String(values[index].date).slice(5)}
        </text>
      ))}
      <text x="8" y={padding.top + 4} className="situation-chart-label">{maxCount}</text>
      <text x="20" y={padding.top + plotHeight + 4} className="situation-chart-label">0</text>
    </svg>
  );
}

const reviewColors = {
  approved: '#218653',
  rejected: '#c53b48',
  needs_correction: '#d88a21',
  pending: '#64748b',
};

function ReviewStatusChart({ items }) {
  const values = (Array.isArray(items) ? items : []).map(item => ({
    status: typeof item.status === 'string' ? item.status : 'unknown',
    count: Number.isFinite(Number(item.count)) ? Math.max(0, Number(item.count)) : 0,
  }));
  const total = values.reduce((sum, item) => sum + item.count, 0);
  let angle = 0;
  const segments = values.map(item => {
    const start = angle;
    angle += total ? item.count / total * 360 : 0;
    return `${reviewColors[item.status] || '#8b94a3'} ${start}deg ${angle}deg`;
  });
  const background = total
    ? `conic-gradient(${segments.join(', ')})`
    : 'conic-gradient(#e5e9ef 0deg 360deg)';

  return (
    <div className="situation-review-chart">
      <div className="situation-review-donut" style={{ background }} role="img" aria-label={`Review status totals: ${total}`}>
        <span>{total}</span>
        <small>submissions</small>
      </div>
      {total ? (
        <ul className="situation-review-legend">
          {values.map(item => (
            <li key={item.status}>
              <span className="situation-review-swatch" style={{ backgroundColor: reviewColors[item.status] || '#8b94a3' }} />
              <span>{item.status.replaceAll('_', ' ')}</span>
              <strong>{item.count}</strong>
            </li>
          ))}
        </ul>
      ) : (
        <p className="situation-chart-empty">No submissions to summarize yet.</p>
      )}
    </div>
  );
}

function FitMapToMarkers({ points, pointKey }) {
  const map = useMap();
  useEffect(() => {
    if (points.length === 1) map.setView(points[0], 12);
    if (points.length > 1) map.fitBounds(points, { padding: [28, 28], maxZoom: 13 });
  }, [map, pointKey]);
  return null;
}

export default function SituationRoom({
  api,
  locations,
  setLocations,
  refreshKey,
  canManageProjects = false,
}) {
  const [dashboard, setDashboard] = useState(null);
  const [mapData, setMapData] = useState(null);
  const [loading, setLoading] = useState(false);
  const [loadError, setLoadError] = useState('');
  const [filter, setFilter] = useState('all');
  const [search, setSearch] = useState('');
  const [mapProjectId, setMapProjectId] = useState('');
  const [mapHours, setMapHours] = useState('24');
  const [boundaryEnforced, setBoundaryEnforced] = useState(false);
  const [boundaryMessage, setBoundaryMessage] = useState('');
  const boundaryFileRef = useRef(null);
  const boundaryProjectSelectionRef = useRef('');
  const [now, setNow] = useState(Date.now());
  const [serverClockOffset, setServerClockOffset] = useState(0);
  const [incidents, setIncidents] = useState([]);
  const [incidentFilter, setIncidentFilter] = useState('');
  const [incidentNotes, setIncidentNotes] = useState({});
  const apiRef = useRef(api);
  apiRef.current = api;

  const refresh = useCallback(async () => {
    setLoading(true);
    setLoadError('');
    try {
      const result = await apiRef.current('/api/situation-room/dashboard');
      const incidentResult = await apiRef.current('/api/situation-room/incidents?limit=100');
      const mapQuery = new URLSearchParams({ hours: mapHours });
      if (mapProjectId) mapQuery.set('project_id', mapProjectId);
      const mapResult = await apiRef.current(
        `/api/situation-room/map-data?${mapQuery.toString()}`,
      );
      setServerClockOffset(Date.parse(result.generated_at) - Date.now());
      setDashboard(result);
      setIncidents(incidentResult.items || []);
      setMapData(mapResult);
      const selectedBoundary = mapResult.boundaries?.find(
        boundary => boundary.project_id === Number(mapProjectId),
      );
      if (boundaryProjectSelectionRef.current !== mapProjectId) {
        boundaryProjectSelectionRef.current = mapProjectId;
        setBoundaryEnforced(Boolean(selectedBoundary?.enforced));
      }
      setLocations(previous => {
        const latest = new Map();
        const activeIds = new Set(result.enumerators.map(person => person.user_id));
        for (const point of previous) {
          if (activeIds.has(point.user_id)) latest.set(point.user_id, point);
        }
        for (const person of result.enumerators) {
          if (person.latitude == null || person.longitude == null) continue;
          const current = latest.get(person.user_id);
          const storedAt = Date.parse(person.recorded_at || '');
          const currentAt = Date.parse(current?.recorded_at || '');
          if (!current || !Number.isFinite(currentAt) || storedAt >= currentAt) {
            latest.set(person.user_id, person);
          }
        }
        return [...latest.values()];
      });
    } catch (error) {
      setLoadError(`Could not load Situation Room data: ${error.message}`);
    } finally {
      setLoading(false);
    }
  }, [mapHours, mapProjectId, setLocations]);

  useEffect(() => {
    refresh();
    const timer = window.setInterval(refresh, 30000);
    return () => window.clearInterval(timer);
  }, [refresh, refreshKey]);

  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 10000);
    return () => window.clearInterval(timer);
  }, []);

  const liveLocations = useMemo(
    () => new Map(locations.map(point => [point.user_id, point])),
    [locations],
  );
  const enumerators = useMemo(() => (dashboard?.enumerators || []).map(person => {
    const update = liveLocations.get(person.user_id);
    const storedTime = Date.parse(person.recorded_at || '');
    const updateTime = Date.parse(update?.recorded_at || '');
    const point = update && (!Number.isFinite(storedTime) || updateTime >= storedTime)
      ? { ...person, ...update }
      : person;
    const recordedTime = Date.parse(point.recorded_at || '');
    const age = Number.isFinite(recordedTime)
      ? Math.max(0, Math.floor((now + serverClockOffset - recordedTime) / 1000))
      : null;
    const trackingStatus = !point.tracking_enabled
      ? 'tracking_paused'
      : age == null
        ? 'no_location'
        : age <= (dashboard?.stale_after_seconds || 90)
          ? point.capture_source === 'offline_sync' ? 'synchronized' : 'live'
          : age <= 300 ? 'stale' : 'offline';
    return { ...point, age_seconds: age, tracking_status: trackingStatus };
  }), [dashboard, liveLocations, now, serverClockOffset]);

  const mappedEnumerators = enumerators.filter(
    person => person.latitude != null && person.longitude != null,
  );
  const mappedIncidents = incidents.filter(item => item.latitude != null && item.longitude != null);
  const mappedInterviews = (mapData?.interviews || []).filter(
    item => item.latitude != null && item.longitude != null,
  );
  const mapTrails = (mapData?.trails || []).filter(
    trail => Array.isArray(trail.points) && trail.points.length > 1,
  );
  const projectBoundaries = mapData?.boundaries || [];
  const boundaryMapPoints = projectBoundaries.flatMap(boundary =>
    boundaryCoordinates(boundary.geojson),
  );
  const mapPoints = [
    ...mappedEnumerators.map(person => [person.latitude, person.longitude]),
    ...mappedIncidents.map(item => [item.latitude, item.longitude]),
    ...mappedInterviews.map(item => [item.latitude, item.longitude]),
    ...boundaryMapPoints,
  ];
  const pointKey = [
    ...mappedEnumerators.map(person => `${person.user_id}:${person.latitude}:${person.longitude}`),
    ...mappedIncidents.map(item => `incident-${item.id}:${item.latitude}:${item.longitude}`),
    ...mappedInterviews.map(item => `interview-${item.id}:${item.latitude}:${item.longitude}`),
    ...projectBoundaries.map(boundary => `boundary-${boundary.project_id}:${JSON.stringify(boundary.geojson)}`),
  ].join('|');
  const center = mapPoints[0] || [6.5244, 3.3792];
  const feed = (dashboard?.submissions || []).filter(submission => {
    if (filter === 'flagged' && !submission.quality_flags?.length) return false;
    const term = search.trim().toLowerCase();
    return !term || [
      submission.enumerator_name,
      submission.project_name,
      submission.form_title,
    ].some(value => value?.toLowerCase().includes(term));
  });
  const stats = dashboard?.stats || {};
  const openIncidents = incidents.filter(item => item.status !== 'resolved').length;
  const visibleIncidents = incidentFilter
    ? incidents.filter(item => item.status === incidentFilter)
    : incidents;

  const importBoundary = async event => {
    const file = event.target.files?.[0];
    if (!file || !mapProjectId) return;
    setBoundaryMessage('');
    try {
      if (file.size > 2_000_000) {
        throw new Error('GeoJSON boundary files must be 2 MB or smaller.');
      }
      const geojson = JSON.parse(await file.text());
      await apiRef.current(`/api/projects/${mapProjectId}/boundary`, {
        method: 'PUT',
        body: JSON.stringify({ geojson, enforce: boundaryEnforced }),
      });
      setBoundaryMessage('Project boundary imported and saved.');
      await refresh();
    } catch (error) {
      setBoundaryMessage(`Boundary import failed: ${error.message}`);
    } finally {
      event.target.value = '';
    }
  };

  const exportBoundary = async () => {
    if (!mapProjectId) return;
    setBoundaryMessage('');
    try {
      const geojson = await apiRef.current(
        `/api/projects/${mapProjectId}/boundary.geojson`,
      );
      const url = URL.createObjectURL(
        new Blob([JSON.stringify(geojson, null, 2)], {
          type: 'application/geo+json',
        }),
      );
      const link = document.createElement('a');
      link.href = url;
      link.download = `project-${mapProjectId}-boundary.geojson`;
      link.click();
      window.setTimeout(() => URL.revokeObjectURL(url), 1000);
      setBoundaryMessage('Project boundary exported.');
    } catch (error) {
      setBoundaryMessage(`Boundary export failed: ${error.message}`);
    }
  };

  const updateIncident = async (incident, status) => {
    try {
      const updated = await apiRef.current(`/api/situation-room/incidents/${incident.id}`, {
        method: 'PATCH',
        body: JSON.stringify({
          status,
          supervisor_note: incidentNotes[incident.id] || '',
        }),
      });
      setIncidents(previous => previous.map(item => item.id === incident.id ? updated : item));
    } catch (error) {
      setLoadError(`Could not update incident #${incident.id}: ${error.message}`);
    }
  };

  return (
    <section className="situation-room">
      <div className="section-head situation-heading">
        <div>
          <p className="situation-kicker">FIELD OPERATIONS / MONITORING</p>
          <h2>Situation Room</h2>
          <p className="muted">Monitor submissions, GPS evidence, audio uploads and fieldwork review flags.</p>
        </div>
        <button className="secondary" onClick={refresh} disabled={loading}>
          {loading ? 'Refreshing…' : '↻ Refresh feed'}
        </button>
      </div>

      {loadError && <p className="situation-error" role="alert">{loadError}</p>}

      <div className="situation-stats" aria-label="Fieldwork summary">
        <article className="situation-stat"><span>Total received</span><strong>{stats.total_received ?? '—'}</strong></article>
        <article className="situation-stat"><span>GPS captured</span><strong>{stats.gps_captured ?? '—'}</strong></article>
        <article className="situation-stat"><span>Audio uploaded</span><strong>{stats.audio_uploaded ?? '—'}</strong></article>
        <article className="situation-stat situation-stat-flagged"><span>Flagged</span><strong>{stats.flagged ?? '—'}</strong></article>
        <article className="situation-stat situation-stat-flagged"><span>Open field reports</span><strong>{openIncidents}</strong></article>
      </div>

      <div className="situation-analytics" aria-label="Submission analytics">
        <section className="panel situation-chart-panel">
          <h3>Submission trend</h3>
          <p>Accepted interviews by day over the last 14 days.</p>
          <SubmissionTrendChart points={dashboard?.analytics?.daily_received} />
        </section>
        <section className="panel situation-chart-panel">
          <h3>Review status</h3>
          <p>All submissions in this workspace.</p>
          <ReviewStatusChart items={dashboard?.analytics?.review_status_counts} />
        </section>
      </div>

      <section className="panel situation-map-panel">
        <div className="section-head">
          <div>
            <h3>Live enumerator map</h3>
            <p className="muted">Positions are classified as live, stale, offline or synchronized. GPS paths and interview locations use the selected period.</p>
          </div>
          <button className="secondary" onClick={refresh} disabled={loading}>Refresh positions</button>
        </div>
        <div className="situation-map-controls">
          <label>
            Project
            <select
              value={mapProjectId}
              onChange={event => setMapProjectId(event.target.value)}
            >
              <option value="">All projects</option>
              {(mapData?.projects || []).map(project => (
                <option key={project.project_id} value={project.project_id}>
                  {project.project_name}
                </option>
              ))}
            </select>
          </label>
          <label>
            Trail period
            <select value={mapHours} onChange={event => setMapHours(event.target.value)}>
              <option value="24">Last 24 hours</option>
              <option value="72">Last 3 days</option>
              <option value="168">Last 7 days</option>
            </select>
          </label>
          {canManageProjects && (
            <label className="situation-boundary-enforce">
              <input
                type="checkbox"
                checked={boundaryEnforced}
                onChange={event => setBoundaryEnforced(event.target.checked)}
              />
              Enforce boundary on submissions
            </label>
          )}
          {canManageProjects && (
            <button
              className="secondary"
              onClick={() => boundaryFileRef.current?.click()}
              disabled={!mapProjectId}
            >
              Import GeoJSON boundary
            </button>
          )}
          <input
            ref={boundaryFileRef}
            type="file"
            accept=".geojson,.json,application/geo+json,application/json"
            onChange={importBoundary}
            hidden
          />
          <button
            className="secondary"
            onClick={exportBoundary}
            disabled={!mapProjectId || !projectBoundaries.length}
          >
            Export GeoJSON
          </button>
        </div>
        {boundaryMessage && <p className="situation-map-message" role="status">{boundaryMessage}</p>}
        <div className="situation-map-layout">
          <div className="situation-map">
            {mapPoints.length ? (
              <MapContainer center={center} zoom={12} scrollWheelZoom style={{ height: 330, width: '100%' }}>
                <TileLayer
                  attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap contributors</a>'
                  url="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
                />
                <FitMapToMarkers points={mapPoints} pointKey={pointKey} />
                {projectBoundaries.map(boundary => boundary.geojson && (
                  <GeoJSON
                    key={`boundary-${boundary.project_id}`}
                    data={boundary.geojson}
                    style={{
                      color: boundary.enforced ? '#b4232f' : '#1565c0',
                      weight: 2,
                      fillOpacity: 0.12,
                    }}
                  />
                ))}
                {mapTrails.map(trail => (
                  <Polyline
                    key={`trail-${trail.user_id}`}
                    positions={trail.points.map(point => [point.latitude, point.longitude])}
                    pathOptions={{ color: '#6f42c1', weight: 3, opacity: 0.7 }}
                  />
                ))}
                {mappedEnumerators.map(person => (
                  <Marker key={person.user_id} position={[person.latitude, person.longitude]} icon={markerIcon}>
                    <Popup>
                      <strong>{person.name}</strong><br />
                      {person.tracking_status === 'live' ? 'Live' : person.tracking_status.replace('_', ' ')}<br />
                      {formatAge(person.age_seconds)}<br />
                      Sync: {person.sync_status || 'unknown'}<br />
                      GPS ±{person.accuracy == null ? '—' : `${Math.round(person.accuracy)}m`}<br />
                      Battery {person.battery == null ? 'unknown' : `${person.battery}%`}
                    </Popup>
                  </Marker>
                ))}
                {mappedInterviews.map(interview => (
                  <CircleMarker
                    key={`interview-${interview.id}`}
                    center={[interview.latitude, interview.longitude]}
                    radius={6}
                    pathOptions={{
                      color: interview.review_status === 'approved' ? '#25824f' : '#d48616',
                      fillOpacity: 0.85,
                    }}
                  >
                    <Popup>
                      <strong>Interview #{interview.id}</strong><br />
                      {interview.form_title} · {interview.enumerator_name}<br />
                      {interview.review_status.replaceAll('_', ' ')}<br />
                      GPS ±{interview.accuracy == null ? '—' : `${Math.round(interview.accuracy)}m`}
                    </Popup>
                  </CircleMarker>
                ))}
                {mappedIncidents.map(incident => (
                  <Marker key={`incident-${incident.id}`} position={[incident.latitude, incident.longitude]} icon={markerIcon}>
                    <Popup>
                      <strong>{incident.priority.toUpperCase()} field report</strong><br />
                      {incident.reporter_name} · {incident.category.replaceAll('_', ' ')}<br />
                      {incident.status.replaceAll('_', ' ')}<br />
                      {incident.description}
                    </Popup>
                  </Marker>
                ))}
              </MapContainer>
            ) : (
              <div className="situation-map-empty">No enumerator GPS positions received yet.</div>
            )}
          </div>
          <div className="situation-enumerator-list" aria-label="Enumerator locations">
            {enumerators.length ? enumerators.map(person => (
              <article className={`situation-enumerator ${person.tracking_status}`} key={person.user_id}>
                <span className="situation-status-dot" aria-hidden="true" />
                <div>
                  <strong>{person.name}</strong>
                  <small>{person.tracking_status === 'live' ? 'Live' : person.tracking_status.replace('_', ' ')}</small>
                  <small>{formatAge(person.age_seconds)} · GPS ±{person.accuracy == null ? '—' : `${Math.round(person.accuracy)}m`}</small>
                  <small>Sync: {person.sync_status || 'unknown'}{person.capture_source === 'offline_sync' ? ' · offline capture' : ''}</small>
                </div>
                <span className="situation-battery">{person.battery == null ? '—' : `${person.battery}%`}</span>
              </article>
            )) : (
              <div className="situation-map-empty">No active enumerators in this workspace.</div>
            )}
          </div>
        </div>
      </section>

      <section className="panel situation-incidents-panel">
        <div className="section-head">
          <div>
            <h3>Field incidents &amp; supervisor actions</h3>
            <p className="muted">Reports from enumerators are recorded and audited. Resolution requires a supervisor note.</p>
          </div>
          <label>
            <span className="sr-only">Filter field reports</span>
            <select value={incidentFilter} onChange={event => setIncidentFilter(event.target.value)}>
              <option value="">All reports</option>
              <option value="open">Open</option>
              <option value="acknowledged">Acknowledged</option>
              <option value="needs_follow_up">Needs follow-up</option>
              <option value="resolved">Resolved</option>
            </select>
          </label>
        </div>
        {incidents.length === 0 && <p className="empty">No field reports match this filter.</p>}
        <div className="situation-incident-list">
          {visibleIncidents.map(incident => (
            <article className={`situation-incident ${incident.priority}`} key={incident.id}>
              <div className="form-row">
                <div>
                  <strong>{incident.category.replaceAll('_', ' ')} · {incident.reporter_name}</strong>
                  <small>{submissionTime(incident.created_at)} · {incident.status.replaceAll('_', ' ')}</small>
                  {incident.latitude != null && <small>GPS {incident.latitude.toFixed(5)}, {incident.longitude.toFixed(5)}</small>}
                </div>
                <span className={`incident-priority ${incident.priority}`}>{incident.priority}</span>
              </div>
              <p>{incident.description}</p>
              {incident.supervisor_note && <p className="incident-supervisor-note"><b>Supervisor note:</b> {incident.supervisor_note}</p>}
              {incident.status !== 'resolved' && (
                <>
                  <label>
                    Supervisor note
                    <textarea
                      rows="2"
                      maxLength={2000}
                      value={incidentNotes[incident.id] ?? incident.supervisor_note ?? ''}
                      onChange={event => setIncidentNotes(previous => ({ ...previous, [incident.id]: event.target.value }))}
                    />
                  </label>
                  <div className="actions">
                    {incident.status === 'open' && <button className="secondary" onClick={() => updateIncident(incident, 'acknowledged')}>Acknowledge</button>}
                    <button className="secondary" onClick={() => updateIncident(incident, 'needs_follow_up')}>Needs follow-up</button>
                    <button className="primary" disabled={!(incidentNotes[incident.id] || '').trim()} onClick={() => updateIncident(incident, 'resolved')}>Resolve incident</button>
                  </div>
                </>
              )}
            </article>
          ))}
        </div>
      </section>

      <section className="panel situation-feed-panel">
        <div className="section-head situation-feed-heading">
          <div>
            <h3>Incident &amp; submission feed</h3>
            <p className="muted">Latest accepted interviews; GPS and audio status reflect received data.</p>
          </div>
          <div className="situation-feed-controls">
            <label>
              <span className="sr-only">Filter submissions</span>
              <select value={filter} onChange={event => setFilter(event.target.value)}>
                <option value="all">All</option>
                <option value="flagged">Flagged</option>
              </select>
            </label>
            <label>
              <span className="sr-only">Search enumerator, project, or questionnaire</span>
              <input value={search} onChange={event => setSearch(event.target.value)} placeholder="Search enumerator or project" />
            </label>
          </div>
        </div>
        <div className="situation-feed-table-wrap">
          <table className="situation-feed-table">
            <thead>
              <tr><th>Received</th><th>Enumerator</th><th>Project / questionnaire</th><th>Timing</th><th>GPS</th><th>Audio</th><th>Review</th><th>Media</th></tr>
            </thead>
            <tbody>
              {feed.map(submission => (
                <tr key={submission.id}>
                  <td>{submissionTime(submission.submitted_at)}</td>
                  <td>{submission.enumerator_name}</td>
                  <td>{submission.project_name}<small>{submission.form_title}{submission.form_version_number ? ` · v${submission.form_version_number}` : ''}</small></td>
                  <td>
                    <details>
                      <summary>
                        Active {formatDuration(submission.active_duration_seconds ?? submission.duration_seconds)}
                        {submission.pause_count ? ` · ${submission.pause_count} pauses` : ''}
                      </summary>
                      <dl>
                        <dt>Assignment issued (server)</dt><dd>{submissionTime(submission.assignment_issued_at)}</dd>
                        <dt>Device start</dt><dd>{submissionTime(submission.device_started_at)}</dd>
                        <dt>Device finish</dt><dd>{submissionTime(submission.device_finished_at)}</dd>
                        <dt>Device submit</dt><dd>{submissionTime(submission.device_submitted_at)}</dd>
                        <dt>Server received</dt><dd>{submissionTime(submission.submitted_at)}</dd>
                        <dt>Elapsed</dt><dd>{formatDuration(submission.elapsed_duration_seconds)}</dd>
                        <dt>Active</dt><dd>{formatDuration(submission.active_duration_seconds ?? submission.duration_seconds)}</dd>
                      </dl>
                      {submission.timing_events?.length > 0 && (
                        <ol>
                          {submission.timing_events.map(event => (
                            <li key={event.event_id}>
                              {String(event.event_type || 'event').replaceAll('_', ' ')} · {submissionTime(event.occurred_at)}
                            </li>
                          ))}
                        </ol>
                      )}
                      <small>Device times are reported by the enumerator app; delayed offline sync is not evidence of misconduct.</small>
                    </details>
                  </td>
                  <td>{submission.gps_captured ? `Captured${submission.gps_accuracy == null ? '' : ` · ±${Math.round(submission.gps_accuracy)}m`}` : 'Missing'}</td>
                  <td>{submission.audio_uploaded ? 'Uploaded' : '—'}</td>
                  <td>
                    <span className={`situation-review-badge ${submission.quality_flags?.length ? 'flagged' : submission.review_status}`}>
                      {submission.quality_flags?.length ? 'Flagged' : (submission.review_status || 'pending').replace('_', ' ')}
                    </span>
                    {submission.quality_flags?.length > 0 && <small>{submission.quality_flags.join(', ')}</small>}
                  </td>
                  <td><SubmissionMediaReview submissionId={submission.id} /></td>
                </tr>
              ))}
              {!feed.length && <tr><td className="situation-feed-empty" colSpan="8">No submissions match this filter.</td></tr>}
            </tbody>
          </table>
        </div>
      </section>
    </section>
  );
}
