import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from starlette.requests import Request

from app.rate_limit import parse_trusted_proxy_networks, rate_limit_client_ip


def make_request(peer_ip: str, forwarded_for: str | None = None) -> Request:
    headers = []
    if forwarded_for is not None:
        headers.append((b"x-forwarded-for", forwarded_for.encode("ascii")))
    return Request({
        "type": "http",
        "asgi": {"version": "3.0"},
        "http_version": "1.1",
        "method": "GET",
        "scheme": "http",
        "path": "/",
        "raw_path": b"/",
        "query_string": b"",
        "headers": headers,
        "client": (peer_ip, 12345),
        "server": ("testserver", 80),
    })


class RateLimitClientIpTests(unittest.TestCase):
    def test_direct_connection_ignores_spoofed_forwarded_headers(self):
        trusted = parse_trusted_proxy_networks("10.20.0.4")
        first = rate_limit_client_ip(
            make_request("198.51.100.10", "203.0.113.1"),
            trusted,
        )
        second = rate_limit_client_ip(
            make_request("198.51.100.10", "203.0.113.2"),
            trusted,
        )
        self.assertEqual(first, "198.51.100.10")
        self.assertEqual(second, first)

    def test_untrusted_peer_cannot_choose_identity_with_forwarded_header(self):
        trusted = parse_trusted_proxy_networks("10.20.0.0/24")
        resolved = rate_limit_client_ip(
            make_request("192.0.2.10", "203.0.113.22"),
            trusted,
        )
        self.assertEqual(resolved, "192.0.2.10")

    def test_trusted_proxy_uses_nearest_untrusted_hop_not_spoofed_prefix(self):
        trusted = parse_trusted_proxy_networks("10.20.0.0/24")
        resolved = rate_limit_client_ip(
            make_request("10.20.0.4", "203.0.113.99, 198.51.100.24"),
            trusted,
        )
        self.assertEqual(resolved, "198.51.100.24")

    def test_trusted_proxy_chain_walks_back_only_through_trusted_hops(self):
        trusted = parse_trusted_proxy_networks("10.20.0.4, 10.20.0.5")
        resolved = rate_limit_client_ip(
            make_request("10.20.0.5", "203.0.113.99, 198.51.100.24, 10.20.0.4"),
            trusted,
        )
        self.assertEqual(resolved, "198.51.100.24")

    def test_malformed_forwarded_chain_falls_back_to_proxy_address(self):
        trusted = parse_trusted_proxy_networks("10.20.0.4")
        resolved = rate_limit_client_ip(
            make_request("10.20.0.4", "not-an-ip"),
            trusted,
        )
        self.assertEqual(resolved, "10.20.0.4")

    def test_invalid_trusted_proxy_configuration_is_rejected(self):
        for value in ("10.20.0.4,not-a-network", "0.0.0.0/0", "::/0"):
            with self.subTest(value=value), self.assertRaises(RuntimeError):
                parse_trusted_proxy_networks(value)


if __name__ == "__main__":
    unittest.main()
