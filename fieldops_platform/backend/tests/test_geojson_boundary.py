import unittest

from app.verification import point_in_geojson_boundary, validate_geojson_boundary


class GeoJsonBoundaryTests(unittest.TestCase):
    def setUp(self):
        self.boundary = validate_geojson_boundary({
            "type": "FeatureCollection",
            "features": [{
                "type": "Feature",
                "properties": {"name": "Field area"},
                "geometry": {
                    "type": "Polygon",
                    "coordinates": [
                        [[3, 6], [4, 6], [4, 7], [3, 7], [3, 6]],
                        [[3.4, 6.4], [3.6, 6.4], [3.6, 6.6], [3.4, 6.6], [3.4, 6.4]],
                    ],
                },
            }],
        })

    def test_polygon_includes_inside_and_boundary_but_excludes_holes(self):
        self.assertTrue(point_in_geojson_boundary(3.2, 6.2, self.boundary))
        self.assertTrue(point_in_geojson_boundary(3, 6.5, self.boundary))
        self.assertFalse(point_in_geojson_boundary(3.5, 6.5, self.boundary))
        self.assertFalse(point_in_geojson_boundary(4.2, 6.5, self.boundary))

    def test_multipolygon_and_antimeridian_boundaries(self):
        multipolygon = validate_geojson_boundary({
            "type": "FeatureCollection",
            "features": [{
                "type": "Feature",
                "properties": {},
                "geometry": {
                    "type": "MultiPolygon",
                    "coordinates": [
                        [[[3, 6], [4, 6], [4, 7], [3, 7], [3, 6]]],
                        [[[-179, 10], [179, 10], [179, 11], [-179, 11], [-179, 10]]],
                    ],
                },
            }],
        })
        self.assertTrue(point_in_geojson_boundary(3.5, 6.5, multipolygon))
        self.assertTrue(point_in_geojson_boundary(180, 10.5, multipolygon))
        self.assertFalse(point_in_geojson_boundary(0, 10.5, multipolygon))

    def test_rejects_unclosed_and_out_of_range_rings(self):
        invalid = {
            "type": "FeatureCollection",
            "features": [{
                "type": "Feature",
                "properties": {},
                "geometry": {
                    "type": "Polygon",
                    "coordinates": [[[3, 6], [4, 6], [4, 7], [3, 7]]],
                },
            }],
        }
        with self.assertRaisesRegex(ValueError, "closed"):
            validate_geojson_boundary(invalid)
        invalid["features"][0]["geometry"]["coordinates"][0][-1] = [3, 6]
        invalid["features"][0]["geometry"]["coordinates"][0][1] = [181, 6]
        with self.assertRaisesRegex(ValueError, "ranges"):
            validate_geojson_boundary(invalid)


if __name__ == "__main__":
    unittest.main()
