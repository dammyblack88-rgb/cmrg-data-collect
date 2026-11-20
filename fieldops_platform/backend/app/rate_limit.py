import ipaddress
from collections.abc import Sequence

from starlette.requests import Request


def parse_trusted_proxy_networks(value: str) -> tuple[
    ipaddress.IPv4Network | ipaddress.IPv6Network, ...
]:
    networks = []
    for item in value.split(","):
        item = item.strip()
        if not item:
            continue
        try:
            network = ipaddress.ip_network(item, strict=False)
        except ValueError as exc:
            raise RuntimeError(
                "TRUSTED_PROXY_IPS must contain only valid IP addresses or CIDR networks"
            ) from exc
        if network.prefixlen == 0:
            raise RuntimeError(
                "TRUSTED_PROXY_IPS must not trust an unrestricted address range"
            )
        networks.append(network)
    return tuple(networks)


def is_trusted_proxy_address(
    address: ipaddress.IPv4Address | ipaddress.IPv6Address,
    networks: Sequence[ipaddress.IPv4Network | ipaddress.IPv6Network],
) -> bool:
    return any(address.version == network.version and address in network for network in networks)


def rate_limit_client_ip(
    request: Request,
    trusted_proxy_networks: Sequence[
        ipaddress.IPv4Network | ipaddress.IPv6Network
    ],
) -> str:
    peer_host = request.client.host if request.client else "unknown"
    try:
        peer = ipaddress.ip_address(peer_host)
    except ValueError:
        return peer_host

    peer_ip = peer.compressed
    if not is_trusted_proxy_address(peer, trusted_proxy_networks):
        return peer_ip

    forwarded_for = request.headers.get("x-forwarded-for", "")
    if not forwarded_for or len(forwarded_for) > 2048:
        return peer_ip
    forwarded_hops = [item.strip() for item in forwarded_for.split(",")]
    if not forwarded_hops or len(forwarded_hops) > 32:
        return peer_ip

    try:
        chain = [ipaddress.ip_address(item) for item in forwarded_hops]
    except ValueError:
        return peer_ip

    current = peer
    for candidate in reversed(chain):
        if not is_trusted_proxy_address(current, trusted_proxy_networks):
            break
        current = candidate
    return current.compressed
