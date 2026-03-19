#!/usr/bin/env python3
"""
Test chunked MediaText upload for the production table.

For each chunk of production rows (a valid JSON array <= 64k chars):
  1. PATCH MediaItemSet(ItemId=51250) with MediaText = JSON array
  2. GET and verify the content round-trips correctly

This mirrors the real flow where each chunk will be a separate MediaItem.
Here we reuse item 51250 sequentially to confirm the mechanism works.

Usage:
    python test_media_text_chunks.py --host https://upgrade-lkabcfg.ifs.cloud

Authentication (environment variables):
    IFS_TOKEN_URL / IFS_CLIENT_ID / IFS_CLIENT_SECRET  -- or -- IFS_TOKEN
"""

import argparse
import json
import os
import sys
import urllib.request
import urllib.error
import urllib.parse

RESULT_FILE = "result.json"
CHUNK_ROWS  = 200          # rows per chunk; adjust down if still too large
MAX_CHARS   = 63000        # safe limit below the 64k MediaText cap


def get_token() -> str:
    token = os.environ.get("IFS_TOKEN")
    if token:
        return token
    token_url     = os.environ.get("IFS_TOKEN_URL")
    client_id     = os.environ.get("IFS_CLIENT_ID")
    client_secret = os.environ.get("IFS_CLIENT_SECRET")
    if not all([token_url, client_id, client_secret]):
        sys.exit("Set IFS_TOKEN_URL, IFS_CLIENT_ID and IFS_CLIENT_SECRET (or IFS_TOKEN).")
    body = urllib.parse.urlencode({
        "grant_type":    "client_credentials",
        "scope":         "openid",
        "client_id":     client_id,
        "client_secret": client_secret,
    }).encode()
    req = urllib.request.Request(
        token_url, data=body,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
    )
    try:
        with urllib.request.urlopen(req) as resp:
            return json.loads(resp.read())["access_token"]
    except urllib.error.HTTPError as e:
        sys.exit(f"Token request failed {e.code}: {e.read().decode()}")


def collection_url(host: str) -> str:
    return (
        f"{host}/main/ifsapplications/projection/v1"
        f"/MediaItemHandling.svc/MediaItemSet"
    )


def item_url(host: str, item_id: int) -> str:
    return f"{collection_url(host)}(ItemId={item_id})"


def post_new_item(host: str, token: str) -> tuple[int, str]:
    """POST a new MediaItem. Returns (item_id, etag)."""
    payload = json.dumps({
        "Name":             "LOG_OPT_TEST",
        "Description":      "Chunk upload test for LogOptProduction",
        "MediaItemType":    "Text",
        "PrivateMediaItem": False,
        "Repository":       "Database",
        "MediaText":        "[]",
    }).encode()
    req = urllib.request.Request(
        collection_url(host),
        data=payload,
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type":  "application/json",
            "Accept":        "application/json",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req) as resp:
            etag = resp.headers.get("ETag", "")
            body = json.loads(resp.read())
            return body["ItemId"], etag
    except urllib.error.HTTPError as e:
        sys.exit(f"POST failed {e.code}: {e.read().decode()}")


def get_item(url: str, token: str) -> tuple[dict, str]:
    """GET the media item. Returns (body_dict, etag)."""
    req = urllib.request.Request(
        url,
        headers={"Authorization": f"Bearer {token}", "Accept": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as resp:
            etag = resp.headers.get("ETag", "")
            return json.loads(resp.read()), etag
    except urllib.error.HTTPError as e:
        sys.exit(f"GET failed {e.code}: {e.read().decode()}")


def patch_media_text(url: str, token: str, etag: str, item: dict, text: str) -> str:
    """PATCH MediaText. Returns new ETag."""
    payload = json.dumps({
        "Name":             item.get("Name", "LOG_TEST"),
        "Description":      item.get("Description", ""),
        "MediaItemType":    "Text",
        "PrivateMediaItem": item.get("PrivateMediaItem", False),
        "Repository":       "Database",
        "MediaText":        text,
    }).encode()
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type":  "application/json",
        "Accept":        "application/json",
    }
    if etag:
        headers["If-Match"] = etag
    req = urllib.request.Request(url, data=payload, headers=headers, method="PATCH")
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.headers.get("ETag", "")
    except urllib.error.HTTPError as e:
        sys.exit(f"PATCH failed {e.code}: {e.read().decode()[:500]}")


def make_chunks(rows: list, chunk_rows: int, max_chars: int) -> list[str]:
    """Split rows into JSON array strings that each fit within max_chars."""
    chunks = []
    i = 0
    while i < len(rows):
        # Start with chunk_rows, shrink if the serialised size exceeds max_chars
        size = chunk_rows
        while size > 1:
            candidate = json.dumps(rows[i:i + size], separators=(",", ":"))
            if len(candidate) <= max_chars:
                break
            size = size * 3 // 4   # reduce by 25% and retry
        else:
            candidate = json.dumps(rows[i:i + 1], separators=(",", ":"))
        chunks.append(candidate)
        i += size
    return chunks


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", required=True)
    parser.add_argument("--result", default=RESULT_FILE)
    parser.add_argument("--chunk-rows", type=int, default=CHUNK_ROWS)
    parser.add_argument("--max-chars", type=int, default=MAX_CHARS)
    parser.add_argument("--chunks-to-test", type=int, default=3,
                        help="Number of chunks to actually upload (default: 3, 0=all)")
    args = parser.parse_args()

    host = args.host.rstrip("/")

    with open(args.result) as f:
        doc = json.load(f)
    rows = doc["result"]["data"]["production"]
    print(f"production rows : {len(rows)}")

    chunks = make_chunks(rows, args.chunk_rows, args.max_chars)
    print(f"chunks          : {len(chunks)}  "
          f"(max {args.chunk_rows} rows, max {args.max_chars} chars each)")
    for i, c in enumerate(chunks):
        print(f"  chunk {i:3d}: {len(json.loads(c)):4d} rows, {len(c):6d} chars")

    limit = len(chunks) if args.chunks_to_test == 0 else args.chunks_to_test
    print(f"\nTesting first {limit} chunk(s) against ItemId={ITEM_ID} ...\n")

    token = get_token()

    # Create a new MediaItem owned by this API user
    print(f"POSTing new MediaItem ...", end=" ", flush=True)
    item_id, etag = post_new_item(host, token)
    url = item_url(host, item_id)
    print(f"created ItemId={item_id}  ETag={etag}")

    item, _ = get_item(url, token)

    for i in range(limit):
        chunk_text = chunks[i]
        print(f"Chunk {i}: {len(chunk_text):,} chars — PATCHing ...", end=" ", flush=True)
        etag = patch_media_text(url, token, etag, item, chunk_text)
        print("OK. Verifying ...", end=" ", flush=True)

        item2, etag = get_item(url, token)
        returned = item2.get("MediaText") or ""
        if returned == chunk_text:
            print(f"PASS ({len(returned):,} chars round-tripped correctly)")
        else:
            print(f"FAIL — sent {len(chunk_text):,}, got back {len(returned):,}")
            if returned:
                print(f"  First 200 returned: {returned[:200]}")

    print("\nDone.")


if __name__ == "__main__":
    main()
