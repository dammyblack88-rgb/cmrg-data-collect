from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
import json
import math

from geopy.distance import geodesic


@dataclass(frozen=True)
class GeofenceDecision:
    accepted: bool
    reason: str | None
    distance_m: float | None


def check_circular_geofence(
    *,
    target_lat: float,
    target_lon: float,
    radius_m: float,
    latitude: float | None,
    longitude: float | None,
    accuracy_m: float | None,
    captured_at: datetime | None,
    max_accuracy_m: float,
    max_age_seconds: int,
    now: datetime | None = None,
    future_clock_skew_seconds: int = 30,
) -> GeofenceDecision:
    if latitude is None or longitude is None:
        return GeofenceDecision(False, "gps_missing", None)
    if accuracy_m is None:
        return GeofenceDecision(False, "gps_accuracy_missing", None)
    if accuracy_m > max_accuracy_m:
        return GeofenceDecision(False, "gps_accuracy_exceeded", None)

    distance_m = geodesic((target_lat, target_lon), (latitude, longitude)).meters
    if distance_m > radius_m:
        return GeofenceDecision(False, "geofence_breach", distance_m)

    if captured_at is None or captured_at.utcoffset() is None:
        return GeofenceDecision(False, "gps_timestamp_missing_or_invalid", distance_m)

    current_time = now or datetime.now(timezone.utc)
    location_time = captured_at.astimezone(timezone.utc)
    if location_time > current_time + timedelta(seconds=future_clock_skew_seconds):
        return GeofenceDecision(False, "gps_timestamp_in_future", distance_m)
    if current_time - location_time > timedelta(seconds=max_age_seconds):
        return GeofenceDecision(True, "gps_timestamp_stale", distance_m)
    return GeofenceDecision(True, None, distance_m)


def validate_geojson_boundary(value: object) -> dict:
    if not isinstance(value, dict) or value.get("type") != "FeatureCollection":
        raise ValueError("A GeoJSON FeatureCollection is required.")
    features = value.get("features")
    if not isinstance(features, list) or not features or len(features) > 100:
        raise ValueError("The boundary must contain between 1 and 100 polygon features.")

    vertex_count = 0
    clean_features = []
    for feature in features:
        if not isinstance(feature, dict) or feature.get("type") != "Feature":
            raise ValueError("Every boundary feature must be a GeoJSON Feature.")
        geometry = feature.get("geometry")
        if not isinstance(geometry, dict) or geometry.get("type") not in ("Polygon", "MultiPolygon"):
            raise ValueError("Boundaries may contain only Polygon or MultiPolygon geometries.")
        polygons = (
            [geometry.get("coordinates")]
            if geometry["type"] == "Polygon"
            else geometry.get("coordinates")
        )
        if not isinstance(polygons, list) or not polygons:
            raise ValueError("A polygon must contain at least one exterior ring.")

        clean_polygons = []
        for polygon in polygons:
            if not isinstance(polygon, list) or not polygon:
                raise ValueError("A polygon must contain at least one exterior ring.")
            clean_rings = []
            for ring in polygon:
                if not isinstance(ring, list) or len(ring) < 4:
                    raise ValueError("Polygon rings must contain at least four positions.")
                clean_ring = []
                for position in ring:
                    if (
                        not isinstance(position, (list, tuple))
                        or len(position) < 2
                        or isinstance(position[0], bool)
                        or isinstance(position[1], bool)
                        or not isinstance(position[0], (int, float))
                        or not isinstance(position[1], (int, float))
                    ):
                        raise ValueError("GeoJSON positions must contain numeric longitude and latitude.")
                    longitude, latitude = float(position[0]), float(position[1])
                    if (
                        not math.isfinite(longitude)
                        or not math.isfinite(latitude)
                        or not -180 <= longitude <= 180
                        or not -90 <= latitude <= 90
                    ):
                        raise ValueError("GeoJSON coordinates are outside valid longitude/latitude ranges.")
                    clean_ring.append([longitude, latitude])
                if clean_ring[0] != clean_ring[-1]:
                    raise ValueError("Polygon rings must be closed.")
                if len({(point[0], point[1]) for point in clean_ring[:-1]}) < 3:
                    raise ValueError("Polygon rings must contain at least three distinct positions.")
                vertex_count += len(clean_ring)
                if vertex_count > 20000:
                    raise ValueError("The boundary exceeds the 20,000-position limit.")
                clean_rings.append(clean_ring)
            clean_polygons.append(clean_rings)

        clean_geometry = {
            "type": geometry["type"],
            "coordinates": clean_polygons[0] if geometry["type"] == "Polygon" else clean_polygons,
        }
        properties = feature.get("properties", {})
        if not isinstance(properties, dict):
            raise ValueError("GeoJSON feature properties must be an object.")
        clean_feature = {"type": "Feature", "properties": properties, "geometry": clean_geometry}
        if isinstance(feature.get("id"), (str, int)) and not isinstance(feature.get("id"), bool):
            clean_feature["id"] = feature["id"]
        clean_features.append(clean_feature)

    clean = {"type": "FeatureCollection", "features": clean_features}
    if len(json.dumps(clean, separators=(",", ":"), ensure_ascii=False).encode("utf-8")) > 2_000_000:
        raise ValueError("The boundary GeoJSON must be 2 MB or smaller.")
    return clean


def _point_in_ring(longitude: float, latitude: float, ring: list[list[float]]) -> bool:
    unwrapped = [ring[0][0]]
    for position in ring[1:]:
        previous = unwrapped[-1]
        delta = (position[0] - previous + 180) % 360 - 180
        unwrapped.append(previous + delta)
    center = (min(unwrapped) + max(unwrapped)) / 2
    point_longitude = longitude + 360 * math.floor((center - longitude) / 360 + 0.5)

    inside = False
    previous_index = len(ring) - 1
    for index, position in enumerate(ring):
        x1, y1 = unwrapped[previous_index], ring[previous_index][1]
        x2, y2 = unwrapped[index], position[1]
        cross = (point_longitude - x1) * (y2 - y1) - (latitude - y1) * (x2 - x1)
        if (
            abs(cross) <= 1e-10
            and min(x1, x2) - 1e-10 <= point_longitude <= max(x1, x2) + 1e-10
            and min(y1, y2) - 1e-10 <= latitude <= max(y1, y2) + 1e-10
        ):
            return True
        if (y1 > latitude) != (y2 > latitude):
            crossing_longitude = x1 + (latitude - y1) * (x2 - x1) / (y2 - y1)
            if point_longitude < crossing_longitude:
                inside = not inside
        previous_index = index
    return inside


def point_in_geojson_boundary(
    longitude: float,
    latitude: float,
    boundary: dict,
) -> bool:
    for feature in boundary["features"]:
        geometry = feature["geometry"]
        polygons = (
            [geometry["coordinates"]]
            if geometry["type"] == "Polygon"
            else geometry["coordinates"]
        )
        for polygon in polygons:
            if not _point_in_ring(longitude, latitude, polygon[0]):
                continue
            if any(_point_in_ring(longitude, latitude, ring) for ring in polygon[1:]):
                continue
            return True
    return False
