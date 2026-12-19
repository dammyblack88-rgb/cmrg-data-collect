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
import './SituationRoomLocation.css';
import './FieldIncidents.css';
import SubmissionMediaReview from './SubmissionMediaReview.jsx';
import FieldMessenger from './FieldMessenger.jsx';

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

function AnimatedMetric({ value, suffix = '', decimals = 0 }) {
  const numericValue = typeof value === 'number' && Number.isFinite(value)
    ? value
    : null;
  const [displayValue, setDisplayValue] = useState(numericValue || 0);
  const displayValueRef = useRef(numericValue || 0);

  useEffect(() => {
    if (numericValue == null) return undefined;
    const startValue = displayValueRef.current;
    const startedAt = performance.now();
    let frameId;
    const animate = now => {
      const progress = Math.min(1, (now - startedAt) / 650);
      const eased = 1 - (1 - progress) ** 3;
      const nextValue = startValue + (numericValue - startValue) * eased;
      displayValueRef.current = nextValue;
      setDisplayValue(nextValue);
      if (progress < 1) frameId = requestAnimationFrame(animate);
    };
    frameId = requestAnimationFrame(animate);
    return () => cancelAnimationFrame(frameId);
  }, [numericValue]);

  if (numericValue == null) return <>{value ?? '—'}</>;
  return (
    <>
      {displayValue.toLocaleString(undefined, {
        minimumFractionDigits: decimals,
        maximumFractionDigits: decimals,
      })}
      {suffix}
    </>
  );
}

function MotionGlobe({ activeCount }) {
  return (
    <article className="situation-globe-panel">
      <div className="situation-globe-copy">
        <p className="situation-kicker">REGIONAL SIGNAL</p>
        <h3>West Africa field network</h3>
        <p>Live field activity routed to CMRG headquarters.</p>
        <div className="situation-globe-status">
          <span className="situation-live-dot" />
          <strong>{activeCount}</strong>
          <span>enumerators live</span>
        </div>
        <small>NETWORK FOCUS · NIGERIA</small>
      </div>
      <div
        className="situation-globe"
        role="img"
        aria-label={`Animated West Africa globe focused on Nigeria, with ${activeCount} live enumerators`}
      >
        <svg viewBox="0 0 240 240" aria-hidden="true">
          <defs>
            <clipPath id="situation-globe-clip">
              <circle cx="120" cy="120" r="94" />
            </clipPath>
            <radialGradient id="situation-globe-fill" cx="38%" cy="35%">
              <stop offset="0%" stopColor="#153a52" />
              <stop offset="100%" stopColor="#07131f" />
            </radialGradient>
          </defs>
          <circle className="situation-globe-orbit" cx="120" cy="120" r="105" />
          <circle className="situation-globe-surface" cx="120" cy="120" r="94" fill="url(#situation-globe-fill)" />
          <g clipPath="url(#situation-globe-clip)">
            <ellipse className="situation-globe-grid" cx="120" cy="120" rx="49" ry="94" />
            <ellipse className="situation-globe-grid" cx="120" cy="120" rx="94" ry="35" />
            <path
              className="situation-globe-land"
              d="M92 40 112 45 127 54 139 71 135 83 147 97 139 111 135 127 125 139 123 159 111 179 101 163 97 145 88 132 83 113 73 102 81 86 76 70 84 54Z"
            />
            <path className="situation-globe-arc arc-one" d="M42 77 Q93 35 123 108" />
            <path className="situation-globe-arc arc-two" d="M190 67 Q151 62 123 108" />
            <path className="situation-globe-arc arc-three" d="M63 174 Q92 162 123 108" />
            <circle className="situation-globe-origin origin-one" cx="43" cy="77" r="3" />
            <circle className="situation-globe-origin origin-two" cx="190" cy="67" r="3" />
            <circle className="situation-globe-origin origin-three" cx="63" cy="174" r="3" />
            <circle className="situation-globe-hq" cx="123" cy="108" r="4" />
          </g>
        </svg>
        <span className="situation-globe-label">HQ · LAGOS</span>
      </div>
    </article>
  );
}

function FitMapToMarkers({ points, pointKey, focused }) {
  const map = useMap();
  useEffect(() => {
    if (focused) return;
    if (points.length === 1) map.setView(points[0], 12);
    if (points.length > 1) map.fitBounds(points, { padding: [28, 28], maxZoom: 13 });
  }, [map, pointKey, focused]);
  return null;
}

function FlyToPoint({ target }) {
  const map = useMap();
  useEffect(() => {
    if (!target) return;
    map.flyTo(
      [target.latitude, target.longitude],
      Math.max(15, map.getZoom()),
      { animate: true, duration: 1.15 },
    );
  }, [map, target?.id, target?.latitude, target?.longitude]);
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
  const [mapSearchInput, setMapSearchInput] = useState('');
  const [mapSearch, setMapSearch] = useState('');
  const [mapProjectId, setMapProjectId] = useState('');
  const [mapHours, setMapHours] = useState('168');
  const [boundaryEnforced, setBoundaryEnforced] = useState(false);
  const [boundaryMessage, setBoundaryMessage] = useState('');
  const boundaryFileRef = useRef(null);
  const boundaryProjectSelectionRef = useRef('');
  const [now, setNow] = useState(Date.now());
  const [serverClockOffset, setServerClockOffset] = useState(0);
  const [incidents, setIncidents] = useState([]);
  const [incidentFilter, setIncidentFilter] = useState('');
  const [incidentNotes, setIncidentNotes] = useState({});
  const [syncLatencyMs, setSyncLatencyMs] = useState(null);
  const [focusedInterview, setFocusedInterview] = useState(null);
  const [selectedInterview, setSelectedInterview] = useState(null);
  const [selectedLocation, setSelectedLocation] = useState(null);
  const [locationError, setLocationError] = useState('');
  const [loadingLocation, setLoadingLocation] = useState(false);
  const [selectedEnumerator, setSelectedEnumerator] = useState(null);
  const [enumeratorDetail, setEnumeratorDetail] = useState(null);
  const [loadingEnumeratorDetail, setLoadingEnumeratorDetail] = useState(false);
  const [messengerOpen, setMessengerOpen] = useState(false);
  const [messengerEnumeratorId, setMessengerEnumeratorId] = useState(null);
  const locationRequestId = useRef(0);
  const [transcriptionWarnings, setTranscriptionWarnings] = useState({});
  const handleTranscriptQualityChange = useCallback((submissionId, needsReview) => {
    setTranscriptionWarnings(current => ({
      ...current,
      [submissionId]: needsReview,
    }));
  }, []);
  const apiRef = useRef(api);
  const mapPanelRef = useRef(null);
  apiRef.current = api;
  const loadPhotoBlob = useCallback(
    path => apiRef.current(path, { responseType: 'blob' }),
    [],
  );
  const apiBlob = useCallback(
    path => apiRef.current(path, { responseType: 'blob' }),
    [],
  );

  const refresh = useCallback(async () => {
    const startedAt = performance.now();
    setLoading(true);
    setLoadError('');
    try {
      const result = await apiRef.current('/api/situation-room/dashboard');
      const incidentResult = await apiRef.current('/api/situation-room/incidents?limit=100');
      setServerClockOffset(Date.parse(result.generated_at) - Date.now());
      setDashboard(result);
      setIncidents(incidentResult.items || []);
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
      setSyncLatencyMs(Math.round(performance.now() - startedAt));
      setLoading(false);
    }
  }, [setLocations]);

  const refreshMapData = useCallback(async () => {
    try {
      const mapQuery = new URLSearchParams({ hours: mapHours });
      if (mapProjectId) mapQuery.set('project_id', mapProjectId);
      if (mapSearch) mapQuery.set('search', mapSearch);
      const mapResult = await apiRef.current(
        `/api/situation-room/map-data?${mapQuery.toString()}`,
      );
      setMapData(mapResult);
      const selectedBoundary = mapResult.boundaries?.find(
        boundary => boundary.project_id === Number(mapProjectId),
      );
      if (boundaryProjectSelectionRef.current !== mapProjectId) {
        boundaryProjectSelectionRef.current = mapProjectId;
        setBoundaryEnforced(Boolean(selectedBoundary?.enforced));
      }
    } catch (error) {
      setLoadError(`Could not load map data: ${error.message}`);
    }
  }, [mapHours, mapProjectId, mapSearch]);

  useEffect(() => {
    refresh();
    const timer = window.setInterval(refresh, 30000);
    return () => window.clearInterval(timer);
  }, [refresh, refreshKey]);

  useEffect(() => {
    const timer = window.setTimeout(
      () => setMapSearch(mapSearchInput.trim()),
      250,
    );
    return () => window.clearTimeout(timer);
  }, [mapSearchInput]);

  useEffect(() => {
    refreshMapData();
    const timer = window.setInterval(refreshMapData, 30000);
    return () => window.clearInterval(timer);
  }, [refreshMapData, refreshKey]);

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
  const visibleMappedEnumerators = mapSearch
    ? mappedEnumerators.filter(person => person.name?.toLowerCase().includes(mapSearch.toLowerCase()))
    : mappedEnumerators;
  const visibleEnumerators = mapSearch
    ? enumerators.filter(person => person.name?.toLowerCase().includes(mapSearch.toLowerCase()))
    : enumerators;
  const mappedIncidents = mapSearch
    ? []
    : incidents.filter(item => item.latitude != null && item.longitude != null);
  const mappedInterviews = (mapData?.interviews || []).filter(
    item => item.latitude != null && item.longitude != null,
  );
  const interviewLocationsById = useMemo(
    () => new Map(mappedInterviews.map(interview => [interview.id, interview])),
    [mapData],
  );
  const mapTrails = (mapData?.trails || []).filter(
    trail => Array.isArray(trail.points) && trail.points.length > 1,
  );
  const projectBoundaries = mapData?.boundaries || [];
  const boundaryMapPoints = projectBoundaries.flatMap(boundary =>
    boundaryCoordinates(boundary.geojson),
  );
  const mapPoints = mapSearch
    ? [
      ...visibleMappedEnumerators.map(person => [person.latitude, person.longitude]),
      ...mappedInterviews.map(item => [item.latitude, item.longitude]),
    ]
    : [
      ...mappedEnumerators.map(person => [person.latitude, person.longitude]),
      ...mappedIncidents.map(item => [item.latitude, item.longitude]),
      ...mappedInterviews.map(item => [item.latitude, item.longitude]),
      ...boundaryMapPoints,
    ];
  const pointKey = [
    mapSearch,
    ...visibleMappedEnumerators.map(person => `${person.user_id}:${person.latitude}:${person.longitude}`),
    ...(mapSearch ? [] : mappedIncidents.map(item => `incident-${item.id}:${item.latitude}:${item.longitude}`)),
    ...mappedInterviews.map(item => `interview-${item.id}:${item.latitude}:${item.longitude}`),
    ...projectBoundaries.map(boundary => `boundary-${boundary.project_id}:${JSON.stringify(boundary.geojson)}`),
  ].join('|');
  const center = mapPoints[0] || [6.5244, 3.3792];
  const feed = (dashboard?.submissions || []).filter(submission => {
    if (filter === 'flagged' && !submission.quality_flags?.length) return false;
    const term = search.trim().toLowerCase();
    return !term || [
      submission.enumerator_name,
      submission.source_username,
      submission.outlet_code,
      submission.state,
      submission.region,
      submission.project_name,
      submission.form_title,
    ].some(value => value?.toLowerCase().includes(term));
  });
  const stats = dashboard?.stats || {};
  const activeEnumeratorCount = enumerators.filter(
    person => person.tracking_status === 'live',
  ).length;
  const latestSubmission = dashboard?.submissions?.[0] || null;
  const openIncidents = incidents.filter(item => item.status !== 'resolved').length;
  const visibleIncidents = incidentFilter
    ? incidents.filter(item => item.status === incidentFilter)
    : incidents;

  const focusInterview = async interview => {
    const requestId = ++locationRequestId.current;
    setFocusedInterview(interview);
    setSelectedInterview(interview);
    setSelectedLocation(null);
    setLocationError('');
    setLoadingLocation(true);
    setMapHours('168');
    mapPanelRef.current?.scrollIntoView({ behavior: 'smooth', block: 'center' });
    try {
      const location = await apiRef.current(
        `/api/submissions/${interview.id}/location`,
      );
      if (requestId === locationRequestId.current) setSelectedLocation(location);
    } catch (error) {
      if (requestId === locationRequestId.current) setLocationError(error.message);
    } finally {
      if (requestId === locationRequestId.current) setLoadingLocation(false);
    }
  };

  const openEnumerator = async person => {
    setSelectedEnumerator(person);
    setEnumeratorDetail(null);
    setLoadingEnumeratorDetail(true);
    try {
      const query = mapProjectId ? `?project_id=${encodeURIComponent(mapProjectId)}` : '';
      setEnumeratorDetail(
        await apiRef.current(
          `/api/situation-room/enumerators/${person.user_id}${query}`,
        ),
      );
    } catch (error) {
      setLoadError(`Could not load enumerator activity: ${error.message}`);
    } finally {
      setLoadingEnumeratorDetail(false);
    }
  };

  const closeEnumerator = () => {
    setSelectedEnumerator(null);
    setEnumeratorDetail(null);
  };

  const openEnumeratorMessenger = person => {
    setMessengerEnumeratorId(person.user_id);
    setMessengerOpen(true);
  };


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
      <div className="situation-command-header">
        <div className="situation-command-symbol" aria-hidden="true">
          <span />
        </div>
        <div className="situation-command-copy">
          <p>CMRG FIELD INTELLIGENCE</p>
          <h2>Situation Room</h2>
        </div>
        <p className="situation-command-description">
          Real-time visibility into field operations, interviews, enumerator activity and research progress.
        </p>
        <div className="situation-command-status">
          <span className="situation-live-badge"><span className="situation-live-dot" /> LIVE</span>
          <small>WebSocket telemetry / 30 sec refresh</small>
        </div>
        <button className="situation-header-refresh" onClick={refresh} disabled={loading}>
          {loading ? 'Refreshing…' : '↻ Refresh'}
        </button>
      </div>

      {loadError && <p className="situation-error" role="alert">{loadError}</p>}

      <div className="situation-stats" aria-label="Fieldwork summary">
        <article className="situation-stat">
          <span className="situation-stat-icon">▦</span>
          <div><span>Active projects</span><strong><AnimatedMetric value={stats.active_projects} /></strong></div>
        </article>
        <article className="situation-stat">
          <span className="situation-stat-icon">♟</span>
          <div><span>Enumerators online</span><strong><AnimatedMetric value={activeEnumeratorCount} /></strong></div>
        </article>
        <article className="situation-stat">
          <span className="situation-stat-icon">▤</span>
          <div><span>Total submissions</span><strong><AnimatedMetric value={stats.total_received} /></strong></div>
        </article>
        <article className="situation-stat">
          <span className="situation-stat-icon">▣</span>
          <div><span>Interviews today</span><strong><AnimatedMetric value={stats.interviews_today} /></strong></div>
        </article>
        <article className="situation-stat">
          <span className="situation-stat-icon">⌖</span>
          <div>
            <span>Geofence pass rate</span>
            <strong><AnimatedMetric value={stats.geofence_pass_rate} suffix="%" decimals={1} /></strong>
          </div>
        </article>
        <article className="situation-stat">
          <span className="situation-stat-icon">◷</span>
          <div><span>Pending submissions</span><strong><AnimatedMetric value={stats.pending_review} /></strong></div>
        </article>
        <article className="situation-stat situation-stat-flagged">
          <span className="situation-stat-icon">⚑</span>
          <div><span>Flagged</span><strong><AnimatedMetric value={stats.flagged} /></strong></div>
        </article>
        <article className="situation-stat">
          <span className="situation-stat-icon">↻</span>
          <div><span>Sync latency</span><strong><AnimatedMetric value={syncLatencyMs} suffix=" ms" /></strong></div>
        </article>
      </div>

      <div className="situation-analytics" aria-label="Submission analytics">
        <section className="panel situation-chart-panel">
          <div className="situation-chart-heading">
            <h3>Submission &amp; interview analytics</h3>
            <span>7 Days</span>
          </div>
          <SubmissionTrendChart points={dashboard?.analytics?.daily_received} />
        </section>
        <section className="panel situation-chart-panel situation-coverage-panel">
          <h3>Live field coverage</h3>
          <div className="situation-live-coverage">
            <p className="situation-coverage-note">
              Counts use server-received project, location, and submission data.
              Live locations require enumerator sharing and may be delayed by
              device connectivity or permissions.
            </p>
            <div className="situation-coverage-stats">
              <div><strong>{(mapData?.projects || []).length}</strong><span>projects in map data</span></div>
              <div><strong>{mappedEnumerators.length}</strong><span>enumerators with GPS</span></div>
              <div><strong>{stats.gps_captured ?? 0}</strong><span>GPS-tagged submissions</span></div>
            </div>
          </div>
        </section>
        <section className="panel situation-chart-panel situation-review-panel">
          <h3>Submission quality</h3>
          <ReviewStatusChart items={dashboard?.analytics?.review_status_counts} />
        </section>
      </div>

      <section className="panel situation-map-panel" ref={mapPanelRef}>
        <div className="section-head">
          <div>
            <h3>Live enumerator map</h3>
            <p className="muted">Positions are classified as live, stale, offline or synchronized. GPS paths and interview locations use the selected period.</p>
          </div>
          <button className="secondary" onClick={refresh} disabled={loading}>Refresh positions</button>
        </div>
        <div className="situation-map-controls">
          <label className="situation-map-search">
            Search locations
            <input
              type="search"
              maxLength={120}
              value={mapSearchInput}
              onChange={event => setMapSearchInput(event.target.value)}
              placeholder="Landmark, LGA/state, enumerator, household ID, access code"
              aria-label="Search map by location, landmark, LGA, state, enumerator, household ID, or access code"
            />
          </label>
          <label>
            Project
            <select
              value={mapProjectId}
              onChange={event => {
                setFocusedInterview(null);
                setMapProjectId(event.target.value);
              }}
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
            <select
              value={mapHours}
              onChange={event => {
                setFocusedInterview(null);
                setMapHours(event.target.value);
              }}
            >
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
        {mapSearch && (
          <p className="situation-map-message" role="status">
            {mappedInterviews.length + visibleMappedEnumerators.length} matching map result(s) in the selected time period.
          </p>
        )}
        {boundaryMessage && <p className="situation-map-message" role="status">{boundaryMessage}</p>}
        <div className="situation-map-layout">
          <div className="situation-map">
            {mapPoints.length ? (
              <MapContainer center={center} zoom={12} scrollWheelZoom style={{ height: 330, width: '100%' }}>
                <TileLayer
                  attribution='Tiles &copy; Esri &mdash; Source: Esri, Maxar, Earthstar Geographics'
                  url="https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
                />
                <TileLayer
                  attribution='&copy; Esri'
                  url="https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}"
                />
                <FitMapToMarkers
                  points={mapPoints}
                  pointKey={pointKey}
                  focused={Boolean(focusedInterview)}
                />
                <FlyToPoint target={focusedInterview} />
                {projectBoundaries.map(boundary => boundary.geojson && (
                  <GeoJSON
                    key={`boundary-${boundary.project_id}`}
                    data={boundary.geojson}
                    style={{
                      color: boundary.enforced ? '#F04E45' : '#667085',
                      weight: 2,
                      fillOpacity: 0.12,
                    }}
                  />
                ))}
                {mapTrails.map(trail => (
                  <Polyline
                    key={`trail-${trail.user_id}`}
                    positions={trail.points.map(point => [point.latitude, point.longitude])}
                    pathOptions={{
                      color: '#10B981',
                      weight: 3,
                      opacity: 0.8,
                      dashArray: '8 10',
                      className: 'situation-movement-trail',
                    }}
                  />
                ))}
                {visibleMappedEnumerators.map(person => (
                  <Marker
                    key={person.user_id}
                    position={[person.latitude, person.longitude]}
                    icon={L.divIcon({
                      className: `situation-location-marker ${person.tracking_status}`,
                      html: '<span class="situation-marker-ring"></span><span class="situation-marker-core"></span>',
                      iconSize: [28, 28],
                      iconAnchor: [14, 14],
                    })}
                  >
                    <Popup>
                      <strong>{person.name}</strong><br />
                      {person.tracking_status === 'live' ? 'Live' : person.tracking_status.replace('_', ' ')}<br />
                      {formatAge(person.age_seconds)}<br />
                      Sync: {person.sync_status || 'unknown'}<br />
                      GPS ±{person.accuracy == null ? '—' : `${Math.round(person.accuracy)}m`}<br />
                      Battery {person.battery == null ? 'unknown' : `${person.battery}%`}<br />
                    </Popup>
                  </Marker>
                ))}
                {mappedInterviews.map(interview => (
                  <React.Fragment key={`interview-${interview.id}`}>
                    <CircleMarker
                      center={[interview.latitude, interview.longitude]}
                      radius={14}
                      pathOptions={{
                        className: 'situation-interview-radar',
                        color: '#F04E45',
                        fillOpacity: 0,
                        opacity: 0.75,
                        weight: 2,
                      }}
                    />
                    <CircleMarker
                      center={[interview.latitude, interview.longitude]}
                      radius={6}
                      pathOptions={{
                        className: 'situation-interview-point',
                        color: interview.quality_flags?.length
                          ? '#ff667d'
                          : interview.review_status === 'approved' ? '#48e39b' : '#f5b84b',
                        fillColor: interview.quality_flags?.length
                          ? '#ff667d'
                          : interview.review_status === 'approved' ? '#48e39b' : '#f5b84b',
                        fillOpacity: 0.9,
                      }}
                    >
                      <Popup>
                        <strong>{interview.outlet_code || `Interview #${interview.id}`}</strong>
                        {interview.outlet_code && <> · Submission #{interview.id}</>}<br />
                        {interview.form_title} · {interview.enumerator_name}<br />
                        {[interview.landmark, interview.lga, interview.state, interview.region].filter(Boolean).length > 0 && (
                          <>{[interview.landmark, interview.lga, interview.state, interview.region].filter(Boolean).join(' · ')}<br /></>
                        )}
                        {interview.household_id && <>Household: {interview.household_id}<br /></>}
                        {interview.source_username && <>Source username: {interview.source_username}<br /></>}
                        {interview.review_status.replaceAll('_', ' ')}<br />
                        {interview.quality_flags?.length
                          ? <>QC: {interview.quality_flags.join(', ')}<br /></>
                          : null}
                        GPS ±{interview.accuracy == null ? '—' : `${Math.round(interview.accuracy)}m`}
                        <br />
                        <button
                          type="button"
                          className="situation-message-button"
                          onClick={() => focusInterview(interview)}
                        >
                          Inspect location
                        </button>
                      </Popup>
                    </CircleMarker>
                  </React.Fragment>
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
              <div className="situation-map-empty">
                {mapSearch
                  ? 'No mapped interviews or enumerators match this search.'
                  : 'No GPS positions or interview locations received yet.'}
              </div>
            )}
          </div>
          <div className="situation-enumerator-list" aria-label="Enumerator locations">
            {visibleEnumerators.length ? visibleEnumerators.map(person => (
              <article
                className={`situation-enumerator ${person.tracking_status}`}
                key={person.user_id}
                role="button"
                tabIndex={0}
                aria-label={`Inspect ${person.name}`}
                onClick={() => openEnumerator(person)}
                onKeyDown={event => {
                  if (event.key === 'Enter' || event.key === ' ') {
                    event.preventDefault();
                    openEnumerator(person);
                  }
                }}
              >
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
              <div className="situation-map-empty">
                {mapSearch ? 'No enumerators match this search.' : 'No active enumerators in this workspace.'}
              </div>
            )}
          </div>
        </div>
        {selectedEnumerator && (
          <aside className="situation-enumerator-inspector" aria-label="Enumerator activity inspector">
            <div className="section-head">
              <div>
                <h4>{selectedEnumerator.name}</h4>
                <p className="muted">
                  {selectedEnumerator.tracking_status === 'live'
                    ? 'Live location'
                    : selectedEnumerator.tracking_status.replaceAll('_', ' ')}
                </p>
              </div>
              <div className="actions">
                <button
                  type="button"
                  className="secondary"
                  onClick={() => openEnumeratorMessenger(selectedEnumerator)}
                >
                  Contact enumerator
                </button>
                <button type="button" className="text-btn" onClick={closeEnumerator}>
                  Close
                </button>
              </div>
            </div>
            {loadingEnumeratorDetail && <p role="status">Loading enumerator activity…</p>}
            {enumeratorDetail && (
              <>
                <dl className="situation-location-details">
                  <dt>Name</dt>
                  <dd>{enumeratorDetail.enumerator.name}</dd>
                  <dt>Tracking</dt>
                  <dd>{enumeratorDetail.enumerator.tracking_status.replaceAll('_', ' ')}</dd>
                  <dt>Last known location</dt>
                  <dd>
                    {enumeratorDetail.enumerator.location
                      ? `${enumeratorDetail.enumerator.location.latitude.toFixed(5)}, ${enumeratorDetail.enumerator.location.longitude.toFixed(5)}`
                      : 'No location received'}
                  </dd>
                  <dt>Location update</dt>
                  <dd>
                    {enumeratorDetail.enumerator.location?.recorded_at
                      ? submissionTime(enumeratorDetail.enumerator.location.recorded_at)
                      : 'No location timestamp'}
                  </dd>
                  <dt>GPS accuracy</dt>
                  <dd>
                    {enumeratorDetail.enumerator.location?.accuracy == null
                      ? 'Unavailable'
                      : `±${Math.round(enumeratorDetail.enumerator.location.accuracy)}m`}
                  </dd>
                  <dt>Active assignments</dt>
                  <dd>{enumeratorDetail.active_assignment_count}</dd>
                  <dt>Submissions</dt>
                  <dd>
                    {enumeratorDetail.submission_activity.completed} completed ·{' '}
                    {enumeratorDetail.submission_activity.pending} pending ·{' '}
                    {enumeratorDetail.submission_activity.flagged} flagged
                  </dd>
                </dl>
                <h4>Current assignment</h4>
                {enumeratorDetail.assignments.slice(0, 5).map(assignment => (
                  <article className="form-row" key={assignment.id}>
                    <div>
                      <b>{assignment.project_name}</b>
                      <small>
                        {assignment.form_title} · {assignment.status}
                        {assignment.target_count ? ` · Target ${assignment.target_count}` : ''}
                      </small>
                      {assignment.instructions && <small>{assignment.instructions}</small>}
                      {assignment.due_at && <small>Due {submissionTime(assignment.due_at)}</small>}
                      {assignment.assigned_by && <small>Assigned by {assignment.assigned_by}</small>}
                    </div>
                  </article>
                ))}
                <h4>Recent submissions</h4>
                {enumeratorDetail.recent_submissions.slice(0, 5).map(submission => (
                  <article className="form-row" key={submission.id}>
                    <div>
                      <b>Submission #{submission.id}</b>
                      <small>
                        {submission.review_status.replaceAll('_', ' ')} ·{' '}
                        {submissionTime(submission.submitted_at)}
                      </small>
                      {submission.quality_flags?.length > 0 && (
                        <small>QC: {submission.quality_flags.join(', ')}</small>
                      )}
                    </div>
                  </article>
                ))}
                {!enumeratorDetail.recent_submissions.length && (
                  <p className="muted">No authorized submissions recorded for this assignment.</p>
                )}
                <h4>Relevant evidence</h4>
                {enumeratorDetail.evidence.slice(0, 8).map(item => (
                  <article className="form-row" key={item.id}>
                    <div>
                      <b>{item.name}</b>
                      <small>
                        Submission #{item.submission_id} · {item.content_type}
                        {item.audio_review_status ? ` · ${item.audio_review_status}` : ''}
                      </small>
                      <small>SHA-256 {item.sha256}</small>
                    </div>
                  </article>
                ))}
                {!enumeratorDetail.evidence.length && (
                  <p className="muted">No relevant evidence uploaded.</p>
                )}
              </>
            )}
          </aside>
        )}
        {selectedInterview && (
          <aside className="situation-location-inspector" aria-label="Submission location details">
            <div className="section-head">
              <div>
              <h4>Submission #{selectedInterview.id} location</h4>
              <p className="muted">
                {selectedInterview.enumerator_name} · {selectedInterview.form_title}
              </p>
              </div>
              <button
              type="button"
              className="text-btn"
              onClick={() => {
                locationRequestId.current += 1;
                setSelectedInterview(null);
                setSelectedLocation(null);
                setLocationError('');
              }}
              >
              Close
              </button>
            </div>
            {loadingLocation && <p role="status">Loading precise location details…</p>}
            {locationError && <p className="situation-error" role="alert">{locationError}</p>}
            <dl className="situation-location-details">
              <dt>Latitude</dt>
              <dd>{Number(selectedLocation?.latitude ?? selectedInterview.latitude).toFixed(6)}</dd>
              <dt>Longitude</dt>
              <dd>{Number(selectedLocation?.longitude ?? selectedInterview.longitude).toFixed(6)}</dd>
              <dt>GPS accuracy</dt>
              <dd>
              {(selectedLocation?.accuracy ?? selectedInterview.accuracy) == null
                ? 'Unavailable'
                : `±${Number(selectedLocation?.accuracy ?? selectedInterview.accuracy).toFixed(1)} meters`}
              </dd>
              <dt>Closest street / town landmark</dt>
              <dd>{selectedLocation?.landmark || selectedInterview.landmark || 'Not available'}</dd>
              <dt>LGA / State</dt>
              <dd>
              {[selectedLocation?.lga || selectedInterview.lga, selectedLocation?.state || selectedInterview.state]
                .filter(Boolean).join(' · ') || 'Not provided'}
              </dd>
              <dt>Household ID</dt>
              <dd>{selectedInterview.household_id || 'Not provided'}</dd>
              <dt>Geocoding</dt>
              <dd>
              {selectedLocation?.geocoding_status === 'reverse_geocoded'
                ? 'Reverse geocoded by the configured CMRG service'
                : selectedLocation?.geocoding_status === 'field_reported'
                  ? 'Landmark supplied with the interview; private reverse geocoder is not configured'
                  : selectedLocation?.geocoding_status === 'no_result'
                    ? 'The configured service found no nearby address'
                    : 'Configure CMRG_REVERSE_GEOCODER_URL for private reverse geocoding. Respondent coordinates are not sent to public geocoders.'}
              </dd>
            </dl>
          </aside>
        )}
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

      {messengerOpen && (
        <FieldMessenger
          api={apiRef.current}
          apiBlob={apiBlob}
          projects={(mapData?.projects || []).map(project => ({
            project_id: project.project_id,
            project_name: project.project_name,
          }))}
          enumerators={enumerators.map(person => ({
            user_id: person.user_id,
            name: person.name,
          }))}
          initialEnumeratorId={messengerEnumeratorId}
          initialProjectId={mapProjectId || null}
          requestKey={refreshKey ?? 0}
          refreshKey={refreshKey ?? 0}
          onClose={() => {
            setMessengerOpen(false);
            setMessengerEnumeratorId(null);
          }}
        />
      )}

      <section className="panel situation-feed-panel">
        <div className="section-head situation-feed-heading">
          <div>
            <h3>⚡ Live Field Activity Feed</h3>
            <p className="muted">Real-time accepted submissions and field reports.</p>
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
        <div className="situation-activity-list" aria-live="polite" key={refreshKey ?? 0}>
          {feed.slice(0, 7).map((submission, index) => (
            <article className={`situation-activity-item ${submission.quality_flags?.length ? 'flagged' : ''}`} key={submission.id}>
              <span className="situation-activity-icon">
                {submission.quality_flags?.length ? '⚑' : '✓'}
              </span>
              <div>
                <time>{submission.submitted_at ? new Date(submission.submitted_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : 'Time unavailable'}</time>
                <strong>
                  {submission.enumerator_name} {submission.quality_flags?.length ? 'has a flagged submission' : 'completed an interview'}
                </strong>
                <small>{submission.project_name} · {submission.form_title}</small>
              </div>
              {interviewLocationsById.has(submission.id) && (
                <button
                  type="button"
                  onClick={() => focusInterview(interviewLocationsById.get(submission.id))}
                  aria-label={`Locate submission ${submission.id}`}
                >
                  ◉
                </button>
              )}
            </article>
          ))}
          {!feed.length && (
            <div className="situation-feed-empty">Waiting for the next live field submission.</div>
          )}
        </div>
        <div className="situation-feed-table-wrap">
          <table className="situation-feed-table">
            <thead>
              <tr><th>Received</th><th>Enumerator</th><th>Project / questionnaire</th><th>Timing</th><th>GPS</th><th>Audio</th><th>Review</th><th>Media</th><th>QC dispatch</th></tr>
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
                  <td>
                    {submission.gps_captured ? `Captured${submission.gps_accuracy == null ? '' : ` · ±${Math.round(submission.gps_accuracy)}m`}` : 'Missing'}
                    {interviewLocationsById.has(submission.id) && (
                      <button
                        className="situation-locate-button"
                        type="button"
                        onClick={() => focusInterview(interviewLocationsById.get(submission.id))}
                      >
                        Locate
                      </button>
                    )}
                  </td>
                  <td>{submission.audio_uploaded ? 'Uploaded' : '—'}</td>
                  <td>
                    <span className={`situation-review-badge ${submission.quality_flags?.length ? 'flagged' : submission.review_status}`}>
                      {submission.quality_flags?.length ? 'Flagged' : (submission.review_status || 'pending').replace('_', ' ')}
                    </span>
                    {submission.quality_flags?.length > 0 && <small>{submission.quality_flags.join(', ')}</small>}
                  </td>
                  <td>
                    <SubmissionMediaReview
                      submissionId={submission.id}
                      onTranscriptQualityChange={handleTranscriptQualityChange}
                    />
                  </td>
                  <td>
                    {transcriptionWarnings[submission.id] && (
                      <small className="transcript-qc-warning" role="status">
                        Transcript flagged for audio QC
                      </small>
                    )}
                  </td>
                </tr>
              ))}
              {!feed.length && <tr><td className="situation-feed-empty" colSpan="9">No submissions match this filter.</td></tr>}
            </tbody>
          </table>
        </div>
      </section>
    </section>
  );
}
