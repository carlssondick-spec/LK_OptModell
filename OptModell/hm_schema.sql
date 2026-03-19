/*!metadata
{
   "title": "Hugin & Munin Reference Manual",
   "version": "0.1"
}

*/

------------------------------------------------------
--- Introduction
------------------------------------------------------
/*!intro Introduction

In this document we list the data requirements for the Hugin & Munin optimization model, including all required and optional data tables that can be used to define a Hugin & Munin data case.

This document also contains a list of all possible tables that may be created when the solver has finished successfully in the section about <<_result_tables,Result tables>>.

*/

------------------------------------------------------
--- Essential tables
------------------------------------------------------

/*!essential Essential tables

This section lists the most essential tables that are required to define a Hugin & Munin data case.

.Overview of the minimum set of required tables.
[%autowidth.stretch,options="header"]
|===
| Table                                         | Description
| <<parameters,parameters>>	| 
| <<production_site,production_site>>	| This table provides detailed information on the production plans for various sites, including the production of raw materials, pellets, and special products. This table is essential for managing and tracking the planned production quantities across different periods and locations.
| <<production_base_fixed,production_base_fixed>>	| This table  define the production modes that are locked to specific products. This table only includes combinations where the production mode is locked, meaning that for certain periods and sites, specific products are fixed for production. This table manage  fixed commitments to produce certain products. 
| <<production_raw_downtime,production_raw_downtime>>	| This table is used to record the production downtime for raw materials at specific sites, measured in hours within a 24-hour cycle. This table only includes entries for periods that have downtime.
| <<production_base_downtime,production_base_downtime>>	| This table is used to record the production downtime for base products at specific sites, measured in hours within a 24-hour cycle. This table only includes entries for periods that have downtime.
| <<dock_downtime,dock_downtime>>	| This table sets the downtime for loading vessels at defined docks, easured in hours within a 24-hour cycle. This table only includes entries for periods that have downtime.
| <<local_demand,local_demand>>	| This table defines local demand, includes site for train transports. Does not include local demand set by vessel transports.
| <<service_available,service_available>>	| This table is used to define the minimum service capacity required for moving materials, specified in hours for each defined time period. This table sets the parameters for service availability, including the minimum and maximum number of hours and the cost of overtime.
| <<service_overtime_max_month,service_overtime_max_month>>	| This table is specifically designed to establish the maximum service capacity for handling moving materials per month, with the capacity set in terms of the maximum amount of hours available for overtime during each defined time period.
| <<trains_planned,trains_planned>>	| This table defines the schema to track the scheduling of trains that transport products from various sites to harbors. This table specifically lists the trains that are planned for loading but have not yet been loaded, thus providing schedule of pending shipments.
| <<trains_transit,trains_transit>>	| This table is defined the monitor trains that are actively in transit, transporting products between different sites. This table records details of the trains that have already been loaded with specific base products. OBS! Only trains given for the first day of the planning period will be considered.
| <<vessels_loading,vessels_loading>>	| This table defines and tracks vessels that are currently being loaded or are in the setup phase at various docks. This table records details about the specific dock, the vessel involved, the type of product being loaded, the hours already spent on setup, and the quantity of the product already loaded onto the vessel.
| <<train_leg_available_slots,train_leg_available_slots>>	| This table quantifies the available time slots for train routes, facilitating transport between different sites. This table is structured to record the number of even-numbered slots available for a train route from one location to another during a specified period. Each entry ensures the maximum availability of transport capacity by train route detailing slots that represent the possible number of train operations on that route.
| <<train_combo_available_slots,train_combo_available_slots>>	| This table defines the maxiumum shared time slots for a combo route. The individual train routs included in a combo route can not in total exceed the defined maximum time slots of the combined route.
| <<inventory_basic,inventory_basic>>	| This table gives basic information about inventory that can be changed. Some data is only applicable to inventory at certain locations.
| <<inventory_products,inventory_products>>	| This table defines product-specific storage guidelines and quantities within inventory handling of raw material and base products. All quantities are given in kton.
| <<vessel_layday,vessel_layday>>	| This table defines the laydays of unique vessels for loading the base product from a location and dock. The layday is defined by a fixed date or a timeframe defined by from and to possible arrival. The table also includes a demurrage cost that is unique by vessel. Often set by the vessel size or client agreement.
| <<vessel_product_quantity,vessel_product_quantity>>	| This table defines the demanded base product being loaded to a vessel and shipped to end customer. The vessel can have a mixed demand of base product as defined by vessel products. 
| <<vessel_dock_cost,vessel_dock_cost>>	| This table defines the cost of loading a vessel by defined docks. 
|===

*/

/*
@section essential
*/
create table parameters(
    parameter_id integer not null references parameter_ids(id),
    value text not null,
    case_id text not null,
    unique(parameter_id)
);

/*
This table provides detailed information on the production plans for various sites, including the production of raw materials, pellets, and special products. This table is essential for managing and tracking the planned production quantities across different periods and locations.
@section essential
*/
create table production_site(
    period integer not null references periods(id),
    site integer not null references sites(id),
    /* Quantity is given in kton */
    quantity real not null check (quantity >= 0),
    case_id text not null,
    unique(period,site)
);

/*
This table  define the production modes that are locked to specific products. This table only includes combinations where the production mode is locked, meaning that for certain periods and sites, specific products are fixed for production. This table manage  fixed commitments to produce certain products. 
@section essential
*/
create table production_base_fixed(
    period integer not null references periods(id),
    site integer not null references sites(id),
    base_product integer not null references products(id),
    case_id text not null,
    unique(period,site)
);

/*
This table is used to record the production downtime for raw materials at specific sites, measured in hours within a 24-hour cycle. This table only includes entries for periods that have downtime.
@section essential
*/
create table production_raw_downtime(
    period integer not null references periods(id),
    site integer not null references sites(id),
    /* Number of hours the site has downtime this period */
    downtime real not null check (downtime >= 0),
    case_id text not null,
    unique(period,site)
);

/*
This table is used to record the production downtime for base products at specific sites, measured in hours within a 24-hour cycle. This table only includes entries for periods that have downtime.
@section essential
*/
create table production_base_downtime(
    period integer not null references periods(id),
    site integer not null references sites(id),
    /* Number of hours the site has downtime this period */
    downtime real not null check (downtime >= 0),
    case_id text not null,
    unique(period,site)
);

/*
This table sets the downtime for loading vessels at defined docks, easured in hours within a 24-hour cycle. This table only includes entries for periods that have downtime.
@section essential
*/
create table dock_downtime(
    period integer not null references periods(id),
    dock integer not null references docks(id),
    /* Number of hours the dock has downtime this period */
    downtime real not null check (downtime >= 0),
    case_id text not null,
    unique(period,dock)
);

/*
This table defines local demand, includes site for train transports. Does not include local demand set by vessel transports.
@section essential
*/
create table local_demand(
    period integer not null references periods(id),
    /* The quantity is given in kton */
    quantity real not null check (quantity >= 0),
    case_id text not null,
    unique(period)
);

/*
This table is used to define the minimum service capacity required for moving materials, specified in hours for each defined time period. This table sets the parameters for service availability, including the minimum and maximum number of hours and the cost of overtime.
@section essential
*/
create table service_available(
    period integer not null references periods(id),
    /* Minimum number of hours to use to service carts. */
    min_available real not null check (min_available >=0),
    /* Maximum number of hours to use to service carts. */
    max_available real not null check (max_available >=0),
    /* Cost in kr/hour to use overtime */
    cost_overtime real not null check (cost_overtime >=0),
    case_id text not null,
    unique(period)
);

/*
This table is specifically designed to establish the maximum service capacity for handling moving materials per month, with the capacity set in terms of the maximum amount of hours available for overtime during each defined time period.
@section essential
*/
create table service_overtime_max_month(
    /* The first day of each month is given. */
    period integer not null references periods(id),
    /* Maximum number of hours available for overtime */
    max_overtime real not null check (max_overtime >= 0),
    case_id text not null,
    unique(period)
);

/*
This table defines the schema to track the scheduling of trains that transport products from various sites to harbors. This table specifically lists the trains that are planned for loading but have not yet been loaded, thus providing schedule of pending shipments.
@section essential
*/
create table trains_planned(
    location integer not null references locations(id),
    harbour integer not null references harbours(id),
    vessel_product integer not null references vessel_products(id),
    period integer not null references periods(id),
    /* Given in kton */
    quantity real not null check (quantity >=0),
    case_id text not null,
    unique(location,harbour,vessel_product,period)
);

/*
This table is defined the monitor trains that are actively in transit, transporting products between different sites. This table records details of the trains that have already been loaded with specific base products. OBS! Only trains given for the first day of the planning period will be considered.
@section essential
*/
create table trains_transit(
    harbour integer not null references harbours(id),
    vessel_product integer not null references vessel_products(id),
    period integer not null references periods(id),
    quantity real not null check (quantity >= 0),
    case_id text not null
);

/*
This table defines and tracks vessels that are currently being loaded or are in the setup phase at various docks. This table records details about the specific dock, the vessel involved, the type of product being loaded, the hours already spent on setup, and the quantity of the product already loaded onto the vessel.
@section essential
*/
create table vessels_loading(
    dock integer not null references docks(id),
    vessel_id integer not null references vessel_ids(id),
    vessel_product integer not null references vessel_products(id),
    /* Hours left of the setup time for the specific product before loading can start */
    setup_hours real not null check (setup_hours >=0),
    /* OBS! Given in ton. The quantity that has been loaded already is given. */
    quantity_loaded real not null check (quantity_loaded >=0),
    case_id text not null,
    unique(vessel_id,vessel_product)
);

/*
This table quantifies the available time slots for train routes, facilitating transport between different sites. This table is structured to record the number of even-numbered slots available for a train route from one location to another during a specified period. Each entry ensures the maximum availability of transport capacity by train route detailing slots that represent the possible number of train operations on that route.
@section essential
*/
create table train_leg_available_slots(
    location_from integer not null references locations(id),
    location_to integer not null references locations(id),
    period integer not null references periods(id),
    /* Number of slots (possible number of trains) */
    available_slots real not null check (available_slots >=0),
    case_id text not null,
    unique(location_from,location_to,period)
);

/*
This table defines the maxiumum shared time slots for a combo route. The individual train routs included in a combo route can not in total exceed the defined maximum time slots of the combined route.
@section essential
*/
create table train_combo_available_slots(
    combo_id integer not null references combo_ids(id),
    period integer not null references periods(id),
    available_slots real not null check (available_slots >=0),
    case_id text not null,
    unique(combo_id,period)
);

/*
This table gives basic information about inventory that can be changed. Some data is only applicable to inventory at certain locations.
@section essential
*/
create table inventory_basic(
    location integer not null references locations(id),
    inventory_id integer not null references inventory_ids(id),
    capacity real not null check (capacity >=0),
    /* If the inventory has a dead quantity, it is given here in kton. Only used for inventory in a harbour. If no dead quantity then either set -1 or leave empty. */
    dead_quantity real check (dead_quantity >=0),
    /* Maximum outflow speed from the dead part of the inventory, given in kton/day. Only used for inventory in a harbour. */
    dead_max_outflow real not null check (dead_max_outflow >=-1),
    /* Given in kton/day if there is a limit on the speed of flow in to outside inventory. If no limit then set -1 or leave empty. For harbours, give the outside inventory but for production inventory, give the inventory_id from which there is a limit how much can be sent to outside inventory. */
    max_inflow real check (max_inflow >=-1),
    /* Given in kton/day if there is a limit in the speed of flow out from the inventory */
    max_outflow real check (max_outflow >=-1),
    /* Cost for each ton added to the inventory, if any. Only used for inventory in harbour and at prodution sites but not in site inventories. */
    cost_in real check (cost_in >=0),
    /* Cost for each ton in inventory at the end of each period. */
    cost real check (cost >=0),
    /* 1 if it is possible to mix different products in this inventory. Only used for inventries in harbours. */
    mix_possible integer check (mix_possible >=0),
    /* kton/hour that can be offloaded with the vessel loader, if a vessel loader is needed. Only used for inventories in harbours. */
    time_vessel_loader real check (time_vessel_loader >=0),
    /* Cost/kton to load a train directly from this inventory, if applicable. Only used for inventories at production sites. */
    cost_load_to_train real check (cost_load_to_train >=0),
    case_id text not null,
    unique(location,inventory_id)
);

/*
This table defines product-specific storage guidelines and quantities within inventory handling of raw material and base products. All quantities are given in kton.
@section essential
*/
create table inventory_products(
    location integer not null references locations(id),
    inventory_id integer not null references inventory_ids(id),
    /* It can be either raw_products or vessel_product */
    product integer not null references products(id),
    /* Initial inventory level. */
    initial_quantity real not null check (initial_quantity >=0),
    /* Minimum allowed inventory level. Only used for raw materials. */
    min real not null check (min >=0),
    /* Minimum goal inventory level, if any. Only used for inventories in harbours and for raw materials. */
    goal_min real check (goal_min >=0),
    /* Maximum goal inventory level, if any. Only used for raw materials. */
    goal_max real check (goal_max >=0),
    case_id text not null,
    unique(location,inventory_id,product)
);

/*
This table defines the laydays of unique vessels for loading the base product from a location and dock. The layday is defined by a fixed date or a timeframe defined by from and to possible arrival. The table also includes a demurrage cost that is unique by vessel. Often set by the vessel size or client agreement.
@section essential
*/
create table vessel_layday(
    vessel_id integer not null references vessel_ids(id),
    /* The start date and time of the layday */
    layday_from text not null,
    /* The end date of the layday */
    layday_to date not null,
    /* The demurrage for each day late. */
    demurrage real not null check (demurrage >=0),
    case_id text not null,
    unique(vessel_id)
);

/*
This table defines the demanded base product being loaded to a vessel and shipped to end customer. The vessel can have a mixed demand of base product as defined by vessel products. 
@section essential
*/
create table vessel_product_quantity(
    vessel_id integer not null references vessel_ids(id),
    /* The first product has position 1 and so on increasing */
    product_position integer not null check (product_position >= 1),
    vessel_product integer not null references vessel_products(id),
    /* Quantity in ton, or max factor of the total quantity of the following product (the next product_position) that this product can be used if less than 1. */
    quantity real not null check (quantity >=0),
    case_id text not null,
    unique(vessel_id,vessel_product)
);

/*
This table defines the cost of loading a vessel by defined docks. 
@section essential
*/
create table vessel_dock_cost(
    vessel_id integer not null references vessel_ids(id),
    dock integer not null references docks(id),
    cost real not null check (cost >=-1),
    case_id text not null,
    unique(vessel_id,dock)
);


---------------------------------------------------------------------------
--- Master data tables
---------------------------------------------------------------------------
/*!master Master data tables

All master tables are automatically populated from values found
in other tables. If you give data for a master table then you
override this behavior.

*/

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table periods(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table sites(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table docks(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table locations(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table harbours(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table vessel_products(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table vessel_ids(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table combo_ids(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table inventory_ids(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table base_products(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table raw_products(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table products(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated and is therefore not required.
@section master
*/
create table product_types(
    id integer primary key,
    name text unique not null
);

/*
This table is automatically populated from the <<parameters,parameters>> table and is not required.
@section master
*/
create table parameter_ids(
    id integer primary key,
    name text unique not null
);


/*
This is a table used for verification against <<sites,sites>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table sites_check(
    name text unique not null
);

/*
This is a table used for verification against <<docks,docks>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table docks_check(
    name text unique not null
);

/*
This is a table used for verification against <<locations,locations>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table locations_check(
    name text unique not null
);

/*
This is a table used for verification against <<harbours,harbours>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table harbours_check(
    name text unique not null
);

/*
This is a table used for verification against <<vessel_products,vessel_products>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table vessel_products_check(
    name text unique not null
);

/*
This is a table used for verification against <<combo_ids,combo_ids>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table combo_ids_check(
    name text unique not null
);

/*
This is a table used for verification against <<inventory_ids,inventory_ids>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table inventory_ids_check(
    name text unique not null
);

/*
This is a table used for verification against <<base_products,base_products>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table base_products_check(
    name text unique not null
);

/*
This is a table used for verification against <<raw_products,raw_products>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table raw_products_check(
    name text unique not null
);

/*
This is a table used for verification against <<products,products>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table products_check(
    name text unique not null
);

/*
This is a table used for verification against <<product_types,product_types>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table product_types_check(
    name text unique not null
);

/*
This is a table used for verification against <<parameter_ids,parameter_ids>> and part of basic tables and not given as input.
@exclude yes
@section verify
*/
create table parameter_ids_check(
    name text unique not null
);


---------------------------------------------------------------------------
--- Result tables
---------------------------------------------------------------------------
/*!result Result tables

*/

/*
This table is used to track where production activities are utilized across different locations, sites, and periods. 
@section result
*/
create table production(
    location integer not null references locations(id),
    site text not null,
    period integer not null references periods(id),
    vessel_product text not null,
    /* Quantity is given in kton. */
    quantity real not null check (quantity >=-0.0001),
    /* Days factor is a value represenation of utlized production during a full day cycle that equals 1. Thereby providing a procentage of utilized production from 0 to 1. */
    days_factor real not null check (days_factor >=-0.0001),
    /* Color attribute. */
    color integer not null,
    /* Case specific name for unique case id. */
    case_id text not null
);

/*
This table is used to track the chronological order of production activities at various locations and sites. 
@section result
*/
create table production_sequence(
    location integer not null references locations(id),
    site text not null,
    /* Start time for a specific production cycle at a defined location.  */
    start_time text not null,
    /* Finish time for a production cycle at a defined location. */
    finish_time text not null,
    vessel_product text not null,
    /* Quantity is given in kton */
    quantity real not null check (quantity >=-0.0001),
    /* Days factor is a value represenation of utlized production during a full day cycle that equals 1. Thereby providing a procentage of utilized production from 0 to 1. */
    days_factor real not null check (days_factor >=-0.0001),
    /* Color attribute. */
    color integer not null,
    /* Case specific name for results linked with the case id. */
    case_id text not null
);

/*
This table is used to track the quantities of various products stored in different inventories across multiple locations and periods.
@section result
*/
create table inventory(
    location integer not null references locations(id),
    inventory_id text not null,
    period integer not null references periods(id),
    /* Product that can be stored, handled or produced, refering to either raw product or base product. Reference for products are given in product_id. */
    product text not null,
    /* Quantity is given in kton */
    quantity real not null,
    /* Color attribute. */
    color integer not null,
    /* Case specific name for unique case id. */
    case_id text not null,
    unique(location,inventory_id,period,product)
);

/*
This table is designed to track the quantities of products transported via train routes over specific periods.
@section result
*/
create table train_slots(
    /* Unique train route given in train_routes. */
    train_route_id text not null,
    period integer not null references periods(id),
    /* Number of slots used (doesn't have to be integer). */
    used_slots real not null check (used_slots >=0),
    /* Number of slots used (float). */
    used_slots_dbl real not null check (used_slots_dbl >=-0.0001),
    /* Number of slots available. */
    available_slots real not null check (available_slots >=0),
    /* Given maximum capacity for each slot. */
    capacity_max real not null check (capacity_max >=-0.0001),
    /* Case specific name for unique case id. */
    case_id text not null,
    unique(train_route_id,period)
);

/*
This table is designed to track the quantities of products transported via train routes over specific periods.
@section result
*/
create table train_quantities(
    /* Unique train route given in train_routes. */
    train_route_id text not null,
    period integer not null references periods(id),
    vessel_product text not null,
    /* Quantity is given in kton */
    quantity real not null check (quantity >=-0.0001),
    /* Days factor is a value represenation of utlized production during a full day cycle that equals 1. Thereby providing a procentage of utilized production from 0 to 1. */
    days_factor real not null check (days_factor >=-0.0001),
    /* Given maximum capacity by train transports.  */
    capacity_max real not null check (capacity_max >=-0.0001),
    /* Color attribute. */
    color integer not null,
    /* Case specific name for unique case id. */
    case_id text not null,
    unique(train_route_id,period,vessel_product)
);

/*
This table is used to track the allocation of service times across different periods and service types.
@section result
*/
create table service_time(
    period integer not null references periods(id),
    /* Type of information */
    type text not null,
    /* The amount of service hours by period (given in hours 0 to 24).  */
    time real not null check (time >=-0.0001),
    /* Color attribute. */
    color integer not null,
    /* Case specific name for unique case id. */
    case_id text not null
);

/*
This table is used to track the availability and quantities of service carts allocated across different periods and service types.
@section result
*/
create table service_carts(
    period integer not null references periods(id),
    /* Type of information */
    type text not null,
    /* Quantity is given in kton */
    quantity real not null check (quantity >=-0.0001),
    /* Color attribute. */
    color integer not null,
    /* Value for available capacity depending on theoretical maximum that equals 1. */
    availability real not null check (availability >=-0.0001 AND availability <= 1.0001),
    /* Case specific name for unique case id. */
    case_id text not null
);

/*
This table is used to track the work load (capacity utlization) in tonkm for train transports between different locations.
@section result
*/
create table tonkm(
    period integer not null references periods(id),
    /* Type of information */
    type text not null,
    /* Quantity is given in kton */
    quantity real not null check (quantity >=-0.0001),
    /* Color attribute. */
    color integer not null,
    /* Case specific name for unique case id. */
    case_id text not null,
    unique(period,type)
);

/*
This table is used to track the sequence of vessel operations at various locations. This table ensures accurate tracking and scheduling of vessel activities, from arrival to loading completion.
@section result
*/
create table vessel_sequence(
    vessel_id text not null,
    location text not null,
    dock integer not null references docks(id),
    vessel_product text not null,
    /* Start time for setup and loading sequence at given dock.  */
    start_time text not null,
    /* Start time for a loading of base product at a given dock.  */
    loading_start_time text not null,
    /* End time for loading vessel and set time for departure at given dock. */
    loading_finishing_time text not null,
    /* Quantity is given in kton */
    quantity real not null check (quantity >=-0.0001),
    /* Number of days loading starts after last layday. */
    no_days_late integer not null,
    /* Time factor is a value represenation of utlized loading time during a full day cycle that equals 1. Thereby providing a procentage of utilized production from 0 to 1. */
    time_factor real not null,
    /* Color attribute. */
    color integer not null,
    /* Case specific name for unique case id. */
    case_id text not null
);

/*
This table is used to track the demurrage costs at a specific dock with a unique vessel, also tracking the number of days delayed. 
@section result
*/
create table demurrage(
    location integer not null references locations(id),
    dock integer not null references docks(id),
    vessel_id integer not null references vessel_ids(id),
    period integer not null references periods(id),
    /* Number of days loading starts after last layday. */
    no_days_late integer not null check (no_days_late >= 0),
    /* Demurage cost modelled is a penalty cost that is determined by a modified demurage cost by vessel and number of days late starting from the last layday. */
    demurrage_cost_model real not null check (demurrage_cost_model >=-0.0001),
    /* Demurage cost is a penalty cost that is determined by demurage cost by vessel and number of days late starting from the last layday. */
    demurrage_cost_real real not null check (demurrage_cost_real >=-0.0001),
    /* Case specific name for unique case id. */
    case_id text not null
);

/*
This table includes different defined costs that are summarized from the optimization model.
@section result
*/
create table costs(
    period integer not null references periods(id),
    /* Cost of production swapping between different campaigns.  */
    cost_change_campain real not null check (cost_change_campain >=-0.0001),
    /* Cost of production for base products at sites.  */
    production_cost_site real not null check (production_cost_site >=-0.0001),
    /* Cost of storing raw products in inventories.  */
    inventory_cost_raw real not null check (inventory_cost_raw >=-0.00010),
    /* Penalty cost for going below set minimum levels for raw products.  */
    cost_negative_inventory_raw real not null check (cost_negative_inventory_raw >=-0.00010),
    /* Cost of inventory at sites.  */
    inventory_cost_site real not null check (inventory_cost_site >=-0.00010),
    /* Cost of exterior inventory at site. Exterior inventories is outside production facilities.  */
    inventory_cost_exterior_site real not null check (inventory_cost_exterior_site >=-0.00010),
    /* Cost of deliveries to exterior inventories. */
    cost_transport_to_exterior_inventory_site real not null check (cost_transport_to_exterior_inventory_site >=-0.00010),
    /* Cost of train transports. */
    transport_cost_train real not null check (transport_cost_train >=-0.00010),
    /* Cost of inventory at all harbours. */
    inventory_cost_harbour real not null check (inventory_cost_harbour >=-0.00010),
    /* Cost of delivery to inventory at all harbours. */
    cost_transport_to_inventory_harbour real not null check (cost_transport_to_inventory_harbour >=-0.00010),
    /* Cost of delivery to virtual inventory at all harbours (not allowed). */
    cost_transport_to_virtual_inventory_harbour real not null,
    /* Cost of loading vessels.  */
    loading_cost_vessels real not null check (loading_cost_vessels >=-0.00010),
    /* Income from delivering base products at the base products price upon loading is finished.  */
    revenue_vessels real not null,
    /* Penalty cost for not fully filling a complete vessel for transport. Failed to deliver demand. */
    penalty_not_fulfilled_demand_vessels real not null check (penalty_not_fulfilled_demand_vessels >=-0.00010),
    /* Penalty cost for delivering the set local demand.  */
    penalty_not_fulfilled_local_demand real not null check (penalty_not_fulfilled_local_demand >=-0.00010),
    /* Cost of producing raw products at production locations. */
    cost_production_raw real not null check (cost_production_raw >=-0.00010),
    /* Cost of transporting raw products. */
    cost_transport_raw real not null check (cost_transport_raw >=-0.00010),
    /* Penalty cost for keeping raw products above set maximum target. */
    penalty_inventory_raw real not null check (penalty_inventory_raw >=-0.00010),
    /* Penalty cost for vessel not delivering any base products. Failed to deliver. */
    penalty_not_fulfilled_vessel_trips real not null check (penalty_not_fulfilled_vessel_trips >=-0.00010),
    /* Penalty cost for not delivering even daily train flows over a week. */
    cost_train_quantity_deviate_from_daily_average_weekly real not null check (cost_train_quantity_deviate_from_daily_average_weekly >=-0.00010),
    /* Cost of demurrage is defined by the vessel cost of not being loaded starting from the last layday.  */
    demurrage real not null check (demurrage >=-0.00010),
    /* Cost below target level per product (compared to lp) */
    cost_lp_product real not null check (cost_lp_product >=-0.00010),
    /* Cost below target level (compared to lp) */
    cost_lp_total real not null check (cost_lp_total >=-0.00010),
    /* Penalty cost below target campaign length at site. */
    deviate_target_campain_site real not null check (deviate_target_campain_site >=-0.00010),
    /* Case specific name for unique case id. */
    case_id text not null,
    unique(period)
);

/*
This tableis used to track the vessels not loaded, both the ones that need to be loaded and the ones that are optional.
@section result
*/
create table not_loaded_vessels(
    vessel_id text not null,
    /* The start date of the layday */
    layday_from text not null,
    /* The end date of the layday */
    layday_to text not null,
    /* Docks that can load the vessel */
    docks text not null,
    /* The demurrage for each day late. */
    demurrage real not null check (demurrage >=0),
    /* If the vessel is optional then 1, otherwise 0. */
    optional text not null,
    all_products text not null,
    /* Case specific name for unique case id. */
    case_id text not null,
    unique(vessel_id)
);

/*
This table is used to track how the vessels are loaded. This table ensures tracking of from which inventory_ids the vessel is loaded.
@section result
*/
create table vessel_loadings(
    inventory_id text not null,
    dock integer not null references docks(id),
    vessel_product text not null,
    vessel_id text not null,
    period integer not null references periods(id),
    quantity real not null check (quantity >=-0.0001),
    price_product real not null,
    case_id text not null
);
