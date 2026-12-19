import argparse
import asyncio
import json
import math
import os
import statistics
import time

import httpx


async def run(base_url: str, token: str, requests: int, concurrency: int, page_size: int) -> int:
    semaphore = asyncio.Semaphore(concurrency)
    latencies = []
    failures = []

    async with httpx.AsyncClient(
        base_url=base_url.rstrip("/"),
        headers={"Authorization": f"Bearer {token}"},
        timeout=httpx.Timeout(30),
    ) as client:
        async def fetch(index: int) -> None:
            async with semaphore:
                start = time.perf_counter()
                try:
                    response = await client.get(
                        "/api/projects",
                        params={"offset": (index % 100) * page_size, "limit": page_size},
                    )
                    elapsed = time.perf_counter() - start
                    if response.status_code != 200:
                        failures.append({"status": response.status_code})
                        return
                    payload = response.json()
                    if not isinstance(payload.get("items"), list):
                        failures.append({"status": "invalid_response"})
                        return
                    latencies.append(elapsed)
                except (httpx.HTTPError, ValueError) as error:
                    failures.append({"error": type(error).__name__})

        started = time.perf_counter()
        await asyncio.gather(*(fetch(index) for index in range(requests)))
        elapsed = time.perf_counter() - started

    ordered = sorted(latencies)
    report = {
        "target": base_url,
        "requests_requested": requests,
        "requests_succeeded": len(latencies),
        "requests_failed": len(failures),
        "concurrency": concurrency,
        "page_size": page_size,
        "elapsed_seconds": round(elapsed, 3),
        "throughput_requests_per_second": round(len(latencies) / elapsed, 2) if elapsed else 0,
        "latency_ms_median": round(statistics.median(ordered) * 1000, 2) if ordered else None,
        "latency_ms_p95": round(ordered[max(0, math.ceil(len(ordered) * 0.95) - 1)] * 1000, 2)
        if ordered else None,
        "failure_samples": failures[:10],
    }
    print(json.dumps(report, indent=2))
    return 0 if not failures else 1


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Run bounded read-only project-list load against an explicitly designated staging API"
    )
    parser.add_argument("--requests", type=int, default=200)
    parser.add_argument("--concurrency", type=int, default=10)
    parser.add_argument("--page-size", type=int, default=50)
    args = parser.parse_args()
    if os.getenv("LOAD_TEST_ENVIRONMENT") != "staging":
        parser.error("Set LOAD_TEST_ENVIRONMENT=staging; never run this harness against production")
    if os.getenv("LOAD_TEST_CONFIRM_NON_PRODUCTION") != "YES":
        parser.error("Set LOAD_TEST_CONFIRM_NON_PRODUCTION=YES after verifying the isolated target")
    base_url = os.getenv("LOAD_TEST_BASE_URL")
    token = os.getenv("LOAD_TEST_TOKEN")
    if not base_url or not token:
        parser.error("Set LOAD_TEST_BASE_URL and LOAD_TEST_TOKEN for the staging API")
    if not 1 <= args.requests <= 10_000 or not 1 <= args.concurrency <= 200:
        parser.error("Requests must be 1–10000 and concurrency 1–200")
    if not 1 <= args.page_size <= 100:
        parser.error("Page size must be 1–100")
    raise SystemExit(asyncio.run(run(base_url, token, args.requests, args.concurrency, args.page_size)))


if __name__ == "__main__":
    main()
