#!/usr/bin/env python3
"""
Test script: upload all production rows from result.json to LogOptProduction
in the LogOptTestProduction projection, using parallel workers.

Usage:
    python test_upload_production.py --host https://your-env.ifs.cloud
    python test_upload_production.py --host https://your-env.ifs.cloud --workers 32
    python test_upload_production.py --host https://your-env.ifs.cloud --result path/to/result.json

Authentication (set as environment variables):
    IFS_TOKEN_URL     Full token endpoint, e.g.
                      https://your-env.ifs.com/auth/realms/lukiXXX1/protocol/openid-connect/token
    IFS_CLIENT_ID     OAuth2 client id
    IFS_CLIENT_SECRET OAuth2 client secret

    Or set IFS_TOKEN directly to skip the token request.
"""

import argparse
import base64
import json
import os
import sys
import time
import threading
import urllib.request
import urllib.error
import urllib.parse
from concurrent.futures import ThreadPoolExecutor, as_completed

URL_TEMPLATE = "{host}/main/ifsapplications/projection/v1/LogOptTestProduction.svc/LogOptProductionSet"

# Refresh token this many seconds before it actually expires
TOKEN_REFRESH_BUFFER = 30


def fetch_token() -> tuple[str, float]:
    """Fetch a new token. Returns (access_token, expiry_unix_timestamp)."""
    token_url     = os.environ.get("IFS_TOKEN_URL")
    client_id     = os.environ.get("IFS_CLIENT_ID")
    client_secret = os.environ.get("IFS_CLIENT_SECRET")
    if not all([token_url, client_id, client_secret]):
        sys.exit(
            "Set IFS_TOKEN_URL, IFS_CLIENT_ID and IFS_CLIENT_SECRET "
            "(or IFS_TOKEN) environment variables."
        )
    body = urllib.parse.urlencode({
        "grant_type":    "client_credentials",
        "scope":         "openid",
        "client_id":     client_id,
        "client_secret": client_secret,
    }).encode()
    req = urllib.request.Request(
        token_url,
        data=body,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
    )
    try:
        with urllib.request.urlopen(req) as resp:
            payload = json.loads(resp.read())
    except urllib.error.HTTPError as e:
        sys.exit(f"Token request failed {e.code}: {e.read().decode()}")

    token = payload["access_token"]
    # Decode expiry from the JWT payload (middle segment, base64url encoded)
    try:
        segment = token.split(".")[1]
        segment += "=" * (4 - len(segment) % 4)
        claims = json.loads(base64.b64decode(segment))
        expiry = float(claims["exp"])
    except Exception:
        # Fall back to expires_in if JWT decode fails
        expiry = time.time() + float(payload.get("expires_in", 300))

    return token, expiry


class TokenManager:
    """Thread-safe token holder that auto-refreshes before expiry."""

    def __init__(self):
        self._lock = threading.Lock()
        if os.environ.get("IFS_TOKEN"):
            self._token = os.environ["IFS_TOKEN"]
            self._expiry = float("inf")
        else:
            self._token, self._expiry = fetch_token()

    def get(self) -> str:
        with self._lock:
            if time.time() >= self._expiry - TOKEN_REFRESH_BUFFER:
                self._token, self._expiry = fetch_token()
                remaining = self._expiry - time.time()
                print(f"\n  [token refreshed, valid for {remaining:.0f}s]")
            return self._token


def to_ifs_row(row: dict) -> dict:
    return {
        "Cf_Case_Id":        row["case_id"],
        "Cf_Location":       row["location"],
        "Cf_Site":           row["site"],
        "Cf_Period":         row["period"],
        "Cf_Vessel_Product": row["vessel_product"],
        "Cf_Color":          row["color"],
        "Cf_Days_Factor":    row["days_factor"],
        "Cf_Quantity":       row["quantity"],
    }


def post_row(url: str, token_mgr: TokenManager, row: dict, timeout: int,
             rate_limiter: threading.Semaphore) -> tuple[int, str]:
    body = json.dumps(row).encode()
    backoff = 5
    for attempt in range(4):
        rate_limiter.acquire()
        try:
            req = urllib.request.Request(
                url,
                data=body,
                headers={
                    "Authorization": f"Bearer {token_mgr.get()}",
                    "Content-Type": "application/json",
                    "Accept": "application/json",
                },
                method="POST",
            )
            try:
                with urllib.request.urlopen(req, timeout=timeout) as resp:
                    return resp.status, ""
            except urllib.error.HTTPError as e:
                return e.code, e.read().decode()
            except Exception as e:
                if attempt < 3:
                    print(f"\n  [retry {attempt+1}/3 after {backoff}s: {e}]")
                    time.sleep(backoff)
                    backoff *= 2
                else:
                    return 0, str(e)
        finally:
            threading.Timer(1.0, rate_limiter.release).start()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", required=True, help="IFS Cloud base URL, e.g. https://env.ifs.cloud")
    parser.add_argument("--result", default="result.json", help="Path to result.json")
    parser.add_argument("--workers", type=int, default=8, help="Parallel workers (default: 8)")
    parser.add_argument("--rate", type=int, default=20,
                        help="Max requests per second across all workers (default: 20)")
    parser.add_argument("--chunk-size", type=int, default=500,
                        help="Submit this many rows then pause (default: 500, 0=no chunking)")
    parser.add_argument("--chunk-pause", type=float, default=3.0,
                        help="Seconds to pause between chunks (default: 3.0)")
    parser.add_argument("--timeout", type=int, default=30,
                        help="Per-request timeout in seconds (default: 30)")
    args = parser.parse_args()

    host = args.host.rstrip("/")
    url = URL_TEMPLATE.format(host=host)

    with open(args.result) as f:
        data = json.load(f)
    rows = [to_ifs_row(r) for r in data["result"]["data"]["production"]]

    print(f"Endpoint : {url}")
    print(f"Rows     : {len(rows)}")
    print(f"Workers  : {args.workers}")

    token_mgr = TokenManager()
    remaining = token_mgr._expiry - time.time()
    chunk_size = args.chunk_size if args.chunk_size > 0 else len(rows)
    rate_limiter = threading.Semaphore(args.rate)
    print(f"Token obtained (valid for {remaining:.0f}s).")
    print(f"Workers: {args.workers}, rate: {args.rate} req/s, chunk: {chunk_size}, pause: {args.chunk_pause}s\n")

    ok = err = 0
    error_counts: dict[int, int] = {}
    t0 = time.time()

    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        for chunk_start in range(0, len(rows), chunk_size):
            chunk = rows[chunk_start:chunk_start + chunk_size]
            futures = {pool.submit(post_row, url, token_mgr, row, args.timeout, rate_limiter): i
                       for i, row in enumerate(chunk)}
            for future in as_completed(futures):
                status, body = future.result()
                if 200 <= status < 300:
                    ok += 1
                else:
                    err += 1
                    error_counts[status] = error_counts.get(status, 0) + 1
                    if sum(error_counts.values()) <= 3:
                        print(f"  HTTP {status}: {body[:200]}")
                if (ok + err) % 200 == 0:
                    elapsed = time.time() - t0
                    rate = (ok + err) / elapsed
                    print(f"  {ok + err}/{len(rows)} ({rate:.1f} rows/s) — {ok} ok, {err} errors")

            chunk_end = chunk_start + len(chunk)
            if chunk_end < len(rows):
                print(f"  Chunk done ({chunk_end}/{len(rows)}). Pausing {args.chunk_pause}s...")
                time.sleep(args.chunk_pause)

    elapsed = time.time() - t0
    print(f"\nDone in {elapsed:.1f}s — {ok} ok, {err} errors — {len(rows)/elapsed:.1f} rows/s avg")
    if error_counts:
        print(f"Error breakdown: { {k: v for k, v in sorted(error_counts.items())} }")


if __name__ == "__main__":
    main()
