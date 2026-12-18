# Heating With Terminal Cooling HVAC

Creates a heating source and cooling-only PTACs together in unserved zones. Chaining a heating measure
with `hvac_ptac` fails because each create operation rejects zones the other already serves.

| `heating_source` | Heating | Outdoor air |
| --- | --- | --- |
| `central_gas_furnace` (default) | One shared constant-volume gas-furnace air loop, supply air reset to the coldest zone | Furnace loop; PTACs do not ventilate |
| `hot_water_baseboard` | Hot-water baseboard per zone on a new boiler loop | PTACs |
| `electric_baseboard` | Electric baseboard per zone | PTACs |
| `hot_water_ptac_coil` | Hot-water coil in each PTAC on a new boiler loop | PTACs |

Every PTAC cools with a single-speed DX coil. Except for `hot_water_ptac_coil`, its heating coil is a
zero-capacity, always-off electric placeholder, so the PTAC never heats. `boiler_fuel` applies only to
the hot-water options. A PTAC does not ventilate in a zone that a dedicated outdoor-air system already
serves; the PTACs in the other target zones do.

Zone equipment order: existing equipment (a dedicated outdoor-air terminal, a zone exhaust fan) stays first for
cooling and heating; an exhaust fan carries no load, so this doesn't change how the load is split.
Next, in both orders, comes the new unit that brings in outdoor air: the furnace diffuser, or the PTAC when
it ventilates. EnergyPlus gives each unit the load left by the units before it, so outdoor air delivered
after the zone load is met would leave the zone off setpoint. When the PTACs do not ventilate (a dedicated
outdoor-air system serves the zones), the PTAC cools first and the baseboard heats first.

Only `operation=create` is supported. The zones must be unserved, apart from dedicated outdoor-air
systems and zone exhaust fans (`Fan:ZoneExhaust`), which are kept. `central_gas_furnace` cannot be combined
with a dedicated outdoor-air system, so the measure rejects it on zones that one already serves.

## BuildingSync mapping

| Measure input | Candidate BuildingSync field(s) | Selection rule | Confidence/notes |
|---|---|---|---|
| Selection | Two `Delivery` records in one `HVACSystem` serving the same premises, in the explicit form: the heating `Delivery` references a `CoolingSource` with `CoolingSourceType/NoCooling`, and the PTAC `Delivery` (`DXSystemType = "Packaged terminal air conditioner (PTAC)"`) references a `HeatingSource` with `HeatingSourceType/NoHeating`. `hot_water_ptac_coil` is one `Delivery` whose PTAC is heated from a hot-water boiler plant | Use only when the heating and terminal cooling records serve the same zone scope | High when the IDREFs agree. Otherwise a resolution profile must confirm the pairing |
| `heating_source` | `HeatingSourceType/Furnace` with a `DeliveryType/CentralAirDistribution` `Delivery` → `central_gas_furnace`; `HeatingSourceType/SourceHeatingPlantID` → `HeatingPlant/Boiler/BoilerType = "Hot water"` with `Delivery/DeliveryType/ZoneEquipment/Convection/ConvectionType = "Perimeter baseboard"` → `hot_water_baseboard`; `HeatingSourceType/ElectricResistance` with the same baseboard `Delivery` → `electric_baseboard`; `HeatingSourceType/SourceHeatingPlantID` → hot-water boiler with the PTAC as its delivery → `hot_water_ptac_coil` | The heating delivery decides the option | Medium. Confirm the hot-water arrangement |
| `boiler_fuel` | `HeatingPlant/PrimaryFuel` on the boiler plant; exports may repeat it on `HeatingSource/PrimaryFuel` | The plant value wins, else the source value; a disagreement between them is conflicting input. Natural gas → `NaturalGas`, Electricity → `Electricity`, Fuel oil no 1 → `FuelOilNo1`, Fuel oil no 2 → `FuelOilNo2`, Propane and Liquid propane → `Propane` | High when present. A missing, `Unknown` or unsupported fuel is not defaulted (missing detailed fields are not permission to select measure defaults). District steam or district hot water is a district-heating configuration, not a boiler fuel |
| `target_zone_names` | `LinkedPremises` IDREFs on the HVAC system or its components | Resolve every IDREF to an exact model-zone name | The consumer resolves BuildingSync IDs to model names |
| `standards_template` | No direct BuildingSync field | Set by workflow or baseline policy | Not audit data |

### Selection rules

Abbreviations: `D` = `Delivery`; `A` = `D/DeliveryType/CentralAirDistribution`; `Z` = `D/DeliveryType/ZoneEquipment`; `HS`/`CS` = the `HeatingSource`/`CoolingSource` referenced by `D/HeatingSourceID/@IDref` / `D/CoolingSourceID/@IDref`; `H`/`C` = their `HeatingSourceType`/`CoolingSourceType`; `DX` = `C/DX`; `HP` = the `HeatingPlant` referenced by `H/SourceHeatingPlantID/@IDref`; `CN` = a referenced `CondenserPlant`.

Every delivery needs **both** `HeatingSourceID` and `CoolingSourceID`, each resolving to exactly one record of the right kind; duplicate, broken or wrong-kind references fail. A missing `NoHeating`/`NoCooling` reference is missing input. Treating it as absent heating or cooling is a named **non-blocking by policy** exception (see [Mapping results and exceptions](#mapping-results-and-exceptions)).

**Separate heating with cooling-only PTAC** (two deliveries, one `HVACSystem`, same premises; heating `D` → `CS` with `exists(C/NoCooling)`; PTAC `D` → `HS` with `exists(H/NoHeating)`):

- PTAC half: `exists(Z)`; `DX/DXSystemType = "Packaged terminal air conditioner (PTAC)"`; `CS/PrimaryFuel = "Electricity"`; `CS/CoolingMedium` in `{ "Air", "Refrigerant" }`; absent `Z/Convection`, `Z/Radiant`, `Z/Other`, `Z/FanBased/FanBasedDistributionType`. `DX/CondenserPlantIDs` absent, or resolving to `CN` with `exists(CN/AirCooled)` and no `EvaporativelyCooledCondenser`.
- `central_gas_furnace`: `exists(A)`; `A/AirDeliveryType = "Central fan"`; `A/TerminalUnit = "CAV terminal box no reheat"`; `A/ReheatSource = "None"`; `HeatingAndCoolingSystems/ZoningSystemType` in `{ "Single zone", "Multi zone" }`; `exists(H/Furnace)`, `H/Furnace/FurnaceType` in `{ "Warm air", "Other" }`; `HS/PrimaryFuel = "Natural gas"`; `HS/HeatingMedium = "Air"`; `HS/Quantity = 1`; absent `A/ReheatPlantID`, `A/FanBased/FanBasedDistributionType`.
- `electric_baseboard`: `Z/Convection/ConvectionType = "Perimeter baseboard"`; `exists(H/ElectricResistance)`; `HS/PrimaryFuel = "Electricity"`; `HS/HeatingMedium = "Air"`; absent `Z/Radiant`, `Z/Other`, `Z/FanBased/FanBasedDistributionType`.
- `hot_water_baseboard`: the same baseboard delivery; `HP/Boiler/BoilerType = "Hot water"`; `HS/HeatingMedium = "Hot water"`; `HP/Quantity` and `HP/Boiler/Quantity` = `1`.

**PTAC with hot water coil** (`hot_water_ptac_coil`, one delivery): `exists(Z)`; `HP/Boiler/BoilerType = "Hot water"`; `HS/HeatingMedium = "Hot water"`; the PTAC cooling half above; `HP/Quantity` and `HP/Boiler/Quantity` = `1`.

**Identity:** one call builds one furnace loop or one boiler loop. Several pairs, or several heating deliveries sharing one furnace or boiler plant, go in one call on their zone union; do not split one plant across calls. At most one plant-generating call runs on a model without existing plant loops. `central_gas_furnace` cannot share zones with a DOAS.

Not this measure: gas-heated PTACs, standalone baseboards or radiators, and steam or district heating are **not mappeable in this gem**.

## Mapping results and exceptions

A consumer classifies each BuildingSync record as a match, missing input, conflicting input, mapping gap (the measure exists but the schema or measure cannot pin down the configuration), or **not mappeable in this gem**. Only a match runs this measure. Another result can be relaxed only through a named exception: **non-blocking by policy** (a deliberate departure) or **approximation** (a stand-in model). Report each as a warning with its name, the affected IDs and zones, the original result, and what was generated or omitted. Strict mode, the default, disables every exception. Never drop an unsupported constituent silently.

## Workflow order

1. Prepare the model: standards building type, climate zone and design days (for example from `create_typical_building_from_model`).
2. Conditioning topology measures, including this one, each with its exact zone set.
3. `hvac_doas` / `hvac_ventilation_only`, last among topology steps.
4. Optional sizing inputs: design supply-air temperatures (`modify_existing_air_loop_controls`) or design loop exit temperatures (`modify_existing_plant_loop_temperatures`) meant to drive sizing.
5. `apply_standard_hvac_sizing_and_efficiency`, once for the whole model.
6. Post-sizing additions from outside this gem, such as ComStock's `upgrade_hvac_exhaust_air_energy_or_heat_recovery`. This gem does not create heat recovery.
7. Final audited overrides with `modify_existing_*`. Step 5 can overwrite values set before it. Apply the `comstock_erv` preset before audited effectiveness values.

Modifiers resolve their target objects when they run; a step with no matching object fails. Do not re-run topology or sizing after step 7 without rebuilding the plan.
