#!/usr/bin/env python3
"""
Import result.json into IFS Cloud 24R2 LogOptResult custom entities via OData REST API.

Usage:
    python import_result.py --host https://your-env.ifs.cloud --result result.json
    python import_result.py --host https://your-env.ifs.cloud --result result.json --delete-first

Authentication (set as environment variables):
    IFS_TOKEN_URL     Full token endpoint, e.g.
                      https://your-env.ifs.com/auth/realms/lukiXXX1/protocol/openid-connect/token
    IFS_CLIENT_ID     OAuth2 client id
    IFS_CLIENT_SECRET  OAuth2 client secret

    Or set IFS_TOKEN directly to skip the token request.
"""

import argparse
import json
import os
import sys
import urllib.request
import urllib.error
import urllib.parse

# ---------------------------------------------------------------------------
# Field name mapping: result.json key -> IFS attribute base name (as defined
# in the XML, without prefix). Only abbreviated/renamed fields need an entry;
# all others are derived by uppercasing the JSON key.
# IFS exposes attributes in OData as Cf_Title_Case (e.g. CASE_ID -> Cf_Case_Id).
# ---------------------------------------------------------------------------
FIELD_MAP = {
    # costs table abbreviations
    "cost_negative_inventory_raw":                    "COST_NEG_INVENTORY_RAW",
    "cost_transport_to_exterior_inventory_site":      "COST_TR_EXT_INV_SITE",
    "cost_transport_to_inventory_harbour":            "COST_TR_INV_HARBOUR",
    "cost_transport_to_virtual_inventory_harbour":    "COST_TR_VIRT_INV_HARB",
    "cost_train_quantity_deviate_from_daily_average_weekly": "COST_TRAIN_DEV_DAILY",
    "deviate_target_campain_site":                    "DEV_TGT_CAMPAIN_SITE",
    "penalty_not_fulfilled_demand_vessels":           "PNLTY_NO_FILL_DEM_VSL",
    "penalty_not_fulfilled_local_demand":             "PNLTY_NO_FILL_LOC_DEM",
    "penalty_not_fulfilled_vessel_trips":             "PNLTY_NO_FILL_VES_TRP",
    "inventory_cost_exterior_site":                   "INV_COST_EXTERIOR_SITE",
    # reserved-word renames (trailing underscore in IFS attribute name)
    "type":                                           "TYPE_",
    "time":                                           "TIME_",
}

# IFS entity set names for each result.json table key
ENTITY_SETS = {
    "production":          "LogOptProductionSet",
    "production_sequence": "LogOptProductionSequenceSet",
    "inventory":           "LogOptInventorySet",
    "train_slots":         "LogOptTrainSlotsSet",
    "train_quantities":    "LogOptTrainQuantitiesSet",
    "service_time":        "LogOptServiceTimeSet",
    "service_carts":       "LogOptServiceCartsSet",
    "tonkm":               "LogOptTonkmSet",
    "vessel_sequence":     "LogOptVesselSequenceSet",
    "demurrage":           "LogOptDemurrageSet",
    "costs":               "LogOptCostsSet",
    "not_loaded_vessels":  "LogOptNotLoadedVesselsSet",
    "vessel_loadings":     "LogOptVesselLoadingsSet",
}

PROJECTION = "LogOptResult"
BATCH_SIZE = 500


def _title_case(attr_name: str) -> str:
    """Convert UPPER_CASE (or UPPER_CASE_) to Title_Case (preserving trailing _)."""
    trailing = "_" if attr_name.endswith("_") else ""
    parts = attr_name.rstrip("_").split("_")
    return "_".join(p.capitalize() for p in parts) + trailing


def ifs_attr(json_key: str) -> str:
    """Return the OData attribute name for a result.json field key.

    IFS Cloud exposes custom entity attributes as Cf_<Title_Case>, e.g.:
      VESSEL_PRODUCT -> Cf_Vessel_Product
      CASE_ID        -> Cf_Case_Id
      TYPE_          -> Cf_Type_
    """
    base = FIELD_MAP.get(json_key, json_key.upper())
    return "Cf_" + _title_case(base)


def get_token() -> str:
    """Obtain a bearer token via OAuth2 client credentials."""
    token = os.environ.get("IFS_TOKEN")
    if token:
        return token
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
            return json.loads(resp.read())["access_token"]
    except urllib.error.HTTPError as e:
        sys.exit(f"Token request failed {e.code}: {e.read().decode()}")


def odata_url(host: str, entity_set: str) -> str:
    return f"{host}/main/ifsapplications/projection/v1/{PROJECTION}.svc/{entity_set}"


def delete_by_case(host: str, token: str, entity_set: str, case_id: str) -> int:
    """Delete all rows for a given case_id from an entity set. Returns count deleted."""
    filter_url = (
        odata_url(host, entity_set)
        + f"?$filter=Cf_CASE_ID eq '{urllib.parse.quote(case_id)}'"
        + "&$select=Id"
    )
    headers = {"Authorization": f"Bearer {token}", "Accept": "application/json"}
    try:
        req = urllib.request.Request(filter_url, headers=headers)
        with urllib.request.urlopen(req) as resp:
            rows = json.loads(resp.read()).get("value", [])
    except urllib.error.HTTPError as e:
        print(f"  WARNING: could not list {entity_set}: {e.code} {e.read().decode()}")
        return 0

    deleted = 0
    for row in rows:
        row_id = row.get("Id") or row.get("id")
        if row_id is None:
            continue
        del_url = odata_url(host, entity_set) + f"({row_id})"
        del_req = urllib.request.Request(del_url, headers=headers, method="DELETE")
        try:
            urllib.request.urlopen(del_req)
            deleted += 1
        except urllib.error.HTTPError as e:
            print(f"  WARNING: delete {row_id} failed: {e.code}")
    return deleted


def post_batch(host: str, token: str, entity_set: str, rows: list) -> tuple[int, int]:
    """POST rows in batches. Returns (ok_count, error_count)."""
    url = odata_url(host, entity_set)
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
        "Accept": "application/json",
    }
    ok = err = 0
    for i in range(0, len(rows), BATCH_SIZE):
        chunk = rows[i : i + BATCH_SIZE]
        for record in chunk:
            body = json.dumps(record).encode()
            req = urllib.request.Request(url, data=body, headers=headers, method="POST")
            try:
                urllib.request.urlopen(req)
                ok += 1
            except urllib.error.HTTPError as e:
                err += 1
                if err <= 3:
                    print(f"  ERROR POST: {e.code} {e.read().decode()[:200]}")
    return ok, err


def transform_row(row: dict) -> dict:
    """Convert a result.json row to an IFS OData record (Cf_ATTR_NAME keys)."""
    return {ifs_attr(k): v for k, v in row.items()}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", required=True, help="IFS Cloud base URL, e.g. https://env.ifs.cloud")
    parser.add_argument("--result", default="result.json", help="Path to result.json")
    parser.add_argument("--delete-first", action="store_true",
                        help="Delete existing rows for each case_id before inserting")
    parser.add_argument("--tables", nargs="*", help="Only import these tables (default: all)")
    args = parser.parse_args()

    host = args.host.rstrip("/")

    with open(args.result) as f:
        doc = json.load(f)
    data = doc["result"]["data"]
    case_id = doc["result"]["metadata"].get("case_id", "")

    token = get_token()

    tables = args.tables or list(ENTITY_SETS.keys())

    for table in tables:
        if table not in ENTITY_SETS:
            print(f"Unknown table '{table}', skipping.")
            continue
        rows = data.get(table, [])
        entity_set = ENTITY_SETS[table]
        print(f"{table} ({len(rows)} rows) -> {entity_set}")

        if args.delete_first and case_id:
            deleted = delete_by_case(host, token, entity_set, case_id)
            print(f"  Deleted {deleted} existing rows for case_id='{case_id}'")

        if not rows:
            continue

        records = [transform_row(r) for r in rows]
        ok, err = post_batch(host, token, entity_set, records)
        print(f"  Inserted {ok}, errors {err}")

    print("Done.")


if __name__ == "__main__":
    main()
