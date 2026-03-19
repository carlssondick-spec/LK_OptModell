# Generate IFS Cloud 24R2 configuration packages for Hugin & Munin entities
# Output: LOG_OPT_Essential.zip and LOG_OPT_Result.zip

$MODULE  = "CONFIG"
$NOW     = (Get-Date).ToString("yyyy-MM-dd-HH.mm.ss")
$DATESHORT = (Get-Date).ToString("yyMMdd")

function New-Rk { [System.Guid]::NewGuid().ToString("N").ToUpper() }

function ConvertTo-Pascal($s) {
    ($s -split '_' | ForEach-Object { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() }) -join ''
}
function Get-LuName($t)   { "LogOpt" + (ConvertTo-Pascal $t) }
function Get-DbBase($t)   { "LOG_OPT_" + $t.ToUpper() }
function Get-TableDb($t)  { (Get-DbBase $t) + "_CLT" }
function Get-ViewDb($t)   { (Get-DbBase $t) + "_CLV" }
function Get-PkgDb($t)    { (Get-DbBase $t) + "_CLP" }
function Get-SvcPkg($t)   { (Get-DbBase $t) + "_SVC" }
function Get-Prompt($s)   { ($s -split '_' | ForEach-Object { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() }) -join ' ' }
function Get-EntityPrompt($t) { "Log Opt " + (($t -split '_' | ForEach-Object { $_.Substring(0,1).ToUpper() + $_.Substring(1).ToLower() }) -join ' ') }

# Column: @(attr_name, data_type, data_length_or_null, mandatory_bool)
# data_type: NUMBER | STRING | DATE

$ESSENTIAL_TABLES = [ordered]@{
    parameters = @(
        @('PARAMETER_ID','NUMBER',$null,$true),
        @('VALUE','STRING',2000,$true)
    )
    production_site = @(
        @('PERIOD','NUMBER',$null,$true),
        @('SITE','NUMBER',$null,$true),
        @('QUANTITY','NUMBER',$null,$true)
    )
    production_base_fixed = @(
        @('PERIOD','NUMBER',$null,$true),
        @('SITE','NUMBER',$null,$true),
        @('BASE_PRODUCT','NUMBER',$null,$true)
    )
    production_raw_downtime = @(
        @('PERIOD','NUMBER',$null,$true),
        @('SITE','NUMBER',$null,$true),
        @('DOWNTIME','NUMBER',$null,$true)
    )
    production_base_downtime = @(
        @('PERIOD','NUMBER',$null,$true),
        @('SITE','NUMBER',$null,$true),
        @('DOWNTIME','NUMBER',$null,$true)
    )
    dock_downtime = @(
        @('PERIOD','NUMBER',$null,$true),
        @('DOCK','NUMBER',$null,$true),
        @('DOWNTIME','NUMBER',$null,$true)
    )
    local_demand = @(
        @('PERIOD','NUMBER',$null,$true),
        @('QUANTITY','NUMBER',$null,$true)
    )
    service_available = @(
        @('PERIOD','NUMBER',$null,$true),
        @('MIN_AVAILABLE','NUMBER',$null,$true),
        @('MAX_AVAILABLE','NUMBER',$null,$true),
        @('COST_OVERTIME','NUMBER',$null,$true)
    )
    service_overtime_max_month = @(
        @('PERIOD','NUMBER',$null,$true),
        @('MAX_OVERTIME','NUMBER',$null,$true)
    )
    trains_planned = @(
        @('LOCATION','NUMBER',$null,$true),
        @('HARBOUR','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','NUMBER',$null,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('QUANTITY','NUMBER',$null,$true)
    )
    trains_transit = @(
        @('HARBOUR','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','NUMBER',$null,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('QUANTITY','NUMBER',$null,$true)
    )
    vessels_loading = @(
        @('DOCK','NUMBER',$null,$true),
        @('VESSEL_ID','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','NUMBER',$null,$true),
        @('SETUP_HOURS','NUMBER',$null,$true),
        @('QUANTITY_LOADED','NUMBER',$null,$true)
    )
    train_leg_available_slots = @(
        @('LOCATION_FROM','NUMBER',$null,$true),
        @('LOCATION_TO','NUMBER',$null,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('AVAILABLE_SLOTS','NUMBER',$null,$true)
    )
    train_combo_available_slots = @(
        @('COMBO_ID','NUMBER',$null,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('AVAILABLE_SLOTS','NUMBER',$null,$true)
    )
    inventory_basic = @(
        @('LOCATION','NUMBER',$null,$true),
        @('INVENTORY_ID','NUMBER',$null,$true),
        @('CAPACITY','NUMBER',$null,$true),
        @('DEAD_QUANTITY','NUMBER',$null,$false),
        @('DEAD_MAX_OUTFLOW','NUMBER',$null,$true),
        @('MAX_INFLOW','NUMBER',$null,$false),
        @('MAX_OUTFLOW','NUMBER',$null,$false),
        @('COST_IN','NUMBER',$null,$false),
        @('COST','NUMBER',$null,$false),
        @('MIX_POSSIBLE','NUMBER',$null,$false),
        @('TIME_VESSEL_LOADER','NUMBER',$null,$false),
        @('COST_LOAD_TO_TRAIN','NUMBER',$null,$false)
    )
    inventory_products = @(
        @('LOCATION','NUMBER',$null,$true),
        @('INVENTORY_ID','NUMBER',$null,$true),
        @('PRODUCT','NUMBER',$null,$true),
        @('INITIAL_QUANTITY','NUMBER',$null,$true),
        @('MIN','NUMBER',$null,$true),
        @('GOAL_MIN','NUMBER',$null,$false),
        @('GOAL_MAX','NUMBER',$null,$false)
    )
    vessel_layday = @(
        @('VESSEL_ID','NUMBER',$null,$true),
        @('LAYDAY_FROM','STRING',100,$true),
        @('LAYDAY_TO','DATE',$null,$true),
        @('DEMURRAGE','NUMBER',$null,$true)
    )
    vessel_product_quantity = @(
        @('VESSEL_ID','NUMBER',$null,$true),
        @('PRODUCT_POSITION','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','NUMBER',$null,$true),
        @('QUANTITY','NUMBER',$null,$true)
    )
    vessel_dock_cost = @(
        @('VESSEL_ID','NUMBER',$null,$true),
        @('DOCK','NUMBER',$null,$true),
        @('COST','NUMBER',$null,$true)
    )
}

$RESULT_TABLES = [ordered]@{
    production = @(
        @('LOCATION','NUMBER',$null,$true),
        @('SITE','STRING',100,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','STRING',100,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('DAYS_FACTOR','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    production_sequence = @(
        @('LOCATION','NUMBER',$null,$true),
        @('SITE','STRING',100,$true),
        @('START_TIME','STRING',100,$true),
        @('FINISH_TIME','STRING',100,$true),
        @('VESSEL_PRODUCT','STRING',100,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('DAYS_FACTOR','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    inventory = @(
        @('LOCATION','NUMBER',$null,$true),
        @('INVENTORY_ID','STRING',100,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('PRODUCT','STRING',100,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    train_slots = @(
        @('TRAIN_ROUTE_ID','STRING',100,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('USED_SLOTS','NUMBER',$null,$true),
        @('USED_SLOTS_DBL','NUMBER',$null,$true),
        @('AVAILABLE_SLOTS','NUMBER',$null,$true),
        @('CAPACITY_MAX','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    train_quantities = @(
        @('TRAIN_ROUTE_ID','STRING',100,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','STRING',100,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('DAYS_FACTOR','NUMBER',$null,$true),
        @('CAPACITY_MAX','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    service_time = @(
        @('PERIOD','NUMBER',$null,$true),
        @('TYPE_','STRING',100,$true),
        @('TIME_','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    service_carts = @(
        @('PERIOD','NUMBER',$null,$true),
        @('TYPE_','STRING',100,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('AVAILABILITY','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    tonkm = @(
        @('PERIOD','NUMBER',$null,$true),
        @('TYPE_','STRING',100,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    vessel_sequence = @(
        @('VESSEL_ID','STRING',100,$true),
        @('LOCATION','STRING',100,$true),
        @('DOCK','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','STRING',100,$true),
        @('START_TIME','STRING',100,$true),
        @('LOADING_START_TIME','STRING',100,$true),
        @('LOADING_FINISHING_TIME','STRING',100,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('NO_DAYS_LATE','NUMBER',$null,$true),
        @('TIME_FACTOR','NUMBER',$null,$true),
        @('COLOR','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    demurrage = @(
        @('LOCATION','NUMBER',$null,$true),
        @('DOCK','NUMBER',$null,$true),
        @('VESSEL_ID','NUMBER',$null,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('NO_DAYS_LATE','NUMBER',$null,$true),
        @('DEMURRAGE_COST_MODEL','NUMBER',$null,$true),
        @('DEMURRAGE_COST_REAL','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    costs = @(
        @('PERIOD','NUMBER',$null,$true),
        @('COST_CHANGE_CAMPAIN','NUMBER',$null,$true),
        @('PRODUCTION_COST_SITE','NUMBER',$null,$true),
        @('INVENTORY_COST_RAW','NUMBER',$null,$true),
        @('COST_NEG_INVENTORY_RAW','NUMBER',$null,$true),
        @('INVENTORY_COST_SITE','NUMBER',$null,$true),
        @('INVENTORY_COST_EXTERIOR_SITE','NUMBER',$null,$true),
        @('COST_TRANSPORT_EXT_INV_SITE','NUMBER',$null,$true),
        @('TRANSPORT_COST_TRAIN','NUMBER',$null,$true),
        @('INVENTORY_COST_HARBOUR','NUMBER',$null,$true),
        @('COST_TRANSPORT_INV_HARBOUR','NUMBER',$null,$true),
        @('COST_TRANSPORT_VIRT_INV_HARB','NUMBER',$null,$true),
        @('LOADING_COST_VESSELS','NUMBER',$null,$true),
        @('REVENUE_VESSELS','NUMBER',$null,$true),
        @('PNLTY_NOT_FULFILL_DEM_VESSEL','NUMBER',$null,$true),
        @('PNLTY_NOT_FULFILL_LOCAL_DEM','NUMBER',$null,$true),
        @('COST_PRODUCTION_RAW','NUMBER',$null,$true),
        @('COST_TRANSPORT_RAW','NUMBER',$null,$true),
        @('PENALTY_INVENTORY_RAW','NUMBER',$null,$true),
        @('PNLTY_NOT_FULFILL_VES_TRIPS','NUMBER',$null,$true),
        @('COST_TRAIN_QTY_DEV_DAILY_AVG','NUMBER',$null,$true),
        @('DEMURRAGE','NUMBER',$null,$true),
        @('COST_LP_PRODUCT','NUMBER',$null,$true),
        @('COST_LP_TOTAL','NUMBER',$null,$true),
        @('DEVIATE_TARGET_CAMPAIN_SITE','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
    not_loaded_vessels = @(
        @('VESSEL_ID','STRING',100,$true),
        @('LAYDAY_FROM','STRING',100,$true),
        @('LAYDAY_TO','STRING',100,$true),
        @('DOCKS','STRING',2000,$true),
        @('DEMURRAGE','NUMBER',$null,$true),
        @('OPTIONAL','STRING',10,$true),
        @('ALL_PRODUCTS','STRING',2000,$true),
        @('CASE_ID','STRING',200,$true)
    )
    vessel_loadings = @(
        @('INVENTORY_ID','STRING',100,$true),
        @('DOCK','NUMBER',$null,$true),
        @('VESSEL_PRODUCT','STRING',100,$true),
        @('VESSEL_ID','STRING',100,$true),
        @('PERIOD','NUMBER',$null,$true),
        @('QUANTITY','NUMBER',$null,$true),
        @('PRICE_PRODUCT','NUMBER',$null,$true),
        @('CASE_ID','STRING',200,$true)
    )
}

function New-CustomLuXml($tableName, $columns) {
    $lu      = Get-LuName $tableName
    $tbl     = Get-TableDb $tableName
    $vw      = Get-ViewDb $tableName
    $pkg     = Get-PkgDb $tableName
    $entRk   = New-Rk
    $prompt  = Get-EntityPrompt $tableName

    $attrRows = foreach ($col in $columns) {
        $attr = $col[0]; $dtype = $col[1]; $dlen = $col[2]; $mand = $col[3]
        $fmt  = if ($dtype -eq 'DATE') { 'DATE' } else { 'UNFORMATTED' }
        $dlenXml = if ($null -ne $dlen) { "<DATA_LENGTH>$dlen</DATA_LENGTH>" } else { "<DATA_LENGTH/>" }
        $mandStr = if ($mand) { 'TRUE' } else { 'FALSE' }
        $attrPrompt = Get-Prompt $attr
        $ark = New-Rk
@"
      <CUSTOM_FIELD_ATTRIBUTE_ROW>
        <ATTRIBUTE_NAME>$attr</ATTRIBUTE_NAME>
        <DATA_TYPE_DB>$dtype</DATA_TYPE_DB>
        <FORMAT_DB>$fmt</FORMAT_DB>
        $dlenXml
        <DEFAULT_VALUE_TYPE_DB>NO_DEFAULT_VALUE</DEFAULT_VALUE_TYPE_DB>
        <DEFAULT_VALUE/>
        <MANDATORY_DB>$mandStr</MANDATORY_DB>
        <INSERTABLE_DB>TRUE</INSERTABLE_DB>
        <UPDATEABLE_DB>TRUE</UPDATEABLE_DB>
        <QUERYABLE_DB>TRUE</QUERYABLE_DB>
        <PRIVATE_DB>FALSE</PRIVATE_DB>
        <LOV_DB>FALSE</LOV_DB>
        <INDEXED_DB>FALSE</INDEXED_DB>
        <PROMPT>$attrPrompt</PROMPT>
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
      </CUSTOM_FIELD_ATTRIBUTE_ROW>
"@
    }

@"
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
    <ROWKEY>$entRk</ROWKEY>
    <CUSTOM_FIELD_ATTRIBUTE>
$($attrRows -join "`n")
    </CUSTOM_FIELD_ATTRIBUTE>
    <TRANSLATIONS>
  </TRANSLATIONS>
  </CUSTOM_LU>
</CUSTOM_OBJECT>
"@
}

function New-CustomProjectionXml($tableName) {
    $lu   = Get-LuName $tableName
    $svc  = Get-SvcPkg $tableName
    $rk   = New-Rk
    $desc = Get-EntityPrompt $tableName
@"
<?xml version="1.0"?>
<CUSTOM_OBJECT>
  <NAME>$lu</NAME>
  <TYPE>CUSTOM_PROJECTION</TYPE>
  <DESCRIPTION>$desc</DESCRIPTION>
  <CUSTOM_PROJECTION>
    <PROJECTION_NAME>$lu</PROJECTION_NAME>
    <PROJECTION_PACKAGE>$svc</PROJECTION_PACKAGE>
    <CATEGORY>Users</CATEGORY>
    <DESCRIPTION>$desc</DESCRIPTION>
    <PUBLISHED>TRUE</PUBLISHED>
    <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
    <PUBLISHED_DATE>$NOW</PUBLISHED_DATE>
    <DEFAULT_CREATED/>
    <DEFAULT_FOR_TYPE/>
    <ROWKEY>$rk</ROWKEY>
  </CUSTOM_PROJECTION>
</CUSTOM_OBJECT>
"@
}

function New-ProjectionConfigXml($tableName) {
    $lu   = Get-LuName $tableName
    $vw   = Get-ViewDb $tableName
    $cfgRk = New-Rk
    $entRk = New-Rk
@"
<?xml version="1.0"?>
<CUSTOM_OBJECT>
  <NAME>$lu</NAME>
  <TYPE>CUSTOM_PROJCONFIG</TYPE>
  <DESCRIPTION/>
  <CUSTOM_PROJCONFIG>
    <PROJECTION_NAME>$lu</PROJECTION_NAME>
    <PUBLISHED>TRUE</PUBLISHED>
    <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
    <PUBLISHED_DATE>$NOW</PUBLISHED_DATE>
    <ROWKEY>$cfgRk</ROWKEY>
    <CONFIGURATION_TYPE>CUSTOM</CONFIGURATION_TYPE>
    <PROJECTION_CONFIG_ENTITIES>
      <PROJECTION_CONFIG_ENTITIES_ROW>
        <PROJECTION_NAME>$lu</PROJECTION_NAME>
        <CONFIG_ENTITY_NAME>$lu</CONFIG_ENTITY_NAME>
        <CONFIG_ENTITYSET_NAME>${lu}Set</CONFIG_ENTITYSET_NAME>
        <LU_TYPE>CUSTOM</LU_TYPE>
        <OPERATIONS_ALLOWED>^READ^CREATE^UPDATE^DELETE^</OPERATIONS_ALLOWED>
        <USED>TRUE</USED>
        <WHERE_CLAUSE/>
        <CONFIG_LU_NAME>$lu</CONFIG_LU_NAME>
        <FROM_VIEW>$vw</FROM_VIEW>
        <DEFINITION_MODIFIED_DATE>$NOW</DEFINITION_MODIFIED_DATE>
        <ROWKEY>$entRk</ROWKEY>
      </PROJECTION_CONFIG_ENTITIES_ROW>
    </PROJECTION_CONFIG_ENTITIES>
    <PROJ_CONFIG_ENTASSOCS>
  </PROJ_CONFIG_ENTASSOCS>
    <PROJ_CONFIG_ACTIONS>
  </PROJ_CONFIG_ACTIONS>
  </CUSTOM_PROJCONFIG>
</CUSTOM_OBJECT>
"@
}

function New-ManifestXml($packageName, $description, $items) {
    $pkgId = [System.Guid]::NewGuid().ToString("N").ToUpper()
    $itemsXml = foreach ($item in $items) {
@"
    <ITEMS_ROW>
      <NAME>$($item.Name)</NAME>
      <TYPE>$($item.Type)</TYPE>
      <DESCRIPTION>$($item.Desc)</DESCRIPTION>
      <FILENAME>$($item.File)</FILENAME>
    </ITEMS_ROW>
"@
    }
@"
<?xml version="1.0"?>
<APPLICATION_CONFIGURATION>
  <EXPORT_DEF_VERSION>1</EXPORT_DEF_VERSION>
  <PACKAGE_ID>$pkgId</PACKAGE_ID>
  <NAME>$packageName</NAME>
  <DESCRIPTION>$description</DESCRIPTION>
  <AUTHOR>generated</AUTHOR>
  <VERSION>CFG $DATESHORT</VERSION>
  <VERSION_TIME_STAMP>$NOW</VERSION_TIME_STAMP>
  <ORIGIN>hm-schema-generator</ORIGIN>
  <LAST_MODIFIED_DATE>$NOW</LAST_MODIFIED_DATE>
  <ITEMS>
$($itemsXml -join "")
  </ITEMS>
  <ADDITIONAL_ITEMS/>
</APPLICATION_CONFIGURATION>
"@
}

function New-Package($zipPath, $packageName, $description, $tables) {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem

    $enc   = [System.Text.Encoding]::UTF8
    $stream = [System.IO.MemoryStream]::new()
    $zip   = [System.IO.Compression.ZipArchive]::new($stream, 'Create', $true)

    $items = [System.Collections.Generic.List[hashtable]]::new()

    foreach ($tableName in $tables.Keys) {
        $cols = $tables[$tableName]
        $lu   = Get-LuName $tableName
        $disp = Get-EntityPrompt $tableName

        $luFile   = "CustomLogicalUnit-$lu.xml"
        $projFile = "CustomProjection-$lu.xml"
        $cfgFile  = "ProjectionConfiguration-$lu.xml"

        $luXml   = New-CustomLuXml   $tableName $cols
        $projXml = New-CustomProjectionXml $tableName
        $cfgXml  = New-ProjectionConfigXml $tableName

        foreach ($pair in @(
            @{ Path = "Items/$luFile";   Xml = $luXml },
            @{ Path = "Items/$projFile"; Xml = $projXml },
            @{ Path = "Items/$cfgFile";  Xml = $cfgXml }
        )) {
            $entry  = $zip.CreateEntry($pair.Path)
            $writer = [System.IO.StreamWriter]::new($entry.Open(), $enc)
            $writer.Write($pair.Xml)
            $writer.Dispose()
        }

        $items.Add(@{ Name=$disp;  Type='CUSTOM_LU';         Desc='';     File=$luFile })
        $items.Add(@{ Name=$lu;    Type='CUSTOM_PROJECTION';  Desc=$disp;  File=$projFile })
        $items.Add(@{ Name=$lu;    Type='CUSTOM_PROJCONFIG';  Desc='';     File=$cfgFile })
    }

    $manifest = New-ManifestXml $packageName $description $items
    $mEntry   = $zip.CreateEntry("$packageName.xml")
    $mWriter  = [System.IO.StreamWriter]::new($mEntry.Open(), $enc)
    $mWriter.Write($manifest)
    $mWriter.Dispose()

    $zip.Dispose()

    [System.IO.File]::WriteAllBytes($zipPath, $stream.ToArray())
    $stream.Dispose()
    Write-Host "Created: $zipPath"
}

$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

New-Package `
    (Join-Path $dir 'LOG_OPT_Essential.zip') `
    'LOG_OPT_Essential' `
    'LOG OPT: Hugin and Munin essential input entities' `
    $ESSENTIAL_TABLES

New-Package `
    (Join-Path $dir 'LOG_OPT_Result.zip') `
    'LOG_OPT_Result' `
    'LOG OPT: Hugin and Munin result entities' `
    $RESULT_TABLES

Write-Host "Done."
