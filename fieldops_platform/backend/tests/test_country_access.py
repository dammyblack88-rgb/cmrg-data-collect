import os
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

_test_directory = tempfile.TemporaryDirectory(prefix="cmrg-country-access-tests-")
_test_path = Path(_test_directory.name)
os.environ["DATABASE_URL"] = "sqlite:///" + str(_test_path / "country-access.sqlite").replace("\\", "/")
os.environ["UPLOAD_DIR"] = str(_test_path / "uploads")
os.environ["SECRET_KEY"] = "test-country-access-secret-key-long-enough"
os.environ["OWNER_EMAIL"] = "owner@example.test"
os.environ["ENVIRONMENT"] = "development"
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import settings
from app.country_access import country_access_decision, country_is_allowed, verified_request_country
from app.models import CountryAccessPolicy
from app.schemas import CountryAccessPolicyIn


class CountryAccessTests(unittest.TestCase):
    def request(self, peer="192.0.2.10", country="NG"):
        return SimpleNamespace(
            client=SimpleNamespace(host=peer),
            headers={"CF-IPCountry": country},
        )

    def test_allow_and_deny_modes_evaluate_the_country_list(self):
        self.assertTrue(country_is_allowed("NG", "allow", {"NG", "GH"}))
        self.assertFalse(country_is_allowed("BJ", "allow", {"NG", "GH"}))
        self.assertFalse(country_is_allowed("GH", "deny", {"GH"}))
        self.assertTrue(country_is_allowed("NG", "deny", {"GH"}))
        self.assertFalse(country_is_allowed(None, "deny", {"GH"}))

    def test_country_header_is_ignored_when_request_peer_is_not_trusted(self):
        with patch.object(settings, "trusted_proxy_ips", "192.0.2.10/32"):
            self.assertEqual(verified_request_country(self.request()), "NG")
            self.assertIsNone(
                verified_request_country(self.request(peer="198.51.100.8")),
            )

    def test_invalid_or_missing_country_header_is_unverified(self):
        with patch.object(settings, "trusted_proxy_ips", "192.0.2.10/32"):
            self.assertIsNone(verified_request_country(self.request(country="XX")))
            self.assertIsNone(verified_request_country(self.request(country="NG,GH")))
            self.assertIsNone(verified_request_country(self.request(country="")))

    def test_enabled_allow_policy_allows_nigeria_and_rejects_other_countries(self):
        policy = SimpleNamespace(enabled=True, mode="allow", countries=["NG"])
        database = SimpleNamespace(get=lambda model, key: policy if model is CountryAccessPolicy else None)
        user = SimpleNamespace(organization_id=7, id=1)
        with patch.object(settings, "trusted_proxy_ips", "192.0.2.10/32"):
            allowed = country_access_decision(self.request(country="NG"), user, database)
            denied = country_access_decision(self.request(country="GH"), user, database)

        self.assertTrue(allowed.allowed)
        self.assertEqual(allowed.country, "NG")
        self.assertFalse(denied.allowed)
        self.assertEqual(denied.reason, "country_restricted")

    def test_enabled_deny_policy_allows_unlisted_countries_and_rejects_listed(self):
        policy = SimpleNamespace(enabled=True, mode="deny", countries=["GH"])
        database = SimpleNamespace(get=lambda model, key: policy if model is CountryAccessPolicy else None)
        user = SimpleNamespace(organization_id=7, id=1)
        with patch.object(settings, "trusted_proxy_ips", "192.0.2.10/32"):
            self.assertTrue(country_access_decision(self.request(country="NG"), user, database).allowed)
            self.assertFalse(country_access_decision(self.request(country="GH"), user, database).allowed)

    def test_policy_schema_rejects_empty_enabled_allow_list_and_invalid_codes(self):
        with self.assertRaises(ValueError):
            CountryAccessPolicyIn(enabled=True, mode="allow", countries=[])
        with self.assertRaises(ValueError):
            CountryAccessPolicyIn(enabled=True, mode="allow", countries=["NGA"])
        with self.assertRaises(ValueError):
            CountryAccessPolicyIn(enabled=True, mode="allow", countries=["NG", "ng"])


if __name__ == "__main__":
    unittest.main()
