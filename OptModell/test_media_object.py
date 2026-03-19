#!/usr/bin/env python3
"""
Test whether MediaObject (BLOB) on MEDIA_ITEM_TAB can hold result.json.

Steps:
  1. GET MediaItemSet(ItemId=51248) to obtain ETag
  2. PATCH same item with MediaObject = base64(result.json)
  3. GET again and compare MediaObject length to confirm round-trip

Usage:
    python test_media_object.py --host https://upgrade-lkabcfg.ifs.cloud

Authentication (environment variables):
    IFS_TOKEN_URL     Full token endpoint
    IFS_CLIENT_ID     OAuth2 client id
    IFS_CLIENT_SECRET OAuth2 client secret
    -- or --
    IFS_TOKEN         Pre-fetched bearer token
"""

import argparse
import base64
import json
import os
import sys
import urllib.request
import urllib.error
import urllib.parse

ITEM_ID = 51250
RESULT_FILE = "result.json"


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
        token_url,
        data=body,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
    )
    try:
        with urllib.request.urlopen(req) as resp:
            return json.loads(resp.read())["access_token"]
    except urllib.error.HTTPError as e:
        sys.exit(f"Token request failed {e.code}: {e.read().decode()}")


def item_url(host: str) -> str:
    return (
        f"{host}/main/ifsapplications/projection/v1"
        f"/MediaItemHandling.svc/MediaItemSet(ItemId={ITEM_ID})"
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", required=True)
    parser.add_argument("--result", default=RESULT_FILE)
    parser.add_argument("--small-test", action="store_true",
                        help="Send only first 1000 bytes of result.json to test the mechanism")
    args = parser.parse_args()

    host = args.host.rstrip("/")
    url  = item_url(host)

    # Read result.json and base64-encode it
    with open(args.result, "rb") as f:
        raw = f.read()
    if args.small_test:
        raw = raw[:1000]
        print("(small-test mode: using first 1000 bytes only)")
    b64 = base64.b64encode(raw).decode("ascii")
    print(f"result.json : {len(raw):,} bytes  ->  base64: {len(b64):,} chars")

    token = get_token()
    headers_auth = {"Authorization": f"Bearer {token}", "Accept": "application/json"}

    # --- Step 1: GET to obtain ETag ---
    print(f"\nGET {url}")
    req = urllib.request.Request(url, headers=headers_auth)
    try:
        with urllib.request.urlopen(req) as resp:
            etag = resp.headers.get("ETag", "")
            body = json.loads(resp.read())
    except urllib.error.HTTPError as e:
        sys.exit(f"GET failed {e.code}: {e.read().decode()}")

    print(f"  ETag          : {etag}")
    print(f"  Name          : {body.get('Name')}")
    print(f"  MediaItemType : {body.get('MediaItemType')}")
    print(f"  MediaText len : {len(body.get('MediaText') or '')}")
    print(f"  MediaObject   : {repr((body.get('MediaObject') or '')[:80])}")

    # --- Step 2: PATCH with MediaObject ---
    patch_payload = json.dumps({
        "Name":              body.get("Name", "LOG_TEST"),
        "Description":       body.get("Description", "Test media item text"),
        "MediaItemType":     "Text",
        "PrivateMediaItem":  body.get("PrivateMediaItem", False),
        "Repository":        "Database",
        "MediaObject":       b64,
    }).encode()

    patch_headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type":  "application/json",
        "Accept":        "application/json",
    }
    if etag:
        patch_headers["If-Match"] = etag

    print(f"\nPATCH {url}")
    print(f"  Sending MediaObject with {len(b64):,} base64 chars ...")
    req = urllib.request.Request(url, data=patch_payload, headers=patch_headers, method="PATCH")
    try:
        with urllib.request.urlopen(req) as resp:
            status = resp.status
            resp_body = resp.read().decode()
    except urllib.error.HTTPError as e:
        status = e.code
        resp_body = e.read().decode()

    print(f"  HTTP {status}")
    if status not in (200, 204):
        print(f"  Response: {resp_body[:500]}")
        sys.exit("PATCH failed.")

    print("  PATCH succeeded.")

    # --- Step 3: GET again and verify ---
    print(f"\nGET {url}  (verify round-trip)")
    req = urllib.request.Request(url, headers=headers_auth)
    try:
        with urllib.request.urlopen(req) as resp:
            body2 = json.loads(resp.read())
    except urllib.error.HTTPError as e:
        sys.exit(f"Verification GET failed {e.code}: {e.read().decode()}")

    obj = body2.get("MediaObject") or ""
    print(f"  MediaObject returned : {len(obj):,} chars")
    if len(obj) == len(b64):
        print("  Round-trip OK — MediaObject holds the full payload.")
    elif len(obj) > 0:
        print(f"  Partial — sent {len(b64):,}, got back {len(obj):,}. Possible truncation.")
    else:
        print("  MediaObject is empty after PATCH — approach not viable.")

    # Try to decode and verify content integrity
    if obj:
        try:
            decoded = base64.b64decode(obj)
            if decoded == raw:
                print("  Content integrity: PASS (decoded matches original file).")
            else:
                print(f"  Content integrity: FAIL (decoded {len(decoded):,} bytes, original {len(raw):,} bytes).")
        except Exception as ex:
            print(f"  Could not base64-decode response: {ex}")


if __name__ == "__main__":
    main()
