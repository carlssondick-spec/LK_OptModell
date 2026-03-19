#!/usr/bin/env bash
# Generate IFS Cloud 24R2 configuration packages for Hugin & Munin entities
# - Attribute names have no prefix in the XML (IFS adds CF$_ internally)
# - One shared projection + projection config per package (all entities in one)
set -e

MODULE="CONFIG"
NOW=$(date +"%Y-%m-%d-%H.%M.%S")
DATESHORT=$(date +"%y%m%d")
OUTDIR="$(cd "$(dirname "$0")" && pwd)"
TMPDIR_E="$OUTDIR/_tmp_essential"
TMPDIR_R="$OUTDIR/_tmp_result"

rm -rf "$TMPDIR_E" "$TMPDIR_R"
mkdir -p "$TMPDIR_E/Items"
mkdir -p "$TMPDIR_R/Items"

rk() { printf '%08X%08X%08X%08X' $RANDOM$RANDOM $RANDOM$RANDOM $RANDOM$RANDOM $RANDOM$RANDOM; }

pascal() {
  echo "$1" | sed 's/_/ /g' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) tolower(substr($i,2)); print}' | tr -d ' '
}

# Abbreviation map: table names whose LOG_OPT_<NAME>_CLT would exceed 30 chars.
# Format: "original=abbreviated" — abbreviated name is used for LU/DB names only;
# the original is still used for the human-readable PROMPT.
declare -A ABBREV
ABBREV[production_base_fixed]="prod_base_fixed"
ABBREV[production_raw_downtime]="prod_raw_dtime"
ABBREV[production_base_downtime]="prod_base_dtime"
ABBREV[service_overtime_max_month]="svc_ot_max_month"
ABBREV[train_leg_available_slots]="train_leg_avail"
ABBREV[train_combo_available_slots]="train_combo_avail"
ABBREV[vessel_product_quantity]="vessel_prod_qty"
ABBREV[production_sequence]="prod_sequence"

abbrev()       { echo "${ABBREV[$1]:-$1}"; }
lu_name()      { echo "LogOpt$(pascal $(abbrev $1))"; }
db_base()      { echo "LOG_OPT_$(echo $(abbrev $1) | tr '[:lower:]' '[:upper:]')"; }
view_db()      { echo "$(db_base $1)_CLV"; }
pkg_db()       { echo "$(db_base $1)_CLP"; }
table_db()     { echo "$(db_base $1)_CLT"; }
attr_prompt()  { echo "$1" | sed 's/_/ /g' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) tolower(substr($i,2)); print}'; }
entity_prompt(){ echo "Log Opt $(echo $1 | sed 's/_/ /g' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) tolower(substr($i,2)); print}')"; }

# ── Write CustomLogicalUnit XML for one entity ────────────────────────────────
# Usage: write_custom_lu outfile tablename ATTR|TYPE|LEN|MAND ...
write_custom_lu() {
  local outfile="$1"; local tname="$2"; shift 2
  local lu;     lu=$(lu_name "$tname")
  local tbl;    tbl=$(table_db "$tname")
  local vw;     vw=$(view_db "$tname")
  local pkg;    pkg=$(pkg_db "$tname")
  local ent_rk; ent_rk=$(rk)
  local prompt; prompt=$(entity_prompt "$tname")

  local attr_rows=""
  for col_def in "$@"; do
    IFS='|' read -r attr dtype dlen mand <<< "$col_def"
    local ark; ark=$(rk)
    local fmt; [[ "$dtype" == "DATE" ]] && fmt="DATE" || fmt="UNFORMATTED"
    local dlen_xml; [[ -n "$dlen" ]] && dlen_xml="<DATA_LENGTH>$dlen</DATA_LENGTH>" || dlen_xml="<DATA_LENGTH/>"
    local mand_str; [[ "$mand" == "true" ]] && mand_str="TRUE" || mand_str="FALSE"
    local ap; ap=$(attr_prompt "$attr")
    attr_rows+="
      <CUSTOM_FIELD_ATTRIBUTE_ROW>
        <ATTRIBUTE_NAME>${attr}</ATTRIBUTE_NAME>
        <DATA_TYPE_DB>$dtype</DATA_TYPE_DB>
        <FORMAT_DB>$fmt</FORMAT_DB>
        $dlen_xml
        <DEFAULT_VALUE_TYPE_DB>NO_DEFAULT_VALUE</DEFAULT_VALUE_TYPE_DB>
        <DEFAULT_VALUE/>
        <MANDATORY_DB>$mand_str</MANDATORY_DB>
        <INSERTABLE_DB>TRUE</INSERTABLE_DB>
        <UPDATEABLE_DB>TRUE</UPDATEABLE_DB>
        <QUERYABLE_DB>TRUE</QUERYABLE_DB>
        <PRIVATE_DB>FALSE</PRIVATE_DB>
        <LOV_DB>FALSE</LOV_DB>
        <INDEXED_DB>FALSE</INDEXED_DB>
        <PROMPT>$ap</PROMPT>
        <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
        <CUSTOM_FIELD_TYPE_DB>PERSISTENT_FIELD</CUSTOM_FIELD_TYPE_DB>
        <CUSTOM_FIELD_IMPL_TYPE_DB>NOT_APPLICABLE</CUSTOM_FIELD_IMPL_TYPE_DB>
        <EXPRESSION/>
        <METADATA/>
        <LU_REFERENCE/>
        <UI_OBJECT_DB>DEFAULT</UI_OBJECT_DB>
        <USED_DB>TRUE</USED_DB>
        <READ_ONLY_EXPRESSION_DB>FALSE</READ_ONLY_EXPRESSION_DB>
        <NOTE/>
        <ENABLED_ON_REPORTS_DB>FALSE</ENABLED_ON_REPORTS_DB>
        <CONSTRAINT_TYPE_DB>RESTRICTED</CONSTRAINT_TYPE_DB>
        <LOV_VIEW/>
        <ALTERNATE_KEY_DB>FALSE</ALTERNATE_KEY_DB>
        <ROWKEY>$ark</ROWKEY>
      </CUSTOM_FIELD_ATTRIBUTE_ROW>"
  done

  cat > "$outfile" << XMLEOF
<?xml version="1.0"?>
<CUSTOM_OBJECT>
  <NAME>$prompt</NAME>
  <TYPE>CUSTOM_LU</TYPE>
  <DESCRIPTION/>
  <CUSTOM_LU EXPORT_DEF_VERSION="1">
    <LU>$lu</LU>
    <TABLE_NAME>$tbl</TABLE_NAME>
    <VIEW_NAME>$vw</VIEW_NAME>
    <PACKAGE_NAME>$pkg</PACKAGE_NAME>
    <MODULE>$MODULE</MODULE>
    <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
    <EXPORT_DATE>$NOW</EXPORT_DATE>
    <USED_DB>TRUE</USED_DB>
    <NOTE/>
    <PROMPT>$prompt</PROMPT>
    <CREATE_PROJECTION_DB>TRUE</CREATE_PROJECTION_DB>
    <TIMESTAMP_TZ_REF>none</TIMESTAMP_TZ_REF>
    <SITE_TIME_ZONE_REF/>
    <ROWKEY>$ent_rk</ROWKEY>
    <CUSTOM_FIELD_ATTRIBUTE>$attr_rows
    </CUSTOM_FIELD_ATTRIBUTE>
    <TRANSLATIONS>
  </TRANSLATIONS>
  </CUSTOM_LU>
</CUSTOM_OBJECT>
XMLEOF
}

# ── Write one shared CustomProjection for the whole package ───────────────────
# Usage: write_shared_projection outfile proj_name description
write_shared_projection() {
  local outfile="$1"; local proj_name="$2"; local desc="$3"
  local svc_pkg; svc_pkg="$(echo "$proj_name" | sed 's/\([A-Z]\)/_\1/g' | tr -d '[:lower:]' | sed 's/^_//' | tr '[:lower:]' '[:upper:]')_SVC"
  # Derive DB package name from proj_name: LogOptEssential -> LOG_OPT_ESSENTIAL_SVC
  svc_pkg=$(echo "$proj_name" | sed 's/\([A-Z]\)/_\1/g' | sed 's/^_//' | tr '[:lower:]' '[:upper:]')_SVC
  local prk; prk=$(rk)
  cat > "$outfile" << XMLEOF
<?xml version="1.0"?>
<CUSTOM_OBJECT>
  <NAME>$proj_name</NAME>
  <TYPE>CUSTOM_PROJECTION</TYPE>
  <DESCRIPTION>$desc</DESCRIPTION>
  <CUSTOM_PROJECTION>
    <PROJECTION_NAME>$proj_name</PROJECTION_NAME>
    <PROJECTION_PACKAGE>$svc_pkg</PROJECTION_PACKAGE>
    <CATEGORY>Users</CATEGORY>
    <DESCRIPTION>$desc</DESCRIPTION>
    <PUBLISHED>TRUE</PUBLISHED>
    <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
    <PUBLISHED_DATE>$NOW</PUBLISHED_DATE>
    <DEFAULT_CREATED/>
    <DEFAULT_FOR_TYPE/>
    <ROWKEY>$prk</ROWKEY>
  </CUSTOM_PROJECTION>
</CUSTOM_OBJECT>
XMLEOF
}

# ── Write one shared ProjectionConfiguration listing all entities ─────────────
# Usage: write_shared_proj_config outfile proj_name table_name1 table_name2 ...
write_shared_proj_config() {
  local outfile="$1"; local proj_name="$2"; shift 2
  local cfg_rk; cfg_rk=$(rk)

  local ent_rows=""
  for tname in "$@"; do
    local lu; lu=$(lu_name "$tname")
    local vw;  vw=$(view_db "$tname")
    local erk; erk=$(rk)
    ent_rows+="
      <PROJECTION_CONFIG_ENTITIES_ROW>
        <PROJECTION_NAME>$proj_name</PROJECTION_NAME>
        <CONFIG_ENTITY_NAME>$lu</CONFIG_ENTITY_NAME>
        <CONFIG_ENTITYSET_NAME>${lu}Set</CONFIG_ENTITYSET_NAME>
        <LU_TYPE>CUSTOM</LU_TYPE>
        <OPERATIONS_ALLOWED>^READ^CREATE^UPDATE^DELETE^</OPERATIONS_ALLOWED>
        <USED>TRUE</USED>
        <WHERE_CLAUSE/>
        <CONFIG_LU_NAME>$lu</CONFIG_LU_NAME>
        <FROM_VIEW>$vw</FROM_VIEW>
        <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
        <ROWKEY>$erk</ROWKEY>
      </PROJECTION_CONFIG_ENTITIES_ROW>"
  done

  cat > "$outfile" << XMLEOF
<?xml version="1.0"?>
<CUSTOM_OBJECT>
  <NAME>$proj_name</NAME>
  <TYPE>CUSTOM_PROJCONFIG</TYPE>
  <DESCRIPTION/>
  <CUSTOM_PROJCONFIG>
    <PROJECTION_NAME>$proj_name</PROJECTION_NAME>
    <PUBLISHED>TRUE</PUBLISHED>
    <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
    <PUBLISHED_DATE>$NOW</PUBLISHED_DATE>
    <ROWKEY>$cfg_rk</ROWKEY>
    <CONFIGURATION_TYPE>CUSTOM</CONFIGURATION_TYPE>
    <PROJECTION_CONFIG_ENTITIES>$ent_rows
    </PROJECTION_CONFIG_ENTITIES>
    <PROJ_CONFIG_ENTASSOCS>
  </PROJ_CONFIG_ENTASSOCS>
    <PROJ_CONFIG_ACTIONS>
  </PROJ_CONFIG_ACTIONS>
  </CUSTOM_PROJCONFIG>
</CUSTOM_OBJECT>
XMLEOF
}

# ── Write manifest ────────────────────────────────────────────────────────────
write_manifest() {
  local outfile="$1"; local pkg_name="$2"; local desc="$3"; local items_file="$4"
  local pkg_id; pkg_id=$(rk)
  cat > "$outfile" << XMLEOF
<?xml version="1.0"?>
<APPLICATION_CONFIGURATION>
  <EXPORT_DEF_VERSION>1</EXPORT_DEF_VERSION>
  <PACKAGE_ID>$pkg_id</PACKAGE_ID>
  <NAME>$pkg_name</NAME>
  <DESCRIPTION>$desc</DESCRIPTION>
  <AUTHOR>generated</AUTHOR>
  <VERSION>CFG $DATESHORT</VERSION>
  <VERSION_TIME_STAMP>$NOW</VERSION_TIME_STAMP>
  <ORIGIN>hm-schema-generator</ORIGIN>
  <LAST_MODIFIED_DATE>$NOW</LAST_MODIFIED_DATE>
  <ITEMS>
$(cat "$items_file")
  </ITEMS>
  <ADDITIONAL_ITEMS/>
</APPLICATION_CONFIGURATION>
XMLEOF
}

# ── Helpers to accumulate entity list and manifest items ─────────────────────
add_lu_entity() {
  # add_lu_entity tmpdir items_file entity_list_file tname col_defs...
  local tmpdir="$1"; local items_file="$2"; local elist_file="$3"
  local tname="$4"; shift 4
  local lu; lu=$(lu_name "$tname")
  local disp; disp=$(entity_prompt "$tname")
  local lu_file="CustomLogicalUnit-${lu}.xml"

  write_custom_lu "$tmpdir/Items/$lu_file" "$tname" "$@"

  echo "$tname" >> "$elist_file"

  cat >> "$items_file" << XMLEOF
    <ITEMS_ROW>
      <NAME>$disp</NAME>
      <TYPE>CUSTOM_LU</TYPE>
      <DESCRIPTION/>
      <FILENAME>$lu_file</FILENAME>
    </ITEMS_ROW>
XMLEOF
}

# ── ESSENTIAL TABLES ──────────────────────────────────────────────────────────
ITEMS_E="$TMPDIR_E/_items.xml";  > "$ITEMS_E"
ELIST_E="$TMPDIR_E/_elist.txt";  > "$ELIST_E"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" parameters \
  "PARAMETER_ID|NUMBER||true" "VALUE|STRING|2000|true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" production_site \
  "PERIOD|NUMBER||true" "SITE|NUMBER||true" "QUANTITY|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" production_base_fixed \
  "PERIOD|NUMBER||true" "SITE|NUMBER||true" "BASE_PRODUCT|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" production_raw_downtime \
  "PERIOD|NUMBER||true" "SITE|NUMBER||true" "DOWNTIME|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" production_base_downtime \
  "PERIOD|NUMBER||true" "SITE|NUMBER||true" "DOWNTIME|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" dock_downtime \
  "PERIOD|NUMBER||true" "DOCK|NUMBER||true" "DOWNTIME|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" local_demand \
  "PERIOD|NUMBER||true" "QUANTITY|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" service_available \
  "PERIOD|NUMBER||true" "MIN_AVAILABLE|NUMBER||true" \
  "MAX_AVAILABLE|NUMBER||true" "COST_OVERTIME|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" service_overtime_max_month \
  "PERIOD|NUMBER||true" "MAX_OVERTIME|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" trains_planned \
  "LOCATION|NUMBER||true" "HARBOUR|NUMBER||true" \
  "VESSEL_PRODUCT|NUMBER||true" "PERIOD|NUMBER||true" "QUANTITY|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" trains_transit \
  "HARBOUR|NUMBER||true" "VESSEL_PRODUCT|NUMBER||true" \
  "PERIOD|NUMBER||true" "QUANTITY|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" vessels_loading \
  "DOCK|NUMBER||true" "VESSEL_ID|NUMBER||true" "VESSEL_PRODUCT|NUMBER||true" \
  "SETUP_HOURS|NUMBER||true" "QUANTITY_LOADED|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" train_leg_available_slots \
  "LOCATION_FROM|NUMBER||true" "LOCATION_TO|NUMBER||true" \
  "PERIOD|NUMBER||true" "AVAILABLE_SLOTS|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" train_combo_available_slots \
  "COMBO_ID|NUMBER||true" "PERIOD|NUMBER||true" "AVAILABLE_SLOTS|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" inventory_basic \
  "LOCATION|NUMBER||true" "INVENTORY_ID|NUMBER||true" "CAPACITY|NUMBER||true" \
  "DEAD_QUANTITY|NUMBER||false" "DEAD_MAX_OUTFLOW|NUMBER||true" \
  "MAX_INFLOW|NUMBER||false" "MAX_OUTFLOW|NUMBER||false" \
  "COST_IN|NUMBER||false" "COST|NUMBER||false" \
  "MIX_POSSIBLE|NUMBER||false" "TIME_VESSEL_LOADER|NUMBER||false" \
  "COST_LOAD_TO_TRAIN|NUMBER||false" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" inventory_products \
  "LOCATION|NUMBER||true" "INVENTORY_ID|NUMBER||true" "PRODUCT|NUMBER||true" \
  "INITIAL_QUANTITY|NUMBER||true" "MIN|NUMBER||true" \
  "GOAL_MIN|NUMBER||false" "GOAL_MAX|NUMBER||false" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" vessel_layday \
  "VESSEL_ID|NUMBER||true" "LAYDAY_FROM|STRING|100|true" \
  "LAYDAY_TO|DATE||true" "DEMURRAGE|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" vessel_product_quantity \
  "VESSEL_ID|NUMBER||true" "PRODUCT_POSITION|NUMBER||true" \
  "VESSEL_PRODUCT|NUMBER||true" "QUANTITY|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_E" "$ITEMS_E" "$ELIST_E" vessel_dock_cost \
  "VESSEL_ID|NUMBER||true" "DOCK|NUMBER||true" "COST|NUMBER||true" \
  "CASE_ID|STRING|200|true"

# Shared projection + config for Essential
PROJ_NAME_E="LogOptEssential"
PROJ_FILE_E="CustomProjection-${PROJ_NAME_E}.xml"
CFG_FILE_E="ProjectionConfiguration-${PROJ_NAME_E}.xml"

write_shared_projection \
  "$TMPDIR_E/Items/$PROJ_FILE_E" \
  "$PROJ_NAME_E" \
  "LOG OPT: Hugin and Munin essential input entities"

write_shared_proj_config \
  "$TMPDIR_E/Items/$CFG_FILE_E" \
  "$PROJ_NAME_E" \
  $(cat "$ELIST_E")

cat >> "$ITEMS_E" << XMLEOF
    <ITEMS_ROW>
      <NAME>$PROJ_NAME_E</NAME>
      <TYPE>CUSTOM_PROJECTION</TYPE>
      <DESCRIPTION>LOG OPT: Hugin and Munin essential input entities</DESCRIPTION>
      <FILENAME>$PROJ_FILE_E</FILENAME>
    </ITEMS_ROW>
    <ITEMS_ROW>
      <NAME>$PROJ_NAME_E</NAME>
      <TYPE>CUSTOM_PROJCONFIG</TYPE>
      <DESCRIPTION/>
      <FILENAME>$CFG_FILE_E</FILENAME>
    </ITEMS_ROW>
XMLEOF

write_manifest "$TMPDIR_E/LOG_OPT_Essential.xml" \
  "LOG_OPT_Essential" "LOG OPT: Hugin and Munin essential input entities" "$ITEMS_E"

# ── RESULT TABLES ─────────────────────────────────────────────────────────────
ITEMS_R="$TMPDIR_R/_items.xml";  > "$ITEMS_R"
ELIST_R="$TMPDIR_R/_elist.txt";  > "$ELIST_R"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" production \
  "LOCATION|STRING|100|true" "SITE|STRING|100|true" "PERIOD|STRING|100|true" \
  "VESSEL_PRODUCT|STRING|100|true" "QUANTITY|NUMBER||true" \
  "DAYS_FACTOR|NUMBER||true" "COLOR|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" production_sequence \
  "LOCATION|STRING|100|true" "SITE|STRING|100|true" \
  "START_TIME|STRING|100|true" "FINISH_TIME|STRING|100|true" \
  "VESSEL_PRODUCT|STRING|100|true" "QUANTITY|NUMBER||true" \
  "DAYS_FACTOR|NUMBER||true" "COLOR|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" inventory \
  "LOCATION|STRING|100|true" "INVENTORY_ID|STRING|100|true" \
  "PERIOD|STRING|100|true" "PRODUCT|STRING|100|true" \
  "QUANTITY|NUMBER||true" "COLOR|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" train_slots \
  "TRAIN_ROUTE_ID|STRING|100|true" "PERIOD|STRING|100|true" \
  "USED_SLOTS|NUMBER||true" "USED_SLOTS_DBL|NUMBER||true" \
  "AVAILABLE_SLOTS|NUMBER||true" "CAPACITY_MAX|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" train_quantities \
  "TRAIN_ROUTE_ID|STRING|100|true" "PERIOD|STRING|100|true" \
  "VESSEL_PRODUCT|STRING|100|true" "QUANTITY|NUMBER||true" \
  "DAYS_FACTOR|NUMBER||true" "CAPACITY_MAX|NUMBER||true" \
  "COLOR|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" service_time \
  "PERIOD|STRING|100|true" "TYPE_|STRING|100|true" \
  "TIME_|NUMBER||true" "COLOR|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" service_carts \
  "PERIOD|STRING|100|true" "TYPE_|STRING|100|true" \
  "QUANTITY|NUMBER||true" "COLOR|NUMBER||true" \
  "AVAILABILITY|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" tonkm \
  "PERIOD|STRING|100|true" "TYPE_|STRING|100|true" \
  "QUANTITY|NUMBER||true" "COLOR|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" vessel_sequence \
  "VESSEL_ID|STRING|100|true" "LOCATION|STRING|100|true" \
  "DOCK|STRING|100|true" "VESSEL_PRODUCT|STRING|100|true" \
  "START_TIME|STRING|100|true" "LOADING_START_TIME|STRING|100|true" \
  "LOADING_FINISHING_TIME|STRING|100|true" "QUANTITY|NUMBER||true" \
  "NO_DAYS_LATE|NUMBER||true" "TIME_FACTOR|NUMBER||true" \
  "COLOR|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" demurrage \
  "LOCATION|STRING|100|true" "DOCK|STRING|100|true" \
  "VESSEL_ID|STRING|100|true" "PERIOD|STRING|100|true" \
  "NO_DAYS_LATE|NUMBER||true" "DEMURRAGE_COST_MODEL|NUMBER||true" \
  "DEMURRAGE_COST_REAL|NUMBER||true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" costs \
  "PERIOD|STRING|100|true" \
  "COST_CHANGE_CAMPAIN|NUMBER||true" \
  "PRODUCTION_COST_SITE|NUMBER||true" \
  "INVENTORY_COST_RAW|NUMBER||true" \
  "COST_NEG_INVENTORY_RAW|NUMBER||true" \
  "INVENTORY_COST_SITE|NUMBER||true" \
  "INV_COST_EXTERIOR_SITE|NUMBER||true" \
  "COST_TR_EXT_INV_SITE|NUMBER||true" \
  "TRANSPORT_COST_TRAIN|NUMBER||true" \
  "INVENTORY_COST_HARBOUR|NUMBER||true" \
  "COST_TR_INV_HARBOUR|NUMBER||true" \
  "COST_TR_VIRT_INV_HARB|NUMBER||true" \
  "LOADING_COST_VESSELS|NUMBER||true" \
  "REVENUE_VESSELS|NUMBER||true" \
  "PNLTY_NO_FILL_DEM_VSL|NUMBER||true" \
  "PNLTY_NO_FILL_LOC_DEM|NUMBER||true" \
  "COST_PRODUCTION_RAW|NUMBER||true" \
  "COST_TRANSPORT_RAW|NUMBER||true" \
  "PENALTY_INVENTORY_RAW|NUMBER||true" \
  "PNLTY_NO_FILL_VES_TRP|NUMBER||true" \
  "COST_TRAIN_DEV_DAILY|NUMBER||true" \
  "DEMURRAGE|NUMBER||true" \
  "COST_LP_PRODUCT|NUMBER||true" \
  "COST_LP_TOTAL|NUMBER||true" \
  "DEV_TGT_CAMPAIN_SITE|NUMBER||true" \
  "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" not_loaded_vessels \
  "VESSEL_ID|STRING|100|true" "LAYDAY_FROM|STRING|100|true" \
  "LAYDAY_TO|STRING|100|true" "DOCKS|STRING|2000|true" \
  "DEMURRAGE|NUMBER||true" "OPTIONAL|STRING|10|true" \
  "ALL_PRODUCTS|STRING|2000|true" "CASE_ID|STRING|200|true"

add_lu_entity "$TMPDIR_R" "$ITEMS_R" "$ELIST_R" vessel_loadings \
  "INVENTORY_ID|STRING|100|true" "DOCK|STRING|100|true" \
  "VESSEL_PRODUCT|STRING|100|true" "VESSEL_ID|STRING|100|true" \
  "PERIOD|STRING|100|true" "QUANTITY|NUMBER||true" \
  "PRICE_PRODUCT|NUMBER||true" "CASE_ID|STRING|200|true"

# Shared projection + config for Result
PROJ_NAME_R="LogOptResult"
PROJ_FILE_R="CustomProjection-${PROJ_NAME_R}.xml"
CFG_FILE_R="ProjectionConfiguration-${PROJ_NAME_R}.xml"

write_shared_projection \
  "$TMPDIR_R/Items/$PROJ_FILE_R" \
  "$PROJ_NAME_R" \
  "LOG OPT: Hugin and Munin result entities"

write_shared_proj_config \
  "$TMPDIR_R/Items/$CFG_FILE_R" \
  "$PROJ_NAME_R" \
  $(cat "$ELIST_R")

cat >> "$ITEMS_R" << XMLEOF
    <ITEMS_ROW>
      <NAME>$PROJ_NAME_R</NAME>
      <TYPE>CUSTOM_PROJECTION</TYPE>
      <DESCRIPTION>LOG OPT: Hugin and Munin result entities</DESCRIPTION>
      <FILENAME>$PROJ_FILE_R</FILENAME>
    </ITEMS_ROW>
    <ITEMS_ROW>
      <NAME>$PROJ_NAME_R</NAME>
      <TYPE>CUSTOM_PROJCONFIG</TYPE>
      <DESCRIPTION/>
      <FILENAME>$CFG_FILE_R</FILENAME>
    </ITEMS_ROW>
XMLEOF

write_manifest "$TMPDIR_R/LOG_OPT_Result.xml" \
  "LOG_OPT_Result" "LOG OPT: Hugin and Munin result entities" "$ITEMS_R"

# ── Package into ZIP ──────────────────────────────────────────────────────────
ZIP_E="$OUTDIR/LOG_OPT_Essential.zip"
ZIP_R="$OUTDIR/LOG_OPT_Result.zip"
TMP_E="$OUTDIR/LOG_OPT_Essential.new.zip"
TMP_R="$OUTDIR/LOG_OPT_Result.new.zip"

rm -f "$TMP_E" "$TMP_R"
(cd "$TMPDIR_E" && 7z a -tzip "$TMP_E" "LOG_OPT_Essential.xml" "Items/" -mx=5 > /dev/null)
(cd "$TMPDIR_R" && 7z a -tzip "$TMP_R" "LOG_OPT_Result.xml"    "Items/" -mx=5 > /dev/null)
mv -f "$TMP_E" "$ZIP_E" 2>/dev/null || { rm -f "$ZIP_E"; mv "$TMP_E" "$ZIP_E"; }
mv -f "$TMP_R" "$ZIP_R" 2>/dev/null || { rm -f "$ZIP_R"; mv "$TMP_R" "$ZIP_R"; }

rm -rf "$TMPDIR_E" "$TMPDIR_R"

echo "Created: $ZIP_E"
echo "Created: $ZIP_R"
echo "Done."
