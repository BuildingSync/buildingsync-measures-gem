# Ventilation-Only HVAC

Adds a central supply-only ventilation loop, without heating or cooling, to zones without air-loop service, or replaces the air loops serving selected zones. Zone equipment is kept.

## Arguments

| Argument | Meaning | Default |
|---|---|---|
| `operation` | `create` or `replace` | `create` |
| `target_zone_names` | Exact comma-separated model zones; blank selects all only for `create` | Blank |
| `standards_template` | Workflow template recorded for consistency | `90.1-2019` |

## BuildingSync mapping

| Measure input | Candidate BuildingSync field(s) | Selection rule | Confidence/notes |
|---|---|---|---|
| `operation` and L200 selection (preferred) | `HVACSystem/OtherHVACSystems/OtherHVACSystem/OtherHVACType/MechanicalVentilation/VentilationType = "Supply only"`; `HeatingAndCoolingSystems/HeatingSources/HeatingSource/HeatingSourceType/NoHeating`; `CoolingSources/CoolingSource/CoolingSourceType/NoCooling`; `Deliveries/Delivery/DeliveryType/CentralAirDistribution` | `create` for zones without air-loop service; `replace` only when the workflow explicitly replaces the air loops on those zones. `@Status` alone never selects `replace`. All rules in [Selection rules](#selection-rules) must hold | High when every selection rule holds |
| L100/L000 family label | `HVACSystem/PrincipalHVACSystemType = "Ventilation Only"` | Identifies the family only. Generating from it alone needs a named exception (see [Mapping results and exceptions](#mapping-results-and-exceptions)); L200 detail always overrides it | Not a match |
| MANUAL CHECK | Heating/cooling are merely absent rather than explicit, ventilation type is not `Supply only`, or central delivery cannot be joined | Confirm ventilation-only topology and complete replacement scope | Required if any condition applies |
| `target_zone_names` | Ventilation/delivery/HVAC `LinkedPremises/ThermalZone/LinkedThermalZoneID/@IDref`; alternatives `LinkedSpaceID/@IDref` and `LinkedSectionID/@IDref` | Resolve all premises; include every shared-loop zone for `replace` | Consumer owns ID resolution |
| `standards_template` | No direct field | Workflow policy | Direct construction does not query standards data |

### Selection rules

Abbreviations: `O` = `OtherHVACSystem`, `MV` = `O/OtherHVACType/MechanicalVentilation`, `D` = a linked `Delivery`, `A` = `D/DeliveryType/CentralAirDistribution`, `H`/`C` = the heating/cooling source type referenced by `D/HeatingSourceID` / `D/CoolingSourceID`.

- `MV/VentilationType = "Supply only"`; `O/Integration = "Stand-alone"`; at least one `O/LinkedDeliveryIDs/LinkedDeliveryID/@IDref` resolves to a `D`.
- Every linked `D`: `exists(A)`; `A/AirDeliveryType = "Central fan"`; `A/TerminalUnit = "CAV terminal box no reheat"`; `A/ReheatSource = "None"`; `exists(H/NoHeating)`; `exists(C/NoCooling)`. Missing heating/cooling references are missing input, not proof of unconditioned air.
- Absent: `A/ReheatPlantID`, `A/FanBased/FanBasedDistributionType`, `MV/MakeupAirSourceID`, `MV/VentilationControlMethods`, `MV/VentilationZoneControl`.
- Guards: `MV/DemandControlVentilation` is `false` or `0`; `O/PrimaryFuel = "Electricity"`; `O/Quantity = 1`.
- One call per `O`; its zones are the union of the linked deliveries' zones. Ventilation deliveries are distinct from conditioning deliveries and belong to only one ventilation `O`; ventilation loops do not overlap, and no unsupported HRV/ERV/exhaust/humidity-control constituent may be attached.
- Not this measure: `Exhaust only` and spot exhaust, whatever the `O/Integration` value, are **not mappeable in this gem**; supply ventilation is not an exhaust substitute. HRV/ERV and supply-only units with heating or cooling are also not mappeable. `Dedicated outdoor air system` uses `hvac_doas`. An `O/Integration` of `Integrated with central/local air distribution` with another ventilation type needs no ventilation measure: the conditioning system supplies the outdoor air.

### Behavior

This measure constructs topology directly. It can be combined with a zone-equipment topology (PTAC, PTHP, fan coil, WLHP, GSHP, radiant, VRF); air-loop topologies cannot share zones with it. Replacement keeps pre-existing plant loops that still serve loads, removes those left without loads, and rejects partial shared-loop removal, so `replace` must list every zone the loop serves. The loop supplies outdoor air directly to each zone through its own terminal and takes the first zone-equipment priority. Existing zone equipment is kept, and its outdoor air is set to 0 so the loop is the only ventilation source. Zone exhaust fans are kept. It creates no heating or cooling coils, heat recovery, or exhaust.

Run it after every conditioning topology measure: a zone-equipment measure run afterward keeps its own outdoor air, so ventilation would be counted twice.

## Mapping results and exceptions

A consumer classifies each BuildingSync record as a match, missing input, conflicting input, mapping gap (the measure exists but the schema or measure cannot pin down the configuration), or **not mappeable in this gem**. Only a match runs this measure. Another result can be relaxed only through a named exception: **non-blocking by policy** (a deliberate departure, such as reading `MV/VentilationType = "Unknown"` as untyped) or **approximation** (a stand-in model). Report each as a warning with its name, the affected IDs and zones, the original result, and what was generated or omitted. Strict mode, the default, disables every exception. Never drop an unsupported constituent silently.

## Workflow order

1. Prepare the model: standards building type, climate zone and design days (for example from `create_typical_building_from_model`).
2. Conditioning topology measures, each with its exact zone set.
3. `hvac_doas` / `hvac_ventilation_only`, last among topology steps.
4. Optional sizing inputs: design supply-air temperatures (`modify_existing_air_loop_controls`) or design loop exit temperatures (`modify_existing_plant_loop_temperatures`) meant to drive sizing.
5. `apply_standard_hvac_sizing_and_efficiency`, once for the whole model.
6. Post-sizing additions from outside this gem, such as ComStock's `upgrade_hvac_exhaust_air_energy_or_heat_recovery`. This gem does not create heat recovery.
7. Final audited overrides with `modify_existing_*`. Step 5 can overwrite values set before it. Apply the `comstock_erv` preset before audited effectiveness values.

Modifiers resolve their target objects when they run; a step with no matching object fails. Do not re-run topology or sizing after step 7 without rebuilding the plan.