# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This repository contains the **Hugin & Munin (H&M) Optimization Model** — a supply chain optimization schema for production, inventory, and logistics planning. The sole source file is `OptModell/hm_schema.sql`.

The schema defines the data contract between the planning system and an external solver: input tables describe the scenario, and result tables are populated by the solver after a successful optimization run.

## Schema Architecture

The schema is organized into three tiers, documented via `/*!section` comment markers in the SQL file:

### Tier 1: Essential Input Tables (`@section essential`)
Hand-entered planning data required to define a scenario. Key tables:
- **Production**: `production_site` (planned quantities per period/site), `production_base_fixed` (locked product assignments), `production_raw_downtime` / `production_base_downtime` (downtime hours)
- **Inventory**: `inventory_basic` (storage parameters), `inventory_products` (product-specific quantities, in kton)
- **Train logistics**: `trains_planned` (scheduled but unloaded), `trains_transit` (already loaded, first-day-only), `train_leg_available_slots` / `train_combo_available_slots` (capacity slots)
- **Vessel logistics**: `vessels_loading` (in-progress loading), `vessel_layday` (arrival windows + demurrage rates), `vessel_product_quantity` (demand per vessel), `vessel_dock_cost`
- **Operations**: `local_demand`, `dock_downtime`, `service_available`, `service_overtime_max_month`
- **Config**: `parameters` / `parameter_ids`

### Tier 2: Master Data Tables (`@section master`)
Auto-populated lookup/reference tables derived from values in the essential tables. Includes dimension tables (`periods`, `sites`, `docks`, `locations`, `harbours`) and product classification tables (`products`, `base_products`, `raw_products`, `product_types`). Also includes `*_check` verification tables for data integrity.

### Tier 3: Result Tables (`@section result`)
Written by the solver after optimization. Key outputs:
- `production`, `production_sequence` — what is produced, where, and when
- `inventory` — stock levels across locations and periods
- `train_slots`, `train_quantities`, `vessel_sequence`, `vessel_loadings` — logistics execution
- `costs` — detailed cost breakdown; `demurrage` — vessel delay penalties
- `service_time`, `service_carts`, `tonkm` — service and transport metrics
- `not_loaded_vessels` — unfulfilled vessel commitments

## Domain Concepts

- **Periods**: Discrete time buckets for the planning horizon
- **Sites**: Production locations; each has raw material and base product processing
- **Combo routes**: Groups of train legs sharing a capacity limit (`train_combo_available_slots`)
- **Laydays**: Vessel arrival windows; missing a layday incurs demurrage costs
- **Dead quantity**: Non-mobilizable stock in harbour inventory (`inventory_basic`)
- **Campaigns**: Production runs; switching between base products incurs costs tracked in `production_sequence`
- All quantities are in **kton** unless otherwise noted in column comments

## Documentation Convention

Human-readable documentation is embedded directly in the SQL file as `/*!section` block comments (not standard SQL). These are parsed by an external tool to generate the reference manual. Do not remove or alter this comment syntax.

## IFS Cloud Configuration Packages

`OptModell/gen_packages.sh` generates two IFS Cloud 24R2 importable configuration packages covering the Essential and Result tiers (Master/Verify tables are excluded — they are auto-populated by the solver):

| Package | File | Contents |
|---|---|---|
| `LOG_OPT_Essential.zip` | 19 custom entities | Essential input tables |
| `LOG_OPT_Result.zip` | 13 custom entities | Result/output tables |

Run from the `OptModell/` directory (requires 7-Zip on `PATH`):
```bash
bash gen_packages.sh
```

### Package structure
Each package contains one `CustomLogicalUnit` XML per entity, plus a single shared `CustomProjection` and `ProjectionConfiguration` listing all entities. Component is `CONFIG`, module prefix is `LOG_OPT_`.

### Naming conventions
- **LU name**: `LogOpt` + PascalCase of table name (e.g. `LogOptProductionSite`)
- **DB objects**: `LOG_OPT_<TABLE>_CLT/CLV/CLP` (e.g. `LOG_OPT_PRODUCTION_SITE_CLT`)
- **Attributes**: all prefixed with `CF$_` (e.g. `CF$_PERIOD`)
- **`CF$_CASE_ID`** (STRING 200, mandatory) is present on every essential table, allowing all input rows for a given scenario to be grouped under a single case identifier. Result tables already carry `CF$_CASE_ID` from the solver output.

### IFS VARCHAR2 limits (causes `ORA-06502` on import if exceeded)
- `TABLE_NAME` / `VIEW_NAME` / `PACKAGE_NAME`: **≤ 30 characters**
- `ATTRIBUTE_NAME` (including the `CF$_` prefix): **≤ 26 characters**

Eight entity names are too long when expanded to DB object names and are abbreviated via the `ABBREV[]` map at the top of `gen_packages.sh`. The human-readable `PROMPT` field always uses the original full name. Several `costs` table attribute names are also abbreviated for the same reason.
